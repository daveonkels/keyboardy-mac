@preconcurrency import AppKit
import ApplicationServices
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "MenuClickDetector")

/// The core technical spike: detect when a user clicks a menu item that has a keyboard shortcut.
///
/// Approach:
/// 1. CGEvent tap intercepts all mouse clicks
/// 2. On each click, query AXUIElement under the cursor
/// 3. Walk up the element hierarchy to find a menu item
/// 4. Extract the keyboard shortcut from the menu item's AX attributes
///
/// Alternative approach (more reliable):
/// When an app becomes active, scan its entire menu bar and cache all shortcuts.
/// Then use NSEvent global monitor to detect when a menu closes (meaning user selected something).
/// Compare with the cached shortcuts to identify what was selected.
final class MenuClickDetector {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var menuBarScanner: MenuBarScanner

    init() {
        self.menuBarScanner = MenuBarScanner()
    }

    func start() {
        startEventTap()
        startAppActivationObserver()

        // Scan the currently active app immediately
        if let frontApp = NSWorkspace.shared.frontmostApplication {
            menuBarScanner.scanMenuBar(for: frontApp)
        }
    }

    // MARK: - App Activation Observer

    /// When the user switches apps, scan the new app's menu bar for shortcuts.
    private func startAppActivationObserver() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            self?.menuBarScanner.scanMenuBar(for: app)
        }
    }

    // MARK: - CGEvent Tap

    private func startEventTap() {
        // We listen for left mouse down events.
        // The callback will check if the click target is a menu item.
        let eventMask: CGEventMask = (1 << CGEventType.leftMouseDown.rawValue)

        // Create the event tap. We use a passive listener (.listenOnly) since we don't need
        // to modify events, just observe them.
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: { proxy, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else { return Unmanaged.passRetained(event) }
                let detector = Unmanaged<MenuClickDetector>.fromOpaque(refcon).takeUnretainedValue()
                detector.handleMouseDown(event: event)
                return Unmanaged.passRetained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            logger.error("Failed to create CGEvent tap. Is Accessibility permission granted?")
            return
        }

        self.eventTap = tap

        // Add the tap to the run loop
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        logger.info("CGEvent tap started successfully")
    }

    // MARK: - Mouse Event Handling

    private func handleMouseDown(event: CGEvent) {
        let location = event.location

        // Get the AXUIElement at the click location
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(
            AXUIElementCreateSystemWide(),
            Float(location.x),
            Float(location.y),
            &element
        )

        guard result == .success, let element = element else {
            return
        }

        // Check if this element (or a parent) is a menu item
        checkForMenuItem(element: element, clickLocation: location)
    }

    /// Walk the element and its parents to find a menu item with a keyboard shortcut.
    private func checkForMenuItem(element: AXUIElement, clickLocation: CGPoint) {
        var current: AXUIElement? = element

        // Walk up the hierarchy (max 5 levels to avoid infinite loops)
        for _ in 0..<5 {
            guard let el = current else { break }

            // Get the role of this element
            var roleRef: CFTypeRef?
            let roleResult = AXUIElementCopyAttributeValue(el, kAXRoleAttribute as CFString, &roleRef)

            if roleResult == .success, let role = roleRef as? String {
                if role == kAXMenuItemRole as String {
                    handleMenuItemClick(menuItem: el)
                    return
                }
            }

            // Move to parent
            var parentRef: CFTypeRef?
            let parentResult = AXUIElementCopyAttributeValue(el, kAXParentAttribute as CFString, &parentRef)
            if parentResult == .success {
                current = (parentRef as! AXUIElement)
            } else {
                break
            }
        }
    }

    /// Extract information from a clicked menu item.
    private func handleMenuItemClick(menuItem: AXUIElement) {
        // Get the menu item title
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(menuItem, kAXTitleAttribute as CFString, &titleRef)
        let title = (titleRef as? String) ?? "<unknown>"

        // Skip separators and empty items
        if title.isEmpty || title == "separator" { return }

        // Get the keyboard shortcut character
        var cmdCharRef: CFTypeRef?
        let cmdCharResult = AXUIElementCopyAttributeValue(
            menuItem,
            "AXMenuItemCmdChar" as CFString,
            &cmdCharRef
        )

        // Get the modifier keys
        var cmdModifiersRef: CFTypeRef?
        let cmdModResult = AXUIElementCopyAttributeValue(
            menuItem,
            "AXMenuItemCmdModifiers" as CFString,
            &cmdModifiersRef
        )

        // Get the menu path by walking up the menu hierarchy
        let menuPath = getMenuPath(for: menuItem)

        // Get the active app name
        let appName = NSWorkspace.shared.frontmostApplication?.localizedName ?? "<unknown app>"

        if cmdCharResult == .success, let cmdChar = cmdCharRef as? String, !cmdChar.isEmpty {
            let modifiers = (cmdModResult == .success) ? (cmdModifiersRef as? Int ?? 0) : 0
            let shortcutString = formatShortcut(char: cmdChar, axModifiers: modifiers)

            logger.info("[\(appName)] \(menuPath) — shortcut: \(shortcutString)")
            print("[\(appName)] \(menuPath) — shortcut: \(shortcutString)")
        } else {
            logger.info("[\(appName)] \(menuPath) — no shortcut")
            print("[\(appName)] \(menuPath) — no shortcut")
        }
    }

    /// Walk up the menu hierarchy to build the full path: "Edit > Find > Find and Replace"
    private func getMenuPath(for menuItem: AXUIElement) -> String {
        var path: [String] = []

        // Get this item's title
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(menuItem, kAXTitleAttribute as CFString, &titleRef)
        if let title = titleRef as? String, !title.isEmpty {
            path.append(title)
        }

        // Walk up: menuItem -> menu -> menuBarItem -> menu -> menuBarItem ...
        var current: AXUIElement = menuItem
        for _ in 0..<10 {
            // Get parent (the menu container)
            var parentRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parentRef) == .success else {
                break
            }
            let parent = parentRef as! AXUIElement

            // Check if parent is a menu
            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(parent, kAXRoleAttribute as CFString, &roleRef)
            let role = roleRef as? String

            if role == kAXMenuBarRole as String {
                // Reached the menu bar, stop
                break
            }

            if role == kAXMenuRole as String {
                // Get the parent of the menu (the menu bar item or parent menu item)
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

    /// Format a shortcut from AX attributes into a human-readable string like "⌘⇧H"
    ///
    /// AX modifier flags:
    /// - kAXMenuItemCmdModifierShift   = 1 << 0
    /// - kAXMenuItemCmdModifierOption  = 1 << 1
    /// - kAXMenuItemCmdModifierControl = 1 << 2
    /// - kAXMenuItemCmdModifierNoCommand = 1 << 3
    private func formatShortcut(char: String, axModifiers: Int) -> String {
        var parts: [String] = []

        // Control
        if axModifiers & (1 << 2) != 0 { parts.append("\u{2303}") } // ⌃
        // Option
        if axModifiers & (1 << 1) != 0 { parts.append("\u{2325}") } // ⌥
        // Shift
        if axModifiers & (1 << 0) != 0 { parts.append("\u{21E7}") } // ⇧
        // Command (default unless NoCommand flag is set)
        if axModifiers & (1 << 3) == 0 { parts.append("\u{2318}") } // ⌘

        parts.append(char.uppercased())
        return parts.joined()
    }

    deinit {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
    }
}
