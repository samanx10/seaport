import AppKit
import SwiftUI

/// Adaptive harbor colors shared by the popover and Settings.
enum Theme {
    private static func color(light: UInt32, dark: UInt32) -> Color {
        let lightColor = rgb(light)
        let darkColor = rgb(dark)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor
        })
    }

    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    static let bg0 = color(light: 0xF6F7FA, dark: 0x101720)
    static let bg1 = color(light: 0xEFF3F7, dark: 0x151E29)
    static let bg2 = color(light: 0xE6ECF2, dark: 0x1B2634)
    static let surfaceHi = color(light: 0xFFFFFF, dark: 0x202C39)

    static let ink = Color(nsColor: .labelColor)
    static let inkDim = color(light: 0x465869, dark: 0xAEBCCC)
    static let inkFaint = color(light: 0x526476, dark: 0xA2B4C5)
    static let line = ink.opacity(0.08)
    static let lineStrong = ink.opacity(0.14)

    static let accent = color(light: 0x006786, dark: 0x80C9E9)
    static let cyan = color(light: 0x007690, dark: 0x7DD6F1)
    static let warning = Color(nsColor: .systemOrange)
    static let danger = Color(nsColor: .systemRed)

    static let popoverGradient = LinearGradient(
        colors: [bg1, bg0], startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

extension View {
    /// Glass is reserved for the control layer. Older macOS uses native material.
    func seaGlass(cornerRadius: CGFloat = 12) -> some View {
        modifier(SeaGlass(cornerRadius: cornerRadius))
    }
}

private struct SeaGlass: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content.background(Theme.surfaceHi, in: shape)
                .overlay(shape.strokeBorder(Theme.lineStrong, lineWidth: 1))
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(.regularMaterial, in: shape)
                    .overlay(shape.strokeBorder(Theme.lineStrong, lineWidth: 1))
            }
            #else
            content.background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(Theme.lineStrong, lineWidth: 1))
            #endif
        }
    }
}

struct HarborMark: View {
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: "water.waves")
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(Theme.accent)
            .frame(width: size, height: size)
            .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}
