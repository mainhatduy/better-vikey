import SwiftUI

/// Outcome line under a backup or import row: green for success, red for a failure.
struct SettingsResultText: View {
    let text: String
    let isError: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let tokens = Tokens(scheme)
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(isError ? tokens.danger : tokens.success)
            .fixedSize(horizontal: false, vertical: true)
    }
}
