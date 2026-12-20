import EVKeyKit
import SwiftUI

/// The Gemini API key: paste it, "Kiểm tra & lưu" tests it with Gemini and stores it in the Keychain, "Xóa key" removes it.
/// The saved key is never shown again.
struct SettingsGeminiKeyRow: View {
    @ObservedObject private var state = AppState.shared
    @State private var key = ""
    @State private var busy = false
    /// The last outcome (checking, saved, deleted or an error); nil falls back to whether a key is saved.
    @State private var outcome: (text: String, isError: Bool)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let tokens = Tokens(scheme)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(UIStrings.tr("gemini.key"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.fg)
                Text("Keychain")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(tokens.fgMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(tokens.control, in: Capsule())
            }
            HStack(spacing: 8) {
                SecureField(
                    state.geminiKeySaved ? UIStrings.tr("gemini.key.placeholderSet") : UIStrings.tr("gemini.key.placeholderUnset"),
                    text: $key)
                    .textFieldStyle(.roundedBorder)
                    .disableAutocorrection(true)
                    .onSubmit(save)
                Button(UIStrings.tr("gemini.key.save"), action: save)
                    .buttonStyle(PressButtonStyle(primary: true))
                    .disabled(busy || key.trimmingCharacters(in: .whitespaces).isEmpty)
                if state.geminiKeySaved {
                    Button(UIStrings.tr("gemini.key.delete"), role: .destructive, action: delete)
                        .buttonStyle(PressButtonStyle())
                        .disabled(busy)
                }
            }
            Text(statusText)
                .font(.system(size: 11))
                .foregroundStyle(outcome?.isError == true ? tokens.danger : tokens.fgMuted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .settingsBlock()
    }

    private var statusText: String {
        if let outcome { return outcome.text }
        return UIStrings.tr(state.geminiKeySaved ? "gemini.key.statusSet" : "gemini.key.statusUnset")
    }

    private func save() {
        guard !busy else { return }
        busy = true
        outcome = (UIStrings.tr("gemini.key.checking"), false)
        Task { @MainActor in
            do {
                try await state.saveGeminiKey(key)
                key = ""
                outcome = (UIStrings.tr("gemini.key.saved"), false)
            } catch {
                outcome = (error.localizedDescription, true)
            }
            busy = false
        }
    }

    private func delete() {
        do {
            try state.deleteGeminiKey()
            outcome = (UIStrings.tr("gemini.key.deleted"), false)
        } catch {
            outcome = (error.localizedDescription, true)
        }
    }
}
