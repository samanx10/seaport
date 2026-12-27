import AppKit
import SwiftUI
import Observation
import KeyboardShortcuts

/// Popover UI state that must survive the popover content being torn down on close.
@MainActor @Observable
final class PopoverState {
    var collapsedSections: Set<String> = []
    var collapsedSearchSections: Set<String> = []
}

/// Owns the status item and the popover. The popover's SwiftUI tree exists
/// only while it is shown, so a closed popover costs no view memory or renders.
@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {

    private static let popoverSize = NSSize(width: 460, height: 600)

    private let store: PortStore
    private let tunnelStore: TunnelStore
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let popoverState = PopoverState()

    init(store: PortStore, tunnelStore: TunnelStore) {
        self.store = store
        self.tunnelStore = tunnelStore
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        popover.behavior = .transient
        popover.delegate = self
        popover.contentSize = Self.popoverSize
        configureStatusItem()
        trackBadge()
        KeyboardShortcuts.onKeyUp(for: .togglePopover) { [weak self] in
            self?.togglePopover()
        }
    }

    func setAppearance(_ appearance: NSAppearance) {
        popover.appearance = appearance
    }

    // MARK: - Popover

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let button = statusItem.button else { return }
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(store: store)
                .environment(tunnelStore)
                .environment(store.settings)
                .environment(popoverState)
        )
        popover.contentSize = Self.popoverSize
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        // Popovers open unfocused; make the window key so search takes typing at once.
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverWillShow(_ notification: Notification) {
        store.setPopoverVisible(true)
    }

    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
        store.setPopoverVisible(false)
    }

    // MARK: - Status item

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        let icon = NSImage(systemSymbolName: "water.waves", accessibilityDescription: "Seaport")
        icon?.size = NSSize(width: 18, height: 18)
        icon?.isTemplate = true
        button.image = icon
        button.imagePosition = .imageLeading
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.action = #selector(handleClick(_:))
        button.target = self
    }

    @objc private func handleClick(_ sender: Any?) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        let preferences = NSMenuItem(
            title: String(localized: "menu.preferences"),
            action: #selector(AppDelegate.openSettings(_:)),
            keyEquivalent: ","
        )
        preferences.target = nil
        menu.addItem(preferences)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: String(localized: "menu.quitSeaPort"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))
        // Attach only for this click so the next left click still opens the popover.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    // MARK: - Badge

    /// Re-arms whenever the badge mode or visible count changes. A hidden badge
    /// observes only the mode, so scans cost the menu bar nothing.
    private func trackBadge() {
        withObservationTracking {
            let mode = store.settings.badgeMode
            let count = mode == .hidden ? 0 : store.filteredPorts.count
            updateBadge(count: count, mode: mode)
        } onChange: { [weak self] in
            Task { @MainActor in self?.trackBadge() }
        }
    }

    private func updateBadge(count: Int, mode: BadgeMode) {
        guard let button = statusItem.button else { return }
        let title: String
        switch mode {
        case .count:  title = count > 0 ? " \(count)" : ""
        case .dot:    title = count > 0 ? " •" : ""
        case .hidden: title = ""
        }
        if button.title != title { button.title = title }
    }
}
