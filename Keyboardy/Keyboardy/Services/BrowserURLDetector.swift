import AppKit
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "BrowserURL")

/// Detects the active URL from the frontmost browser tab.
///
/// Strategy per browser type:
/// - Safari: AppleScript (`URL of current tab of front window`)
/// - Chromium (Chrome, Arc, Edge, etc.): AppleScript (`URL of active tab of front window`)
/// - Firefox/Zen: AXUIElement fallback (read address bar text via Accessibility)
final class BrowserURLDetector {
    /// Chromium-based browsers and their AppleScript application names
    private static let chromiumBrowsers: [String: String] = [
        "com.google.Chrome": "Google Chrome",
        "com.google.Chrome.canary": "Google Chrome Canary",
        "com.brave.Browser": "Brave Browser",
        "com.microsoft.edgemac": "Microsoft Edge",
        "com.vivaldi.Vivaldi": "Vivaldi",
        "company.thebrowser.Browser": "Arc",
        "com.operasoftware.Opera": "Opera",
    ]

    /// Firefox-based browsers (no AppleScript support, use AX fallback)
    private static let firefoxBased: Set<String> = [
        "org.mozilla.firefox",
        "org.mozilla.firefoxdeveloperedition",
        "app.zen-browser.zen",
    ]

    private static let safariBundleID = "com.apple.Safari"
    private static let safariTechPreviewBundleID = "com.apple.SafariTechnologyPreview"

    /// All recognized browser bundle IDs
    static var browserBundleIDs: Set<String> {
        var ids = Set(chromiumBrowsers.keys)
        ids.insert(safariBundleID)
        ids.insert(safariTechPreviewBundleID)
        ids.formUnion(firefoxBased)
        return ids
    }

    static func isBrowser(bundleID: String) -> Bool {
        browserBundleIDs.contains(bundleID)
    }

    /// Get the active tab URL from the frontmost browser.
    func getActiveURL(for app: NSRunningApplication) -> String? {
        guard let bundleID = app.bundleIdentifier else { return nil }

        // Safari
        if bundleID == Self.safariBundleID || bundleID == Self.safariTechPreviewBundleID {
            return getAppleScriptURL(script: """
                tell application "\(app.localizedName ?? "Safari")"
                    if (count of windows) > 0 then
                        return URL of current tab of front window
                    end if
                end tell
                """)
        }

        // Chromium-based: AppleScript is reliable and doesn't require address bar focus
        if let chromiumName = Self.chromiumBrowsers[bundleID] {
            return getAppleScriptURL(script: """
                tell application "\(chromiumName)"
                    if (count of windows) > 0 then
                        return URL of active tab of front window
                    end if
                end tell
                """)
        }

        // Firefox/Zen: no AppleScript support, read address bar via AX
        if Self.firefoxBased.contains(bundleID) {
            return getURLViaAccessibility(app: app)
        }

        return nil
    }

    // MARK: - AppleScript

    private func getAppleScriptURL(script source: String) -> String? {
        let script = NSAppleScript(source: source)
        var error: NSDictionary?
        let result = script?.executeAndReturnError(&error)

        if let error = error {
            let code = error["NSAppleScriptErrorNumber"] as? Int ?? 0
            if code == -1743 {
                print("[BrowserURL] Automation permission denied. Grant access in System Settings > Privacy & Security > Automation.")
            } else {
                print("[BrowserURL] AppleScript error (\(code)): \(error["NSAppleScriptErrorBriefMessage"] ?? error)")
            }
            return nil
        }

        guard let url = result?.stringValue, !url.isEmpty else {
            return nil
        }
        return url
    }

    // MARK: - AXUIElement fallback (Firefox/Zen)

    private func getURLViaAccessibility(app: NSRunningApplication) -> String? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        var windowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success else {
            print("[BrowserURL] Could not get focused window for \(app.localizedName ?? "?")")
            return nil
        }
        let window = windowRef as! AXUIElement

        return findURLInElement(window, depth: 0)
    }

    /// Recursively search for a text field that looks like a URL bar.
    /// Skips AXWebArea nodes to avoid scanning page content.
    private func findURLInElement(_ element: AXUIElement, depth: Int) -> String? {
        guard depth < 12 else { return nil }

        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        let role = roleRef as? String

        // Skip web page content entirely
        if role == "AXWebArea" { return nil }

        // Check text fields and combo boxes for URL-like values
        if role == kAXTextFieldRole as String || role == "AXComboBox" {
            var valueRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
               let value = valueRef as? String, !value.isEmpty {
                if let url = normalizeURLValue(value) {
                    return url
                }
            }
        }

        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement] else {
            return nil
        }

        for child in children {
            if let url = findURLInElement(child, depth: depth + 1) {
                return url
            }
        }

        return nil
    }

    /// Normalize a text value into a URL if it looks like one.
    private func normalizeURLValue(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return trimmed
        }

        // Looks like a bare domain (contains a dot, no spaces)
        if trimmed.contains(".") && !trimmed.contains(" ") {
            return "https://\(trimmed)"
        }

        return nil
    }
}
