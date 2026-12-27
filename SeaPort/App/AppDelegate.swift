import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {

    private var store: PortStore?
    private var tunnelStore: TunnelStore?
    private var menuBar: MenuBarController?
    private var settingsWindow: NSWindow?
    private var effectiveAppearanceObservation: NSKeyValueObservation?
    private var userPresence = UserPresence()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = SettingsStore()
        let processController = ProcessController()
        let store = PortStore(
            scanner: PortScanner(source: LibprocPortSource()),
            settings: settings,
            processController: processController,
            enrichmentCoordinator: EnrichmentCoordinator(providers: [
                HTTPProbeProvider(),
                CwdProvider(processController: processController),
            ])
        )
        let tunnelStore = TunnelStore(settings: settings)
        Task { await tunnelStore.refreshInstallState() }

        self.store = store
        self.tunnelStore = tunnelStore
        self.menuBar = MenuBarController(store: store, tunnelStore: tunnelStore)

        store.start()
        trackAppearance()
        observeEffectiveAppearance()
        observeUserPresence()
        trackTunnelPruning()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let tunnelStore, tunnelStore.hasPendingWork else { return .terminateNow }
        Task {
            await tunnelStore.stopAll()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        store?.stop()
    }

    // MARK: - Tunnels

    /// Stops tunnels whose port is no longer listening.
    private func trackTunnelPruning() {
        withObservationTracking {
            if let ports = store?.ports, let tunnelStore {
                tunnelStore.prune(livePorts: Set(ports.map(\.port)))
            }
        } onChange: { [weak self] in
            Task { @MainActor in self?.trackTunnelPruning() }
        }
    }

    // MARK: - User presence

    /// Nobody can see fresh rows while the display sleeps or another user is
    /// active, so scanning pauses until they're back.
    private struct UserPresence {
        var isDisplayAsleep = false
        var isSessionInactive = false
        var isAway: Bool { isDisplayAsleep || isSessionInactive }
    }

    private func observeUserPresence() {
        let center = NSWorkspace.shared.notificationCenter
        let updates: [(Notification.Name, (inout UserPresence) -> Void)] = [
            (NSWorkspace.screensDidSleepNotification, { $0.isDisplayAsleep = true }),
            (NSWorkspace.screensDidWakeNotification, { $0.isDisplayAsleep = false }),
            (NSWorkspace.sessionDidResignActiveNotification, { $0.isSessionInactive = true }),
            (NSWorkspace.sessionDidBecomeActiveNotification, { $0.isSessionInactive = false }),
        ]
        for (name, update) in updates {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    update(&self.userPresence)
                    self.store?.setUserAway(self.userPresence.isAway)
                }
            }
        }
    }

    // MARK: - Appearance

    private func trackAppearance() {
        withObservationTracking {
            if let appearance = store?.settings.appearance {
                NSApp.appearance = appearance.nsAppearance
            }
        } onChange: { [weak self] in
            Task { @MainActor in self?.trackAppearance() }
        }
    }

    private func observeEffectiveAppearance() {
        effectiveAppearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.initial]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                let appearance = NSApp.effectiveAppearance
                self?.menuBar?.setAppearance(appearance)
                self?.settingsWindow?.appearance = appearance
            }
        }
    }

    // MARK: - Settings window

    @objc func openSettings(_ sender: Any?) {
        guard let store else { return }
        let window = settingsWindow ?? makeSettingsWindow(settings: store.settings)
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeSettingsWindow(settings: SettingsStore) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings)))
        window.title = String(localized: "settings.window.title")
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 760, height: 520))
        window.contentMinSize = NSSize(width: 720, height: 480)
        window.center()
        window.appearance = NSApp.effectiveAppearance
        window.delegate = self
        return window
    }

    /// The Settings window is rarely open; free its view tree when closed.
    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === settingsWindow else { return }
        settingsWindow?.contentViewController = nil
        settingsWindow = nil
    }
}

private extension Appearance {
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light:  return NSAppearance(named: .aqua)
        case .dark:   return NSAppearance(named: .darkAqua)
        }
    }
}
