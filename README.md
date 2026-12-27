<div align="center">

<img src="docs/logo.png" alt="SeaPort" width="128" />

# SeaPort

**See every port. Kill what you don't need. Share the rest.**

A native macOS menu bar app that shows localhost listening ports and lets
you open, copy, kill, inspect, share over Cloudflare Tunnel or ngrok, and
scan to your phone. Built with SwiftUI + AppKit, targets macOS 14+.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/popover-dark.png" />
  <img src="docs/popover-light.png" alt="SeaPort popover listing dev servers and databases" width="460" />
</picture>

[![CI](https://img.shields.io/github/actions/workflow/status/samanx10/seaport/ci.yml?branch=main&label=ci)](https://github.com/samanx10/seaport/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/samanx10/seaport?label=release)](https://github.com/samanx10/seaport/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/samanx10/seaport/total)](https://github.com/samanx10/seaport/releases)
[![Stars](https://img.shields.io/github/stars/samanx10/seaport?style=flat)](https://github.com/samanx10/seaport/stargazers)
[![License: MIT](https://img.shields.io/github/license/samanx10/seaport)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift 5.9](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)](https://swift.org)

[Website](https://seaport.samanp.xyz) · [Releases](https://github.com/samanx10/seaport/releases) · [Contributing](./CONTRIBUTING.md) · [Architecture](./ARCHITECTURE.md)

</div>

---

## Install

Download [**SeaPort.dmg**](https://github.com/samanx10/seaport/releases/latest/download/SeaPort.dmg),
open it, and drag `SeaPort.app` to `/Applications`. SeaPort lives in the
menu bar: click the waves icon or press ⌃⌥⌘P.

> Builds are not notarized yet, so macOS blocks the first launch. Open
> **System Settings > Privacy & Security** and click **Open Anyway**, or run
> `xattr -dr com.apple.quarantine /Applications/SeaPort.app`.

## Features

- Live list of TCP listening ports, refreshed every 1 / 3 / 10 seconds
- Open in browser / copy `localhost:PORT` / kill PID (with confirm)
- Inspect panel: working directory, executable, framework hint, HTTP
  status, file count
- LAN URL + QR code for testing on a phone over Wi-Fi
- One-click public sharing via **Cloudflare Tunnel** (free) or **ngrok**
  (with inline authtoken setup)
- Framework and project detection (Next.js, Vite, Astro, Django, Rails, …)
- Categorized sections (Dev servers, Databases, Runtimes, App helpers,
  System), collapsible, with a list/sections toggle
- Pinned port groups: toggle a preset (Next.js, Postgres, Supabase, …)
  or define your own; pinned ports always show
- Light on resources: in-process port scanning (no `lsof` subprocess),
  full speed only while the popover is open, paused while your display
  sleeps
- Global hotkey (default ⌃⌥⌘P, configurable)
- Settings: refresh interval, appearance, badge mode, port range,
  process blocklist, launch at login,
  tunnel provider

## Develop

### Prerequisites

- macOS 14+ (CI builds and tests on macOS 26 and 27)
- Xcode 15+ (Xcode 26 or later for Liquid Glass; releases build with Xcode 27)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Optional: [`cloudflared`](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/) and/or [`ngrok`](https://ngrok.com/download) for the tunnel feature

### Project setup

```sh
git clone https://github.com/samanx10/seaport.git
cd seaport
xcodegen generate
open SeaPort.xcodeproj
```

`project.yml` is the source of truth. Re-run `xcodegen generate` after
editing it.

### Run tests

```sh
swift test
```

Tests live in the `SeaPortCore` SwiftPM package (everything except the
views and app delegate), so they run without opening Xcode.

## Release

Push a version tag and the [release workflow](.github/workflows/release.yml)
tests, archives, signs, packages the DMG, and publishes a GitHub release:

```sh
git tag v1.2.0 && git push origin v1.2.0
```

The tag sets the version, and the workflow run number becomes the build
number. Each release includes `SeaPort.dmg` (a stable name, so
`releases/latest/download/SeaPort.dmg` always serves the newest build),
`SeaPort-<version>.dmg`, and its SHA-256.

Builds are ad-hoc signed until Developer ID secrets are added to the repo
(listed at the top of the workflow); then the same workflow signs and
notarizes. [`Scripts/release.sh`](./Scripts/release.sh) runs the same
steps locally (needs Xcode, XcodeGen, and `pip install dmgbuild`).

## Permissions

SeaPort reads other processes' sockets through libproc and stops processes
with `kill(2)`, so it is **not sandboxed** and App Store distribution is not
an option. The hardened runtime is enabled.
No special entitlements beyond standard hardened runtime are required.

## Project layout

```
SeaPort/
  App/         AppDelegate, SeaPortApp, Info.plist, entitlements
  Core/        Value types: PortInfo, Enrichment, ProcessCategory, …
  Services/    Actors and providers (scanner, libproc, enrichment, tunnels)
  Stores/      @Observable view-models
  Views/       SwiftUI views
  Resources/   Localizable.xcstrings (English), app icon
SeaPortTests/  XCTest suite
Casks/         Homebrew Cask formula
Scripts/       release.sh, DMG layout, icon and DMG background generators
web/           seaport.samanp.xyz landing page
docs/          README screenshots
ARCHITECTURE.md, CONTRIBUTING.md, project.yml, Package.swift
```

## License

MIT. See [LICENSE](./LICENSE).

Built with care by [@samanx10](https://github.com/samanx10). PRs welcome.
