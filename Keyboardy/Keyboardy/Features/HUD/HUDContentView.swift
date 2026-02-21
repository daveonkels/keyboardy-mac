import SwiftUI

/// The SwiftUI content displayed inside the HUD panel.
struct HUDContentView: View {
    let actionName: String
    let shortcut: String
    var scale: Double = 1.0

    var body: some View {
        HStack(spacing: 12 * scale) {
            VStack(alignment: .leading, spacing: 2 * scale) {
                Text(actionName)
                    .font(.system(size: 13 * scale, weight: .medium))
                    .foregroundStyle(.primary)
                Text("Use the keyboard shortcut instead")
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(.secondary)
            }

            Text(shortcut)
                .font(.system(size: 18 * scale, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .padding(.horizontal, 10 * scale)
                .padding(.vertical, 6 * scale)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6 * scale))
        }
        .padding(.horizontal, 16 * scale)
        .padding(.vertical, 12 * scale)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12 * scale))
    }
}
