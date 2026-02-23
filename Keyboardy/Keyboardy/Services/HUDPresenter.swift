import AppKit
import SwiftUI
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "HUD")

/// Manages the HUD panel lifecycle: show, position, auto-dismiss.
@MainActor
final class HUDPresenter {
    private var panel: HUDPanel?
    private var dismissTimer: Timer?
    private var isAnimatingDismiss = false

    private static let animationDuration: TimeInterval = 0.25
    private static let slideOffset: CGFloat = 8

    /// Show the HUD with the given action name and shortcut string.
    /// Position, scale, opacity, and duration are read from AppSettings.
    func show(actionName: String, shortcut: String) {
        dismissTimer?.invalidate()
        dismissTimer = nil

        let scale = AppSettings.hudScale
        let content = HUDContentView(actionName: actionName, shortcut: shortcut, scale: scale)
        let hostingView = NSHostingView(rootView: content)
        hostingView.setFrameSize(hostingView.fittingSize)
        let targetOpacity = AppSettings.hudOpacity

        // Build the new panel at its final position
        let newPanel = HUDPanel(contentRect: NSRect(origin: .zero, size: hostingView.fittingSize))
        newPanel.contentView = hostingView
        newPanel.alphaValue = 0
        positionPanel(newPanel)

        let isReplacement = panel != nil && !isAnimatingDismiss
        let finalOrigin = newPanel.frame.origin

        // For fresh appearances, offset the panel so it can slide in
        if !isReplacement {
            let offset = slideOffset(for: AppSettings.hudPosition)
            newPanel.setFrameOrigin(NSPoint(
                x: finalOrigin.x + offset.dx,
                y: finalOrigin.y + offset.dy
            ))
        }

        // Fade out the old panel (if any)
        let oldPanel = panel
        if let oldPanel {
            isAnimatingDismiss = false
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = Self.animationDuration
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                oldPanel.animator().alphaValue = 0
            } completionHandler: {
                oldPanel.close()
            }
        }

        // Show and fade in the new panel
        newPanel.orderFrontRegardless()
        self.panel = newPanel

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = Self.animationDuration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            newPanel.animator().alphaValue = CGFloat(targetOpacity)
            if !isReplacement {
                newPanel.animator().setFrameOrigin(finalOrigin)
            }
        }

        // Schedule auto-dismiss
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

        guard let panel else { return }
        isAnimatingDismiss = true

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = Self.animationDuration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            guard let self else { return }
            // Only close if still the same panel and still dismissing
            if self.isAnimatingDismiss {
                self.panel?.close()
                self.panel = nil
                self.isAnimatingDismiss = false
            }
        }
    }

    // MARK: - Private

    /// Returns a slide offset vector based on HUD position so the panel
    /// slides in from the nearest screen edge.
    private func slideOffset(for position: HUDPosition) -> CGVector {
        let d = Self.slideOffset
        switch position {
        case .topRight:    return CGVector(dx: d, dy: d)
        case .topCenter:   return CGVector(dx: 0, dy: d)
        case .topLeft:     return CGVector(dx: -d, dy: d)
        case .center:      return CGVector(dx: 0, dy: d)
        case .bottomRight: return CGVector(dx: d, dy: -d)
        case .bottomLeft:  return CGVector(dx: -d, dy: -d)
        }
    }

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
