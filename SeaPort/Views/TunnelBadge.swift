import SwiftUI

/// Inline badge shown next to a row's process name while its tunnel is live.
struct TunnelBadge: View {
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Theme.cyan)
                .frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Theme.cyan)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(
            Capsule()
                .fill(Theme.cyan.opacity(0.08))
        )
    }
}
