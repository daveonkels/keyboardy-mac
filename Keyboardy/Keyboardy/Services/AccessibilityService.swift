@preconcurrency import AppKit
import ApplicationServices
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "Accessibility")

/// Information about a clicked menu item, extracted via Accessibility API.
struct MenuItemInfo: Sendable {
    let actionName: String
    let menuPath: String
    let shortcutKey: String?
    let shortcutModifiers: Int
    let appBundleID: String
    let appName: String

    var keyCombo: KeyCombo? {
        guard let key = shortcutKey, !key.isEmpty else { return nil }
        return KeyCombo(key: key, axModifiers: shortcutModifiers)
    }
}

/// Wraps Accessibility API calls for menu item identification.
/// All methods are nonisolated and thread-safe (AX C APIs are thread-safe).
final class AccessibilityService: @unchecked Sendable {
    let menuBarScanner = MenuBarScanner()

    /// Identify the menu item under the given screen position.
    /// Returns nil if the element is not a menu item or has no title.
    /// Must be called synchronously during mouseDown — the menu is only visible during the event.
    func identifyMenuItem(at point: CGPoint, appBundleID: String, appName: String) -> MenuItemInfo? {
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(
            AXUIElementCreateSystemWide(),
            Float(point.x),
            Float(point.y),
            &element
        )

        guard result == .success, let element else { return nil }
        guard let menuItem = findMenuItem(from: element) else { return nil }

        return extractMenuItemInfo(from: menuItem, appBundleID: appBundleID, appName: appName)
    }

    // MARK: - Private

    private func findMenuItem(from element: AXUIElement) -> AXUIElement? {
        var current: AXUIElement? = element

        for _ in 0..<5 {
            guard let el = current else { break }

            var roleRef: CFTypeRef?
            let roleResult = AXUIElementCopyAttributeValue(el, kAXRoleAttribute as CFString, &roleRef)

            if roleResult == .success, let role = roleRef as? String,
               role == kAXMenuItemRole as String {
                return el
            }

            var parentRef: CFTypeRef?
            let parentResult = AXUIElementCopyAttributeValue(el, kAXParentAttribute as CFString, &parentRef)
            if parentResult == .success {
                current = (parentRef as! AXUIElement)
            } else {
                break
            }
        }
        return nil
    }

    private func extractMenuItemInfo(from menuItem: AXUIElement, appBundleID: String, appName: String) -> MenuItemInfo? {
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(menuItem, kAXTitleAttribute as CFString, &titleRef)
        let title = (titleRef as? String) ?? ""

        if title.isEmpty || title == "separator" { return nil }

        var cmdCharRef: CFTypeRef?
        let cmdCharResult = AXUIElementCopyAttributeValue(
            menuItem, "AXMenuItemCmdChar" as CFString, &cmdCharRef
        )
        let shortcutKey = (cmdCharResult == .success) ? (cmdCharRef as? String) : nil

        var cmdModRef: CFTypeRef?
        let cmdModResult = AXUIElementCopyAttributeValue(
            menuItem, "AXMenuItemCmdModifiers" as CFString, &cmdModRef
        )
        let modifiers = (cmdModResult == .success) ? (cmdModRef as? Int ?? 0) : 0

        let menuPath = getMenuPath(for: menuItem)

        return MenuItemInfo(
            actionName: title,
            menuPath: menuPath,
            shortcutKey: shortcutKey,
            shortcutModifiers: modifiers,
            appBundleID: appBundleID,
            appName: appName
        )
    }

    private func getMenuPath(for menuItem: AXUIElement) -> String {
        var path: [String] = []

        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(menuItem, kAXTitleAttribute as CFString, &titleRef)
        if let title = titleRef as? String, !title.isEmpty {
            path.append(title)
        }

        var current: AXUIElement = menuItem
        for _ in 0..<10 {
            var parentRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parentRef) == .success else {
                break
            }
            let parent = parentRef as! AXUIElement

            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(parent, kAXRoleAttribute as CFString, &roleRef)
            let role = roleRef as? String

            if role == kAXMenuBarRole as String { break }

            if role == kAXMenuRole as String {
                var menuParentRef: CFTypeRef?
                guard AXUIElementCopyAttributeValue(parent, kAXParentAttribute as CFString, &menuParentRef) == .success else {
                    break
                }
                let menuParent = menuParentRef as! AXUIElement

                var mpTitleRef: CFTypeRef?
                AXUIElementCopyAttributeValue(menuParent, kAXTitleAttribute as CFString, &mpTitleRef)
                if let mpTitle = mpTitleRef as? String, !mpTitle.isEmpty {
                    path.append(mpTitle)
                }

                current = menuParent
            } else {
                current = parent
            }
        }

        return path.reversed().joined(separator: " > ")
    }
}
