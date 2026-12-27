import SwiftUI

struct SettingsView: View {
    @Bindable var settings: SettingsStore

    @State private var selection: Pane = .general
    @FocusState private var focusedPane: Pane?

    private let topInset: CGFloat = 20
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    enum Pane: String, Hashable, CaseIterable, Identifiable {
        case general
        case filters
        case about

        var id: String { rawValue }

        var label: LocalizedStringKey {
            switch self {
            case .general: return "settings.pane.general"
            case .filters: return "settings.pane.filters"
            case .about:   return "settings.pane.about"
            }
        }

        var icon: String {
            switch self {
            case .general: return "gearshape"
            case .filters: return "line.3.horizontal.decrease.circle"
            case .about:   return "info.circle"
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            SettingsDivider(vertical: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(selection.label)
                        .font(.system(size: 20, weight: .semibold))
                        .frame(minHeight: 32)
                        .accessibilityAddTraits(.isHeader)

                    paneContent
                }
                .frame(maxWidth: 580, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, topInset)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(selection)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .foregroundStyle(Theme.primaryText)
        .tint(Theme.accent)
        .frame(minWidth: 720, minHeight: 480)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                HarborMark(size: 28)
                Text("Seaport")
                    .font(.system(size: 14, weight: .semibold))
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 16)

            ForEach(Pane.allCases) { pane in
                sidebarButton(for: pane)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, topInset)
        .frame(width: 192)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            if reduceTransparency {
                Color(nsColor: .underPageBackgroundColor)
            } else {
                Rectangle().fill(.regularMaterial)
            }
        }
        .onMoveCommand { direction in
            guard let focusedPane, let index = Pane.allCases.firstIndex(of: focusedPane) else { return }
            let nextIndex: Int
            switch direction {
            case .up: nextIndex = index - 1
            case .down: nextIndex = index + 1
            default: return
            }
            guard Pane.allCases.indices.contains(nextIndex) else { return }
            let pane = Pane.allCases[nextIndex]
            selection = pane
            self.focusedPane = pane
        }
    }

    private func sidebarButton(for pane: Pane) -> some View {
        let isSelected = selection == pane
        let shape = RoundedRectangle(cornerRadius: 9)

        return Button {
            selection = pane
            if focusedPane != nil {
                focusedPane = pane
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: pane.icon)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 18)
                    .accessibilityHidden(true)
                Text(pane.label)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .foregroundStyle(isSelected ? Theme.accent : Theme.secondaryText)
            .contentShape(shape)
            .background(isSelected ? Theme.accent.opacity(0.14) : .clear, in: shape)
            .settingsHoverFeedback(radius: 7)
        }
        .buttonStyle(.plain)
        .focusable()
        .focused($focusedPane, equals: pane)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var paneContent: some View {
        switch selection {
        case .general: GeneralTab(settings: settings)
        case .filters: FiltersTab(settings: settings)
        case .about:   AboutTab()
        }
    }
}

struct SettingsSection<Content: View>: View {

    var title: LocalizedStringKey? = nil
    var subtitle: LocalizedStringKey? = nil
    var inset: CGFloat = 12
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8, content: content)
                .padding(inset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Theme.separator, lineWidth: 1)
                        .allowsHitTesting(false)
                }
        }
    }
}

struct SettingsDivider: View {

    var vertical = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(width: vertical ? 1 / displayScale : nil, height: vertical ? nil : 1 / displayScale)
            .accessibilityHidden(true)
    }
}

extension View {
    func settingsHoverFeedback(radius: CGFloat = 4, outset: CGFloat = 0) -> some View {
        modifier(SettingsHoverFeedback(radius: radius, outset: outset))
    }
}

private struct SettingsHoverFeedback: ViewModifier {
    let radius: CGFloat
    let outset: CGFloat

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .onHover { isHovered = $0 }
            .background {
                if isEnabled && isHovered {
                    RoundedRectangle(cornerRadius: radius)
                        .fill(Theme.highlight)
                        .padding(-outset)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}
