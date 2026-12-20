import EVKeyKit
import SwiftUI

/// Typing tab: native grouped Form with status, input method, smart typing, and collapsible advanced options.
struct SettingsTypingTab: View {
    @ObservedObject private var state = AppState.shared
    @State private var recorder: String?
    @State private var showAdvanced = false

    private var inputLabel: String {
        switch state.settings.inputType {
        case .telex: "Telex"
        case .vni: "VNI"
        case .simpleTelex1: "Simple Telex 1"
        case .simpleTelex2: "Simple Telex 2"
        }
    }

    private var vietnameseBinding: Binding<Bool> {
        Binding(get: { !state.isEnglish }, set: { state.setEnglish(!$0) })
    }

    var body: some View {
        Form {
            Section {
                statusRow

                Picker(UIStrings.tr("typing.inputMethod"), selection: state.binding(\.inputType)) {
                    Text("Telex").tag(InputKind.telex)
                    Text("VNI").tag(InputKind.vni)
                    Text("Simple Telex 1").tag(InputKind.simpleTelex1)
                    Text("Simple Telex 2").tag(InputKind.simpleTelex2)
                }
                .pickerStyle(.menu)

                SettingsHotkeyRow(
                    id: "toggle",
                    title: UIStrings.tr("keys.toggle"),
                    chord: state.binding(\.toggleHotkey),
                    recorder: $recorder,
                    allowsModifierOnly: true
                )
            }

            Section(UIStrings.tr("smart.heading")) {
                Toggle(UIStrings.tr("smart.spellCheck"), isOn: state.binding(\.checkSpelling))

                if state.settings.checkSpelling {
                    Toggle(UIStrings.tr("smart.restore"), isOn: state.binding(\.restoreIfWrongSpelling))
                }

                Toggle(isOn: state.binding(\.restoreEnglish)) {
                    HStack(spacing: Space.xs) {
                        Text(UIStrings.tr("smart.english"))
                        Text("Beta")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(.quaternary, in: Capsule())
                    }
                }

                Toggle(UIStrings.tr("smart.perApp"), isOn: state.binding(\.rememberAppMode))
                Toggle(UIStrings.tr("smart.escUndo"), isOn: state.binding(\.undoWord))

                VStack(alignment: .leading, spacing: Space.sm) {
                    Toggle(UIStrings.tr("smart.autoCapitalize"), isOn: state.binding(\.upperCaseFirstChar))
                    if state.settings.upperCaseFirstChar {
                        HStack(spacing: Space.sm) {
                            capChip(UIStrings.tr("smart.capsPunct"), isOn: state.binding(\.upperCaseAfterPunct))
                            capChip(UIStrings.tr("smart.capsEnter"), isOn: state.binding(\.upperCaseAfterEnter))
                            capChip(UIStrings.tr("smart.capsFirst"), isOn: state.binding(\.upperCaseFirstLetter))
                        }
                    }
                }
            }

            Section {
                DisclosureGroup(UIStrings.misc("advanced"), isExpanded: $showAdvanced) {
                    Picker(UIStrings.tr("typing.tonePlacement"), selection: state.binding(\.tonePlacement)) {
                        Text(UIStrings.tr("typing.tone.modern")).tag(TonePlacement.new)
                        Text(UIStrings.tr("typing.tone.classic")).tag(TonePlacement.old)
                    }
                    .pickerStyle(.segmented)

                    Picker(UIStrings.tr("typing.codeTable"), selection: state.binding(\.codeTable)) {
                        Text("Unicode").tag(CodeTable.unicode)
                        Text("TCVN3").tag(CodeTable.tcvn3)
                        Text("VNI Windows").tag(CodeTable.vniWindows)
                        Text(UIStrings.tr("codeTable.unicodeCompound")).tag(CodeTable.unicodeCompound)
                    }
                    .pickerStyle(.menu)

                    Toggle(UIStrings.tr("typing.freeTone"), isOn: state.binding(\.freeMark))

                    Picker(UIStrings.tr("keys.tempOff"), selection: state.binding(\.tempOffKey)) {
                        Text(UIStrings.tr("keys.tempOff.none")).tag(TempOffKey.none)
                        Text("⌃").tag(TempOffKey.ctrl)
                        Text("⌥").tag(TempOffKey.alt)
                    }
                    .pickerStyle(.segmented)

                    if state.settings.inputType != .vni {
                        Toggle(isOn: state.binding(\.quickTelex)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(UIStrings.tr("smart.quickTelex"))
                                Text("cc→ch, gg→gi, kk→kh, nn→ng, qq→qu, pp→ph, tt→th")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Toggle(isOn: state.binding(\.quickStartConsonant)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(UIStrings.tr("smart.quickStart"))
                            Text("f→ph, j→gi, w→qu")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Toggle(isOn: state.binding(\.quickEndConsonant)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(UIStrings.tr("smart.quickEnd"))
                            Text("g→ng, h→nh, k→ch")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Toggle(UIStrings.tr("smart.customConsonants"), isOn: state.binding(\.allowConsonantZfwj))
                    if state.settings.allowConsonantZfwj {
                        SettingsConsonantChips()
                    }

                    Toggle(UIStrings.tr("smart.englishUndo"), isOn: state.binding(\.undoEnglishRestore))
                    SettingsWordListLine(
                        title: UIStrings.tr("smart.englishExtra"),
                        placeholder: "rust react",
                        keyPath: \.englishWordsExtra
                    )
                    SettingsWordListLine(
                        title: UIStrings.tr("smart.englishExcluded"),
                        placeholder: "was",
                        keyPath: \.englishWordsExcluded
                    )
                }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }

    private var statusRow: some View {
        HStack(spacing: Space.md) {
            LogoMark(letter: state.isEnglish ? "E" : "V", size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.isEnglish ? UIStrings.tr("hero.english") : UIStrings.tr("hero.vietnamese", inputLabel))
                    .font(.headline)
                HStack(spacing: Space.xs) {
                    Circle()
                        .fill(state.accessibilityTrusted ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(state.accessibilityTrusted ? UIStrings.tr("typing.access.granted") : UIStrings.tr("typing.access.missing"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    if !state.accessibilityTrusted {
                        Button(UIStrings.tr("common.openSettings"), action: state.openAccessibilitySettings)
                            .controlSize(.small)
                    }
                }
            }
            Spacer(minLength: Space.sm)
            Toggle("", isOn: vietnameseBinding)
                .labelsHidden()
        }
    }

    private func capChip(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .toggleStyle(.checkbox)
            .controlSize(.small)
    }
}
