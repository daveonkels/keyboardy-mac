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
}
