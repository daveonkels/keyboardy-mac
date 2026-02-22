@preconcurrency import AppKit
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "AppDelegate")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: AppCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppSettings.registerDefaults()
        ManifestInstaller.installIfNeeded()
        logger.info("Keyboardy starting...")

        if AXIsProcessTrusted() {
            logger.info("Accessibility permission already granted")
            startMonitoring()
        } else {
            requestAccessibilityPermission()
            Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
                if AXIsProcessTrusted() {
                    logger.info("Accessibility permission granted")
                    timer.invalidate()
                    MainActor.assumeIsolated {
                        self?.startMonitoring()
                    }
                }
            }
        }
    }

    private nonisolated func requestAccessibilityPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue()
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    private func startMonitoring() {
        coordinator = AppCoordinator()
        coordinator?.start()
    }
}
