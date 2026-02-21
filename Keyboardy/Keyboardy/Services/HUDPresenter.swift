import AppKit
import SwiftUI
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "HUD")

/// Manages the HUD panel lifecycle: show, position, auto-dismiss.
@MainActor
final class HUDPresenter {
    private var panel: HUDPanel?
    private var dismissTimer: Timer?

    /// Show the HUD with the given action name and shortcut string.
    /// Positions top-right of the main screen with 16pt padding.
    /// Auto-dismisses after 3 seconds.
    func show(actionName: String, shortcut: String) {
        dismiss()

        let content = HUDContentView(actionName: actionName, shortcut: shortcut)
        let hostingView = NSHostingView(rootView: content)
        hostingView.setFrameSize(hostingView.fittingSize)

        let panel = HUDPanel(contentRect: NSRect(origin: .zero, size: hostingView.fittingSize))
        panel.contentView = hostingView
        positionTopRight(panel)
        panel.orderFrontRegardless()

        self.panel = panel

        dismissTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dismiss()
            }
        }

        logger.info("HUD shown: \(actionName) — \(shortcut)")
    }

    func dismiss() {
        dismissTimer?.invalidate()
        dismissTimer = nil
        panel?.close()
        panel = nil
    }

    // MARK: - Private

    private func positionTopRight(_ panel: HUDPanel) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        let padding: CGFloat = 16

        let x = screenFrame.maxX - panelSize.width - padding
        let y = screenFrame.maxY - panelSize.height - padding
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
