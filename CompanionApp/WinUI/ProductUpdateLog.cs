using System.Diagnostics;

namespace DeployRCompanion;

internal static class ProductUpdateLog
{
    internal const string ViewerPath = @"C:\Program Files\2Pint Software\DeployR\Client\TwoPint.DeployR.LogViewer.exe";

    internal static string? Latest(string? runDirectory)
    {
        if (runDirectory is null || !Directory.Exists(runDirectory)) return null;
        return Directory.EnumerateFiles(runDirectory, "*.msi.log", SearchOption.TopDirectoryOnly)
            .OrderByDescending(File.GetLastWriteTimeUtc)
            .ThenByDescending(file => file, StringComparer.OrdinalIgnoreCase)
            .FirstOrDefault();
    }

    internal static ProcessStartInfo ViewerStartInfo(string logPath)
    {
        if (!File.Exists(ViewerPath))
            throw new FileNotFoundException("DeployR Log Viewer was not found. Repair or reinstall the DeployR client.", ViewerPath);
        if (!File.Exists(logPath))
            throw new FileNotFoundException("The requested DeployR log file is not available.", logPath);
        var info = new ProcessStartInfo(ViewerPath) { UseShellExecute = false };
        info.ArgumentList.Add(logPath);
        return info;
    }
}
