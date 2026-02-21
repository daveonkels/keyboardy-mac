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
    /// Position, scale, opacity, and duration are read from AppSettings.
    func show(actionName: String, shortcut: String) {
        dismiss()

        let scale = AppSettings.hudScale
        let content = HUDContentView(actionName: actionName, shortcut: shortcut, scale: scale)
        let hostingView = NSHostingView(rootView: content)
        hostingView.setFrameSize(hostingView.fittingSize)

        let panel = HUDPanel(contentRect: NSRect(origin: .zero, size: hostingView.fittingSize))
        panel.contentView = hostingView
        panel.alphaValue = AppSettings.hudOpacity
        positionPanel(panel)
        panel.orderFrontRegardless()

        self.panel = panel

        let duration = AppSettings.hudDuration
        dismissTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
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

    private func positionPanel(_ panel: HUDPanel) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        let padding: CGFloat = 16

        let x: CGFloat
        let y: CGFloat

        switch AppSettings.hudPosition {
        case .topRight:
            x = screenFrame.maxX - panelSize.width - padding
            y = screenFrame.maxY - panelSize.height - padding
        case .topCenter:
            x = screenFrame.midX - panelSize.width / 2
            y = screenFrame.maxY - panelSize.height - padding
        case .topLeft:
            x = screenFrame.minX + padding
            y = screenFrame.maxY - panelSize.height - padding
        case .center:
            x = screenFrame.midX - panelSize.width / 2
            y = screenFrame.midY - panelSize.height / 2
        case .bottomRight:
            x = screenFrame.maxX - panelSize.width - padding
            y = screenFrame.minY + padding
        case .bottomLeft:
            x = screenFrame.minX + padding
            y = screenFrame.minY + padding
        }

        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
