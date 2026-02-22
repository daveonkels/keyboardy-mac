@preconcurrency import AppKit
import ApplicationServices
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "EventMonitor")

/// Manages the CGEvent tap for intercepting mouse clicks and identifying menu items.
/// The tap runs on the main run loop. AX identification is done synchronously
/// on the callback thread before dispatching results to @MainActor.
final class EventMonitorService: @unchecked Sendable {
    private let accessibilityService: AccessibilityService
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var retryCount = 0

    /// Called on @MainActor when a menu item click is identified.
    nonisolated(unsafe) var onMenuItemIdentified: (@MainActor @Sendable (MenuItemInfo) -> Void)?

    /// Called on @MainActor when a web element click is identified in a browser.
    nonisolated(unsafe) var onWebElementIdentified: (@MainActor @Sendable (WebElementInfo) -> Void)?

    /// Called on @MainActor on every mouse down (for browser URL re-checking).
    nonisolated(unsafe) var onMouseDown: (@MainActor @Sendable () -> Void)?

    /// When true, skip AX-based web element identification (extension provides better data).
    nonisolated(unsafe) var skipWebElementAX: Bool = false

    init(accessibilityService: AccessibilityService) {
        self.accessibilityService = accessibilityService
    }

    func start() {
        startEventTap()
    }

    // MARK: - CGEvent Tap

    private func startEventTap() {
        let eventMask: CGEventMask = (1 << CGEventType.leftMouseDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: { _, _, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passRetained(event) }
                let service = Unmanaged<EventMonitorService>.fromOpaque(refcon).takeUnretainedValue()
                service.handleMouseDown(event: event)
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
                logger.error("Failed to create CGEvent tap after \(self.retryCount) attempts")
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

        // Read frontmost app info here (main run loop thread, safe to access)
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appBundleID = frontApp?.bundleIdentifier ?? ""
        let appName = frontApp?.localizedName ?? "<unknown>"

        // AX lookup — synchronous, must happen before menu dismisses
        if let info = accessibilityService.identifyMenuItem(
            at: location, appBundleID: appBundleID, appName: appName
        ) {
            let callback = onMenuItemIdentified
            Task { @MainActor in
                callback?(info)
            }
        } else if BrowserURLDetector.isBrowser(bundleID: appBundleID) && !skipWebElementAX {
            // Not a native menu item, but we're in a browser — try web element identification
            if let webInfo = accessibilityService.identifyWebElement(
                at: location, appBundleID: appBundleID, appName: appName
            ) {
                let callback = onWebElementIdentified
                Task { @MainActor in
                    callback?(webInfo)
                }
            }
        }

        // Notify about mouse down for browser URL re-checking
        let mouseDownCallback = onMouseDown
        Task { @MainActor in
            mouseDownCallback?()
        }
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
