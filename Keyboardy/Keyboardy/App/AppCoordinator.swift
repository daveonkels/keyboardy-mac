@preconcurrency import AppKit
import SwiftData
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "AppCoordinator")

/// Central orchestrator: wires services together and implements the core loop.
/// click menu item → record → check threshold → show HUD
@MainActor
final class AppCoordinator {
    private let modelContainer: ModelContainer
    private let modelContext: ModelContext

    private let accessibilityService: AccessibilityService
    private let eventMonitorService: EventMonitorService
    private let behaviorTracker: BehaviorTracker
    private let thresholdEngine: ThresholdEngine
    private let hudPresenter: HUDPresenter
    private let extensionBridge: ExtensionBridgeService
    private let browserURLDetector = BrowserURLDetector()
    private let webAppDB = WebAppShortcutDatabase.shared
    private let webElementMatcher = WebElementMatcher()

    private var lastDetectedWebApp: String?
    private var lastDetectedURL: String?

    init() {
        let schema = Schema([TrackedApp.self, ShortcutAction.self, ActionEvent.self])
        do {
            self.modelContainer = try ModelContainer(for: schema)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        self.modelContext = ModelContext(modelContainer)

        self.accessibilityService = AccessibilityService()
        self.eventMonitorService = EventMonitorService(accessibilityService: accessibilityService)
        self.behaviorTracker = BehaviorTracker(modelContext: modelContext)
        self.thresholdEngine = ThresholdEngine()
        self.hudPresenter = HUDPresenter()
        self.extensionBridge = ExtensionBridgeService()
    }

    func start() {
        eventMonitorService.onMenuItemIdentified = { [weak self] info in
            self?.handleIdentifiedClick(info)
        }

        eventMonitorService.onWebElementIdentified = { [weak self] webInfo in
            self?.handleWebElementClick(webInfo)
        }

        eventMonitorService.onMouseDown = { [weak self] in
            self?.checkBrowserOnClick()
        }

        extensionBridge.onExtensionClick = { [weak self] clickInfo in
            self?.handleExtensionClick(clickInfo)
        }
        extensionBridge.onConnectionChanged = { [weak self] connected in
            self?.eventMonitorService.skipWebElementAX = connected
            logger.info("Extension bridge connection changed: \(connected) — AX web path \(connected ? "disabled" : "enabled")")
        }
        extensionBridge.start()

        eventMonitorService.start()
        startAppActivationObserver()

        if let frontApp = NSWorkspace.shared.frontmostApplication {
            handleAppActivation(frontApp)
        }
    }

    // MARK: - Core Loop

    private func handleIdentifiedClick(_ info: MenuItemInfo) {
        guard let keyCombo = info.keyCombo else {
            logger.info("[\(info.appName)] \(info.menuPath) — no shortcut")
            print("[\(info.appName)] \(info.menuPath) — no shortcut")
            return
        }

        let shortcutDisplay = keyCombo.displayString
        logger.info("[\(info.appName)] \(info.menuPath) — shortcut: \(shortcutDisplay)")
        print("[\(info.appName)] \(info.menuPath) — shortcut: \(shortcutDisplay)")

        let action = behaviorTracker.recordMenuClick(info: info)

        if thresholdEngine.evaluate(action: action) {
            hudPresenter.show(actionName: info.actionName, shortcut: shortcutDisplay)
        }
    }

    // MARK: - Web Element Handling

    private func handleWebElementClick(_ webInfo: WebElementInfo) {
        // Only match if we've detected a recognized web app
        guard let webAppName = lastDetectedWebApp,
              let webApp = webAppDB.match(url: lastDetectedURL ?? "") else {
            return
        }

        guard let matchResult = webElementMatcher.match(webInfo.label, in: webApp.shortcuts) else {
            if webInfo.label.count <= 50 {
                logger.debug("[\(webAppName)] Web click: '\(webInfo.label)' (\(webInfo.role)) — no match")
            }
            return
        }

        let shortcutDisplay = matchResult.shortcut.shortcut
        let actionName = matchResult.shortcut.actionName
        logger.info("[\(webAppName)] Web click: '\(webInfo.label)' matched '\(actionName)' — shortcut: \(shortcutDisplay)")
        print("[\(webAppName)] Web click: '\(webInfo.label)' matched '\(actionName)' — shortcut: \(shortcutDisplay)")

        let action = behaviorTracker.recordWebAppClick(
            actionName: actionName,
            webAppName: webAppName,
            shortcutDisplay: shortcutDisplay,
            appBundleID: webInfo.appBundleID,
            appName: webInfo.appName
        )

        if thresholdEngine.evaluate(action: action) {
            hudPresenter.show(actionName: actionName, shortcut: shortcutDisplay)
        }
    }

    // MARK: - Extension Click Handling

    private func handleExtensionClick(_ click: ExtensionClickInfo) {
        // Match URL against WebAppShortcutDatabase
        guard let webApp = webAppDB.match(url: click.url) else { return }

        // Get browser info from frontmost app (the click just happened, browser is still frontmost)
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appBundleID = frontApp?.bundleIdentifier ?? ""
        let appName = frontApp?.localizedName ?? "<unknown>"

        // Check for direct shortcut hints from DOM attributes first
        if let hint = click.ariaKeyShortcuts ?? click.dataShortcut ?? click.accessKey {
            logger.info("[\(webApp.name)] Extension click: '\(click.label)' — direct shortcut: \(hint)")
            print("[\(webApp.name)] Extension click: '\(click.label)' — direct shortcut: \(hint)")

            let action = behaviorTracker.recordWebAppClick(
                actionName: click.label,
                webAppName: webApp.name,
                shortcutDisplay: hint,
                appBundleID: appBundleID,
                appName: appName
            )

            if thresholdEngine.evaluate(action: action) {
                hudPresenter.show(actionName: click.label, shortcut: hint)
            }
            return
        }

        // Fall back to fuzzy match against shortcut database
        guard let matchResult = webElementMatcher.match(click.label, in: webApp.shortcuts) else {
            logger.debug("[\(webApp.name)] Extension click: '\(click.label)' (\(click.role)) — no match")
            return
        }

        let shortcutDisplay = matchResult.shortcut.shortcut
        let actionName = matchResult.shortcut.actionName
        logger.info("[\(webApp.name)] Extension click: '\(click.label)' matched '\(actionName)' — shortcut: \(shortcutDisplay)")
        print("[\(webApp.name)] Extension click: '\(click.label)' matched '\(actionName)' — shortcut: \(shortcutDisplay)")

        let action = behaviorTracker.recordWebAppClick(
            actionName: actionName,
            webAppName: webApp.name,
            shortcutDisplay: shortcutDisplay,
            appBundleID: appBundleID,
            appName: appName
        )

        if thresholdEngine.evaluate(action: action) {
            hudPresenter.show(actionName: actionName, shortcut: shortcutDisplay)
        }
    }

    // MARK: - App Activation

    private func startAppActivationObserver() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            MainActor.assumeIsolated {
                self?.handleAppActivation(app)
            }
        }
    }

    private func handleAppActivation(_ app: NSRunningApplication) {
        accessibilityService.menuBarScanner.scanMenuBar(for: app)

        guard let bundleID = app.bundleIdentifier,
              BrowserURLDetector.isBrowser(bundleID: bundleID) else {
            lastDetectedWebApp = nil
            lastDetectedURL = nil
            return
        }

        checkBrowserURL(for: app)
    }

    // MARK: - Browser URL Detection

    private func checkBrowserOnClick() {
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              let bundleID = frontApp.bundleIdentifier,
              BrowserURLDetector.isBrowser(bundleID: bundleID) else {
            return
        }
        checkBrowserURL(for: frontApp)
    }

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
}
