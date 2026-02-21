import Foundation

/// Decides when to show the HUD based on usage patterns.
/// Phase 1: show after more than 3 mouse clicks, with 60-second per-action cooldown.
@MainActor
final class ThresholdEngine {
    private var lastShownAt: [String: Date] = [:]
    private let cooldownInterval: TimeInterval = 60
    private let clickThreshold: Int = 3

    /// Returns true if the HUD should be shown for this action.
    func evaluate(action: ShortcutAction) -> Bool {
        guard action.mouseClickCount > clickThreshold else { return false }

        let key = "\(action.app?.bundleIdentifier ?? "")::\(action.menuPath)"
        if let lastShown = lastShownAt[key],
           Date().timeIntervalSince(lastShown) < cooldownInterval {
            return false
        }

        lastShownAt[key] = Date()
        return true
    }
}
