import Foundation

/// A keyboard shortcut combination (e.g., ⌘⇧H).
/// Pure value type — not SwiftData.
struct KeyCombo: Codable, Hashable, Sendable {
    let key: String
    let modifiers: Modifiers

    struct Modifiers: OptionSet, Codable, Hashable, Sendable {
        let rawValue: Int

        static let command  = Modifiers(rawValue: 1 << 0)
        static let shift    = Modifiers(rawValue: 1 << 1)
        static let option   = Modifiers(rawValue: 1 << 2)
        static let control  = Modifiers(rawValue: 1 << 3)
    }

    /// Initialize from an AX modifier bitmask and key character.
    /// AX convention: bit 0 = Shift, bit 1 = Option, bit 2 = Control.
    /// Bit 3 inverted: 0 means Command IS present.
    init(key: String, axModifiers: Int) {
        self.key = key
        var mods: Modifiers = []
        if axModifiers & (1 << 0) != 0 { mods.insert(.shift) }
        if axModifiers & (1 << 1) != 0 { mods.insert(.option) }
        if axModifiers & (1 << 2) != 0 { mods.insert(.control) }
        if axModifiers & (1 << 3) == 0 { mods.insert(.command) }
        self.modifiers = mods
    }

    init(key: String, modifiers: Modifiers) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Human-readable display string (e.g., "⌃⌥⇧⌘H").
    /// Order: Control, Option, Shift, Command, Key.
    var displayString: String {
        var parts: [String] = []
        if modifiers.contains(.control) { parts.append("\u{2303}") }
        if modifiers.contains(.option)  { parts.append("\u{2325}") }
        if modifiers.contains(.shift)   { parts.append("\u{21E7}") }
        if modifiers.contains(.command) { parts.append("\u{2318}") }
        parts.append(key.uppercased())
        return parts.joined()
    }
}
