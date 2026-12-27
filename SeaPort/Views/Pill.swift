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
                .foregroundStyle(highlighted ? accent : Theme.inkDim)
                .frame(width: 28, height: 28)
                .background(highlighted ? accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(Text(title))
    }
}
