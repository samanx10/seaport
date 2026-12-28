# SeaPort for Windows

SeaPort for Windows lives in the notification area beside the taskbar clock. Left-click the SeaPort icon to open the compact port panel. Right-click for Scan now, Settings, and Quit.

Current release: **v1.3.1**. Download the [Windows x64 build](https://github.com/samanx10/seaport/releases/latest/download/SeaPort-Windows-x64.exe).

## What works

- Lists listening TCP and bound UDP endpoints for IPv4 and IPv6, with process name and PID.
- Filters by port, process, protocol, or address.
- Copies a local URL, opens it in the default browser, and stops the owning process after confirmation.
- Inspects the owning executable and detects common project folders and runtimes on demand.
- Generates a phone-ready QR code for TCP services reachable from the local Wi-Fi or Ethernet network.
- Starts and stops Cloudflare Tunnel or ngrok for a selected port. SeaPort reads the public URL from the tunnel output.
- Supports system, dark, and light themes, with a configurable scan interval.
- Offers an opt-in launch-at-sign-in setting.

SeaPort reads the Windows IP Helper endpoint tables directly. It does not run a service, poll external servers, or require administrator privileges for ordinary port discovery. Windows may deny process termination when the current user lacks permission.

Project inspection runs only when requested and uses process metadata to find common project markers. QR codes are generated only when requested. A service bound to loopback cannot be opened from a phone; it must listen on a Wi-Fi or Ethernet address first.

## Build on Windows

Requirements: Windows 10 version 1809 or newer and the .NET 10 SDK. Visual Studio 2026 with the **WinUI application development** workload is optional. The project uses the Windows App SDK 2.7.2 and MSIX packaging.

```powershell
dotnet restore .\SeaPort.Windows.sln
dotnet build .\SeaPort.Windows.sln -c Release -p:Platform=x64
dotnet test .\tests\SeaPort.Windows.Core.Tests\SeaPort.Windows.Core.Tests.csproj -c Release
```

To build the single-file `.exe` that releases ship (unpackaged and self-contained, so it runs without installing .NET or the Windows App SDK):

```powershell
dotnet publish .\src\SeaPort.Windows\SeaPort.Windows.csproj -c Release -r win-x64 -p:Platform=x64 `
  -p:WindowsPackageType=None -p:WindowsAppSDKSelfContained=true -p:SelfContained=true `
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:IncludeAllContentForSelfExtract=true `
  -p:EnableCompressionInSingleFile=true -p:DebugType=none -o publish
```

The release workflow runs the same command on every `v*.*.*` tag and attaches `SeaPort-Windows-x64.exe` (about 93 MB) to the GitHub release. It isn't code-signed, so SmartScreen may warn on first run (More info → Run anyway). In the unpackaged build, launch at sign-in uses the per-user Run key; the MSIX build uses its startup task. Unexpected UI errors are written to `%LOCALAPPDATA%\SeaPort\errors.log` instead of closing the app.

To run from Visual Studio, open `SeaPort.Windows.sln`, choose the `SeaPort.Windows` startup project and `x64`, then run. For a local MSIX install, package and sign using a development certificate from Visual Studio. Store or public distribution requires a trusted publisher certificate and signing configuration.

## Tunnel setup

Install `cloudflared` or `ngrok` and make its executable available on `PATH`. Cloudflare quick tunnels work without an account. ngrok requires an account and an authtoken configured with `ngrok config add-authtoken`. SeaPort starts the CLI as a child process and stops that process when the tunnel is stopped or SeaPort exits.

## Packaging and CI

The `windows-latest` GitHub Actions workflow restores, builds, and runs the focused tests. The release workflow attaches the unsigned single-file `.exe`; there is no signed installer because signing credentials are not part of this repository. For Microsoft Store submission, use the package identity and publisher from Partner Center. For direct distribution, add a trusted certificate and release signing step before distributing MSIX packages.

## Resource behavior

The app scans at the chosen interval only while the notification icon host is running. It uses a single timer and native endpoint table queries, and does not continuously probe processes or remote services. Tunnel processes only run while a tunnel is active.

## Known platform boundary

This project must be built and visually reviewed on Windows. WinUI, notification-area placement, MSIX signing, and startup-task behavior cannot be executed from macOS. The unpackaged `.exe` was tested end to end on Windows 11; the MSIX package and its startup task have not been installed and tested yet.
