import EVKeyKit
import SwiftUI

/// Chips for `customConsonants`: removable letters plus a field and '+' button.
struct SettingsConsonantChips: View {
    @ObservedObject private var state = AppState.shared
    @State private var draft = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: Space.xs, alignment: .leading)], alignment: .leading, spacing: Space.xs) {
                ForEach(state.settings.customConsonants, id: \.self) { letter in
                    chip(letter)
                }
            }

            HStack(spacing: Space.sm) {
                TextField("", text: $draft, prompt: Text(UIStrings.tr("consonant.placeholder")))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 72)
                    .onSubmit(add)
                    .onChange(of: draft) { _ in
                        if draft.isEmpty { error = nil } else { add() }
                    }
                Button(action: add) {
                    Image(systemName: "plus")
                }
                .controlSize(.small)
            }

            if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(.vertical, Space.xs)
    }

    private func chip(_ letter: String) -> some View {
        HStack(spacing: Space.xs) {
            Text(letter.uppercased())
                .font(.system(.callout, design: .monospaced).weight(.semibold))
            Button {
                state.removeCustomConsonant(letter)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Space.sm)
        .padding(.vertical, Space.xs)
        .background(.quaternary, in: Capsule())
    }

    private func add() {
        error = state.addCustomConsonant(draft)
        if error == nil { draft = "" }
    }
}
