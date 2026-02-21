@preconcurrency import AppKit
import ApplicationServices
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "Accessibility")

/// Information about a clicked web element, extracted via Accessibility API.
struct WebElementInfo: Sendable {
    let label: String       // Best AX label found
    let role: String        // AX role (e.g., "AXButton")
    let appBundleID: String
    let appName: String
}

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

    // MARK: - Web Element Identification

    /// Interactive AX roles that indicate a clickable web element.
    private static let interactiveRoles: Set<String> = [
        "AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
        "AXCheckBox", "AXRadioButton", "AXTab",
    ]

    /// Identify an interactive web element under the given screen position.
    /// Returns nil if the element is not interactive or has no useful label.
    func identifyWebElement(at point: CGPoint, appBundleID: String, appName: String) -> WebElementInfo? {
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(
            AXUIElementCreateSystemWide(),
            Float(point.x),
            Float(point.y),
            &element
        )

        guard result == .success, let element else { return nil }

        // Check if the element itself is interactive
        if let role = axRole(of: element), Self.interactiveRoles.contains(role) {
            if let label = extractLabel(from: element), !label.isEmpty {
                return WebElementInfo(label: label, role: role, appBundleID: appBundleID, appName: appName)
            }
        }

        // Walk up max 3 parents looking for an interactive ancestor (e.g., clicking text inside a button)
        var current = element
        for _ in 0..<3 {
            var parentRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parentRef) == .success else {
                break
            }
            let parent = parentRef as! AXUIElement

            if let role = axRole(of: parent), Self.interactiveRoles.contains(role) {
                if let label = extractLabel(from: parent), !label.isEmpty {
                    return WebElementInfo(label: label, role: role, appBundleID: appBundleID, appName: appName)
                }
            }
            current = parent
        }

        return nil
    }

    /// Extract the best available label from an AX element.
    /// Priority: description (aria-label) > title > value > first static text child.
    private func extractLabel(from element: AXUIElement) -> String? {
        // 1. kAXDescriptionAttribute — maps to aria-label, most reliable for web
        var descRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXDescriptionAttribute as CFString, &descRef) == .success,
           let desc = descRef as? String, !desc.isEmpty {
            return desc
        }

        // 2. kAXTitleAttribute
        var titleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &titleRef) == .success,
           let title = titleRef as? String, !title.isEmpty {
            return title
        }

        // 3. kAXValueAttribute (for text-like roles)
        var valueRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
           let value = valueRef as? String, !value.isEmpty {
            return value
        }

        // 4. First AXStaticText child's value (button text content)
        var childrenRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef) == .success,
           let children = childrenRef as? [AXUIElement] {
            for child in children {
                if axRole(of: child) == "AXStaticText" {
                    var childValueRef: CFTypeRef?
                    if AXUIElementCopyAttributeValue(child, kAXValueAttribute as CFString, &childValueRef) == .success,
                       let childValue = childValueRef as? String, !childValue.isEmpty {
                        return childValue
                    }
                }
            }
        }

        return nil
    }

    /// Helper to read the AX role of an element.
    private func axRole(of element: AXUIElement) -> String? {
        var roleRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success else {
            return nil
        }
        return roleRef as? String
    }

    // MARK: - Private (Menu Items)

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
