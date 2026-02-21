import AppKit
import ApplicationServices
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "MenuBarScanner")

/// Scans an application's menu bar to discover all keyboard shortcuts.
/// Reads the menu hierarchy via AXUIElement and extracts every menu item
/// that has an associated keyboard shortcut.
final class MenuBarScanner: @unchecked Sendable {
    private var cache: [String: [DiscoveredShortcut]] = [:]

    struct DiscoveredShortcut: Sendable {
        let menuPath: String
        let actionName: String
        let keyCombo: KeyCombo
    }

    func scanMenuBar(for app: NSRunningApplication) {
        guard let bundleID = app.bundleIdentifier else { return }
        if cache[bundleID] != nil { return }

        let appName = app.localizedName ?? bundleID
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)

        var menuBarRef: CFTypeRef?
        let menuBarResult = AXUIElementCopyAttributeValue(appElement, kAXMenuBarAttribute as CFString, &menuBarRef)

        guard menuBarResult == .success, let menuBar = menuBarRef else {
            logger.debug("No menu bar found for \(appName)")
            return
        }

        let menuBarElement = menuBar as! AXUIElement

        var childrenRef: CFTypeRef?
        let childrenResult = AXUIElementCopyAttributeValue(menuBarElement, kAXChildrenAttribute as CFString, &childrenRef)

        guard childrenResult == .success, let children = childrenRef as? [AXUIElement] else {
            logger.debug("No menu bar children for \(appName)")
            return
        }

        var shortcuts: [DiscoveredShortcut] = []

        for menuBarItem in children {
            var titleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(menuBarItem, kAXTitleAttribute as CFString, &titleRef)
            let menuTitle = (titleRef as? String) ?? ""

            if menuTitle.isEmpty || menuTitle == "Apple" { continue }

            var submenuRef: CFTypeRef?
            let submenuResult = AXUIElementCopyAttributeValue(menuBarItem, kAXChildrenAttribute as CFString, &submenuRef)

            guard submenuResult == .success, let submenus = submenuRef as? [AXUIElement] else {
                continue
            }

            for submenu in submenus {
                scanMenu(element: submenu, path: [menuTitle], into: &shortcuts)
            }
        }

        cache[bundleID] = shortcuts

        logger.info("Scanned \(appName): found \(shortcuts.count) shortcuts")
        print("--- Scanned \(appName): \(shortcuts.count) shortcuts ---")
        for s in shortcuts.prefix(10) {
            print("  \(s.keyCombo.displayString.padding(toLength: 8, withPad: " ", startingAt: 0)) \(s.menuPath)")
        }
        if shortcuts.count > 10 {
            print("  ... and \(shortcuts.count - 10) more")
        }
    }

    private func scanMenu(element: AXUIElement, path: [String], into shortcuts: inout [DiscoveredShortcut]) {
        var childrenRef: CFTypeRef?
        let childrenResult = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef)

        guard childrenResult == .success, let children = childrenRef as? [AXUIElement] else {
            return
        }

        for child in children {
            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            let role = roleRef as? String

            guard role == kAXMenuItemRole as String else { continue }

            var titleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXTitleAttribute as CFString, &titleRef)
            let title = (titleRef as? String) ?? ""

            if title.isEmpty { continue }

            var cmdCharRef: CFTypeRef?
            let cmdCharResult = AXUIElementCopyAttributeValue(child, "AXMenuItemCmdChar" as CFString, &cmdCharRef)

            if cmdCharResult == .success, let cmdChar = cmdCharRef as? String, !cmdChar.isEmpty {
                var cmdModRef: CFTypeRef?
                AXUIElementCopyAttributeValue(child, "AXMenuItemCmdModifiers" as CFString, &cmdModRef)
                let modifiers = (cmdModRef as? Int) ?? 0

                let fullPath = (path + [title]).joined(separator: " > ")
                let keyCombo = KeyCombo(key: cmdChar, axModifiers: modifiers)

                shortcuts.append(DiscoveredShortcut(
                    menuPath: fullPath,
                    actionName: title,
                    keyCombo: keyCombo
                ))
            }

            var submenuRef: CFTypeRef?
            let submenuResult = AXUIElementCopyAttributeValue(child, kAXChildrenAttribute as CFString, &submenuRef)

            if submenuResult == .success, let submenus = submenuRef as? [AXUIElement] {
                for submenu in submenus {
                    scanMenu(element: submenu, path: path + [title], into: &shortcuts)
                }
            }
        }
    }

    func shortcuts(for bundleID: String) -> [DiscoveredShortcut]? {
        return cache[bundleID]
    }

    func invalidate(bundleID: String) {
        cache.removeValue(forKey: bundleID)
    }
}
