import Foundation

/// Screen positions where the HUD can appear.
enum HUDPosition: String, CaseIterable, Sendable {
    case topLeft
    case topCenter
    case topRight
    case center
    case bottomLeft
    case bottomRight

    var displayName: String {
        switch self {
        case .topLeft:     "Top Left"
        case .topCenter:   "Top Center"
        case .topRight:    "Top Right"
        case .center:      "Center"
        case .bottomLeft:  "Bottom Left"
        case .bottomRight: "Bottom Right"
        }
    }
}
