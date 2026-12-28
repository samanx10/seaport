using Microsoft.UI.Xaml;
using System.Runtime.InteropServices;

namespace SeaPort.Windows;

public partial class App : Application
{
    private static readonly nint InstanceMutex = CreateMutexW(IntPtr.Zero, true, "Local\\SeaPort.Windows.Singleton");
    private static readonly bool IsDuplicateInstance = Marshal.GetLastWin32Error() == 183;
    private Window? _window;

    public App()
    {
        InitializeComponent();
        // A tray app should not vanish over one failed UI action: log it and keep running.
        UnhandledException += (_, args) =>
        {
            LogError(args.Exception);
            args.Handled = true;
        };
    }

    private static void LogError(Exception exception)
    {
        try
        {
            var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SeaPort");
            Directory.CreateDirectory(folder);
            File.AppendAllText(Path.Combine(folder, "errors.log"), $"{DateTime.Now:O} {exception}\n\n");
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    protected override void OnLaunched(LaunchActivatedEventArgs args)
    {
        GC.KeepAlive(InstanceMutex);
        if (IsDuplicateInstance)
        {
            Exit();
            return;
        }

        _window = new MainWindow();
        _window.Activate();
        _window.AppWindow.Hide();
    }

    [DllImport("kernel32.dll", EntryPoint = "CreateMutexW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern nint CreateMutexW(nint attributes, [MarshalAs(UnmanagedType.Bool)] bool initialOwner, string name);
}
