import SwiftData
import Foundation

@Model
final class ShortcutAction {
    var actionName: String
    var menuPath: String
    var shortcutKey: String
    var shortcutModifiers: Int
    var mouseClickCount: Int

    var app: TrackedApp?

    @Relationship(deleteRule: .cascade, inverse: \ActionEvent.action)
    var events: [ActionEvent] = []

    init(actionName: String, menuPath: String, shortcutKey: String, shortcutModifiers: Int) {
        self.actionName = actionName
        self.menuPath = menuPath
        self.shortcutKey = shortcutKey
        self.shortcutModifiers = shortcutModifiers
        self.mouseClickCount = 0
    }

    var keyCombo: KeyCombo {
        KeyCombo(key: shortcutKey, axModifiers: shortcutModifiers)
    }

    /// True when this action represents a web app shortcut (sentinel modifier = -1).
    var isWebAppShortcut: Bool { shortcutModifiers == -1 }

    /// Human-readable shortcut string. For web shortcuts, returns the raw shortcutKey
    /// (e.g., "C", "⌘Return"). For native shortcuts, returns the KeyCombo display string.
    var displayShortcut: String {
        isWebAppShortcut ? shortcutKey : keyCombo.displayString
    }
}
