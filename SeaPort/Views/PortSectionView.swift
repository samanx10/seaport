import SwiftUI

/// Collapsible section for a pinned group or an auto category.
struct PortSectionView<RowContent: View>: View {
    let title: Text
    let count: Int
    let isPinned: Bool
    let isCollapsed: Bool
    let toggleCollapse: () -> Void
    let ports: [PortInfo]
    let row: (PortInfo) -> RowContent

    var body: some View {
        header
        if !isCollapsed {
            ForEach(ports) { port in
                row(port)
                if port.id != ports.last?.id { RowSeparator() }
            }
        }
    }

    private var header: some View {
        Button(action: toggleCollapse) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .rotationEffect(.degrees(isCollapsed ? 0 : 90))

                if isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(Theme.accent)
                }

                title
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.inkDim)

                Text(verbatim: String(count))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                    .monospacedDigit()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.ink.opacity(0.05), in: Capsule())

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .background(Theme.bg0.opacity(0.55))
        }
        .buttonStyle(.plain)
        .accessibilityValue(isCollapsed ? Text("Collapsed") : Text("Expanded"))
        .hoverFeedback(radius: 0)
    }
}

extension ProcessCategory {
    var label: LocalizedStringKey {
        switch self {
        case .devServer: return "category.devServer"
        case .database:  return "category.database"
        case .runtime:   return "category.runtime"
        case .appHelper: return "category.appHelper"
        case .system:    return "category.system"
        case .unknown:   return "category.unknown"
        }
    }

    var symbol: String {
        switch self {
        case .devServer: return "globe"
        case .database:  return "externaldrive"
        case .runtime:   return "terminal"
        case .appHelper: return "app.badge"
        case .system:    return "gearshape.2"
        case .unknown:   return "network"
        }
    }
}

extension PortSection {
    /// Group names render verbatim; category titles are localized.
    var displayTitle: Text {
        switch self {
        case .group(let group, _):       return Text(verbatim: group.name)
        case .category(let category, _): return Text(category.label)
        }
    }
}
