import SwiftUI

struct Pill: View {
    let icon: String
    let title: LocalizedStringKey
    let accent: Color
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false

    var body: some View {
        let highlighted = isEnabled && isHovering
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(highlighted ? accent : Theme.secondaryText)
                .frame(width: 28, height: 28)
                .background(highlighted ? Theme.highlight : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(Text(title))
    }
}
