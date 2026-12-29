<div align="center">

<img src="docs/logo.png" alt="" width="112" />

# SeaPort

Find out what's listening on your local ports from the desktop, terminal, or browser.

Current release: **v1.3.2**.

[**Download for Mac**](https://github.com/samanx10/seaport/releases/latest/download/SeaPort.dmg) · [**Download for Windows**](https://github.com/samanx10/seaport/releases/latest/download/SeaPort-Windows-x64.exe) · [**npm package**](https://www.npmjs.com/package/seaport-cli) · [Website](https://seaport.samanp.xyz)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/popover-dark.png" />
  <img src="docs/popover-light.png" alt="SeaPort listing dev servers and databases" width="460" />
</picture>

</div>

## Terminal and browser

Install [`seaport-cli`](https://www.npmjs.com/package/seaport-cli) from npm. One package gives you all three:

```sh
npm i -g seaport-cli
```

| Command | What you get |
| --- | --- |
| `seaport` | CLI: a list of listening ports. Add a port to filter, or `--json` for scripts. |
| `seaport tui` | TUI: a list in your terminal that you control from the keyboard. |
| `seaport ui` | Browser: the same list as a local web page. |

To try it without installing, run `npx seaport-cli`.

It runs on macOS, Linux, and Windows with Node.js 20 or later. macOS and Linux also need `lsof`. See the [CLI guide](cli/README.md) for every command.

## Install on macOS

1. Download [**SeaPort.dmg**](https://github.com/samanx10/seaport/releases/latest/download/SeaPort.dmg).
2. Open it and drag SeaPort into Applications.
3. Open SeaPort. A waves icon appears in your menu bar.

If macOS says it can't verify the app, go to **System Settings > Privacy & Security** and click **Open Anyway**. You only need to do this once.

Or install with [Homebrew](https://brew.sh):

```sh
brew trust samanx10/tap
brew install --cask samanx10/tap/seaport
```

Works on macOS 14 or later.

## Windows

Download [**SeaPort for Windows**](https://github.com/samanx10/seaport/releases/latest/download/SeaPort-Windows-x64.exe). It runs on Windows 10 version 1809 or later and Windows 11. SeaPort stays in the notification area beside the clock. See [Windows build and feature notes](Windows/README.md).

## What it does

- Shows every app listening on a port, like dev servers and databases
- Opens one in your browser, or copies its address, in one click
- Stops whatever is holding a port you need
- Tells you what's behind each port: the project, framework, and folder
- Lets you test on your phone over Wi-Fi with a QR code
- Shares a local server publicly with Cloudflare Tunnel or ngrok

Press **⌃⌥⌘P** anywhere to open it. You can change the shortcut in Settings.

SeaPort stays light: it only scans while you're looking, and pauses when your screen is off.

## Help

Found a bug or have an idea? [Open an issue](https://github.com/samanx10/seaport/issues).
Want to build it yourself? See [CONTRIBUTING.md](CONTRIBUTING.md).

MIT licensed.
