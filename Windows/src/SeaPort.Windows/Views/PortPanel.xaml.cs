using System.Collections.ObjectModel;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.ApplicationModel.DataTransfer;
using Windows.Storage.Streams;
using Windows.System;
using QRCoder;
using SeaPort.Windows.Models;
using SeaPort.Windows.Services;

namespace SeaPort.Windows.Views;

public sealed partial class PortPanel : UserControl
{
    private readonly PortScanner _scanner = new();
    private readonly ProcessInspector _processInspector = new();
    private readonly NetworkAddressService _networkAddressService = new();
    private readonly TunnelService _tunnel = new();
    private readonly DispatcherTimer _timer = new();
    private readonly ObservableCollection<PortEndpoint> _visibleEndpoints = [];
    private IReadOnlyList<PortEndpoint> _allEndpoints = [];
    private UserSettings _settings = UserSettings.Load();
    private bool _isScanning;
    private bool _isChangingStartup;
    private string? _publicTunnelUrl;
    private string? _networkUrl;
    private string? _shareEndpointKey;
    private ushort? _activeTunnelPort;

    public PortPanel()
    {
        InitializeComponent();
        EndpointList.ItemsSource = _visibleEndpoints;
        _timer.Tick += async (_, _) => await RefreshAsync();
        _tunnel.StatusChanged += OnTunnelStatusChanged;
        ApplyTheme(_settings.Theme);
        ThemePicker.SelectedIndex = (int)_settings.Theme;
        IntervalPicker.SelectedIndex = _settings.RefreshSeconds switch { 2 => 0, 4 => 1, 10 => 2, _ => 3 };
    }

    public void ScanNow() => _ = RefreshAsync();

    public void ShowSettings()
    {
        SettingsPanel.Visibility = Visibility.Visible;
        EndpointList.Visibility = Visibility.Collapsed;
        EmptyState.Visibility = Visibility.Collapsed;
        DetailPanel.Visibility = Visibility.Collapsed;
        _ = LoadStartupStateAsync();
    }

    private async void Panel_Loaded(object sender, RoutedEventArgs args)
    {
        UpdateTimer();
        await RefreshAsync();
    }

    private void Panel_Unloaded(object sender, RoutedEventArgs args)
    {
        _timer.Stop();
    }

    private async Task RefreshAsync()
    {
        if (_isScanning) return;
        _isScanning = true;
        try
        {
            StatusText.Text = "Checking local ports";
            _allEndpoints = await _scanner.ScanAsync();
            ApplyFilter();
            StatusText.Text = $"{_allEndpoints.Count} active endpoint{(_allEndpoints.Count == 1 ? "" : "s")} · updated just now";
        }
        catch (Exception exception) when (exception is InvalidOperationException or System.ComponentModel.Win32Exception)
        {
            StatusText.Text = "Port scan unavailable";
            FooterText.Text = exception.Message;
        }
        finally { _isScanning = false; }
    }

    private void ApplyFilter()
    {
        var selectedKey = SelectedEndpoint?.Key;
        var query = SearchBox.Text.Trim();
        var filtered = string.IsNullOrEmpty(query)
            ? _allEndpoints
            : _allEndpoints.Where(endpoint => endpoint.Port.ToString().Contains(query, StringComparison.OrdinalIgnoreCase)
                || endpoint.ProcessName.Contains(query, StringComparison.OrdinalIgnoreCase)
                || endpoint.Address.Contains(query, StringComparison.OrdinalIgnoreCase)
                || endpoint.Protocol.ToString().Contains(query, StringComparison.OrdinalIgnoreCase)).ToArray();

        if (SettingsPanel.Visibility == Visibility.Visible) return;
        if (_visibleEndpoints.SequenceEqual(filtered)) return;
        _visibleEndpoints.Clear();
        foreach (var endpoint in filtered) _visibleEndpoints.Add(endpoint);
        if (selectedKey is not null)
            EndpointList.SelectedItem = _visibleEndpoints.FirstOrDefault(endpoint => endpoint.Key == selectedKey);
        EmptyState.Visibility = filtered.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        EmptyTitle.Text = _allEndpoints.Count == 0 ? "No active ports" : "No matching ports";
        EndpointList.Visibility = filtered.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
    }

    private void Search_Changed(object sender, TextChangedEventArgs args) => ApplyFilter();

    private void Endpoint_SelectionChanged(object sender, SelectionChangedEventArgs args)
    {
        if (EndpointList.SelectedItem is not PortEndpoint endpoint)
        {
            DetailPanel.Visibility = Visibility.Collapsed;
            SharePanel.Visibility = Visibility.Collapsed;
            _networkUrl = null;
            _shareEndpointKey = null;
            return;
        }
        if (_shareEndpointKey is not null && _shareEndpointKey != endpoint.Key)
        {
            SharePanel.Visibility = Visibility.Collapsed;
            _networkUrl = null;
            _shareEndpointKey = null;
        }
        SelectedTitle.Text = $"{endpoint.ProcessName} · PID {endpoint.ProcessId}";
        SelectedAddress.Text = $"{endpoint.ProtocolLabel} · {endpoint.DisplayAddress}";
        DetailPanel.Visibility = Visibility.Visible;
    }

    private PortEndpoint? SelectedEndpoint => EndpointList.SelectedItem as PortEndpoint;

    private async void Open_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is { Protocol: TransportProtocol.Tcp } endpoint)
            await Launcher.LaunchUriAsync(new Uri(endpoint.LocalUrl));
        else
            FooterText.Text = "Only TCP endpoints can be opened in a browser.";
    }

    private void Copy_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { } endpoint) return;
        var package = new DataPackage();
        var value = endpoint.Protocol == TransportProtocol.Tcp ? endpoint.LocalUrl : endpoint.DisplayAddress;
        package.SetText(value);
        Clipboard.SetContent(package);
        FooterText.Text = $"Copied {value}";
    }

    private async void ShowQr_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { Protocol: TransportProtocol.Tcp } endpoint)
        {
            FooterText.Text = "A network QR code requires a selected TCP endpoint.";
            return;
        }

        var host = _networkAddressService.GetPhoneAddress(endpoint);
        if (host is null)
        {
            FooterText.Text = "This service only accepts local connections. Bind it to a Wi-Fi or Ethernet address to share it.";
            return;
        }

        try
        {
            _networkUrl = $"http://{host}:{endpoint.Port}";
            using var generator = new QRCodeGenerator();
            using var data = generator.CreateQrCode(_networkUrl, QRCodeGenerator.ECCLevel.M);
            var png = new PngByteQRCode(data).GetGraphic(5);
            using var stream = new InMemoryRandomAccessStream();
            using (var writer = new DataWriter(stream))
            {
                writer.WriteBytes(png);
                await writer.StoreAsync();
                writer.DetachStream();
            }
            stream.Seek(0);
            var image = new Microsoft.UI.Xaml.Media.Imaging.BitmapImage();
            await image.SetSourceAsync(stream);
            NetworkQrImage.Source = image;
            NetworkUrlText.Text = _networkUrl;
            _shareEndpointKey = endpoint.Key;
            SharePanel.Visibility = Visibility.Visible;
        }
        catch (Exception exception) when (exception is InvalidOperationException or ArgumentException or System.Runtime.InteropServices.COMException)
        {
            FooterText.Text = "The network QR code could not be created.";
        }
    }

    private void CopyNetworkUrl_Click(object sender, RoutedEventArgs args)
    {
        if (_networkUrl is null) return;
        var package = new DataPackage();
        package.SetText(_networkUrl);
        Clipboard.SetContent(package);
        FooterText.Text = "Copied network URL. Your phone must be on the same network.";
    }

    private async void Inspect_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { } endpoint) return;
        try
        {
            var details = await _processInspector.InspectAsync(endpoint.ProcessId);
            var content = new StackPanel { Spacing = 8 };
            AddDetail(content, "Runtime", details.Runtime);
            AddDetail(content, "Project folder", details.ProjectPath);
            AddDetail(content, "Executable", details.ExecutablePath);
            var dialog = new ContentDialog
            {
                XamlRoot = XamlRoot,
                Title = $"{endpoint.ProcessName} · PID {endpoint.ProcessId}",
                Content = content,
                CloseButtonText = "Close",
                DefaultButton = ContentDialogButton.Close
            };
            await ShowDialogAsync(dialog);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidOperationException or System.ComponentModel.Win32Exception or System.Management.ManagementException or UnauthorizedAccessException)
        {
            FooterText.Text = "Process details are not available for this service.";
        }
    }

    private bool _dialogOpen;

    /// <summary>WinUI allows one ContentDialog at a time; a second click while one is open is ignored.</summary>
    private async Task<ContentDialogResult> ShowDialogAsync(ContentDialog dialog)
    {
        if (_dialogOpen) return ContentDialogResult.None;
        _dialogOpen = true;
        try { return await dialog.ShowAsync(); }
        finally { _dialogOpen = false; }
    }

    private static void AddDetail(Panel content, string label, string value)
    {
        content.Children.Add(new TextBlock { Text = label, FontWeight = Microsoft.UI.Text.FontWeights.SemiBold });
        content.Children.Add(new TextBlock { Text = value, TextWrapping = TextWrapping.Wrap, IsTextSelectionEnabled = true });
    }

    private async void StopProcess_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { } endpoint) return;
        var dialog = new ContentDialog
        {
            XamlRoot = XamlRoot,
            Title = "Stop this process?",
            Content = $"This will stop {endpoint.ProcessName} (PID {endpoint.ProcessId}) and may close its other work.",
            PrimaryButtonText = "Stop process",
            CloseButtonText = "Cancel",
            DefaultButton = ContentDialogButton.Close
        };
        if (await ShowDialogAsync(dialog) != ContentDialogResult.Primary) return;
        try
        {
            using var process = System.Diagnostics.Process.GetProcessById(endpoint.ProcessId);
            process.Kill();
            // Give Windows a moment to release the socket so the rescan doesn't show a stale row.
            using (var wait = new CancellationTokenSource(TimeSpan.FromSeconds(3)))
            {
                try { await process.WaitForExitAsync(wait.Token); }
                catch (OperationCanceledException) { }
            }
            FooterText.Text = $"Stopped {endpoint.ProcessName}";
            await RefreshAsync();
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidOperationException or System.ComponentModel.Win32Exception)
        {
            FooterText.Text = exception is System.ComponentModel.Win32Exception ? "Windows denied permission to stop this process." : "That process has already stopped.";
        }
    }

    private void StartTunnel_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { Protocol: TransportProtocol.Tcp } endpoint)
        {
            FooterText.Text = "Tunnels require a selected TCP endpoint.";
            return;
        }
        if (_tunnel.IsRunning)
        {
            FooterText.Text = "Stop the current tunnel before starting another.";
            return;
        }
        TunnelSetupRow.Visibility = Visibility.Visible;
    }

    private void LaunchTunnel_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { Protocol: TransportProtocol.Tcp } endpoint) return;
        var provider = TunnelProviderPicker.SelectedIndex == 1 ? TunnelProvider.Ngrok : TunnelProvider.Cloudflare;
        try
        {
            _tunnel.Start(provider, endpoint.LocalUrl);
            _activeTunnelPort = endpoint.Port;
            TunnelStatus.Text = $"Starting tunnel for :{endpoint.Port}";
            TunnelSetupRow.Visibility = Visibility.Collapsed;
            TunnelRow.Visibility = Visibility.Visible;
        }
        catch (System.ComponentModel.Win32Exception)
        {
            FooterText.Text = provider == TunnelProvider.Cloudflare ? "Install cloudflared and add it to PATH." : "Install ngrok and add it to PATH.";
        }
        catch (InvalidOperationException exception) { FooterText.Text = exception.Message; }
    }

    private void StopTunnel_Click(object sender, RoutedEventArgs args)
    {
        _tunnel.Stop();
        TunnelRow.Visibility = Visibility.Collapsed;
        TunnelSetupRow.Visibility = Visibility.Collapsed;
        CopyTunnelButton.Visibility = Visibility.Collapsed;
        _publicTunnelUrl = null;
        _activeTunnelPort = null;
        TunnelStatus.Text = "Tunnel stopped";
    }

    private void OnTunnelStatusChanged(string status) => DispatcherQueue.TryEnqueue(() =>
    {
        TunnelStatus.Text = _activeTunnelPort is { } port && status.StartsWith("https://", StringComparison.Ordinal)
            ? $"Port {port} · {status}"
            : status;
        if (status.StartsWith("https://", StringComparison.Ordinal))
        {
            _publicTunnelUrl = status;
            CopyTunnelButton.Visibility = Visibility.Visible;
            FooterText.Text = "Tunnel is live and reachable at its public URL.";
        }
    });

    private void CopyTunnel_Click(object sender, RoutedEventArgs args)
    {
        if (_publicTunnelUrl is null) return;
        var package = new DataPackage();
        package.SetText(_publicTunnelUrl);
        Clipboard.SetContent(package);
        FooterText.Text = "Copied public tunnel URL.";
    }

    private void SettingsButton_Click(object sender, RoutedEventArgs args) => ShowSettings();

    private void SettingsDone_Click(object sender, RoutedEventArgs args)
    {
        SettingsPanel.Visibility = Visibility.Collapsed;
        ApplyFilter();
        EndpointList.Visibility = _visibleEndpoints.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
        if (EndpointList.SelectedItem is not null) DetailPanel.Visibility = Visibility.Visible;
    }

    private void Theme_Changed(object sender, SelectionChangedEventArgs args)
    {
        if (ThemePicker.SelectedIndex < 0) return;
        _settings = _settings with { Theme = (ThemeChoice)ThemePicker.SelectedIndex };
        ApplyTheme(_settings.Theme);
        SaveSettings();
    }

    private void Interval_Changed(object sender, SelectionChangedEventArgs args)
    {
        if (IntervalPicker.SelectedItem is not ComboBoxItem item || !int.TryParse(item.Tag?.ToString(), out var seconds)) return;
        _settings = _settings with { RefreshSeconds = seconds };
        UpdateTimer();
        SaveSettings();
    }

    private void ApplyTheme(ThemeChoice choice) => RequestedTheme = choice switch
    {
        ThemeChoice.Dark => ElementTheme.Dark,
        ThemeChoice.Light => ElementTheme.Light,
        _ => ElementTheme.Default
    };

    private void UpdateTimer()
    {
        if (_settings.RefreshSeconds <= 0)
        {
            _timer.Stop();
            return;
        }
        _timer.Interval = TimeSpan.FromSeconds(_settings.RefreshSeconds);
        if (IsLoaded && !_timer.IsEnabled) _timer.Start();
    }

    private void SaveSettings()
    {
        try { _settings.Save(); }
        catch (IOException) { FooterText.Text = "Settings could not be saved."; }
        catch (UnauthorizedAccessException) { FooterText.Text = "Settings could not be saved."; }
    }

    private async Task LoadStartupStateAsync()
    {
        try
        {
            var enabled = await SignInLaunch.IsEnabledAsync();
            _isChangingStartup = true;
            StartupToggle.IsOn = enabled;
        }
        catch (Exception exception) when (exception is InvalidOperationException or System.Runtime.InteropServices.COMException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            FooterText.Text = "Sign-in launch is unavailable in this install.";
        }
        finally { _isChangingStartup = false; }
    }

    private async void Startup_Toggled(object sender, RoutedEventArgs args)
    {
        if (_isChangingStartup) return;
        try
        {
            var enabled = await SignInLaunch.SetEnabledAsync(StartupToggle.IsOn);
            if (enabled != StartupToggle.IsOn)
            {
                _isChangingStartup = true;
                StartupToggle.IsOn = enabled;
                _isChangingStartup = false;
                FooterText.Text = "Windows did not enable launch at sign-in.";
            }
            else FooterText.Text = enabled ? "SeaPort will start when you sign in." : "SeaPort won't start at sign-in.";
        }
        catch (Exception exception) when (exception is InvalidOperationException or System.Runtime.InteropServices.COMException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            FooterText.Text = "Sign-in launch is unavailable in this install.";
        }
    }

    private void Refresh_Click(object sender, RoutedEventArgs args) => ScanNow();

    private void Quit_Click(object sender, RoutedEventArgs args)
    {
        Shutdown();
    }

    /// <summary>Raised before the app exits, so the host can remove the notification-area icon.</summary>
    public event Action? Quitting;

    public void Shutdown()
    {
        Quitting?.Invoke();
        _tunnel.Dispose();
        Application.Current.Exit();
    }
}
