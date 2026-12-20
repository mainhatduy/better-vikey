import AppKit
import EVKeyKit
import SwiftUI

/// Menu bar popup: compact 260pt panel with mode switch, inline 4-way input method, encoding, and shortcuts.
struct PopupView: View {
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    private static let inputChoices: [ChoiceOption<InputKind>] = [
        ChoiceOption(value: .telex, label: "Telex"),
        ChoiceOption(value: .vni, label: "VNI"),
        ChoiceOption(value: .simpleTelex1, label: "ST1"),
        ChoiceOption(value: .simpleTelex2, label: "ST2"),
    ]

    private static var tableChoices: [ChoiceOption<CodeTable>] {
        [
            ChoiceOption(value: .unicode, label: "Unicode"),
            ChoiceOption(value: .tcvn3, label: "TCVN3"),
            ChoiceOption(value: .vniWindows, label: "VNI"),
            ChoiceOption(value: .unicodeCompound, label: UIStrings.tr("codeTable.unicodeCompound")),
        ]
    }

    var body: some View {
        let tokens = Tokens(scheme)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                LogoMark(letter: state.isEnglish ? "E" : "V", size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(UIStrings.tr("popup.header"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.fg)
                    Text(state.isEnglish ? UIStrings.tr("hero.english") : currentLabel(Self.inputChoices, state.settings.inputType))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.fgMuted)
                }
                Spacer(minLength: 6)
                Toggle("", isOn: vietnameseBinding)
                    .labelsHidden()
                    .toggleStyle(SettingsSwitchStyle())
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 6)

            if let app = excludedApp {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.warning)
                    Text(UIStrings.tr("popup.excluded", app))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.fg)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(tokens.warning.opacity(0.12), in: Capsule())
                .padding(.horizontal, 6)
                .padding(.bottom, 4)
            }

            SettingsSegmented(choices: Self.inputChoices, selection: state.binding(\.inputType))
                .padding(.horizontal, 6)
                .padding(.vertical, 4)

            Rectangle().fill(tokens.separator).frame(height: 1).padding(.horizontal, 8).padding(.vertical, 3)

            PopupChoiceSection(title: UIStrings.tr("popup.codeTable"), systemImage: "textformat.abc", choices: Self.tableChoices, selected: state.settings.codeTable) { table in
                state.updateSettings { $0.codeTable = table }
            }

            Rectangle().fill(tokens.separator).frame(height: 1).padding(.horizontal, 8).padding(.vertical, 3)

            PopupRow(title: UIStrings.tr("popup.macros"), systemImage: "text.badge.plus") { openSettings(.macro) }
            PopupRow(title: UIStrings.tr("popup.controlPanel"), systemImage: "gearshape", hint: "⌘,") { openSettings(nil) }
            PopupRow(title: UIStrings.tr("popup.quit"), systemImage: "power", hint: "⌘Q") { NSApp.terminate(nil) }
        }
        .padding(6)
        .frame(width: 248)
        .glassSurface(cornerRadius: 12)
        .padding(6)
        .frame(width: 260)
        .fixedSize(horizontal: false, vertical: true)
        .background(shortcuts)
        .noFocusRing()
    }

    private var vietnameseBinding: Binding<Bool> {
        Binding(get: { !state.isEnglish }, set: { state.setEnglish(!$0) })
    }

    private var excludedApp: String? {
        guard let app = state.lastApp, state.settings.excludedAppsMacos.contains(app.bundleID) else { return nil }
        return app.name
    }

    private func currentLabel<V: Hashable>(_ choices: [ChoiceOption<V>], _ value: V) -> String {
        choices.first { $0.value == value }?.label ?? ""
    }

    private func openSettings(_ tab: SettingsTab?) {
        PopupController.shared.hide()
        SettingsWindowController.shared.show(tab: tab)
    }

    private var shortcuts: some View {
        VStack {
            Button("") { openSettings(nil) }
                .keyboardShortcut(",", modifiers: .command)
            Button("") { NSApp.terminate(nil) }
                .keyboardShortcut("q", modifiers: .command)
            Button("") { PopupController.shared.hide() }
                .keyboardShortcut(.cancelAction)
        }
        .frame(width: 0, height: 0)
        .clipped()
        .opacity(0)
    }
}
