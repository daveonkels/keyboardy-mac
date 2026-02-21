import SwiftUI

/// The SwiftUI content displayed inside the HUD panel.
struct HUDContentView: View {
    let actionName: String
    let shortcut: String

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(actionName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                Text("Use the keyboard shortcut instead")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Text(shortcut)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
