import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Toggles the popover from anywhere. Default ⌃⌥⌘P: apps almost never bind all three modifiers; changeable in Settings.
    static let togglePopover = Self(
        "togglePopover",
        default: .init(.p, modifiers: [.control, .option, .command])
    )
}
