@preconcurrency import AppKit
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "AppDelegate")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var menuClickDetector: MenuClickDetector?

    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("Keyboardy spike starting...")

        // Check accessibility permission
        if !AXIsProcessTrusted() {
            logger.warning("Accessibility permission not granted. Requesting...")
            requestAccessibilityPermission()

            // Poll for permission grant
            Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
                if AXIsProcessTrusted() {
                    logger.info("Accessibility permission granted!")
                    timer.invalidate()
                    MainActor.assumeIsolated {
                        self?.startMonitoring()
                    }
                }
            }
        } else {
            logger.info("Accessibility permission already granted")
            startMonitoring()
        }

        setupMenuBar()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Keyboardy")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Keyboardy Spike (check console for output)", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem?.menu = menu
    }

    private nonisolated func requestAccessibilityPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue()
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    private func startMonitoring() {
        menuClickDetector = MenuClickDetector()
        menuClickDetector?.start()
    }
}
