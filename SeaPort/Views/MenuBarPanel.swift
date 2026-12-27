import AppKit

/// Borderless panel that drops down from the status item like a native menu
/// bar extra: Liquid Glass on macOS 26, the menu material before that, no
/// arrow. Non-activating, so the user's frontmost app keeps focus while the
/// panel still takes typing for search.
final class MenuBarPanel: NSPanel {
    static let cornerRadius: CGFloat = 14

    /// Called for Esc.
    var onCancel: (() -> Void)?

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    /// Shows `content` on the system material, or removes it when nil so the
    /// view tree is released while the panel is hidden.
    func setContent(_ content: NSView?) {
        guard let content else {
            contentView = nil
            return
        }
        contentView = Self.materialView(wrapping: content)
        invalidateShadow()
    }

    private static func materialView(wrapping content: NSView) -> NSView {
        content.autoresizingMask = [.width, .height]
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.contentView = content
            return glass
        }
        #endif
        let material = NSVisualEffectView()
        material.material = .menu
        material.blendingMode = .behindWindow
        material.state = .active
        material.maskImage = roundedMask(radius: cornerRadius)
        material.addSubview(content)
        return material
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
