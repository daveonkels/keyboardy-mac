import AppKit
import ApplicationServices
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "MenuBarScanner")

/// Scans an application's menu bar to discover all keyboard shortcuts.
/// This is the "Shortcut Sniffer" — it reads the menu hierarchy via AXUIElement
/// and extracts every menu item that has an associated keyboard shortcut.
final class MenuBarScanner {
    /// Cache of scanned shortcuts per app bundle ID
    private var cache: [String: [DiscoveredShortcut]] = [:]

    struct DiscoveredShortcut {
        let menuPath: String       // e.g., "Edit > Find > Find and Replace"
        let actionName: String     // e.g., "Find and Replace"
        let shortcutChar: String   // e.g., "H"
        let axModifiers: Int       // AX modifier bitmask
        let displayShortcut: String // e.g., "⌘⇧H"
    }

    /// Scan the menu bar of the given application and cache all shortcuts found.
    func scanMenuBar(for app: NSRunningApplication) {
        guard let bundleID = app.bundleIdentifier else { return }

        // Don't re-scan if we already have this app cached
        if cache[bundleID] != nil { return }

        let appName = app.localizedName ?? bundleID
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)

        // Get the menu bar
        var menuBarRef: CFTypeRef?
        let menuBarResult = AXUIElementCopyAttributeValue(appElement, kAXMenuBarAttribute as CFString, &menuBarRef)

        guard menuBarResult == .success, let menuBar = menuBarRef else {
            logger.debug("No menu bar found for \(appName)")
            return
        }

        let menuBarElement = menuBar as! AXUIElement

        // Get all top-level menu bar items
        var childrenRef: CFTypeRef?
        let childrenResult = AXUIElementCopyAttributeValue(menuBarElement, kAXChildrenAttribute as CFString, &childrenRef)

        guard childrenResult == .success, let children = childrenRef as? [AXUIElement] else {
            logger.debug("No menu bar children for \(appName)")
            return
        }

        var shortcuts: [DiscoveredShortcut] = []

        // Iterate through each top-level menu (File, Edit, View, etc.)
        for menuBarItem in children {
            var titleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(menuBarItem, kAXTitleAttribute as CFString, &titleRef)
            let menuTitle = (titleRef as? String) ?? ""

            // Skip the Apple menu
            if menuTitle.isEmpty || menuTitle == "Apple" { continue }

            // Get the submenu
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

        let withShortcuts = shortcuts.count
        logger.info("Scanned \(appName): found \(withShortcuts) shortcuts")
        print("--- Scanned \(appName): \(withShortcuts) shortcuts ---")
        for s in shortcuts.prefix(10) {
            print("  \(s.displayShortcut.padding(toLength: 8, withPad: " ", startingAt: 0)) \(s.menuPath)")
        }
        if shortcuts.count > 10 {
            print("  ... and \(shortcuts.count - 10) more")
        }
    }

    /// Recursively scan a menu and its submenus for items with keyboard shortcuts.
    private func scanMenu(element: AXUIElement, path: [String], into shortcuts: inout [DiscoveredShortcut]) {
        // Get children of this menu
        var childrenRef: CFTypeRef?
        let childrenResult = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef)

        guard childrenResult == .success, let children = childrenRef as? [AXUIElement] else {
            return
        }

        for child in children {
            // Get role
            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            let role = roleRef as? String

            guard role == kAXMenuItemRole as String else { continue }

            // Get title
            var titleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXTitleAttribute as CFString, &titleRef)
            let title = (titleRef as? String) ?? ""

            // Skip separators and empty items
            if title.isEmpty { continue }

            // Check for keyboard shortcut
            var cmdCharRef: CFTypeRef?
            let cmdCharResult = AXUIElementCopyAttributeValue(child, "AXMenuItemCmdChar" as CFString, &cmdCharRef)

            if cmdCharResult == .success, let cmdChar = cmdCharRef as? String, !cmdChar.isEmpty {
                var cmdModRef: CFTypeRef?
                AXUIElementCopyAttributeValue(child, "AXMenuItemCmdModifiers" as CFString, &cmdModRef)
                let modifiers = (cmdModRef as? Int) ?? 0

                let fullPath = (path + [title]).joined(separator: " > ")
                let displayShortcut = formatShortcut(char: cmdChar, axModifiers: modifiers)

                shortcuts.append(DiscoveredShortcut(
                    menuPath: fullPath,
                    actionName: title,
                    shortcutChar: cmdChar,
                    axModifiers: modifiers,
                    displayShortcut: displayShortcut
                ))
            }

            // Check if this menu item has a submenu (for nested menus like Edit > Find > ...)
            var submenuRef: CFTypeRef?
            let submenuResult = AXUIElementCopyAttributeValue(child, kAXChildrenAttribute as CFString, &submenuRef)

            if submenuResult == .success, let submenus = submenuRef as? [AXUIElement] {
                for submenu in submenus {
                    scanMenu(element: submenu, path: path + [title], into: &shortcuts)
                }
            }
        }
    }

    /// Format shortcut for display. Same logic as MenuClickDetector.
    private func formatShortcut(char: String, axModifiers: Int) -> String {
        var parts: [String] = []
        if axModifiers & (1 << 2) != 0 { parts.append("\u{2303}") }
        if axModifiers & (1 << 1) != 0 { parts.append("\u{2325}") }
        if axModifiers & (1 << 0) != 0 { parts.append("\u{21E7}") }
        if axModifiers & (1 << 3) == 0 { parts.append("\u{2318}") }
        parts.append(char.uppercased())
        return parts.joined()
    }

    /// Get cached shortcuts for an app.
    func shortcuts(for bundleID: String) -> [DiscoveredShortcut]? {
        return cache[bundleID]
    }

    /// Clear cache for an app (to force rescan).
    func invalidate(bundleID: String) {
        cache.removeValue(forKey: bundleID)
    }
}
