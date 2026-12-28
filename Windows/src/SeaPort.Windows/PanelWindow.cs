using System.Runtime.InteropServices;
using Microsoft.UI;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using SeaPort.Windows.Views;
using Windows.Graphics;

namespace SeaPort.Windows;

/// <summary>
/// Borderless, always-on-top window that hosts the port panel next to the notification area.
/// WinUI 3 can't show an unparented popup from the tray, so the panel lives in its own window.
/// </summary>
public sealed class PanelWindow : Window
{
    private const int LogicalWidth = 410;
    private const int LogicalHeight = 640;
    private const int Margin = 12;

    public PortPanel Panel { get; } = new();

    public PanelWindow()
    {
        Title = "SeaPort";
        Content = Panel;
        ExtendsContentIntoTitleBar = true;

        var presenter = OverlappedPresenter.CreateForDialog();
        presenter.IsResizable = false;
        presenter.IsMaximizable = false;
        presenter.IsMinimizable = false;
        presenter.IsAlwaysOnTop = true;
        presenter.SetBorderAndTitleBar(true, false);
        AppWindow.SetPresenter(presenter);
        AppWindow.IsShownInSwitchers = false;
        AppWindow.SetIcon(Path.Combine(AppContext.BaseDirectory, "Assets", "SeaPort.ico"));
        AppWindow.Closing += (_, args) => { args.Cancel = true; Hide(); };

        Activated += (_, args) =>
        {
            // The tray flyout closing right after a click can steal focus; ignore that first blip.
            if (args.WindowActivationState == WindowActivationState.Deactivated
                && Environment.TickCount64 - _openedAt > 400)
            {
                Hide();
            }
        };
    }

    private long _openedAt;
    private long _hiddenAt;

    public bool IsOpen => AppWindow.IsVisible;

    public void Toggle()
    {
        if (IsOpen) Hide();
        // Clicking the icon while the panel is open first deactivates (and hides) it; don't reopen.
        else if (Environment.TickCount64 - _hiddenAt > 300) Open();
    }

    public void Open(bool showSettings = false)
    {
        _openedAt = Environment.TickCount64;
        PlaceNearTray();
        AppWindow.Show();
        Activate();
        SetForegroundWindow(WinRT.Interop.WindowNative.GetWindowHandle(this));
        if (showSettings) Panel.ShowSettings();
        Panel.ScanNow();
    }

    public void Hide()
    {
        if (!AppWindow.IsVisible) return;
        _hiddenAt = Environment.TickCount64;
        AppWindow.Hide();
    }

    private void PlaceNearTray()
    {
        var hwnd = WinRT.Interop.WindowNative.GetWindowHandle(this);
        var scale = GetDpiForWindow(hwnd) / 96.0;
        var width = (int)Math.Round(LogicalWidth * scale);
        var height = (int)Math.Round(LogicalHeight * scale);
        var margin = (int)Math.Round(Margin * scale);

        GetCursorPos(out var cursor);
        var display = DisplayArea.GetFromPoint(new PointInt32(cursor.X, cursor.Y), DisplayAreaFallback.Primary);
        var work = display.WorkArea;
        var outer = display.OuterBounds;

        // Anchor to whichever edge the taskbar is on (bottom by default).
        var x = Math.Clamp(cursor.X - width / 2, work.X + margin, work.X + work.Width - width - margin);
        var y = work.Y + work.Height - height - margin;
        if (work.Y > outer.Y) y = work.Y + margin;
        if (work.X > outer.X) x = work.X + margin;
        else if (work.X + work.Width < outer.X + outer.Width) x = work.X + work.Width - width - margin;

        AppWindow.MoveAndResize(new RectInt32(x, Math.Max(work.Y + margin, y), width, Math.Min(height, work.Height - 2 * margin)));
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct NativePoint { public int X; public int Y; }

    [DllImport("user32.dll")] private static extern bool GetCursorPos(out NativePoint point);
    [DllImport("user32.dll")] private static extern uint GetDpiForWindow(nint hwnd);
    [DllImport("user32.dll")] private static extern bool SetForegroundWindow(nint hwnd);
}
