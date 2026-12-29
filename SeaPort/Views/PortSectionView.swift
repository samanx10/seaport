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
            }
        }
    }

    private var header: some View {
        Button(action: toggleCollapse) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .rotationEffect(.degrees(isCollapsed ? 0 : 90))

                if isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(Theme.secondaryText)
                }

                title
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)

                Text(verbatim: String(count))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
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
