using Microsoft.Win32;
using Windows.ApplicationModel;

namespace SeaPort.Windows.Services;

/// <summary>
/// Launch at sign-in. The MSIX package uses its StartupTask; the unpackaged .exe has no package
/// identity, so it uses the per-user Run key instead.
/// </summary>
public static class SignInLaunch
{
    private const string TaskId = "SeaPortStartup";
    private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "SeaPort";

    public static bool IsPackaged { get; } = DetectPackage();

    public static async Task<bool> IsEnabledAsync()
    {
        if (IsPackaged)
        {
            var task = await StartupTask.GetAsync(TaskId);
            return task.State is StartupTaskState.Enabled or StartupTaskState.EnabledByPolicy;
        }
        using var key = Registry.CurrentUser.OpenSubKey(RunKey);
        return key?.GetValue(ValueName) is string value && value.Contains(ExePath, StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>Returns whether launch at sign-in is on after the change.</summary>
    public static async Task<bool> SetEnabledAsync(bool enabled)
    {
        if (IsPackaged)
        {
            var task = await StartupTask.GetAsync(TaskId);
            if (enabled) return await task.RequestEnableAsync() is StartupTaskState.Enabled or StartupTaskState.EnabledByPolicy;
            if (task.State == StartupTaskState.Enabled) task.Disable();
            return false;
        }
        using var key = Registry.CurrentUser.CreateSubKey(RunKey);
        if (enabled) key.SetValue(ValueName, $"\"{ExePath}\"");
        else key.DeleteValue(ValueName, throwOnMissingValue: false);
        return enabled;
    }

    private static string ExePath => Environment.ProcessPath ?? throw new InvalidOperationException("The app path is unknown.");

    private static bool DetectPackage()
    {
        try { return Package.Current is not null; }
        catch (InvalidOperationException) { return false; }
        catch (System.Runtime.InteropServices.COMException) { return false; }
    }
}
