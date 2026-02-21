import Foundation

/// Centralized read-only accessors for UserDefaults-backed settings.
/// SwiftUI views bind directly via @AppStorage using the same keys.
enum AppSettings {
    enum Key {
        static let hudPosition = "hudPosition"
        static let hudScale = "hudScale"
        static let hudOpacity = "hudOpacity"
        static let hudDuration = "hudDuration"
        static let spamFilterEnabled = "spamFilterEnabled"
        static let clickThreshold = "clickThreshold"
        static let cooldownInterval = "cooldownInterval"
    }

    enum Default {
        static let hudPosition = HUDPosition.topRight.rawValue
        static let hudScale = 1.0
        static let hudOpacity = 1.0
        static let hudDuration = 3.0
        static let spamFilterEnabled = true
        static let clickThreshold = 3
        static let cooldownInterval = 60.0
    }

    /// Call once at launch to register defaults and avoid the "zero means unset" problem.
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.hudPosition: Default.hudPosition,
            Key.hudScale: Default.hudScale,
            Key.hudOpacity: Default.hudOpacity,
            Key.hudDuration: Default.hudDuration,
            Key.spamFilterEnabled: Default.spamFilterEnabled,
            Key.clickThreshold: Default.clickThreshold,
            Key.cooldownInterval: Default.cooldownInterval,
        ])
    }

    // MARK: - Typed Accessors

    static var hudPosition: HUDPosition {
        let raw = UserDefaults.standard.string(forKey: Key.hudPosition) ?? Default.hudPosition
        return HUDPosition(rawValue: raw) ?? .topRight
    }

    static var hudScale: Double {
        UserDefaults.standard.double(forKey: Key.hudScale)
    }

    static var hudOpacity: Double {
        UserDefaults.standard.double(forKey: Key.hudOpacity)
    }

    static var hudDuration: Double {
        UserDefaults.standard.double(forKey: Key.hudDuration)
    }

    static var spamFilterEnabled: Bool {
        UserDefaults.standard.bool(forKey: Key.spamFilterEnabled)
    }

    static var clickThreshold: Int {
        UserDefaults.standard.integer(forKey: Key.clickThreshold)
    }

    static var cooldownInterval: Double {
        UserDefaults.standard.double(forKey: Key.cooldownInterval)
    }
}
