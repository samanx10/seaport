import SwiftUI

/// Transient one-line notice pinned to the top of the popover.
struct BannerView: View {
    let store: PortStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let banner = store.banner {
                content(banner)
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: store.banner)
    }

    private func content(_ banner: Banner) -> some View {
        let style = Style(banner.kind)
        return HStack(spacing: 8) {
            Image(systemName: style.icon)
                .foregroundStyle(style.tint)
            Text(banner.message)
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Opaque base keeps the text legible over the popover gradient.
        .background(ZStack { Theme.bg2; style.tint.opacity(0.22) })
        .overlay(alignment: .bottom) {
            Rectangle().fill(style.tint.opacity(0.55)).frame(height: 1)
        }
    }

    private struct Style {
        let icon: String
        let tint: Color

        init(_ kind: BannerKind) {
            switch kind {
            case .success: (icon, tint) = ("checkmark.circle.fill", Theme.cyan)
            case .info:    (icon, tint) = ("info.circle.fill", Theme.accent)
            case .error:   (icon, tint) = ("exclamationmark.triangle.fill", Theme.danger)
            }
        }
    }
}
