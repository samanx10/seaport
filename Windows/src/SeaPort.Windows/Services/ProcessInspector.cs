using System.Management;
using System.Text.Json;
using System.Text.RegularExpressions;
using SeaPort.Windows.Models;

namespace SeaPort.Windows.Services;

public sealed class ProcessInspector
{
    private static readonly Regex WindowsPathPattern = new("(?:\\\"(?<quoted>[A-Za-z]:\\\\[^\\\"]+)\\\"|[A-Za-z]:\\\\[^\\s\\\"]+)", RegexOptions.Compiled | RegexOptions.CultureInvariant);

    public Task<ProcessDetails> InspectAsync(int processId, CancellationToken cancellationToken = default) => Task.Run(() =>
    {
        cancellationToken.ThrowIfCancellationRequested();
        var process = System.Diagnostics.Process.GetProcessById(processId);
        string executablePath;
        try { executablePath = process.MainModule?.FileName ?? "Unknown"; }
        catch (Exception exception) when (exception is InvalidOperationException or System.ComponentModel.Win32Exception or NotSupportedException)
        {
            executablePath = "Not available for this process";
        }
        finally { process.Dispose(); }

        var commandLine = ReadCommandLine(processId);
        var workingDirectory = ProcessWorkingDirectory.TryRead(processId);
        var projectRoot = FindProjectRoot(commandLine, executablePath, workingDirectory);
        var runtime = projectRoot is null ? "Unknown" : DetectRuntime(projectRoot);
        return new ProcessDetails(executablePath, projectRoot ?? "Project folder not detected", runtime);
    }, cancellationToken);

    private static string? ReadCommandLine(int processId)
    {
        try
        {
            using var searcher = new ManagementObjectSearcher($"SELECT CommandLine FROM Win32_Process WHERE ProcessId = {processId}");
            using var results = searcher.Get();
            foreach (ManagementObject process in results)
            {
                using (process)
                    return process["CommandLine"] as string;
            }
        }
        catch (ManagementException) { }
        catch (System.ComponentModel.Win32Exception) { }
        catch (UnauthorizedAccessException) { }
        return null;
    }

    private static string? FindProjectRoot(string? commandLine, string executablePath, string? workingDirectory)
    {
        var candidateDirectories = new List<string>();
        // The working directory comes first: dev servers are usually started from the project folder.
        if (workingDirectory is not null) candidateDirectories.Add(workingDirectory);
        if (!string.IsNullOrWhiteSpace(commandLine))
        {
            foreach (Match match in WindowsPathPattern.Matches(commandLine))
            {
                var path = match.Groups["quoted"].Success ? match.Groups["quoted"].Value : match.Value;
                if (Directory.Exists(path)) candidateDirectories.Add(path);
                else if (File.Exists(path)) candidateDirectories.Add(Path.GetDirectoryName(path)!);
            }
        }
        if (File.Exists(executablePath)) candidateDirectories.Add(Path.GetDirectoryName(executablePath)!);

        foreach (var candidate in candidateDirectories.Distinct(StringComparer.OrdinalIgnoreCase))
        {
            var directory = new DirectoryInfo(candidate);
            while (directory is not null)
            {
                if (!IsWithinNodeModules(directory) && HasProjectMarker(directory.FullName)) return directory.FullName;
                directory = directory.Parent;
            }
        }
        return null;
    }

    private static bool HasProjectMarker(string directory)
    {
        try
        {
            return File.Exists(Path.Combine(directory, "package.json"))
                || File.Exists(Path.Combine(directory, "pyproject.toml"))
                || File.Exists(Path.Combine(directory, "Cargo.toml"))
                || File.Exists(Path.Combine(directory, "go.mod"))
                || File.Exists(Path.Combine(directory, "Package.swift"))
                || File.Exists(Path.Combine(directory, "Gemfile"))
                || Directory.EnumerateFiles(directory, "*.csproj", SearchOption.TopDirectoryOnly).Any();
        }
        catch (IOException) { return false; }
        catch (UnauthorizedAccessException) { return false; }
    }

    private static bool IsWithinNodeModules(DirectoryInfo directory)
    {
        for (DirectoryInfo? current = directory; current is not null; current = current.Parent)
            if (current.Name.Equals("node_modules", StringComparison.OrdinalIgnoreCase)) return true;
        return false;
    }

    private static string DetectRuntime(string root)
    {
        var packageJson = Path.Combine(root, "package.json");
        if (File.Exists(packageJson))
        {
            try
            {
                using var document = JsonDocument.Parse(File.ReadAllText(packageJson));
                var dependencies = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (var field in new[] { "dependencies", "devDependencies" })
                {
                    if (document.RootElement.TryGetProperty(field, out var items) && items.ValueKind == JsonValueKind.Object)
                        foreach (var item in items.EnumerateObject()) dependencies.Add(item.Name);
                }
                foreach (var (name, label) in new[] { ("next", "Next.js"), ("nuxt", "Nuxt"), ("react", "React"), ("vue", "Vue"), ("svelte", "Svelte"), ("angular", "Angular"), ("vite", "Vite") })
                    if (dependencies.Contains(name)) return label;
            }
            catch (IOException) { }
            catch (JsonException) { }
            return "Node.js";
        }
        if (File.Exists(Path.Combine(root, "pyproject.toml"))) return "Python";
        if (File.Exists(Path.Combine(root, "Cargo.toml"))) return "Rust";
        if (File.Exists(Path.Combine(root, "go.mod"))) return "Go";
        if (File.Exists(Path.Combine(root, "Package.swift"))) return "Swift";
        if (File.Exists(Path.Combine(root, "Gemfile"))) return "Ruby";
        return ".NET";
    }
}
