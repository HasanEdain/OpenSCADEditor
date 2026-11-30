import AppKit

/// A menu item's key as the menus show it: its modifiers in Apple's order
/// (⌃⌥⇧⌘), then the key, `⌥⌘I`, `⌥⎋`, `⌃⌘←`.
nonisolated enum KeyEquivalentText {

    /// The key and modifiers as text; `nil` when there is no key.
    static func text(key: String, modifiers: NSEvent.ModifierFlags) -> String? {
        guard let glyph = glyph(for: key) else { return nil }
        let shown = order.filter { modifiers.contains($0.flag) }.map(\.symbol).joined()
        return shown + glyph
    }

    private static let order: [(flag: NSEvent.ModifierFlags, symbol: String)] = [
        (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
    ]

    /// One character's glyph: a key that isn't a character by its symbol,
    /// a letter in capitals as menus show it.
    private static func glyph(for key: String) -> String? {
        guard key.unicodeScalars.count == 1, let scalar = key.unicodeScalars.first else { return nil }
        switch Int(scalar.value) {
        case 0x1B: return "⎋"
        case 0x09: return "⇥"
        case 0x0D: return "↩"
        case 0x20: return "Space"
        case 0x7F: return "⌫"
        case NSLeftArrowFunctionKey: return "←"
        case NSRightArrowFunctionKey: return "→"
        case NSUpArrowFunctionKey: return "↑"
        case NSDownArrowFunctionKey: return "↓"
        case NSF5FunctionKey: return "F5"
        case NSF6FunctionKey: return "F6"
        default: return key.uppercased()
        }
    }
}
