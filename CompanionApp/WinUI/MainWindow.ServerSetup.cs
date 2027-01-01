using System.Text.Json;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.Windows.Storage.Pickers;

namespace DeployRCompanion;

public sealed class DeployRSetupStage
{
    public string Id { get; set; } = "";
    public string Name { get; set; } = "";
    public string Group { get; set; } = "";
    public string State { get; set; } = "";
    public bool RebootRequired { get; set; }
    public bool CanInstall { get; set; }
    public string RebootText => RebootRequired && State != "Installed" ? "Reboot after install" : "";
    public string AutomationId => $"DeployRSetupStage_{Id}";
}

public sealed class DeployRSetupPackage
{
    public string Id { get; set; } = "";
    public string Name { get; set; } = "";
    public string Path { get; set; } = "";
    public int Found { get; set; }
    public bool ValidSignature { get; set; }
    public string State { get; set; } = "";
    public string Detail { get; set; } = "";
}

public sealed class DeployRSetupStatus
{
    public string Fqdn { get; set; } = "";
    public string FqdnError { get; set; } = "";
    public string PackageRoot { get; set; } = "";
    public bool Administrator { get; set; }
    public bool PendingReboot { get; set; }
    public string RebootReason { get; set; } = "";
    public List<DeployRSetupStage> Stages { get; set; } = [];
    public List<DeployRSetupPackage> Packages { get; set; } = [];
    public bool Ready { get; set; }
}

public sealed partial class MainWindow
{
    private DeployRSetupStatus? deployRSetupStatus;
    private string DeployRSetupRoot => Path.Combine(store.DataRoot, "ServerSetup");

    private async Task RefreshDeployRSetupAsync(CancellationToken token)
    {
        using var setup = new WorkerSession(Path.Combine(AppContext.BaseDirectory, "Worker", "CompanionWorker.ps1"), store.DataRoot);
        var request = new
        {
            fqdn = DeployRSetupFqdn.Text.Trim(),
            packageRoot = DeployRSetupPackages.Text.Trim(),
            stateRoot = DeployRSetupRoot
        };
        RecordPowerShellAction("ServerSetupStatus", request);
        var outcome = await setup.RunAsync("ServerSetupStatus", request, "", false,
            new Progress<string>(text => ActivityBox.Text = text), token);
        if (!outcome.Completion.Success)
            throw new InvalidOperationException(outcome.Completion.ErrorMessage ?? "DeployR setup status failed.");
        deployRSetupStatus = outcome.Result?.Deserialize<DeployRSetupStatus>(CompanionJson.Options)
            ?? throw new InvalidDataException("The setup check returned an invalid plan.");
        if (string.IsNullOrWhiteSpace(DeployRSetupFqdn.Text)) DeployRSetupFqdn.Text = deployRSetupStatus.Fqdn;
        if (string.IsNullOrWhiteSpace(DeployRSetupPackages.Text)) DeployRSetupPackages.Text = deployRSetupStatus.PackageRoot;
        DeployRSetupStages.ItemsSource = deployRSetupStatus.Stages;
        DeployRSetupPackageStatus.ItemsSource = deployRSetupStatus.Packages;
        DeployRSetupAvailability.Severity = deployRSetupStatus.Ready ? InfoBarSeverity.Success
            : deployRSetupStatus.PendingReboot ? InfoBarSeverity.Warning : InfoBarSeverity.Informational;
        DeployRSetupAvailability.Title = deployRSetupStatus.Ready ? "Setup plan is ready"
            : deployRSetupStatus.PendingReboot ? "Windows restart pending"
            : "Setup plan needs attention";
        var issues = new List<string>();
        if (!deployRSetupStatus.Administrator) issues.Add("Run Companion as administrator.");
        if (deployRSetupStatus.PendingReboot)
        {
            if (deployRSetupStatus.RebootReason.Length > 0) issues.Add(deployRSetupStatus.RebootReason);
            issues.Add("Restart Windows, then reopen Companion and continue setup.");
        }
        if (deployRSetupStatus.FqdnError.Length > 0) issues.Add(deployRSetupStatus.FqdnError);
        var packageErrors = deployRSetupStatus.Packages.Where(package => package.State == "Error").ToList();
        if (packageErrors.Count > 0) issues.AddRange(packageErrors.Select(package => $"{package.Name}: {package.Detail}"));
        if (issues.Count == 0) issues.Add("All required packages are uniquely identified and signed by 2Pint Software. DeployR will use SQLite; IIS is not part of this setup.");
        DeployRSetupAvailability.Message = string.Join(Environment.NewLine, issues);
        UpdateDeployRSetupActions();
    }

    private void UpdateDeployRSetupActions()
    {
        if (loading) return;
        DeployRSetupBrowse.IsEnabled = !busy;
        DeployRSetupRefresh.IsEnabled = !busy;
        DeployRSetupDownload.IsEnabled = !busy && AutomationEnvironment.IsAdministrator;
        DeployRSetupRun.IsEnabled = !busy && deployRSetupStatus?.Ready == true &&
            AutomationEnvironment.IsAdministrator && !deployRSetupStatus.PendingReboot;
        DeployRSetupRun.Content = deployRSetupStatus?.Stages.Any(stage => stage.State == "Installed") == true
            ? "Review and resume"
            : "Review and install";
        DeployRSetupOpenLogs.IsEnabled = !busy && Directory.Exists(DeployRSetupRoot);
    }

    private async void DeployRSetupRefresh_Click(object sender, RoutedEventArgs args) =>
        await ExecuteAsync(RefreshDeployRSetupAsync);

    private async void DeployRSetupDownload_Click(object sender, RoutedEventArgs args)
    {
        if (await AskAsync("Download official 2Pint Software?",
            "Download the latest stable 2PXE, iPXE Web Service, StifleR, and DeployR ZIP bundles from releases.2pintsoftware.com. " +
            "Companion verifies the published SHA-256 checksums and each extracted MSI signature. The files are staged under the protected Companion data folder.",
            "Download software") != ContentDialogResult.Primary) return;
        await ExecuteAsync(async token =>
        {
            ActivityDrawer.IsExpanded = true;
            var destination = Path.Combine(DeployRSetupRoot, "Packages");
            using var setup = new WorkerSession(Path.Combine(AppContext.BaseDirectory, "Worker", "CompanionWorker.ps1"), store.DataRoot);
            var request = new { destination };
            RecordPowerShellAction("ServerSetupDownload", request);
            var outcome = await setup.RunAsync("ServerSetupDownload", request, "", false,
                new Progress<string>(text => ActivityBox.Text = text), token);
            if (!outcome.Completion.Success)
                throw new InvalidOperationException(outcome.Completion.ErrorMessage ?? "Software download failed.");
            var result = outcome.Result ?? throw new InvalidDataException("The download returned no result.");
            DeployRSetupPackages.Text = result["packageRoot"]?.GetValue<string>() ?? destination;
            Notify("Software downloaded", result["message"]?.GetValue<string>() ??
                "Official setup software was downloaded and verified.", InfoBarSeverity.Success);
            await RefreshDeployRSetupAsync(token);
        });
    }

    private async void DeployRSetupBrowse_Click(object sender, RoutedEventArgs args)
    {
        var picker = new FolderPicker(AppWindow.Id)
        {
            SuggestedStartLocation = PickerLocationId.Downloads,
            ViewMode = PickerViewMode.List
        };
        if (await picker.PickSingleFolderAsync() is { } folder)
            DeployRSetupPackages.Text = folder.Path;
    }

    private async void DeployRSetupRun_Click(object sender, RoutedEventArgs args)
    {
        var plan = deployRSetupStatus ?? throw new InvalidOperationException("Refresh the setup plan before starting installation.");
        if (!plan.Ready) throw new InvalidOperationException("Resolve every readiness item before starting setup.");
        var completed = plan.Stages.Count(stage => stage.State == "Installed");
        if (await AskAsync("Install full DeployR server stack?",
            $"FQDN: {plan.Fqdn}\nPackage folder: {plan.PackageRoot}\n\n" +
            $"Completed stages: {completed} of {plan.Stages.Count}\n" +
            "This installs and configures SQL Express for iPXE Web Service, 2PXE, iPXE Web Service, StifleR Server/Dashboard/WMI Agent, and DeployR. DeployR uses SQLite. IIS is not installed or configured. " +
            "Companion stops at reboot checkpoints and can resume by refreshing and running setup again.\n\n" +
            "The installers make machine-wide service and registry changes. Use a maintenance window and verified backup/snapshot before continuing.",
            "Install and continue") != ContentDialogResult.Primary) return;
        await ExecuteAsync(async token =>
        {
            AutomationEnvironment.RequireSecureData();
            ActivityDrawer.IsExpanded = true;
            using var setup = new WorkerSession(Path.Combine(AppContext.BaseDirectory, "Worker", "CompanionWorker.ps1"),
                DeployRSetupRoot);
            var request = new
            {
                fqdn = plan.Fqdn, packageRoot = plan.PackageRoot, stateRoot = DeployRSetupRoot, confirmed = true
            };
            RecordPowerShellAction("ServerSetupRun", request);
            var outcome = await setup.RunAsync("ServerSetupRun", request, "", false,
                new Progress<string>(text => ActivityBox.Text = text), token);
            var result = outcome.Result ?? throw new InvalidDataException("The setup operation returned no result.");
            var completedSetup = result["completed"]?.GetValue<bool>() ?? false;
            var reboot = result["rebootRequired"]?.GetValue<bool>() ?? false;
            var message = result["message"]?.GetValue<string>() ?? "Setup finished.";
            if (reboot)
                Notify("Restart required", message, InfoBarSeverity.Warning);
            else
                Notify(completedSetup ? "DeployR setup completed" : "DeployR setup stopped", message,
                    completedSetup ? InfoBarSeverity.Success : InfoBarSeverity.Warning);
            await RefreshDeployRSetupAsync(token);
        });
    }

    private async void DeployRSetupStage_Click(object sender, RoutedEventArgs args)
    {
        if (sender is not Button { Tag: DeployRSetupStage stage } || !stage.CanInstall) return;
        if (await AskAsync($"Install {stage.Name}?",
            $"Install only this stage now?\n\nStage: {stage.Name}\nGroup: {stage.Group}\n\n" +
            "Earlier setup stages must already be installed. Companion will stop if this stage requires a reboot.",
            "Install stage") != ContentDialogResult.Primary) return;
        await ExecuteAsync(async token =>
        {
            ActivityDrawer.IsExpanded = true;
            using var setup = new WorkerSession(Path.Combine(AppContext.BaseDirectory, "Worker", "CompanionWorker.ps1"),
                DeployRSetupRoot);
            var request = new
            {
                fqdn = DeployRSetupFqdn.Text.Trim(), packageRoot = DeployRSetupPackages.Text.Trim(),
                stateRoot = DeployRSetupRoot, stageId = stage.Id, confirmed = true
            };
            RecordPowerShellAction("ServerSetupStage", request);
            var outcome = await setup.RunAsync("ServerSetupStage", request, "", false,
                new Progress<string>(text => ActivityBox.Text = text), token);
            var result = outcome.Result ?? throw new InvalidDataException("The setup stage returned no result.");
            var reboot = result["rebootRequired"]?.GetValue<bool>() ?? false;
            var message = result["message"]?.GetValue<string>() ?? $"{stage.Name} finished.";
            Notify(reboot ? "Restart required" : "Setup stage completed", message,
                reboot ? InfoBarSeverity.Warning : InfoBarSeverity.Success);
            await RefreshDeployRSetupAsync(token);
        });
    }

    private void DeployRSetupOpenLogs_Click(object sender, RoutedEventArgs args)
    {
        Directory.CreateDirectory(DeployRSetupRoot);
        System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(DeployRSetupRoot)
            { UseShellExecute = true })?.Dispose();
    }
}
