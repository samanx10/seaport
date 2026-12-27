# SeaPort Architecture

A macOS menu bar app that surfaces localhost listening ports and lets
developers act on them (open, copy, kill, inspect, tunnel).

This document is the design contract. Implementation should mechanically
follow it. If you find yourself deviating, update this file first.

---

## 1. Goals and non-goals

**Goals**
- Zero-config visibility into localhost listening ports.
- Feel native with a SwiftUI popover, system fonts, and dark/light appearance.
- Fast, flicker-free updates on a configurable cadence.
- Pluggable tunnel providers (cloudflared first).
- Enrichment (framework detection, project name) without blocking the UI.

**Non-goals (v1)**
- Remote hosts, containers beyond local Docker awareness.
- App Store distribution (blocked by sandboxing: reading other processes' sockets and sending signals).
- Packet inspection, traffic graphs.
- Multi-user / team features.

**Hard constraints**
- macOS 14+, Swift 5.9+, `@Observable` macro available.
- Not sandboxed (`com.apple.security.app-sandbox = NO`). Signed with
  Developer ID, notarized, hardened runtime on.
- Hot paths never spawn processes. Port scans, process inspection, and kill
  use libproc and syscalls in-process. The only subprocesses are the lsof
  fallback, tunnel binaries, and `ngrok config add-authtoken`, all launched
  by absolute path.

---

## 2. Layered architecture

```
┌───────────────────────────────────────────────────────────┐
│  UI layer (SwiftUI, @MainActor)                            │
│  RootView · PortRow · SettingsView · MenuBarController     │
└───────────────┬───────────────────────────────────────────┘
                │ observes
┌───────────────▼───────────────────────────────────────────┐
│  Store layer (@MainActor @Observable)                      │
│  PortStore · SettingsStore · TunnelStore                   │
└───────────────┬───────────────────────────────────────────┘
                │ awaits
┌───────────────▼───────────────────────────────────────────┐
│  Service layer (actors + protocols)                        │
│  PortScanner · EnrichmentCoordinator · ProcessController   │
│  TunnelProvider · PasteboardService · BrowserService       │
└───────────────┬───────────────────────────────────────────┘
                │ shells out / reads
┌───────────────▼───────────────────────────────────────────┐
│  System layer                                              │
│  libproc · kill(2) · cloudflared · NSWorkspace · Defaults  │
└───────────────────────────────────────────────────────────┘
```

**Rule**: UI never calls the service layer directly. Stores own the
bridge between actors (background) and `@Observable` state (main).

---

## 3. Core types

### `PortInfo`: value type, Identifiable, Codable, Hashable

```swift
struct PortInfo: Identifiable, Codable, Hashable {
    var id: String { "\(pid)-\(port)-\(protocolKind.rawValue)" }

    let port: UInt16
    let pid: Int32
    let processName: String          // kernel process name
    let user: String
    let protocolKind: ProtocolKind   // .ipv4 / .ipv6 / .both
    let firstSeenAt: Date            // preserved across scans

    // Enrichment (nil until EnrichmentCoordinator fills it)
    var enrichment: Enrichment?
}

enum ProtocolKind: String, Codable { case ipv4, ipv6, both }

struct Enrichment: Codable, Hashable {
    var framework: FrameworkHint?    // .nextjs, .vite, .django, .rails, .unknown
    var projectName: String?         // from package.json/Cargo.toml cwd
    var workingDirectory: String?
    var commandPath: String?
    var openFileCount: Int?
    var dockerContainer: String?
    var httpStatus: Int?
    var httpLatencyMs: Int?
}
```

**Stable identity.** `id` combines pid+port+proto. That means a process
restart (new pid, same port) shows as a new row with a fresh
`firstSeenAt`. Correct: it *is* a new server.

**`firstSeenAt` preservation.** `PortScanner` carries forward the
timestamp when a port persists across scans. The "running for 4m" UI
reads `Date().timeIntervalSince(firstSeenAt)`.

---

## 4. Concurrency model

Three zones, explicit boundaries:

| Zone | Isolation | What lives there |
|------|-----------|------------------|
| Main | `@MainActor` | All UI, all `@Observable` stores |
| Scan | `actor PortScanner` | libproc socket enumeration, diffing |
| Enrich | `EnrichmentCoordinator` and provider tasks | HTTP probes, cwd reads |

**Data flow per tick:**

1. `PortStore` subscribes to the scanner's `AsyncStream<ScanUpdate>`.
2. `PortScanner` asks its `PortSource` for listeners on the current
   cadence (see "Resource budget"), carries `firstSeenAt` forward, and
   reports the completion time. It includes rows only when they changed.
3. `PortStore` records completion on MainActor. Only changed rows
   replace the `ports` array.
4. `EnrichmentScheduler` runs at most four enrichment jobs at once, one per
   port identity. It cancels a job when its port disappears or restarts,
   and the store applies a result only while that identity is still live.

### Resource budget

The app idles in the menu bar all day, so work is proportional to what the
user can see:

| State | Scan cadence |
|-------|--------------|
| Popover open | The selected interval (1s, 3s, 10s) |
| Popover closed, badge shown | `max(selected, 15s)` |
| Popover closed, badge hidden | No scanning |
| Display asleep or session switched away | No scanning |
| Manual | Only on ⌘R or Scan now |

`ScanCadence` is the pure policy. Opening the popover speeds up and scans
immediately; slowing down never triggers an extra scan. The scan loop uses a
timer tolerance of 10% of the interval so macOS can coalesce wakeups.

The popover's SwiftUI tree is created when it opens and released when it
closes, and the Settings window is released on close, so closed UI holds no
view memory and does no render work. The LAN address is read when the popover
opens instead of on a timer.

**No shared mutable state across actors.** Snapshots are values.

---

## 5. Scanner subsystem

### Protocol boundary

```swift
protocol PortSource: Sendable {
    func snapshot() async throws -> [PortInfo]
}
```

### `LibprocPortSource` (primary)

Enumerates listening TCP sockets in-process: `proc_listallpids`, then each
process's descriptors (`PROC_PIDLISTFDS`) and socket info
(`PROC_PIDFDSOCKETINFO`), keeping `TSI_S_LISTEN` sockets. Name and user are
read only for processes that actually listen, and user names are cached per
uid for the snapshot. One descriptor buffer is reused across processes.
Processes we may not inspect are skipped, the same visibility lsof has
without root. A scan takes a few milliseconds with no fork or exec.

A dual-stack socket (`::` accepting IPv4) reports as `.both`.
`ListeningSocket.ports(from:now:)` is the pure merge step shared with the lsof
parser: one `PortInfo` per pid and port, merging protocol kinds.

### `LsofPortSource` (fallback)

Used only when the process list itself can't be read. Runs
`/usr/sbin/lsof -iTCP -sTCP:LISTEN -nP -F pcLftPn` through `Subprocess`,
which drains both pipes and kills the child on cancellation or after a two
second timeout. `LsofParser` is a pure `(String) -> [PortInfo]` covered by
fixtures in `SeaPortTests/Fixtures/lsof-*.txt`:
- `lsof-typical.txt` (node, Python, Docker)
- `lsof-empty.txt` (no listeners)
- `lsof-ipv6-only.txt`
- `lsof-both-v4-v6.txt` (same pid binds IPv4 and IPv6 on the same port, merged)
- `lsof-truncated.txt` (simulated partial output)
- `lsof-unicode-command.txt` (non-ASCII process name)

### `PortScanner` actor

Owns the loop:

```swift
actor PortScanner {
    private let source: PortSource
    func updates() -> AsyncStream<ScanUpdate> { ... }

    func start(interval: Duration?, scansImmediately: Bool = true) { ... }
    func stop() { ... }
    func refreshNow() async { ... }
}
```

- Preserves `firstSeenAt` by looking up each scanned port in
  the previous snapshot and copying the timestamp forward. Enrichment is
  owned by `PortStore`, not the scanner.
- Schedules starts using fixed intervals on a monotonic clock.
  An overrun waits one interval after completion
  before trying again, avoiding back-to-back scans after a stall.
- `start(interval:scansImmediately:)` is a no-op for the current interval,
  so cadence updates never restart the loop needlessly.
- Periodic and manual requests share an active scan. `stop()` cancels the
  active scan. Cancelled and failed scans leave the last successful rows
  and timestamp in place.

---

## 6. Enrichment pipeline

Enrichment is slow, unreliable, and shouldn't block the UI. Treat each
signal as an independent async provider.

```swift
protocol EnrichmentProvider: Sendable {
    func enrich(_ port: PortInfo) async -> Enrichment
}
```

Providers (run in parallel per port):

| Provider | What it adds | How |
|----------|--------------|-----|
| `HTTPProbeProvider` | `httpStatus`, `httpLatencyMs`, `framework` hint from headers | `URLSession` HEAD to `127.0.0.1` or `[::1]` (matching the listener) with an 800 ms timeout, no cache or cookies. Skipped for engines that never speak HTTP (Postgres, Redis, MySQL, Mongo, Memcached). |
| `CwdProvider` | Working directory, project, framework, executable, and open file count | `ProcessController.inspect` (libproc), `KERN_PROCARGS2` arguments, and `ProjectResolver` |

`ProjectResolver` walks up from the working directory once (at most six
levels, never `/`). Each directory is listed once and only manifests that
exist are read, with files over 512 KB skipped. The project name and the
framework come from the same walk. Absolute paths in the process arguments
are walked too, sharing a visited set so no directory is probed twice.

### `EnrichmentCoordinator`

- Runs the providers in a task group, merges results in provider order
  (later providers win, so the outcome doesn't depend on timing), and
  classifies the merged result.
- `PortStore` retains enrichment while it continuously sees the same
  port identity. Another port on the same process runs its own HTTP probe.

**Frameworks detected in v1** (via HTTP headers/body sniff):
Next.js, Vite, Create React App, Rails, Django, Flask, Express,
Spring, Rust (Rocket/Actix), Go stdlib, generic. `.unknown` is fine.

---

## 7. Store layer

### `PortStore`: the source of truth for UI

```swift
@MainActor @Observable
final class PortStore {
    private(set) var ports: [PortInfo] = []
    private(set) var lastRefreshAt: Date?
    private(set) var banner: Banner?

    var searchText: String = ""
    var sortMode: SortMode = .portAscending

    var filteredPorts: [PortInfo] { /* PortQuery.apply, cached */ }
    var sectionedPorts: [PortSection] { /* PortQuery.sections, cached */ }

    func start() { /* subscribe to scanner updates, follow ScanCadence */ }
    func setPopoverVisible(_ visible: Bool) { ... }
    func setUserAway(_ away: Bool) { ... }
    func refreshNow() async { ... }
}
```

`PortStore` coordinates; the logic lives in small collaborators:

- `PortQuery` (Core, pure value): blocklist, port range, server filter,
  search, sort, and sectioning. Pinned groups override the range and server
  filter. When several groups claim a port, the one matching the detected
  framework wins (`PresetGroups.presetID(for:)`).
- `EnrichmentScheduler`: bounded, cancellable enrichment jobs.
- `ScanCadence`: the scan interval policy above.

The store caches the derived list and sections until the rows or any query
input change.

The list and section views share the same search. It matches substrings in
the port, process name, PID, displayed framework label, and full project
name, ignoring case.

### `SettingsStore`: @Observable wrapper over UserDefaults

The saved appearance sets the AppKit app appearance. Both the Settings window
and menu bar popover use the app's effective appearance, which follows macOS
when System is selected. `Theme` maps every token to a system color
(label colors, system fills, separator, the user's accent), so both follow
light, dark, and Increase Contrast like native menus.

```swift
@MainActor @Observable
final class SettingsStore {
    var refreshInterval: RefreshInterval  // .s1, .s3, .s10, .manual
    var minPort: UInt16                    // default 1024
    var processBlocklist: [String]         // default ["rapportd", "ControlCenter"]
    var appearance: Appearance             // .system, .light, .dark
    var launchAtLogin: Bool                // SMAppService-backed
    var badgeMode: BadgeMode               // .count, .dot, .hidden
    var globalHotkey: KeyboardShortcuts.Name?
}
```

UserDefaults keys use the `seaport.` prefix. Settings are loaded by
`SettingsStore` and persisted from property observers.

### `TunnelStore`

State of each active tunnel keyed by port. See §9.

---

## 8. UI layer

### File layout

```
Views/
  MenuBarController.swift      // status item, panel placement and dismissal
  MenuBarPanel.swift           // borderless glass panel (AppKit)
  Popover/
    PopoverView.swift          // SwiftUI root, 460x600
    PopoverHeader.swift        // title and scan status
    PopoverSearchField.swift
    PortListView.swift         // sections or flat list, row wiring
    PopoverFooter.swift        // refresh, pin presets, view mode, settings
    BannerView.swift
  PortSectionView.swift        // collapsible section
  PortRow.swift                // single row, hover, actions
  InspectPanel.swift           // inline expanded row content
  HoverFeedback.swift          // popover control highlights and bounds
  Theme.swift                  // system color tokens, harbor mark
  TunnelBadge.swift
  EmptyStateView.swift
  Settings/
    SettingsView.swift         // Sidebar and shared pane styling
    GeneralTab.swift
    FiltersTab.swift
    AboutTab.swift
```

### Rules

- Views take stores via `@Environment` (one store per environment key).
- No view performs I/O. Actions call store methods (including clipboard and
  Finder reveal).
- Split views by the state they read. With `@Observable`, a subview
  re-renders only for the properties it reads, so the banner, search field,
  header timer, and list don't invalidate each other.
- `PortRow` is pure presentation + closure callbacks for actions.
- Monospaced digits: `.monospacedDigit()` on the port number.
- Keep technical values such as ports, PIDs, and URLs legible with
  monospaced digits and explicit LTR formatting where needed.

### List and section rendering

The list uses its filtered snapshot for rows and separators. Section stacks
create rows lazily as they enter the scroll view.

### Badge rendering

`MenuBarController` watches `portStore.filteredPorts.count` and
`settings.badgeMode`. It updates the status item's title when the
displayed badge changes and skips counting while the badge is hidden.

The popover content lives in `MenuBarPanel`, a borderless non-activating
panel that drops down from the status item like a native menu bar extra:
Liquid Glass (`NSGlassEffectView`) on macOS 26, the `.menu` visual effect
material before that, no arrow. The frontmost app keeps focus, Esc or a click
elsewhere closes it, and the status item stays highlighted while it's open.
`MenuBarController` reports visibility to `PortStore`, which drives the
scan cadence. Collapse state lives in `PopoverState`, which survives the
popover content being released. A separate header label tracks the elapsed
time since the last successful scan, so an unchanged scan doesn't trigger
list rendering.

---

## 9. Action layer

### `ProcessController`

```swift
enum KillResult { case ok, requiresPrivileges, notFound, failed(String) }

struct ProcessController: Sendable {
    func kill(pid: Int32, signal: Int32 = SIGTERM) async -> KillResult
    func inspect(pid: Int32) async throws -> ProcessDetails
}
```

- `kill` calls `kill(2)` directly. EPERM maps to `.requiresPrivileges` (the
  UI shows an error and never prompts for sudo) and ESRCH to `.notFound`.
- `inspect` reads the executable (`proc_pidpath`), working directory
  (`PROC_PIDVNODEPATHINFO`), and open file count (`PROC_PIDLISTFDS`). A
  process that is gone or not readable returns empty details.

### `TunnelProvider` protocol

```swift
protocol TunnelProvider: Sendable {
    var id: TunnelProviderID { get }          // .cloudflared, .ngrok
    var displayName: String { get }
    var isInstalled: Bool { get }

    func installHint() -> InstallHint         // brew command
    func start(port: UInt16) -> TunnelURLStream   // yields the public URL
    func stop(port: UInt16)
}

enum TunnelFailure: Error { case needsAuthtoken, exited(status:), error(String) }
```

A `TunnelURLStream` yields the public URL once known and finishes by throwing
a `TunnelFailure`. Cancelling iteration tears the tunnel down.

### Providers

- `TunnelProcesses` is the shared launcher: it finds the binary in the
  Homebrew prefixes (`TunnelBinary`), runs it, splits output into lines with
  a bounded `LineBuffer` (so a URL split across reads isn't lost), and
  reports exit only after the output is drained.
- `CloudflaredProvider` runs `cloudflared tunnel --url http://localhost:PORT`
  and matches the `trycloudflare.com` URL.
- `NgrokProvider` runs `ngrok http PORT`, polls the local inspector API for
  the URL, and maps auth errors to `.needsAuthtoken`, which the inspect panel
  turns into an inline token setup.
- `TunnelStore` keeps `[port: ActiveTunnel]` with only status and provider.
  Log lines never enter observed state, so tunnel output doesn't re-render
  rows, and a port's entry is written only when its status changes.

### Adding a new provider later

1. Create a type conforming to `TunnelProvider`.
2. Add it to `TunnelRegistry.makeProviders()`.
3. Add a `TunnelProviderID` case and a Settings choice.

No changes to UI, store, or scanner needed. This is why the protocol
is worth defining now even though we ship one provider.

### Small services

- `PasteboardService.copy(_ string: String)`: wraps `NSPasteboard`.
- `BrowserService.open(url: URL)`: wraps `NSWorkspace.open`.
- `QRCodeService.generate(from: String) -> NSImage`: CoreImage, rendered
  once to a small bitmap and cached (16 entries).
- `LANAddressService.primaryIPv4() -> String?`: `getifaddrs`, filter
  for en0/en1, skip loopback and link-local.

---

## 10. Data flow, one full tick

```
T+0s    PortScanner fires.
T+0s    LibprocPortSource reads sockets, returns 5 PortInfo (enrichment nil).
T+0s    Scanner diffs: 1 new (pid 47213, port 5173), 4 same.
T+0s    Scanner preserves firstSeenAt on the 4, stamps new port.
T+0s    Scanner reports completion and sends the changed rows.
T+0ms   PortStore receives on MainActor, replaces ports array.
        SwiftUI ForEach animates the new row in.
T+5ms   PortStore calls enrichmentCoordinator.enrich(newPort).
T+5ms   Coordinator runs the HTTP probe and cwd lookup in parallel.
T+180ms HTTP probe returns 200, Server: "Vite". framework = .vite.
T+220ms Cwd lookup returns /Users/me/projects/site with package.json
        name "my-site".
T+260ms Coordinator returns the merged enrichment for the port.
T+260ms PortStore merges enrichment into the matching PortInfo.
        Row subtitle updates from "node 47213" to "Vite · my-site".
```

---

## 11. Settings window

The footer gear and `⌘,` open an AppKit `NSWindow` with native window controls.
`AppDelegate` owns the window and hosts the SwiftUI Settings sidebar.

**General** contains preferences, the shortcut recorder, and launch at login.
**Filters & Groups** contains the visible port range, pinned and suggested
groups, and the blocklist. **About** contains the version, update note, and
project links. The window uses the standard window background, a material
sidebar, and system fills for grouped sections.

---

## 12. Error handling strategy

- **Expected failures** (port scan fails, cloudflared not installed,
  HTTP probe times out): represented as values, surfaced in UI via
  small inline banners or row badges. Never thrown past the store.
- **Unexpected failures** (decode errors, invariant violations): logged
  via `os.Logger` subsystem `com.seaport`, category per module. Don't
  crash the app.
- **User-facing errors** localized via String Catalog. No raw error
  descriptions in UI.

---

## 13. Persistence

| Data | Where | Why |
|------|-------|-----|
| Settings | `UserDefaults` | Small, structured, observable via KVO |
| Tunnel logs (recent) | In-memory only | Ephemeral |
| Pinned ports + aliases | `UserDefaults` | Small |
| Activity log (Tier-3) | `~/Library/Application Support/SeaPort/activity.sqlite` | Queryable, bounded |
| Enrichment results | In memory with the live ports | Rebuilt as ports appear |

---

## 14. Localization

- User-facing strings live in the English `.xcstrings` catalog.
- Numeric fields (ports, PIDs, and URLs) use monospaced digits and
  explicit LTR formatting where the surrounding layout requires it.

---

## 15. Testing strategy

| Layer | Coverage |
|-------|----------|
| `LsofParser` | Heavy unit tests with fixtures. This is the riskiest code. |
| `PortScanner` | Scripted snapshots cover first-seen timestamps, completion, diff suppression, and cancellation. |
| Enrichment | Mock providers cover merging and request lifetime when ports appear and disappear. |
| `PortStore` | Verify filtering, sorting, search. |
| `CloudflaredProvider` | Integration test behind a compile flag; skipped in CI. |
| UI | Snapshot tests for `PortRow` states (idle, hover, inspected, tunneling) using `swift-snapshot-testing` if added. Optional. |

Fixtures live in `SeaPortTests/Fixtures/`. No network in tests.

---

## 16. File and target layout

The current repository structure is documented in `README.md`. The
SwiftPM manifest includes `Core`, `Services`, and `Stores` for the
portable logic target. XcodeGen adds the AppKit and SwiftUI app target
from `project.yml`. The app entry points are `SeaPort/App/SeaPortApp.swift`
and `SeaPort/App/AppDelegate.swift`.

## 17. Signing, entitlements, distribution

- `com.apple.security.app-sandbox` = **NO** (required to read other processes' sockets and send signals).
- Hardened runtime: **ON**.
- Entitlements needed:
  - `com.apple.security.cs.allow-jit` = NO
  - `com.apple.security.cs.allow-unsigned-executable-memory` = NO
  - `com.apple.security.cs.disable-library-validation` = NO
- `Info.plist`:
  - `LSUIElement` = YES (no dock icon, menu bar only)
  - `NSHumanReadableCopyright`
  - No usage descriptions needed (no mic/camera/contacts).
- Distribution: Developer ID signed + notarized DMG.
- `notarytool submit` flow documented in README.

---

## 18. Resolved decisions

1. **Bundle identifier.** `com.seaport.app`.
2. **Default global hotkey.** ⌃⌥⌘P, user-configurable via `KeyboardShortcuts` SPM.
3. **Update mechanism.** Homebrew Cask. Users run
   `brew upgrade --cask seaport`. No in-app updater, no appcast: the
   tap repo is the source of truth.
4. **Tier-1 feature scope.** All five in v1: framework detection,
   project name from cwd, LAN+QR, global hotkey, diff animations.
5. **Language.** The shipped app and website use English copy.

---

## 19. Build order (enforced)

1. Xcode project scaffold + targets + entitlements + Info.plist.
2. `PortInfo`, `Enrichment`, `LsofParser` + fixture tests. **Stop and
   run tests.**
3. `LsofPortSource`, `PortScanner` + scanner tests with mock source.
4. `PortStore` + store tests. Console-log snapshots, no UI yet.
5. `MenuBarController` + minimal `RootView` showing a plain list. Wire
   to `PortStore`. **First visible milestone.**
6. `PortRow` + hover actions (Open, Copy, Kill). `ProcessController`.
7. Tier-1 enrichment: `HTTPProbeProvider`, `CwdProvider`. Wire display.
8. `InspectPanel` expansion.
9. LAN + QR code UI.
10. Global hotkey.
11. `SettingsStore`, `SettingsWindow`, all tabs.
12. `TunnelProvider` protocol, `CloudflaredProvider`, `TunnelStore`,
    per-row tunnel UI.
13. English String Catalog pass and copy verification.
14. Homebrew Cask formula + tap docs.
15. Sign, notarize, DMG script, README polish.

Each step ends with: builds clean, tests pass (if test-bearing),
visible app still launches.
