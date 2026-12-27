# Contributing to SeaPort

Thanks for taking the time to dig in. SeaPort is a small SwiftUI + AppKit
codebase, a few thousand lines, kept deliberately readable. PRs are welcome
from anyone.

## Quick start

You need macOS 14+, Xcode (26 or later for Liquid Glass), and
[XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
git clone https://github.com/samanx10/seaport.git
cd seaport
brew install xcodegen
xcodegen generate
open SeaPort.xcodeproj
```

`project.yml` is the source of truth; re-run `xcodegen generate` after
editing it. Tests live in the SwiftPM package and run without opening Xcode:

```sh
swift test
```

The tunnel feature needs [`cloudflared`](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/)
or [`ngrok`](https://ngrok.com/download) installed.

## Project layout

```
SeaPort/
  App/        AppDelegate, SeaPortApp, Info.plist, entitlements
  Core/       Value types: PortInfo, Enrichment, ProcessCategory, PortGroup, …
  Services/   Actors and providers (scanner, libproc, enrichment, tunnels)
  Stores/     @Observable view-models (PortStore, SettingsStore, TunnelStore)
  Views/      SwiftUI views (Popover/, PortRow, InspectPanel, Settings/…)
  Resources/  Localizable.xcstrings (English), Assets.xcassets (app icon)
SeaPortTests/   XCTest suite
Casks/          Homebrew Cask formula
Scripts/        release.sh, DMG layout, icon and DMG background generators
web/            seaport.samanp.xyz landing page (static html/css/js)
```

`ARCHITECTURE.md` is the source-of-truth design doc. Read it before
touching the scanner, store, or coordinator boundaries.

## Releasing

CI builds and tests every push on macOS 26 and 27. To ship a version, push
a tag:

```sh
git tag v1.2.0 && git push origin v1.2.0
```

The [release workflow](.github/workflows/release.yml) tests, builds with
Xcode 27, packages the DMG, and publishes a GitHub release with
`SeaPort.dmg` (a stable name, so the website's download link always gets the
newest build), `SeaPort-<version>.dmg`, and its SHA-256. The tag sets the
version and the run number sets the build number.

Builds are ad-hoc signed until the Developer ID secrets listed at the top of
the workflow are added; then the same workflow signs and notarizes.
[`Scripts/release.sh`](./Scripts/release.sh) runs the same steps locally
(needs Xcode, XcodeGen, and `pip install dmgbuild`).

SeaPort reads other processes' sockets and stops processes, so it is not
sandboxed and can't ship on the App Store. The hardened runtime is on.

## Pull requests

1. Open an issue first if the change is more than ~50 lines or touches
   the scanner/enrichment pipeline. Easier to align early than to
   redo work.
2. Branch off `main`. Keep one logical change per PR.
3. Run `swift test` locally: CI will block the merge otherwise.
4. Match the existing code style (tight, unjudgmental comments only
   where the *why* isn't obvious from the names).
5. Update or add tests in `SeaPortTests/` for any behaviour change in
   `Core/`, `Services/`, or `Stores/`.
6. UI changes: include a before/after screenshot in the PR description.
   Copy changes: update the English source strings in
   `Localizable.xcstrings`.

## Areas that are easy to land

- **More framework presets**: add to `PresetGroups.all` in
  `SeaPort/Core/PresetGroups.swift`.
- **More framework hints**: extend `FrameworkHint` and
  `FrameworkDetector` to recognize more dev servers from
  `package.json` deps or config files.
- **More database / system process names**: add to
  `CategoryClassifier.swift`.
- **Tunnel providers**: implement `TunnelProvider` and register in
  `TunnelRegistry.swift`. ngrok and Cloudflare Tunnel are the
  reference implementations.
- **Copy**: Keep shipped app and website copy in English, including
  updates to `Localizable.xcstrings`.

## Areas to discuss before working on

- **Scanner backend swap**: anything beyond libproc (with the lsof
  fallback) requires thinking through sandbox and permission tradeoffs.
- **Resource use**: SeaPort idles in the menu bar all day. Keep hot paths
  free of subprocesses and follow the scan cadence in ARCHITECTURE.md.
- **App Store distribution**: incompatible with reading other processes'
  sockets, will need a helper-tool architecture.
- **Auto-update mechanism**: SeaPort ships via Homebrew Cask. New
  release flow plumbing (in-app banners, alternative update
  mechanisms, etc.) needs an issue first.

## Code of conduct

Be kind. Critique code, not people. We follow the
[Contributor Covenant](https://www.contributor-covenant.org/).
