import AppKit
import SwiftUI

/// System colors only, so the UI matches native menus in light, dark, and
/// Increase Contrast, and follows the user's accent color.
enum Theme {
    static let primaryText = Color(nsColor: .labelColor)
    static let secondaryText = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return NSColor(white: dark ? 0.76 : 0.35, alpha: 1)
    })
    static let separator = Color(nsColor: .separatorColor)

    /// Resting background for chips, fields, and grouped content.
    static let fill = Color(nsColor: .quaternarySystemFill)
    /// Hover and selection highlight, like a menu item under the pointer.
    static let highlight = Color(nsColor: .tertiarySystemFill)

    static let accent = Color.accentColor
    static let positive = Color(nsColor: .systemGreen)
    static let warning = Color(nsColor: .systemOrange)
    static let danger = Color(nsColor: .systemRed)
}

struct HarborMark: View {
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: "water.waves")
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(Theme.secondaryText)
            .frame(width: size, height: size)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
