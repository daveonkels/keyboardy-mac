import SwiftData
import Foundation

@Model
final class ActionEvent {
    var timestamp: Date
    var eventTypeRaw: String

    var action: ShortcutAction?
    var app: TrackedApp?

    init(eventType: String = "mouse") {
        self.timestamp = Date()
        self.eventTypeRaw = eventType
    }
}
