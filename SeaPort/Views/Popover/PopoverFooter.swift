import SwiftUI

struct PopoverFooter: View {
    let store: PortStore

    var body: some View {
        HStack(spacing: 2) {
            ScanCadenceLabel(store: store)
            Spacer()

            Button {
                Task { await store.refreshNow() }
            } label: {
                FooterIcon(symbol: "arrow.clockwise", verticalOffset: -0.5)
            }
            .buttonStyle(.plain)
            .hoverFeedback()
            .keyboardShortcut("r", modifiers: .command)
            .help("popover.refreshNow")
            .accessibilityLabel(Text("Refresh now"))

            PinPresetMenu(settings: store.settings)
            ViewModeToggle(settings: store.settings)

            Button {
                NSApp.sendAction(#selector(AppDelegate.openSettings(_:)), to: nil, from: nil)
            } label: {
                FooterIcon(symbol: "gearshape")
            }
            .buttonStyle(.plain)
            .hoverFeedback()
            .keyboardShortcut(",", modifiers: .command)
            .help("menu.preferences")
            .accessibilityLabel(Text("menu.preferences"))

            Button {
                NSApp.terminate(nil)
            } label: {
                FooterIcon(symbol: "power")
            }
            .buttonStyle(.plain)
            .hoverFeedback()
            .keyboardShortcut("q", modifiers: .command)
            .help("menu.quitSeaPort")
            .accessibilityLabel(Text("menu.quitSeaPort"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

private struct ScanCadenceLabel: View {
    let store: PortStore

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: store.scanFailed ? "exclamationmark.triangle" : "clock")
                .foregroundStyle(store.scanFailed ? Theme.warning : Theme.secondaryText)
                .accessibilityHidden(true)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var text: String {
        if store.scanFailed { return String(localized: "Scan failed. Press ⌘R to retry.") }
        switch store.settings.refreshInterval {
        case .s1:     return String(localized: "popover.footer.scanning1s")
        case .s3:     return String(localized: "popover.footer.scanning3s")
        case .s10:    return String(localized: "popover.footer.scanning10s")
        case .manual: return String(localized: "popover.footer.scanningManual")
        }
    }
}

private struct FooterIcon: View {
    let symbol: String
    var size: CGFloat = 12
    var isSelected = false
    var verticalOffset: CGFloat = 0

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size))
            .foregroundStyle(isSelected ? Theme.primaryText : Theme.secondaryText)
            .offset(y: verticalOffset)
            .frame(width: 30, height: 28)
            .contentShape(Rectangle())
    }
}

/// Toggles preset groups without opening Settings. Custom groups stay in Settings.
private struct PinPresetMenu: View {
    let settings: SettingsStore

    var body: some View {
        Menu {
            Section("popover.pinMenu.section") {
                ForEach(PresetGroups.all) { preset in
                    Button {
                        settings.togglePinnedPreset(preset)
                    } label: {
                        if settings.hasPinnedPreset(preset.id) {
                            Label(preset.name, systemImage: "checkmark")
                        } else {
                            Text(preset.name)
                        }
                    }
                }
            }
        } label: {
            FooterIcon(symbol: "pin", size: 10)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .hoverFeedback()
        .help("popover.pinMenu.help")
        .accessibilityLabel(Text("popover.pinMenu.help"))
    }
}

private struct ViewModeToggle: View {
    let settings: SettingsStore

    var body: some View {
        HStack(spacing: 0) {
            segment(.sections, icon: "list.bullet.below.rectangle", size: 10, title: "popover.viewMode.sections")
            segment(.list, icon: "list.bullet", size: 11, title: "popover.viewMode.list")
        }
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 5))
    }

    private func segment(_ mode: PopoverViewMode, icon: String, size: CGFloat, title: LocalizedStringKey) -> some View {
        let isActive = settings.viewMode == mode
        return Button {
            settings.viewMode = mode
        } label: {
            FooterIcon(symbol: icon, size: size, isSelected: isActive)
                .background {
                    if isActive {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Theme.highlight)
                            .padding(2)
                    }
                }
        }
        .buttonStyle(.plain)
        .hoverFeedback(radius: 3, outset: -2)
        .help(title)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
