import SwiftUI

/// Action menu row: monochrome SF Symbol, label, and optional muted AI badge.
struct ActionMenuRow: View {
    let symbol: String
    let title: String
    var ai = false
    var enabled = true
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let tokens = Tokens(scheme)
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 12.5, weight: .medium))
                    .opacity(0.75)
                    .frame(width: 18)
                Text(title).font(.system(size: 13))
                Spacer(minLength: 0)
                if ai { AIBadge(tokens: tokens) }
            }
        }
        .buttonStyle(PopupRowStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .pointerCursor()
    }
}

/// Muted "AI" capsule badge.
struct AIBadge: View {
    let tokens: Tokens

    var body: some View {
        Text("AI")
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(tokens.fgMuted)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(tokens.control, in: Capsule())
    }
}
