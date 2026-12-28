using System.Diagnostics;
using System.Text.RegularExpressions;

namespace SeaPort.Windows.Services;

public enum TunnelProvider
{
    Cloudflare,
    Ngrok
}

public sealed class TunnelService : IDisposable
{
    private static readonly Regex PublicUrlPattern = new("https://[a-zA-Z0-9.-]+", RegexOptions.Compiled | RegexOptions.CultureInvariant);
    private Process? _process;

    public TunnelService() => AppDomain.CurrentDomain.ProcessExit += OnProcessExit;

    public event Action<string>? StatusChanged;
    public bool IsRunning => _process is { HasExited: false };

    public void Start(TunnelProvider provider, string localUrl)
    {
        Stop();
        var startInfo = new ProcessStartInfo
        {
            FileName = provider == TunnelProvider.Cloudflare ? "cloudflared" : "ngrok",
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        if (provider == TunnelProvider.Cloudflare)
        {
            startInfo.ArgumentList.Add("tunnel");
            startInfo.ArgumentList.Add("--url");
            startInfo.ArgumentList.Add(localUrl);
            startInfo.ArgumentList.Add("--no-autoupdate");
        }
        else
        {
            startInfo.ArgumentList.Add("http");
            startInfo.ArgumentList.Add(new Uri(localUrl).Authority);
            startInfo.ArgumentList.Add("--log=stdout");
            startInfo.ArgumentList.Add("--log-format=logfmt");
        }

        _process = Process.Start(startInfo) ?? throw new InvalidOperationException("The tunnel process could not be started.");
        _process.OutputDataReceived += ReadOutput;
        _process.ErrorDataReceived += ReadOutput;
        _process.BeginOutputReadLine();
        _process.BeginErrorReadLine();
        _process.Exited += (_, _) => StatusChanged?.Invoke("Tunnel stopped");
        _process.EnableRaisingEvents = true;
        StatusChanged?.Invoke($"Starting {provider} tunnel…");
    }

    private void ReadOutput(object sender, DataReceivedEventArgs args)
    {
        if (string.IsNullOrWhiteSpace(args.Data)) return;
        var match = PublicUrlPattern.Match(args.Data);
        if (match.Success) StatusChanged?.Invoke(match.Value);
    }

    public void Stop()
    {
        var process = _process;
        _process = null;
        if (process is null) return;
        try
        {
            if (!process.HasExited) process.Kill(entireProcessTree: true);
        }
        catch (InvalidOperationException) { }
        catch (System.ComponentModel.Win32Exception) { }
        process.Dispose();
    }

    private void OnProcessExit(object? sender, EventArgs args) => Stop();

    public void Dispose()
    {
        AppDomain.CurrentDomain.ProcessExit -= OnProcessExit;
        Stop();
    }
}
