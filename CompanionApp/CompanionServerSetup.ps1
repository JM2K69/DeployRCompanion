#Requires -Version 7.0

<#
.SYNOPSIS
    Provides the planned and resumable full-stack DeployR server setup used by Companion.
.DESCRIPTION
    Installs the documented full PXE stack in guarded stages: prerequisites, SQL Express,
    2PXE, iPXE Web Service, StifleR, and DeployR. IIS is intentionally not used. DeployR
    retains its SQLite default. Setup scripts are bundled with Companion and are never
    downloaded and executed from a mutable branch.
.NOTES
    Author: Copilot
    Created: 2027-01-01
    Change History:
    2027-01-01 - Add per-stage installation and verified stable release downloads for setup packages.
    2027-01-01 - Add guided full-stack setup planning, package validation, execution, and resume state.
#>

function Test-CompanionSetupAdministrator {
    ([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-CompanionSetupPendingReboot {
    $reasons = [Collections.Generic.List[string]]::new()
    foreach ($path in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    )) {
        if (Test-Path -LiteralPath $path) {
            $reasons.Add($(if ($path -like '*Component Based Servicing*') {
                'Windows Component Servicing has a reboot pending.'
            } else {
                'Windows Update has a reboot pending.'
            }))
        }
    }
    return [pscustomobject]@{ Pending = $reasons.Count -gt 0; Reason = ($reasons -join "`n") }
}

function Get-CompanionSetupInstalledProducts {
    foreach ($view in @('Registry64', 'Registry32')) {
        $machine = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $view)
        try {
            $uninstall = $machine.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
            try {
                if ($null -eq $uninstall) { continue }
                foreach ($name in $uninstall.GetSubKeyNames()) {
                    $key = $uninstall.OpenSubKey($name)
                    try {
                        if ($null -eq $key) { continue }
                        $display = [string]$key.GetValue('DisplayName')
                        if ($display) {
                            [pscustomobject]@{ Name = $display; Version = [string]$key.GetValue('DisplayVersion') }
                        }
                    }
                    finally { if ($null -ne $key) { $key.Dispose() } }
                }
            }
            finally { if ($null -ne $uninstall) { $uninstall.Dispose() } }
        }
        finally { $machine.Dispose() }
    }
}

function Get-CompanionSetupStageVersions {
    param([string]$Id, [object[]]$Installed)
    $patterns = switch ($Id) {
        'powershell' { @('PowerShell 7*') }
        'dotnet' { @('Microsoft .NET Runtime* (x64)', 'Microsoft ASP.NET Core* (x64)', 'Microsoft Windows Desktop Runtime* (x64)') }
        'sql-express' { @('*SQL Server 2025*') }
        'sql-cu' { @('*SQL Server 2025*') }
        'adk' { @('Windows Assessment and Deployment Kit') }
        'adk-winpe' { @('Windows Assessment and Deployment Kit Windows Preinstallation Environment Add-ons*') }
        'vcredist' { @('Microsoft Visual C++*Redistributable* (x64)*') }
        'two-pxe' { @('*2PXE*') }
        'ipxe-ws' { @('*iPXE*') }
        'stifler' { @('*StifleR*') }
        'deployr' { @('2Pint Software DeployR') }
        default { @() }
    }
    if ($patterns.Count -eq 0) { return @() }
    @($Installed | Where-Object {
        $name = $_.Name
        @($patterns | Where-Object { $name -like $_ }).Count -gt 0
    } | Sort-Object Name, Version | Select-Object -Unique Name, Version |
        ForEach-Object { "$($_.Name) $($_.Version)" })
}

function Get-CompanionSetupStageStatus {
    param([string]$Id, [object[]]$Installed)
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $isServer = $os -and [int]$os.ProductType -ne 1
    $has = {
        param([string]$Pattern)
        @($Installed | Where-Object { $_.Name -like $Pattern }).Count -gt 0
    }
    switch ($Id) {
        'powershell' {
            return @($Installed | Where-Object {
                if ($_.Name -notlike 'PowerShell 7*') { return $false }
                try { [version]$_.Version -ge [version]'7.6' } catch { $false }
            }).Count -gt 0
        }
        'dotnet' { return ((dotnet --list-runtimes 2>$null | Select-String 'Microsoft\.NETCore\.App 10\.') -and
            (dotnet --list-runtimes 2>$null | Select-String 'Microsoft\.AspNetCore\.App 10\.') -and
            (dotnet --list-runtimes 2>$null | Select-String 'Microsoft\.WindowsDesktop\.App 10\.')) }
        'branchcache' {
            if ($isServer) {
                $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
                $output = & $powershell -NoLogo -NoProfile -NonInteractive -Command `
                    "Import-Module ServerManager -WarningAction SilentlyContinue -ErrorAction Stop; [bool](Get-WindowsFeature -Name BranchCache).Installed" 2>$null
                if ($LASTEXITCODE -ne 0) { throw 'Could not query BranchCache feature state.' }
                return ($output -join '').Trim() -eq 'True'
            }
            return [bool](Get-BCStatus -ErrorAction Stop).BranchCacheIsEnabled
        }
        'sql-express' { return $null -ne (Get-Service -Name 'MSSQL$SQLEXPRESS' -ErrorAction SilentlyContinue) }
        'sql-cu' { return $false }
        'adk' { return (Test-Path 'C:\Program Files (x86)\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\DISM\dism.exe') }
        'adk-winpe' { return (& $has 'Windows Assessment and Deployment Kit Windows Preinstallation Environment Add-ons*') }
        'vcredist' { return (& $has 'Microsoft Visual C++*Redistributable* (x64)*') }
        'sql-config' {
            $config = netsh advfirewall firewall show rule name='SQLServer default instance' 2>$null
            return $LASTEXITCODE -eq 0 -and $config -match 'SQLServer default instance'
        }
        'two-pxe' { return (& $has '2Pint*2PXE*') }
        'ipxe-ws' { return (& $has '*iPXE*') }
        'stifler' { return (& $has '*StifleR Server*') -and (& $has '*StifleR Dashboard*') }
        'deployr' { return (& $has '2Pint Software DeployR') }
        default { throw "Unknown setup stage '$Id'." }
    }
}

function Get-CompanionSetupStages {
    param([string]$StateRoot)
    $installed = @(Get-CompanionSetupInstalledProducts)
    $statePath = if ($StateRoot) { Join-Path $StateRoot 'setup-state.json' } else { '' }
    $completedStages = if ($statePath -and (Test-Path -LiteralPath $statePath -PathType Leaf)) {
        @(Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json).completedStages
    } else { @() }
    @(
        @{ id = 'powershell'; name = 'PowerShell 7.6'; script = 'Install-PowerShell76X.ps1'; group = 'Prerequisites' }
        @{ id = 'dotnet'; name = '.NET 10 runtimes'; script = 'Install-DotNetRuntimes100X.ps1'; group = 'Prerequisites' }
        @{ id = 'branchcache'; name = 'BranchCache'; script = 'Install-WinFeatures-BranchCache-Required.ps1'; group = 'Prerequisites' }
        @{ id = 'sql-express'; name = 'SQL Server 2025 Express'; script = 'Install-SQLExpress2025.ps1'; group = 'Prerequisites' }
        @{ id = 'sql-cu'; name = 'SQL Server 2025 cumulative update'; script = 'Install-SQL2025CU.ps1'; group = 'Prerequisites'; reboot = $true }
        @{ id = 'adk'; name = 'Windows ADK Deployment Tools and USMT'; script = 'Install-WindowsADK.ps1'; group = 'Prerequisites' }
        @{ id = 'adk-winpe'; name = 'Windows ADK WinPE add-on'; script = 'Install-WindowsADKWinPE.ps1'; group = 'Prerequisites' }
        @{ id = 'vcredist'; name = 'Visual C++ x64 Redistributable'; script = 'Install-VCRedist-x64.ps1'; group = 'Prerequisites' }
        @{ id = 'sql-config'; name = 'SQL Express configuration'; script = 'Configure-SQLExpress.ps1'; group = 'Prerequisites' }
        @{ id = 'two-pxe'; name = '2PXE Server'; script = 'Install-2PXE.ps1'; group = '2Pint Software' }
        @{ id = 'ipxe-ws'; name = 'iPXE Web Service'; script = 'Install-iPXEWS.ps1'; group = '2Pint Software' }
        @{ id = 'stifler'; name = 'StifleR Server and Dashboard'; script = 'Install-StifleRComponents.ps1'; group = '2Pint Software' }
        @{ id = 'deployr'; name = 'DeployR Server'; script = 'Setup-DeployR.ps1'; group = '2Pint Software' }
    ) | ForEach-Object {
        $_.state = if ($_.id -in $completedStages -or
            ($_.id -ne 'sql-cu' -and (Get-CompanionSetupStageStatus $_.id $installed))) { 'Installed' } else { 'Needs install' }
        $_.rebootRequired = [bool]$_.reboot
        $_.canInstall = $false
        $_
    }
}

function Assert-CompanionSetupFqdn {
    param([string]$Fqdn)
    $fqdn = $Fqdn.Trim().TrimEnd('.')
    if ([uri]::CheckHostName($fqdn) -ne 'Dns' -or
        $fqdn -notmatch '^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$') {
        throw 'Enter a fully qualified DNS host name, such as deployr.example.com.'
    }
    try { $addresses = [Net.Dns]::GetHostAddresses($fqdn) } catch { $addresses = @() }
    if (-not $addresses.Count) { throw "The FQDN '$fqdn' does not currently resolve. Correct DNS before starting setup." }
    return $fqdn
}

function Get-CompanionSetupPackages {
    param([string]$Root)
    if ([string]::IsNullOrWhiteSpace($Root) -or -not [IO.Path]::IsPathFullyQualified($Root) -or -not (Test-Path -LiteralPath $Root -PathType Container)) {
        throw 'Choose an existing absolute package folder.'
    }
    $files = @(Get-ChildItem -LiteralPath $Root -Filter '*.msi' -File -Recurse)
    $definitions = @(
        @{ id = 'two-pxe'; name = '2PXE Server'; matches = @($files | Where-Object { $_.Name -like '*2PXE*.msi' -and $_.Name -notlike '*iPXE*' }) }
        @{ id = 'ipxe-ws'; name = 'iPXE Web Service'; matches = @($files | Where-Object { $_.Name -like '*iPXE*.msi' }) }
        @{ id = 'stifler-server'; name = 'StifleR Server'; matches = @($files | Where-Object { $_.Name -like '*StifleR*Server*.msi' }) }
        @{ id = 'stifler-dashboard'; name = 'StifleR Dashboard'; matches = @($files | Where-Object { $_.Name -like '*Dashboard*.msi' }) }
        @{ id = 'wmi-agent'; name = 'StifleR WMI Agent'; matches = @($files | Where-Object { $_.Name -like '*WMI*.msi' }) }
        @{ id = 'deployr'; name = 'DeployR Server'; matches = @($files | Where-Object {
                $_.Name -like '*DeployR*.msi' -and $_.Name -notlike '*Client*' -and $_.Name -notlike '*Community*' }) }
    )
    foreach ($definition in $definitions) {
        $matches = @($definition.matches)
        $path = if ($matches.Count -eq 1) { $matches[0].FullName } else { '' }
        $validSignature = $false
        if ($path) {
            $signature = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction SilentlyContinue
            $validSignature = $signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match '2Pint Software'
        }
        [pscustomobject]@{
            id = $definition.id; name = $definition.name; path = $path
            found = $matches.Count; validSignature = $validSignature
            state = if ($matches.Count -ne 1) { 'Error' } elseif (-not $validSignature) { 'Error' } else { 'Valid package' }
            detail = if ($matches.Count -eq 0) { 'No matching MSI was found.' }
                elseif ($matches.Count -gt 1) { 'More than one matching MSI was found.' }
                elseif (-not $validSignature) { 'The MSI is not signed by 2Pint Software.' }
                else { $matches[0].Name }
        }
    }
}

function Get-CompanionServerSetupStatus {
    param([string]$Fqdn, [string]$PackageRoot, [string]$StateRoot)
    $statePath = if ($StateRoot) { Join-Path $StateRoot 'setup-state.json' } else { '' }
    if ($statePath -and (Test-Path -LiteralPath $statePath -PathType Leaf)) {
        $saved = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        if ([string]::IsNullOrWhiteSpace($Fqdn)) { $Fqdn = [string]$saved.fqdn }
        if ([string]::IsNullOrWhiteSpace($PackageRoot)) { $PackageRoot = [string]$saved.packageRoot }
    }
    $stages = @(Get-CompanionSetupStages $StateRoot)
    $packages = if ($PackageRoot) { @(Get-CompanionSetupPackages $PackageRoot) } else { @() }
    $fqdnError = ''
    $validatedFqdn = ''
    if ($Fqdn) {
        try { $validatedFqdn = Assert-CompanionSetupFqdn $Fqdn }
        catch { $fqdnError = $_.Exception.Message }
    }
    $reboot = Test-CompanionSetupPendingReboot
    $pendingReboot = $reboot.Pending
    $rebootReasons = [Collections.Generic.List[string]]::new()
    if ($reboot.Reason) { $rebootReasons.Add([string]$reboot.Reason) }
    if ($statePath -and (Test-Path -LiteralPath $statePath -PathType Leaf)) {
        $saved = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        $requestedAt = [DateTimeOffset]::MinValue
        $requested = [bool]$saved.rebootRequired -and
            [DateTimeOffset]::TryParse([string]$saved.rebootRequestedAt, [ref]$requestedAt)
        $boot = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime
        if ($requested -and [DateTimeOffset]$boot -le $requestedAt) {
            $pendingReboot = $true
            $stageName = if ($saved.rebootStage) { [string]$saved.rebootStage } else { 'a previous setup stage' }
            $rebootReasons.Add("Companion setup requested a restart after $stageName.")
        }
    }
    $allPriorInstalled = $true
    foreach ($stage in $stages) {
        $productReady = $stage.id -notin 'two-pxe', 'ipxe-ws', 'stifler', 'deployr' -or
            ($validatedFqdn -and $packages.Count -eq 6 -and -not ($packages | Where-Object state -eq 'Error'))
        $stage.canInstall = $stage.state -eq 'Needs install' -and $allPriorInstalled -and $productReady -and
            (Test-CompanionSetupAdministrator) -and -not $pendingReboot
        if ($stage.state -ne 'Installed') { $allPriorInstalled = $false }
    }
    @{
        fqdn = $validatedFqdn; fqdnError = $fqdnError; packageRoot = $PackageRoot
        administrator = Test-CompanionSetupAdministrator; pendingReboot = $pendingReboot
        rebootReason = ($rebootReasons -join "`n")
        stages = @($stages); packages = @($packages)
        ready = [bool]($validatedFqdn -and $packages.Count -eq 6 -and
            -not ($packages | Where-Object state -eq 'Error') -and -not $pendingReboot)
    }
}

    function Get-CompanionSetupRelease {
        param([string]$Feed, [string]$Prefix)
        $release = Invoke-RestMethod -Uri "https://releases.2pintsoftware.com/$Feed/release.json" `
            -TimeoutSec 60 -MaximumRedirection 0
        if ($release.product -ne $Feed) { throw "The $Feed release feed identified a different product." }
        $latest = @($release.channels.PSObject.Properties | Where-Object Name -NotMatch '(?i)preview' |
            ForEach-Object {
                try { [pscustomobject]@{ Version = [version]$_.Value.version; Value = $_.Value } } catch { }
            }) | Sort-Object Version -Descending | Select-Object -First 1
        if ($null -eq $latest) { throw "The $Feed release feed has no stable release." }
        $artifacts = @($latest.Value.artifacts.PSObject.Properties | Where-Object {
            $_.Name -match "^$([regex]::Escape($Prefix))-$([regex]::Escape([string]$latest.Version))\.zip$"
        })
        if ($artifacts.Count -ne 1 -or -not $latest.Value.checksums) {
            throw "The $Feed release must identify one product ZIP and its checksum file."
        }
        $download = [uri]::new([uri]'https://releases.2pintsoftware.com/', [string]$artifacts[0].Value)
        $checksums = [uri]::new([uri]'https://releases.2pintsoftware.com/', [string]$latest.Value.checksums)
        if ($download.Host -ne 'releases.2pintsoftware.com' -or $checksums.Host -ne 'releases.2pintsoftware.com') {
            throw "The $Feed release feed returned an untrusted URL."
        }
        [pscustomobject]@{
            Feed = $Feed; Version = [string]$latest.Version; FileName = $artifacts[0].Name
            DownloadUrl = $download.AbsoluteUri; ChecksumsUrl = $checksums.AbsoluteUri
        }
    }

    function Expand-CompanionSetupZip {
        param([string]$Extract)
        $expanded = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        for ($depth = 0; $depth -lt 4; $depth++) {
            $nested = @(Get-ChildItem -LiteralPath $Extract -Filter '*.zip' -File -Recurse |
                Where-Object { -not $expanded.Contains($_.FullName) })
            if (-not $nested.Count) { return }
            foreach ($item in $nested) {
                [void]$expanded.Add($item.FullName)
                [IO.Compression.ZipFile]::ExtractToDirectory($item.FullName, "$($item.FullName).extracted")
            }
        }
        throw 'A product bundle exceeded the supported nested ZIP depth.'
    }

    function Save-CompanionSetupRelease {
        param($Release, [string]$Destination)
        $work = Join-Path $Destination ".$($Release.Feed)-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        try {
            Write-Activity "Downloading $($Release.Feed) $($Release.Version)."
            $checksumsText = (Invoke-WebRequest -Uri $Release.ChecksumsUrl -TimeoutSec 60 -MaximumRedirection 0).Content
            $checksumsText = if ($checksumsText -is [byte[]]) { [Text.Encoding]::UTF8.GetString($checksumsText) } else { [string]$checksumsText }
            $hashes = @($checksumsText.TrimStart([char]0xFEFF) -split '\r?\n' | Where-Object {
                $_ -match "^([a-fA-F0-9]{64})\s+\*?$([regex]::Escape($Release.FileName))\s*$"
            } | ForEach-Object { ($_ -split '\s+')[0] })
            if ($hashes.Count -ne 1) { throw "No unique checksum exists for $($Release.FileName)." }
            $zip = Join-Path $work $Release.FileName
            Invoke-WebRequest -Uri $Release.DownloadUrl -OutFile $zip -TimeoutSec 3600 -MaximumRedirection 0 | Out-Null
            if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $hashes[0]) {
                throw "$($Release.FileName) failed SHA-256 validation."
            }
            $extract = Join-Path $work 'Extracted'
            [IO.Compression.ZipFile]::ExtractToDirectory($zip, $extract)
            Expand-CompanionSetupZip $extract
            foreach ($msi in Get-ChildItem -LiteralPath $extract -Filter '*.msi' -File -Recurse) {
                $signature = Get-AuthenticodeSignature -LiteralPath $msi.FullName
                if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '(?i)(?:^|,\s*)O=\"?2Pint Software(?: AB)?\"?(?:,|$)') {
                    throw "Extracted installer does not have a valid 2Pint Software signature: $($msi.FullName)"
                }
                Copy-Item -LiteralPath $msi.FullName -Destination (Join-Path $Destination $msi.Name) -Force
            }
        }
        finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    }

    function Save-CompanionServerSetupPackages {
        param([string]$Destination)
        if (-not (Test-CompanionSetupAdministrator)) {
            throw 'Run DeployR Companion as administrator to download setup packages into its protected data folder.'
        }
        if ([string]::IsNullOrWhiteSpace($Destination) -or -not [IO.Path]::IsPathFullyQualified($Destination)) {
            throw 'The setup package destination must be an absolute path.'
        }
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
        $definitions = @(
            [pscustomobject]@{ Feed = '2pxe'; Prefix = '2PXE' }
            [pscustomobject]@{ Feed = 'ipxews'; Prefix = 'iPXEAnywhereWS' }
            [pscustomobject]@{ Feed = 'stifler'; Prefix = 'StifleR' }
            [pscustomobject]@{ Feed = 'deployr'; Prefix = 'DeployR' }
        )
        foreach ($definition in $definitions) {
            $release = Get-CompanionSetupRelease $definition.Feed $definition.Prefix
            Save-CompanionSetupRelease $release $Destination
        }
        return @{ packageRoot = $Destination; message = 'Downloaded, checksum-validated, signature-validated, and extracted the latest stable 2PXE, iPXE Web Service, StifleR, and DeployR packages.' }
    }

    function Invoke-CompanionServerSetupStage {
        param([string]$Fqdn, [string]$PackageRoot, [string]$StateRoot, [string]$StageId)
        if (-not (Test-CompanionSetupAdministrator)) { throw 'Run DeployR Companion as administrator to install setup stages.' }
        $status = Get-CompanionServerSetupStatus $Fqdn $PackageRoot $StateRoot
        $stage = $status.stages | Where-Object id -EQ $StageId | Select-Object -First 1
        if ($null -eq $stage) { throw "Unknown setup stage '$StageId'." }
        if ($stage.state -eq 'Installed') { return @{ completed = $true; rebootRequired = $false; message = "$($stage.name) is already installed." } }
        if (-not $stage.canInstall) { throw "$($stage.name) is not ready. Complete earlier stages, resolve packages/FQDN, and clear any pending reboot first." }
        Invoke-CompanionServerSetup -Fqdn $Fqdn -PackageRoot $PackageRoot -StateRoot $StateRoot -OnlyStage $StageId
    }

function Save-CompanionSetupState {
    param([string]$Path, [object]$State)
    $temporary = "$Path.$([guid]::NewGuid().ToString('N')).tmp"
    $State | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $temporary -Encoding utf8
    Move-Item -LiteralPath $temporary -Destination $Path -Force
}

function Invoke-CompanionSetupScript {
    param([string]$Script, [string]$PackageRoot, [string]$Fqdn, [string]$StageLog)
    $info = [Diagnostics.ProcessStartInfo]::new('pwsh.exe')
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.Environment['COMPANION_SETUP_PACKAGE_ROOT'] = $PackageRoot
    $info.Environment['COMPANION_SETUP_FQDN'] = $Fqdn
    $info.ArgumentList.Add('-NoLogo'); $info.ArgumentList.Add('-NoProfile')
    $info.ArgumentList.Add('-ExecutionPolicy'); $info.ArgumentList.Add('Bypass')
    $info.ArgumentList.Add('-File'); $info.ArgumentList.Add($Script)
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    $process.Start() | Out-Null
    $outputTask = $process.StandardOutput.ReadToEndAsync()
    $errorTask = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $output = $outputTask.GetAwaiter().GetResult() + $errorTask.GetAwaiter().GetResult()
    $output | Add-Content -LiteralPath $StageLog -Encoding utf8
    if ($process.ExitCode -notin 0, 3010) { throw "$([IO.Path]::GetFileName($Script)) failed with exit code $($process.ExitCode). Log: $StageLog" }
    return $process.ExitCode
}

function Invoke-CompanionServerSetup {
    param([string]$Fqdn, [string]$PackageRoot, [string]$StateRoot, [string]$OnlyStage = '')
    if (-not (Test-CompanionSetupAdministrator)) { throw 'Run DeployR Companion as administrator to install the server stack.' }
    $fqdn = if ($Fqdn) { Assert-CompanionSetupFqdn $Fqdn } else { '' }
    $status = Get-CompanionServerSetupStatus $fqdn $PackageRoot $StateRoot
    if ($OnlyStage) {
        $selected = $status.stages | Where-Object id -EQ $OnlyStage | Select-Object -First 1
        if (-not $selected -or -not $selected.canInstall) { throw 'The selected setup stage is not ready.' }
    }
    elseif (-not $status.ready) { throw 'Setup is not ready. Resolve the package, FQDN, and reboot checks before continuing.' }
    if (-not (Test-Path -LiteralPath $StateRoot -PathType Container)) { New-Item -ItemType Directory -Path $StateRoot -Force | Out-Null }
    $statePath = Join-Path $StateRoot 'setup-state.json'
    $state = if (Test-Path -LiteralPath $statePath -PathType Leaf) {
        Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    } else {
        [pscustomobject]@{
            fqdn = $fqdn; packageRoot = $PackageRoot; started = [DateTimeOffset]::Now.ToString('o')
            completedStages = @(); rebootRequired = $false; failedStage = ''; logRoot = $StateRoot
        }
    }
    $state.fqdn = $fqdn
    $state.packageRoot = $PackageRoot
    $state.rebootRequired = $false
    $completedStages = [Collections.Generic.List[string]]::new()
    foreach ($stageId in @($state.completedStages)) { $completedStages.Add([string]$stageId) }
    foreach ($stage in $status.stages) {
        if ($OnlyStage -and $stage.id -ne $OnlyStage) { continue }
        if ($stage.state -eq 'Installed') { continue }
        Write-Activity "Running $($stage.name)."
        $logPath = Join-Path $StateRoot "$($stage.id).log"
        $scriptPath = Join-Path $PSScriptRoot "SetupScripts\$($stage.script)"
        if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) { throw "Bundled setup script is missing: $scriptPath" }
        $beforeVersions = @(Get-CompanionSetupStageVersions $stage.id @(Get-CompanionSetupInstalledProducts))
        $beforeText = if ($beforeVersions.Count) { $beforeVersions -join '; ' } else { 'Not installed' }
        "[$(Get-Date -Format o)] Before version: $beforeText" | Add-Content -LiteralPath $logPath -Encoding utf8
        $exitCode = Invoke-CompanionSetupScript $scriptPath $PackageRoot $fqdn $logPath
        $afterVersions = @(Get-CompanionSetupStageVersions $stage.id @(Get-CompanionSetupInstalledProducts))
        $afterText = if ($afterVersions.Count) { $afterVersions -join '; ' } else { 'Not detected' }
        "[$(Get-Date -Format o)] After version: $afterText" | Add-Content -LiteralPath $logPath -Encoding utf8
        Write-Activity "$($stage.name) version: $beforeText -> $afterText"
        $reboot = Test-CompanionSetupPendingReboot
        if ($reboot.Pending -or $exitCode -eq 3010 -or $stage.rebootRequired) {
            $state.rebootRequired = $true
            $state | Add-Member -NotePropertyName rebootRequestedAt -NotePropertyValue ([DateTimeOffset]::Now.ToString('o')) -Force
            $state | Add-Member -NotePropertyName rebootStage -NotePropertyValue ([string]$stage.name) -Force
            $completedStages.Add([string]$stage.id)
            $state.completedStages = @($completedStages)
            Save-CompanionSetupState $statePath $state
            return @{
                completed = $false; rebootRequired = $true; failedStage = ''; message = "Reboot required after $($stage.name). Restart Windows, then resume setup."
                logRoot = $StateRoot; statePath = $statePath
            }
        }
        if (-not (Get-CompanionSetupStageStatus $stage.id @(Get-CompanionSetupInstalledProducts))) {
            throw "$($stage.name) did not verify as installed after the script completed. Log: $logPath"
        }
        $completedStages.Add([string]$stage.id)
        $state.completedStages = @($completedStages)
        Save-CompanionSetupState $statePath $state
    }
    if ($OnlyStage) {
        return @{
            completed = $true; rebootRequired = $false; failedStage = ''
            message = "$($status.stages | Where-Object id -EQ $OnlyStage | Select-Object -ExpandProperty name) installed and verified."
            logRoot = $StateRoot; statePath = $statePath
        }
    }
    return @{
        completed = $true; rebootRequired = $false; failedStage = ''
        message = 'The full 2PXE, iPXE Web Service, StifleR, and DeployR stack installed and verified.'
        logRoot = $StateRoot; statePath = $statePath
    }
}
