import SwiftUI

/// The SwiftUI content displayed inside the HUD panel.
struct HUDContentView: View {
    let actionName: String
    let shortcut: String
    var scale: Double = 1.0

    private var cornerRadius: CGFloat { 14 * scale }

    var body: some View {
        HStack(spacing: 12 * scale) {
            VStack(alignment: .leading, spacing: 2 * scale) {
                Text(actionName)
                    .font(.system(size: 14 * scale, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("Use the keyboard shortcut instead")
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(.secondary)
            }

            // Key cap with inset appearance
            Text(shortcut)
                .font(.system(size: 18 * scale, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .padding(.horizontal, 10 * scale)
                .padding(.vertical, 6 * scale)
                .background {
                    RoundedRectangle(cornerRadius: 6 * scale)
                        .fill(.thinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6 * scale)
                                .strokeBorder(.white.opacity(0.15), lineWidth: 0.5)
                        )
                }
        }
        .padding(.horizontal, 16 * scale)
        .padding(.vertical, 12 * scale)
        .background {
            ZStack {
                // Base glass material
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)

                // Gradient overlay for glass depth
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.05), .white.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // Glass edge border
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(.white.opacity(0.3), lineWidth: 0.5)
            }
        }
        // Soft outer shadow for depth
        .shadow(color: .black.opacity(0.15), radius: 12 * scale, x: 0, y: 4 * scale)
    }
}
