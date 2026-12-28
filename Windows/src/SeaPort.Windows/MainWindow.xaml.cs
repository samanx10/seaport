using Microsoft.UI.Xaml;

namespace SeaPort.Windows;

/// <summary>Hidden host for the notification-area icon. The panel itself lives in <see cref="PanelWindow"/>.</summary>
public sealed partial class MainWindow : Window
{
    private readonly PanelWindow _panelWindow = new();

    public MainWindow()
    {
        InitializeComponent();
        TrayIcon.LeftClickCommand = new RelayCommand(_panelWindow.Toggle);
        ScanItem.Command = new RelayCommand(() => _panelWindow.Panel.ScanNow());
        SettingsItem.Command = new RelayCommand(() => _panelWindow.Open(showSettings: true));
        QuitItem.Command = new RelayCommand(() => _panelWindow.Panel.Shutdown());
        _panelWindow.Panel.Quitting += () => TrayIcon.Dispose();
        TrayIcon.ForceCreate();
    }
}
