import Foundation

/// Decides when to show the HUD based on usage patterns.
/// Shows after more than N mouse clicks, with per-action cooldown.
/// All thresholds are read from AppSettings (UserDefaults-backed).
@MainActor
final class ThresholdEngine {
    private var lastShownAt: [String: Date] = [:]

    /// Returns true if the HUD should be shown for this action.
    func evaluate(action: ShortcutAction) -> Bool {
        guard AppSettings.spamFilterEnabled else { return true }
        guard action.mouseClickCount > AppSettings.clickThreshold else { return false }

        let key = "\(action.app?.bundleIdentifier ?? "")::\(action.menuPath)"
        if let lastShown = lastShownAt[key],
           Date().timeIntervalSince(lastShown) < AppSettings.cooldownInterval {
            return false
        }

        lastShownAt[key] = Date()
        return true
    }
}
