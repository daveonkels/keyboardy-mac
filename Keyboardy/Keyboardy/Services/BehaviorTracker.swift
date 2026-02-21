import SwiftData
import Foundation
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "BehaviorTracker")

/// Persists menu click events to SwiftData.
/// Find-or-creates TrackedApp and ShortcutAction, increments counts, inserts events.
@MainActor
final class BehaviorTracker {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    /// Record a menu click for a shortcut action. Returns the updated ShortcutAction.
    func recordMenuClick(info: MenuItemInfo) -> ShortcutAction {
        let trackedApp = findOrCreateApp(bundleID: info.appBundleID, displayName: info.appName)
        let action = findOrCreateAction(
            actionName: info.actionName,
            menuPath: info.menuPath,
            shortcutKey: info.shortcutKey ?? "",
            shortcutModifiers: info.shortcutModifiers,
            app: trackedApp
        )

        action.mouseClickCount += 1

        let event = ActionEvent(eventType: "mouse")
        event.action = action
        event.app = trackedApp
        modelContext.insert(event)

        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save: \(error.localizedDescription)")
        }

        logger.debug("\(info.appName) / \(info.menuPath) — click #\(action.mouseClickCount)")
        return action
    }

    /// Record a web app button/link click. Returns the updated ShortcutAction.
    /// Uses a synthetic menuPath with [WebApp:name] prefix to avoid collisions with native paths.
    /// shortcutModifiers = -1 is a sentinel value indicating a web app shortcut.
    func recordWebAppClick(
        actionName: String,
        webAppName: String,
        shortcutDisplay: String,
        appBundleID: String,
        appName: String
    ) -> ShortcutAction {
        let trackedApp = findOrCreateApp(bundleID: appBundleID, displayName: appName)
        let menuPath = "[WebApp:\(webAppName)] \(actionName)"
        let action = findOrCreateAction(
            actionName: actionName,
            menuPath: menuPath,
            shortcutKey: shortcutDisplay,
            shortcutModifiers: -1,
            app: trackedApp
        )

        action.mouseClickCount += 1

        let event = ActionEvent(eventType: "mouse_web")
        event.action = action
        event.app = trackedApp
        modelContext.insert(event)

        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save: \(error.localizedDescription)")
        }

        logger.debug("[\(webAppName)] \(actionName) — web click #\(action.mouseClickCount)")
        return action
    }

    // MARK: - Private

    private func findOrCreateApp(bundleID: String, displayName: String) -> TrackedApp {
        let predicate = #Predicate<TrackedApp> { $0.bundleIdentifier == bundleID }
        let descriptor = FetchDescriptor<TrackedApp>(predicate: predicate)

        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }

        let app = TrackedApp(bundleIdentifier: bundleID, displayName: displayName)
        modelContext.insert(app)
        return app
    }

    private func findOrCreateAction(
        actionName: String,
        menuPath: String,
        shortcutKey: String,
        shortcutModifiers: Int,
        app: TrackedApp
    ) -> ShortcutAction {
        let bundleID = app.bundleIdentifier
        let predicate = #Predicate<ShortcutAction> {
            $0.menuPath == menuPath && $0.app?.bundleIdentifier == bundleID
        }
        let descriptor = FetchDescriptor<ShortcutAction>(predicate: predicate)

        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }

        let action = ShortcutAction(
            actionName: actionName,
            menuPath: menuPath,
            shortcutKey: shortcutKey,
            shortcutModifiers: shortcutModifiers
        )
        action.app = app
        modelContext.insert(action)
        return action
    }
}
