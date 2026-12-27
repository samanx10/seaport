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

/// Owns the status item and the drop-down panel. The panel's SwiftUI tree
/// exists only while it is shown, so a closed panel costs no view memory or renders.
@MainActor
final class MenuBarController: NSObject {

    private static let panelSize = NSSize(width: 460, height: 600)
    private static let panelGap: CGFloat = 6
    private static let screenMargin: CGFloat = 8

    private let store: PortStore
    private let tunnelStore: TunnelStore
    private let statusItem: NSStatusItem
    private let panel = MenuBarPanel()
    private let popoverState = PopoverState()
    private var outsideClickMonitor: Any?
    private var resignKeyObserver: NSObjectProtocol?

    init(store: PortStore, tunnelStore: TunnelStore) {
        self.store = store
        self.tunnelStore = tunnelStore
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        panel.onCancel = { [weak self] in self?.closePanel() }
        configureStatusItem()
        trackBadge()
        KeyboardShortcuts.onKeyUp(for: .togglePopover) { [weak self] in
            self?.togglePopover()
        }
    }

    func setAppearance(_ appearance: NSAppearance) {
        panel.appearance = appearance
    }

    // MARK: - Panel

    private func togglePopover() {
        panel.isVisible ? closePanel() : showPanel()
    }

    private func showPanel() {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }
        let content = NSHostingView(
            rootView: PopoverView(store: store)
                .environment(tunnelStore)
                .environment(store.settings)
                .environment(popoverState)
        )
        content.frame = NSRect(origin: .zero, size: Self.panelSize)
        panel.setContent(content)

        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        panel.setFrame(Self.panelFrame(below: anchor, on: buttonWindow.screen), display: false)

        store.setPopoverVisible(true)
        button.highlight(true)
        panel.makeKeyAndOrderFront(nil)
        startDismissMonitors()
    }

    private func closePanel() {
        guard panel.isVisible else { return }
        stopDismissMonitors()
        panel.orderOut(nil)
        panel.setContent(nil)
        statusItem.button?.highlight(false)
        store.setPopoverVisible(false)
    }

    /// Left-aligned under the status item like a native menu, kept on screen.
    private static func panelFrame(below anchor: NSRect, on screen: NSScreen?) -> NSRect {
        var frame = NSRect(
            x: anchor.minX,
            y: anchor.minY - panelGap - panelSize.height,
            width: panelSize.width,
            height: panelSize.height
        )
        if let visible = screen?.visibleFrame {
            frame.origin.x = min(max(frame.minX, visible.minX + screenMargin), visible.maxX - screenMargin - frame.width)
        }
        return frame
    }

    /// Closes on a click in another app, or when another window of ours takes
    /// focus (e.g. Settings), unless it's a sheet presented by the panel.
    private func startDismissMonitors() {
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.closePanel() }
        }
        resignKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.panel.attachedSheet == nil, !self.panel.isKeyWindow else { return }
                self.closePanel()
            }
        }
    }

    private func stopDismissMonitors() {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        if let resignKeyObserver { NotificationCenter.default.removeObserver(resignKeyObserver) }
        outsideClickMonitor = nil
        resignKeyObserver = nil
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
        menu.addItem(menuItem(
            "menu.openSeaPort", symbol: "list.bullet.rectangle", action: #selector(openFromMenu),
            key: "p", modifiers: [.control, .option, .command], target: self
        ))
        menu.addItem(.separator())
        menu.addItem(menuItem(
            "menu.preferences", symbol: "gearshape", action: #selector(AppDelegate.openSettings(_:)), key: ","
        ))
        menu.addItem(.separator())
        menu.addItem(menuItem(
            "menu.quitSeaPort", symbol: "power", action: #selector(NSApplication.terminate(_:)), key: "q"
        ))
        // Attach only for this click so the next left click still opens the panel.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func menuItem(
        _ titleKey: String.LocalizationValue,
        symbol: String,
        action: Selector,
        key: String,
        modifiers: NSEvent.ModifierFlags = .command,
        target: AnyObject? = nil
    ) -> NSMenuItem {
        let item = NSMenuItem(title: String(localized: titleKey), action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.target = target
        return item
    }

    @objc private func openFromMenu() {
        showPanel()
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
