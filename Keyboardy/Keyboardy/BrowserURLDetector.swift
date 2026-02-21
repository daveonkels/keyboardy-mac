import AppKit
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "BrowserURL")

/// Detects the active URL from the frontmost browser tab.
/// Uses AppleScript for Safari and Chromium-based browsers,
/// falls back to AXUIElement for unsupported browsers.
final class BrowserURLDetector {
    /// Known browser bundle IDs and their AppleScript application names
    private static let chromiumBrowsers: [String: String] = [
        "com.google.Chrome": "Google Chrome",
        "com.google.Chrome.canary": "Google Chrome Canary",
        "com.brave.Browser": "Brave Browser",
        "com.microsoft.edgemac": "Microsoft Edge",
        "com.vivaldi.Vivaldi": "Vivaldi",
        "company.thebrowser.Browser": "Arc",
        "com.operasoftware.Opera": "Opera",
    ]

    private static let safariBundleID = "com.apple.Safari"
    private static let safariTechPreviewBundleID = "com.apple.SafariTechnologyPreview"

    /// All recognized browser bundle IDs
    static var browserBundleIDs: Set<String> {
        var ids = Set(chromiumBrowsers.keys)
        ids.insert(safariBundleID)
        ids.insert(safariTechPreviewBundleID)
        // Firefox doesn't have good AppleScript support; we'll use AX fallback
        ids.insert("org.mozilla.firefox")
        ids.insert("org.mozilla.firefoxdeveloperedition")
        return ids
    }

    /// Check if the given app is a recognized browser
    static func isBrowser(bundleID: String) -> Bool {
        browserBundleIDs.contains(bundleID)
    }

    /// Get the active tab URL from the frontmost browser.
    /// Returns nil if the app is not a browser or URL cannot be determined.
    func getActiveURL(for app: NSRunningApplication) -> String? {
        guard let bundleID = app.bundleIdentifier else { return nil }

        if bundleID == Self.safariBundleID || bundleID == Self.safariTechPreviewBundleID {
            return getSafariURL(appName: app.localizedName ?? "Safari")
        } else if let chromiumName = Self.chromiumBrowsers[bundleID] {
            return getChromiumURL(appName: chromiumName)
        } else if bundleID.contains("firefox") {
            return getFirefoxURL(app: app)
        }

        return nil
    }

    // MARK: - Safari (AppleScript)

    private func getSafariURL(appName: String) -> String? {
        let script = """
        tell application "\(appName)"
            if (count of windows) > 0 then
                return URL of current tab of front window
            end if
        end tell
        """
        return runAppleScript(script)
    }

    // MARK: - Chromium-based browsers (AppleScript)

    /// All Chromium-based browsers support the same AppleScript interface
    private func getChromiumURL(appName: String) -> String? {
        let script = """
        tell application "\(appName)"
            if (count of windows) > 0 then
                return URL of active tab of front window
            end if
        end tell
        """
        return runAppleScript(script)
    }

    // MARK: - Firefox (AXUIElement fallback)

    /// Firefox doesn't support AppleScript well.
    /// Fallback: read the address bar text via AXUIElement.
    private func getFirefoxURL(app: NSRunningApplication) -> String? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        // Get the focused window
        var windowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success else {
            return nil
        }
        let window = windowRef as! AXUIElement

        // Find the URL bar — look for a text field with role AXTextField that contains a URL-like string
        // Firefox's address bar is typically one of the first text fields in the window
        return findURLInElement(window, depth: 0)
    }

    /// Recursively search for a text field that looks like a URL bar (max depth to avoid perf issues)
    private func findURLInElement(_ element: AXUIElement, depth: Int) -> String? {
        guard depth < 6 else { return nil }

        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        let role = roleRef as? String

        // Check if this is a text field with a URL-like value
        if role == kAXTextFieldRole as String || role == "AXComboBox" {
            var valueRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
               let value = valueRef as? String,
               (value.hasPrefix("http") || value.hasPrefix("www.") || value.contains(".com") || value.contains(".org")) {
                // Normalize — add https:// if missing
                if value.hasPrefix("http") {
                    return value
                } else {
                    return "https://\(value)"
                }
            }
        }

        // Recurse into children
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

    // MARK: - AppleScript Execution

    private func runAppleScript(_ source: String) -> String? {
        let script = NSAppleScript(source: source)
        var error: NSDictionary?
        let result = script?.executeAndReturnError(&error)

        if let error = error {
            logger.debug("AppleScript error: \(error)")
            return nil
        }

        return result?.stringValue
    }
}
