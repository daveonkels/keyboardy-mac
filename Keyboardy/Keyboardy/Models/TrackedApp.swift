import SwiftData
import Foundation

@Model
final class TrackedApp {
    @Attribute(.unique) var bundleIdentifier: String
    var displayName: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \ShortcutAction.app)
    var shortcuts: [ShortcutAction] = []

    @Relationship(deleteRule: .cascade, inverse: \ActionEvent.app)
    var events: [ActionEvent] = []

    init(bundleIdentifier: String, displayName: String) {
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.createdAt = Date()
    }
}
