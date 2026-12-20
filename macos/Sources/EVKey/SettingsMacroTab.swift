import EVKeyKit
import SwiftUI

/// Macros tab: native grouped Form with case matching, 2-column macro rows, and action bar.
struct SettingsMacroTab: View {
    @ObservedObject private var state = AppState.shared
    @State private var rows: [MacroRow] = []
    @State private var error: String?
    @State private var importMessage: String?
    @State private var importFailed = false
    @State private var incomplete: Set<UUID> = []

    private struct MacroRow: Identifiable {
        let id = UUID()
        var key: String
        var value: String
        var saved: String?
    }

    private func isBlank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        Form {
            Section {
                Toggle(UIStrings.tr("smart.macroCase"), isOn: state.binding(\.autoCapsMacro))
            }

            Section {
                ForEach($rows) { $row in
                    HStack(spacing: Space.sm) {
                        TextField("", text: $row.key, prompt: Text(UIStrings.tr("macro.key")))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .overlay(invalidOutline(row, empty: isBlank(row.key)))
                            .frame(width: 140)
                        TextField("", text: $row.value, prompt: Text(UIStrings.tr("macro.value")))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .overlay(invalidOutline(row, empty: isBlank(row.value)))
                        Button {
                            delete(row)
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(UIStrings.tr("macro.delete"))
                    }
                }

                HStack(spacing: Space.sm) {
                    Button(UIStrings.tr("macro.add"), action: addRow)
                    SettingsMacroImportButton(
                        onImported: { count in
                            importMessage = UIStrings.misc("macroImport.done", count)
                            importFailed = false
                            reload()
                        },
                        onFailed: { message in
                            importMessage = message
                            importFailed = true
                        }
                    )
                    Spacer()
                    Button(UIStrings.tr("macro.save"), action: save)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }

                if let error {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
                if let importMessage {
                    Text(importMessage)
                        .font(.callout)
                        .foregroundStyle(importFailed ? .red : .secondary)
                }
            } header: {
                Text(UIStrings.tr("tab.macro"))
            } footer: {
                Text("{date}  {time}  {clipboard}  {cursor}")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .onAppear(perform: reload)
    }

    private func addRow() {
        guard rows.last.map({ !isBlank($0.key) || !isBlank($0.value) }) ?? true else { return }
        withAnimation(.easeInOut(duration: 0.2)) { rows.append(MacroRow(key: "", value: "")) }
    }

    @ViewBuilder
    private func invalidOutline(_ row: MacroRow, empty: Bool) -> some View {
        if empty && incomplete.contains(row.id) {
            RoundedRectangle(cornerRadius: 5).stroke(Color.red, lineWidth: 1.5)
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
