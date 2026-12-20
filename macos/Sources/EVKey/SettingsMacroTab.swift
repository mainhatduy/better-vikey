import EVKeyKit
import SwiftUI

/// Macros tab: case matching, 2-column macro rows, Add / Import / Save actions, and variable strip.
struct SettingsMacroTab: View {
    @ObservedObject private var state = AppState.shared
    @State private var rows: [MacroRow] = []
    @State private var error: String?
    @State private var importMessage: String?
    @State private var importFailed = false
    @Environment(\.colorScheme) private var scheme

    private struct MacroRow: Identifiable {
        let id = UUID()
        var key: String
        var value: String
        var saved: String?
    }

    @State private var incomplete: Set<UUID> = []

    private func isBlank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let tokens = Tokens(scheme)
        SettingsPage(title: UIStrings.tr("tab.macro")) {
            SettingsCard {
                SettingsToggleLine(
                    title: UIStrings.tr("smart.macroCase"),
                    isOn: state.binding(\.autoCapsMacro))
            }

            SettingsCard {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach($rows) { $row in
                        HStack(spacing: 8) {
                            TextField(UIStrings.tr("macro.key"), text: $row.key)
                                .textFieldStyle(.roundedBorder)
                                .overlay(invalidOutline(row, empty: isBlank(row.key), tokens: tokens))
                                .frame(width: 150)
                            TextField(UIStrings.tr("macro.value"), text: $row.value)
                                .textFieldStyle(.roundedBorder)
                                .overlay(invalidOutline(row, empty: isBlank(row.value), tokens: tokens))
                            Button {
                                delete(row)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(tokens.fgMuted)
                                    .frame(width: 24, height: 24)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointerCursor()
                            .help(UIStrings.tr("macro.delete"))
                        }
                        .transition(.opacity)
                    }

                    HStack(spacing: 8) {
                        Button(UIStrings.tr("macro.add"), action: addRow)
                            .buttonStyle(PressButtonStyle())
                        SettingsMacroImportButton(
                            onImported: { count in
                                importMessage = UIStrings.misc("macroImport.done", count)
                                importFailed = false
                                reload()
                            },
                            onFailed: { message in
                                importMessage = message
                                importFailed = true
                            })
                        Spacer()
                        Button(UIStrings.tr("macro.save"), action: save)
                            .buttonStyle(PressButtonStyle(primary: true))
                            .keyboardShortcut(.defaultAction)
                    }
                    .padding(.top, 4)

                    Text("{date}  {time}  {clipboard}  {cursor}")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(tokens.fgMuted)
                        .padding(.top, 2)

                    if let error {
                        Text(error)
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.danger)
                    }
                    if let importMessage {
                        SettingsResultText(text: importMessage, isError: importFailed)
                    }
                }
                .padding(14)
            }
        }
        .onAppear(perform: reload)
    }

    private func addRow() {
        guard rows.last.map({ !isBlank($0.key) || !isBlank($0.value) }) ?? true else { return }
        withAnimation(.easeInOut(duration: 0.2)) { rows.append(MacroRow(key: "", value: "")) }
    }

    @ViewBuilder
    private func invalidOutline(_ row: MacroRow, empty: Bool, tokens: Tokens) -> some View {
        if empty && incomplete.contains(row.id) {
            RoundedRectangle(cornerRadius: 5).stroke(tokens.danger, lineWidth: 1.5)
        }
    }

    private func reload() {
        rows = state.macros.sorted { $0.key < $1.key }.map { MacroRow(key: $0.key, value: $0.value, saved: $0.key) }
        rows.append(MacroRow(key: "", value: ""))
        incomplete = []
    }

    private func delete(_ row: MacroRow) {
        withAnimation(.easeInOut(duration: 0.2)) { rows.removeAll { $0.id == row.id } }
        if rows.isEmpty { rows.append(MacroRow(key: "", value: "")) }
        guard let saved = row.saved else { return }
        do {
            try state.saveMacros(state.macros.filter { $0.key != saved }.map { (key: $0.key, value: $0.value) })
            error = nil
        } catch {
            self.error = error.localizedDescription
            reload()
        }
    }

    private func save() {
        var filled: [(key: String, value: String)] = []
        var bad: Set<UUID> = []
        var firstBad = 0
        for (index, row) in rows.enumerated() {
            let (noKey, noValue) = (isBlank(row.key), isBlank(row.value))
            if noKey != noValue {
                bad.insert(row.id)
                if firstBad == 0 { firstBad = index + 1 }
            } else if !noKey {
                filled.append((key: row.key, value: row.value))
            }
        }
        incomplete = bad
        guard bad.isEmpty else {
            error = UIStrings.tr("macro.rowIncomplete", String(firstBad))
            return
        }
        do {
            try state.saveMacros(filled)
            error = nil
            reload()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
