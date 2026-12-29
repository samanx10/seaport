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
    private PortEndpoint? SelectedEndpoint { get; set; }
    private ContentDialog? _stopDialog;
    private bool _scanFailed;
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
        if (SelectedEndpoint is not null) ShowList();
        ShowPage(SettingsPanel, "Settings");
        _ = LoadStartupStateAsync();
    }

    private void ShowPage(FrameworkElement page, string title)
    {
        var showingList = page == ListPanel;
        ListPanel.Visibility = showingList ? Visibility.Visible : Visibility.Collapsed;
        DetailPanel.Visibility = page == DetailPanel ? Visibility.Visible : Visibility.Collapsed;
        SettingsPanel.Visibility = page == SettingsPanel ? Visibility.Visible : Visibility.Collapsed;
        RefreshButton.Visibility = SettingsButton.Visibility = ListPanel.Visibility;
        BackButton.Visibility = showingList ? Visibility.Collapsed : Visibility.Visible;
        Heading.Text = title;
        FooterText.Text = "SeaPort";
        if (!showingList) BackButton.Focus(FocusState.Programmatic);
    }

    private void Back_Click(object sender, RoutedEventArgs args) => ShowList();

    private void ShowList()
    {
        var previous = SelectedEndpoint;
        SelectedEndpoint = null;
        SharePanel.Visibility = TunnelSetupRow.Visibility = Visibility.Collapsed;
        _networkUrl = null;
        ShowPage(ListPanel, "Local ports");
        if (previous is not null && EndpointList.ContainerFromItem(previous) is ListViewItem row)
            row.Focus(FocusState.Programmatic);
        else
            SearchBox.Focus(FocusState.Programmatic);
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
            _allEndpoints = await _scanner.ScanAsync();
            _scanFailed = false;
        }
        catch (Exception exception) when (exception is InvalidOperationException or System.ComponentModel.Win32Exception)
        {
            _scanFailed = true;
        }
        finally { _isScanning = false; }
        ApplyFilter();

        if (SelectedEndpoint is { } selected && !_allEndpoints.Contains(selected))
        {
            _stopDialog?.Hide();
            ShowList();
            FooterText.Text = "This port has changed. Select it again to continue.";
        }
    }

    private void ApplyFilter()
    {
        var query = SearchBox.Text.Trim();
        var filtered = string.IsNullOrEmpty(query)
            ? _allEndpoints
            : _allEndpoints.Where(endpoint => endpoint.Port.ToString().Contains(query, StringComparison.OrdinalIgnoreCase)
                || endpoint.ProcessName.Contains(query, StringComparison.OrdinalIgnoreCase)
                || endpoint.Address.Contains(query, StringComparison.OrdinalIgnoreCase)
                || endpoint.ProtocolLabel.Contains(query, StringComparison.OrdinalIgnoreCase)).ToArray();

        // Keep existing containers so a refresh doesn't reset keyboard focus or scroll position.
        if (!_visibleEndpoints.SequenceEqual(filtered))
        {
            var remaining = filtered.ToHashSet();
            for (var i = _visibleEndpoints.Count - 1; i >= 0; i--)
                if (!remaining.Contains(_visibleEndpoints[i])) _visibleEndpoints.RemoveAt(i);
            for (var i = 0; i < filtered.Count; i++)
                if (i == _visibleEndpoints.Count || _visibleEndpoints[i] != filtered[i])
                    _visibleEndpoints.Insert(i, filtered[i]);
            while (_visibleEndpoints.Count > filtered.Count)
                _visibleEndpoints.RemoveAt(_visibleEndpoints.Count - 1);
        }

        var empty = filtered.Count == 0;
        EmptyState.Visibility = empty ? Visibility.Visible : Visibility.Collapsed;
        EndpointList.Visibility = empty ? Visibility.Collapsed : Visibility.Visible;
        var count = $"{filtered.Count} port{(filtered.Count == 1 ? "" : "s")}";
        StatusText.Text = _scanFailed ? "Scan failed. Showing the last results." : count;
        if (!empty) return;

        var searching = query.Length > 0 && _allEndpoints.Count > 0;
        ClearSearchButton.Visibility = searching ? Visibility.Visible : Visibility.Collapsed;
        EmptyTitle.Text = searching ? "No matching ports" : _scanFailed ? "Unable to scan ports" : "No active ports";
        EmptyMessage.Text = searching ? "Try a port number, process name or address."
            : _scanFailed ? "Use Refresh ports to try again." : "Open a local service to see its port here.";
        if (_scanFailed && _allEndpoints.Count == 0) StatusText.Text = "";
    }

    private void Search_Changed(object sender, TextChangedEventArgs args) => ApplyFilter();

    private void ClearSearch_Click(object sender, RoutedEventArgs args)
    {
        SearchBox.Text = "";
        SearchBox.Focus(FocusState.Programmatic);
    }

    private void Endpoint_Click(object sender, ItemClickEventArgs args)
    {
        if (args.ClickedItem is not PortEndpoint endpoint) return;
        SelectedEndpoint = endpoint;
        SelectedTitle.Text = $"{endpoint.ProcessName} · {endpoint.ProcessLabel}";
        SelectedAddress.Text = $"{endpoint.ProtocolLabel} · {endpoint.DisplayAddress}";
        var isTcp = endpoint.Protocol == TransportProtocol.Tcp;
        OpenButton.Visibility = SharingActions.Visibility = isTcp ? Visibility.Visible : Visibility.Collapsed;
        Grid.SetColumn(CopyButton, isTcp ? 1 : 0);
        Grid.SetColumnSpan(CopyButton, isTcp ? 1 : 2);
        ShowPage(DetailPanel, $"Port {endpoint.Port}");
        DetailPanel.ChangeView(null, 0, null, true);
    }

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
            var url = $"http://{host}:{endpoint.Port}";
            using var generator = new QRCodeGenerator();
            using var data = generator.CreateQrCode(url, QRCodeGenerator.ECCLevel.M);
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
            if (SelectedEndpoint != endpoint) return;
            _networkUrl = url;
            NetworkQrImage.Source = image;
            NetworkUrlText.Text = _networkUrl;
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
            if (SelectedEndpoint != endpoint) return;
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
            Content = $"Stopping {endpoint.ProcessName} (PID {endpoint.ProcessId}) will close port {endpoint.Port} and all other ports it uses. Unsaved work may be lost.",
            PrimaryButtonText = "Stop process",
            CloseButtonText = "Cancel",
            DefaultButton = ContentDialogButton.Close
        };
        if (_dialogOpen) return;
        _stopDialog = dialog;
        try
        {
            if (await ShowDialogAsync(dialog) != ContentDialogResult.Primary) return;
        }
        finally { _stopDialog = null; }
        try
        {
            using var process = System.Diagnostics.Process.GetProcessById(endpoint.ProcessId);
            var current = await _scanner.ScanAsync();
            if (SelectedEndpoint != endpoint || !current.Contains(endpoint))
            {
                FooterText.Text = "The port changed. Refresh before trying again.";
                return;
            }
            process.Kill();
            // Give Windows a moment to release the socket so the rescan doesn't show a stale row.
            using (var wait = new CancellationTokenSource(TimeSpan.FromSeconds(3)))
            {
                try { await process.WaitForExitAsync(wait.Token); }
                catch (OperationCanceledException)
                {
                    FooterText.Text = "The process has not exited yet. Refresh to check again.";
                    return;
                }
            }
            ShowList();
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
        TunnelSetupRow.Visibility = TunnelSetupRow.Visibility == Visibility.Visible
            ? Visibility.Collapsed : Visibility.Visible;
    }

    private void LaunchTunnel_Click(object sender, RoutedEventArgs args)
    {
        if (SelectedEndpoint is not { Protocol: TransportProtocol.Tcp } endpoint) return;
        var provider = TunnelProviderPicker.SelectedIndex == 1 ? TunnelProvider.Ngrok : TunnelProvider.Cloudflare;
        try
        {
            ClearTunnelUrl();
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
        ClearTunnelUrl();
        _activeTunnelPort = null;
        TunnelStatus.Text = "Tunnel stopped";
    }

    private void ClearTunnelUrl()
    {
        CopyTunnelButton.Visibility = Visibility.Collapsed;
        _publicTunnelUrl = null;
    }

    private void OnTunnelStatusChanged(string status) => DispatcherQueue.TryEnqueue(() =>
    {
        if (!_tunnel.IsRunning)
        {
            ClearTunnelUrl();
            _activeTunnelPort = null;
            TunnelRow.Visibility = Visibility.Collapsed;
            FooterText.Text = "Tunnel stopped";
            return;
        }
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
