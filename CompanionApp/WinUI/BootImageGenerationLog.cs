using System.Globalization;

namespace DeployRCompanion;

internal static class BootImageGenerationLog
{
    internal static string Find(Guid imageId)
    {
        if (imageId == Guid.Empty) throw new ArgumentException("A valid boot-image ID is required.", nameof(imageId));
        var logsFolder = DeploymentLogCatalog.FindLogsFolder()
            ?? throw new DirectoryNotFoundException("DeployR is not installed on this computer, so its Logs folder is unavailable.");
        return Resolve(logsFolder, imageId);
    }

    internal static string Resolve(string logsFolder, Guid imageId)
    {
        if (imageId == Guid.Empty) throw new ArgumentException("A valid boot-image ID is required.", nameof(imageId));
        var root = Path.GetFullPath(logsFolder);
        var path = Path.GetFullPath(Path.Combine(root, imageId.ToString("D", CultureInfo.InvariantCulture) + ".log"));
        if (!path.StartsWith(root.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException("The boot-image generation log path is outside the DeployR Logs folder.");
        return path;
    }
}
