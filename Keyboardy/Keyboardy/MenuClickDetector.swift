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
/// For browsers: detect the active URL and match against a curated web app shortcut database.
final class MenuClickDetector {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var menuBarScanner: MenuBarScanner
    private let browserURLDetector = BrowserURLDetector()
    private let webAppDB = WebAppShortcutDatabase.shared

    /// Tracks the last detected web app to avoid re-printing on every app switch
    private var lastDetectedWebApp: String?
    private var lastDetectedURL: String?

    init() {
        self.menuBarScanner = MenuBarScanner()
    }

    func start() {
        startEventTap()
        startAppActivationObserver()

        // Scan the currently active app immediately
        if let frontApp = NSWorkspace.shared.frontmostApplication {
            handleAppActivation(frontApp)
        }
    }

    // MARK: - App Activation Observer

    /// When the user switches apps, scan the new app's menu bar for shortcuts.
    /// If it's a browser, also check the URL for web app shortcuts.
    private func startAppActivationObserver() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            self?.handleAppActivation(app)
        }
    }

    private func handleAppActivation(_ app: NSRunningApplication) {
        // Always scan the menu bar for native shortcuts
        menuBarScanner.scanMenuBar(for: app)

        // If it's a browser, also check for web app shortcuts
        guard let bundleID = app.bundleIdentifier,
              BrowserURLDetector.isBrowser(bundleID: bundleID) else {
            lastDetectedWebApp = nil
            lastDetectedURL = nil
            return
        }

        checkBrowserURL(for: app)
    }

    /// Poll the browser URL periodically while a browser is active,
    /// since the user can navigate to different pages without switching apps.
    private func checkBrowserURL(for app: NSRunningApplication) {
        guard let url = browserURLDetector.getActiveURL(for: app) else {
            if lastDetectedWebApp != nil {
                logger.info("Browser active but could not read URL")
            }
            lastDetectedWebApp = nil
            lastDetectedURL = nil
            return
        }

        guard url != lastDetectedURL else { return }
        lastDetectedURL = url
        logger.info("Browser URL: \(url)")

        if let match = webAppDB.match(url: url) {
            lastDetectedWebApp = match.name
            logger.info("Web app detected: \(match.name) (\(url))")
            print("\n=== Web App Detected: \(match.name) ===")
            print("URL: \(url)")
            print("Available shortcuts (\(match.shortcuts.count)):")

            let grouped = Dictionary(grouping: match.shortcuts, by: { $0.category })
            for (category, shortcuts) in grouped.sorted(by: { $0.key < $1.key }) {
                print("  [\(category)]")
                for s in shortcuts {
                    print("    \(s.shortcut.padding(toLength: 16, withPad: " ", startingAt: 0)) \(s.actionName)")
                }
            }
            print("")
        } else {
            if lastDetectedWebApp != nil {
                logger.info("No web app match for URL: \(url)")
            }
            lastDetectedWebApp = nil
        }
    }

    // MARK: - CGEvent Tap

    private var retryCount = 0

    private func startEventTap() {
        let eventMask: CGEventMask = (1 << CGEventType.leftMouseDown.rawValue)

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
            retryCount += 1
            if retryCount <= 10 {
                logger.info("CGEvent tap not ready, retrying in 0.5s (attempt \(self.retryCount))")
                let count = retryCount
                Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
                    _ = count
                    self?.startEventTap()
                }
            } else {
                logger.error("Failed to create CGEvent tap after \(self.retryCount) attempts. Is Accessibility permission granted?")
            }
            return
        }

        self.eventTap = tap

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        logger.info("CGEvent tap started successfully")
    }

    // MARK: - Mouse Event Handling

    private func handleMouseDown(event: CGEvent) {
        let location = event.location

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

        // If a browser is active, re-check the URL on each click
        // (user may have navigated to a new page)
        if let frontApp = NSWorkspace.shared.frontmostApplication,
           let bundleID = frontApp.bundleIdentifier,
           BrowserURLDetector.isBrowser(bundleID: bundleID) {
            checkBrowserURL(for: frontApp)
        }
    }

    /// Walk the element and its parents to find a menu item with a keyboard shortcut.
    private func checkForMenuItem(element: AXUIElement, clickLocation: CGPoint) {
        var current: AXUIElement? = element

        for _ in 0..<5 {
            guard let el = current else { break }

            var roleRef: CFTypeRef?
            let roleResult = AXUIElementCopyAttributeValue(el, kAXRoleAttribute as CFString, &roleRef)

            if roleResult == .success, let role = roleRef as? String {
                if role == kAXMenuItemRole as String {
                    handleMenuItemClick(menuItem: el)
                    return
                }
            }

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
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(menuItem, kAXTitleAttribute as CFString, &titleRef)
        let title = (titleRef as? String) ?? "<unknown>"

        if title.isEmpty || title == "separator" { return }

        var cmdCharRef: CFTypeRef?
        let cmdCharResult = AXUIElementCopyAttributeValue(
            menuItem,
            "AXMenuItemCmdChar" as CFString,
            &cmdCharRef
        )

        var cmdModifiersRef: CFTypeRef?
        let cmdModResult = AXUIElementCopyAttributeValue(
            menuItem,
            "AXMenuItemCmdModifiers" as CFString,
            &cmdModifiersRef
        )

        let menuPath = getMenuPath(for: menuItem)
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

    /// Walk up the menu hierarchy to build the full path.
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

            if role == kAXMenuBarRole as String {
                break
            }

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

    /// Format a shortcut from AX attributes into a human-readable string like "⌘⇧H"
    private func formatShortcut(char: String, axModifiers: Int) -> String {
        var parts: [String] = []
        if axModifiers & (1 << 2) != 0 { parts.append("\u{2303}") }
        if axModifiers & (1 << 1) != 0 { parts.append("\u{2325}") }
        if axModifiers & (1 << 0) != 0 { parts.append("\u{21E7}") }
        if axModifiers & (1 << 3) == 0 { parts.append("\u{2318}") }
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
