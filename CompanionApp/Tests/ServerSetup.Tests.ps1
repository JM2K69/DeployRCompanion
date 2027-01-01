#Requires -Version 7.0
<#
.SYNOPSIS
    Verifies the DeployR server setup planner without installing software.
.NOTES
    Author: Copilot
    Created: 2027-01-01
    Change History:
    2027-01-01 - Cover stage ordering, IIS exclusion, saved reboot state, package validation, and warning-free readiness checks.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot) 'CompanionServerSetup.ps1')

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

$root = Join-Path ([IO.Path]::GetTempPath()) "CompanionServerSetupTests-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $root | Out-Null
try {
    $state = @{ completedStages = @('sql-cu') }
    $state | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $root 'setup-state.json')
    $stages = @(Get-CompanionSetupStages $root)
    Assert-True ($stages.Count -eq 13) 'The full stack does not contain the expected stages.'
    Assert-True (($stages | Where-Object Id -EQ 'powershell').state -eq 'Installed') 'Installed PowerShell 7.6+ was not detected.'
    Assert-True (-not ($stages | Where-Object Id -EQ 'iis')) 'IIS must not be offered by DeployR server setup.'
    Assert-True (($stages | Where-Object Id -EQ 'sql-cu').state -eq 'Installed') 'The completed SQL CU reboot checkpoint was not restored.'
    Assert-True (($stages.Id | Select-Object -First 1) -eq 'powershell' -and ($stages.Id | Select-Object -Last 1) -eq 'deployr') 'Setup stages are not in dependency order.'
    $stateAfterReload = Get-Content -LiteralPath (Join-Path $root 'setup-state.json') -Raw | ConvertFrom-Json
    Assert-True ('sql-cu' -in @($stateAfterReload.completedStages)) 'Reloading setup readiness discarded a prior reboot checkpoint.'
    $rebootStatus = Test-CompanionSetupPendingReboot
    Assert-True ($rebootStatus.PSObject.Properties.Name -contains 'Reason' -and
        $rebootStatus.PSObject.Properties.Name -contains 'Pending') 'The reboot check did not return its reason.'

    $packageRoot = Join-Path $root 'packages'
    New-Item -ItemType Directory -Path $packageRoot | Out-Null
    foreach ($name in @(
        '2Pint.2PXE.Installer64.4.0.msi', 'iPXEAnywhere.Installer64.4.0.msi',
        'StifleR-Server.3.1.msi', 'StifleR-Dashboard.3.1.msi',
        'StifleR-WMIAgent.3.1.msi', 'DeployR.1.4.msi')) {
        [IO.File]::WriteAllText((Join-Path $packageRoot $name), 'not a signed MSI')
    }
    $packages = @(Get-CompanionSetupPackages $packageRoot)
    Assert-True ($packages.Count -eq 6 -and @($packages | Where-Object Found -eq 1).Count -eq 6) 'Official package slots were not uniquely classified.'
    Assert-True (@($packages | Where-Object State -eq 'Error').Count -eq 6) 'Unsigned or invalid MSI fixtures were accepted.'

    $invalidFqdnRejected = $false
    try { Assert-CompanionSetupFqdn 'not-a-fqdn' | Out-Null } catch { $invalidFqdnRejected = $true }
    Assert-True $invalidFqdnRejected 'An invalid server FQDN was accepted.'
}
finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

'PASS: DeployR server setup stage order, saved resume state, package classification, signature validation, and FQDN guard'
