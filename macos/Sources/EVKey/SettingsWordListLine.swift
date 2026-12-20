import EVKeyKit
import SwiftUI

/// One-line field of space- or comma-separated words (`restore_english` lists), saved on Return or blur.
struct SettingsWordListLine: View {
    let title: String
    let placeholder: String
    let keyPath: WritableKeyPath<EVSettings, [String]>
    @ObservedObject private var state = AppState.shared
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        LabeledContent(title) {
            TextField("", text: $text, prompt: Text(placeholder))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)
                .focused($focused)
                .onSubmit(commit)
        }
        .onAppear { text = state.settings[keyPath: keyPath].joined(separator: " ") }
        .onChange(of: focused) { isFocused in
            if !isFocused { commit() }
        }
    }

    private func commit() {
        let words = text.split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init)
        state.updateSettings { $0[keyPath: keyPath] = words }
    }
}
