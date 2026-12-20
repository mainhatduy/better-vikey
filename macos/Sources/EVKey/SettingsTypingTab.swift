import EVKeyKit
import SwiftUI

/// Typing tab: flat status row, core typing & hotkey controls, and advanced options.
struct SettingsTypingTab: View {
    @ObservedObject private var state = AppState.shared
    @State private var recorder: String?
    @Environment(\.colorScheme) private var scheme

    private static let inputChoices: [ChoiceOption<InputKind>] = [
        ChoiceOption(value: .telex, label: "Telex"),
        ChoiceOption(value: .vni, label: "VNI"),
        ChoiceOption(value: .simpleTelex1, label: "Simple Telex 1"),
        ChoiceOption(value: .simpleTelex2, label: "Simple Telex 2"),
    ]

    private static var toneChoices: [ChoiceOption<TonePlacement>] {
        [
            ChoiceOption(value: .new, label: UIStrings.tr("typing.tone.modern")),
            ChoiceOption(value: .old, label: UIStrings.tr("typing.tone.classic")),
        ]
    }

    private static var tableChoices: [ChoiceOption<CodeTable>] {
        [
            ChoiceOption(value: .unicode, label: "Unicode"),
            ChoiceOption(value: .tcvn3, label: "TCVN3"),
            ChoiceOption(value: .vniWindows, label: "VNI Windows"),
            ChoiceOption(value: .unicodeCompound, label: UIStrings.tr("codeTable.unicodeCompound")),
        ]
    }

    private static var tempOffChoices: [ChoiceOption<TempOffKey>] {
        [
            ChoiceOption(value: .none, label: UIStrings.tr("keys.tempOff.none")),
            ChoiceOption(value: .ctrl, label: "⌃"),
            ChoiceOption(value: .alt, label: "⌥"),
        ]
    }

    private var inputLabel: String {
        Self.inputChoices.first { $0.value == state.settings.inputType }?.label ?? ""
    }

    private var vietnameseBinding: Binding<Bool> {
        Binding(get: { !state.isEnglish }, set: { state.setEnglish(!$0) })
    }

    var body: some View {
        let tokens = Tokens(scheme)
        SettingsPage(title: UIStrings.tr("tab.typing")) {
            statusRow(tokens: tokens)

            SettingsGroup {
                SettingsMenuRow(
                    title: UIStrings.tr("typing.inputMethod"),
                    choices: Self.inputChoices,
                    selection: state.binding(\.inputType))

                SettingsHotkeyRow(
                    id: "toggle",
                    title: UIStrings.tr("keys.toggle"),
                    subtitle: "",
                    chord: state.binding(\.toggleHotkey),
                    recorder: $recorder,
                    others: [state.settings.translateHotkey, state.settings.actionHotkey],
                    conflictNames: [
                        state.settings.translateHotkey: UIStrings.tr("translate.hotkey"),
                        state.settings.actionHotkey: UIStrings.tr("actions.hotkey"),
                    ],
                    allowsModifierOnly: true)

                SettingsCard {
                    SettingsToggleLine(
                        title: UIStrings.tr("smart.spellCheck"),
                        isOn: state.binding(\.checkSpelling))
                    RevealGroup(isShown: state.settings.checkSpelling) {
                        SettingsDivider()
                        SettingsToggleLine(
                            title: UIStrings.tr("smart.restore"),
                            isOn: state.binding(\.restoreIfWrongSpelling))
                    }
                }

                SettingsToggleRow(
                    title: UIStrings.tr("smart.english"),
                    beta: true,
                    isOn: state.binding(\.restoreEnglish))

                SettingsToggleRow(
                    title: UIStrings.tr("smart.perApp"),
                    isOn: state.binding(\.rememberAppMode))

                SettingsToggleRow(
                    title: UIStrings.tr("smart.escUndo"),
                    isOn: state.binding(\.undoWord))

                capitalizeCard(tokens: tokens)
            }

            SettingsAdvanced(pane: "typing") {
                SettingsHeading(UIStrings.tr("typing.toneHeading"))
                SettingsGroup {
                    SettingsChoiceRow(
                        title: UIStrings.tr("typing.tonePlacement"),
                        choices: Self.toneChoices,
                        selection: state.binding(\.tonePlacement))
                    SettingsMenuRow(
                        title: UIStrings.tr("typing.codeTable"),
                        choices: Self.tableChoices,
                        selection: state.binding(\.codeTable))
                    SettingsToggleRow(
                        title: UIStrings.tr("typing.freeTone"),
                        isOn: state.binding(\.freeMark))
                    SettingsChoiceRow(
                        title: UIStrings.tr("keys.tempOff"),
                        choices: Self.tempOffChoices,
                        selection: state.binding(\.tempOffKey))
                }

                SettingsHeading(UIStrings.tr("smart.quickTyping"))
                SettingsGroup {
                    RevealGroup(isShown: state.settings.inputType != .vni) {
                        SettingsToggleRow(
                            title: UIStrings.tr("smart.quickTelex"),
                            subtitle: "cc→ch, gg→gi, kk→kh, nn→ng, qq→qu, pp→ph, tt→th",
                            isOn: state.binding(\.quickTelex))
                    }
                    SettingsToggleRow(
                        title: UIStrings.tr("smart.quickStart"),
                        subtitle: "f→ph, j→gi, w→qu",
                        isOn: state.binding(\.quickStartConsonant))
                    SettingsToggleRow(
                        title: UIStrings.tr("smart.quickEnd"),
                        subtitle: "g→ng, h→nh, k→ch",
                        isOn: state.binding(\.quickEndConsonant))
                    SettingsCard {
                        SettingsToggleLine(
                            title: UIStrings.tr("smart.customConsonants"),
                            isOn: state.binding(\.allowConsonantZfwj))
                        RevealGroup(isShown: state.settings.allowConsonantZfwj) {
                            SettingsDivider()
                            SettingsConsonantChips()
                        }
                    }
                }

                SettingsHeading(UIStrings.tr("smart.english"))
                SettingsGroup {
                    SettingsCard {
                        SettingsToggleLine(
                            title: UIStrings.tr("smart.englishUndo"),
                            isOn: state.binding(\.undoEnglishRestore))
                        SettingsDivider()
                        SettingsWordListLine(
                            title: UIStrings.tr("smart.englishExtra"),
                            subtitle: "",
                            placeholder: "rust react",
                            keyPath: \.englishWordsExtra)
                        SettingsDivider()
                        SettingsWordListLine(
                            title: UIStrings.tr("smart.englishExcluded"),
                            subtitle: "",
                            placeholder: "was",
                            keyPath: \.englishWordsExcluded)
                    }
                }
            }
        }
    }

    private func statusRow(tokens: Tokens) -> some View {
        HStack(spacing: 12) {
            LogoMark(letter: state.isEnglish ? "E" : "V", size: 36)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(state.isEnglish ? UIStrings.tr("hero.english") : UIStrings.tr("hero.vietnamese", inputLabel))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tokens.fg)
                    if state.settings.toggleHotkey != "none" {
                        Text(HotkeyChord.label(state.settings.toggleHotkey))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(tokens.fgMuted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tokens.control, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                }
                HStack(spacing: 6) {
                    Circle()
                        .fill(state.accessibilityTrusted ? tokens.success : tokens.warning)
                        .frame(width: 7, height: 7)
                    Text(state.accessibilityTrusted ? UIStrings.tr("typing.access.granted") : UIStrings.tr("typing.access.missing"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.fgMuted)
                    if !state.accessibilityTrusted {
                        Button(UIStrings.tr("common.openSettings"), action: state.openAccessibilitySettings)
                            .buttonStyle(PressButtonStyle())
                            .pointerCursor()
                    }
                }
            }
            Spacer(minLength: 12)
            Toggle("", isOn: vietnameseBinding)
                .labelsHidden()
                .toggleStyle(SettingsSwitchStyle(large: true))
        }
        .padding(14)
        .settingsBlock()
    }

    private func capitalizeCard(tokens: Tokens) -> some View {
        SettingsCard {
            SettingsToggleLine(
                title: UIStrings.tr("smart.autoCapitalize"),
                isOn: state.binding(\.upperCaseFirstChar))
            RevealGroup(isShown: state.settings.upperCaseFirstChar) {
                SettingsDivider()
                HStack(spacing: 6) {
                    pillToggle(UIStrings.tr("smart.capsPunct"), isOn: state.binding(\.upperCaseAfterPunct), tokens: tokens)
                    pillToggle(UIStrings.tr("smart.capsEnter"), isOn: state.binding(\.upperCaseAfterEnter), tokens: tokens)
                    pillToggle(UIStrings.tr("smart.capsFirst"), isOn: state.binding(\.upperCaseFirstLetter), tokens: tokens)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
    }

    private func pillToggle(_ title: String, isOn: Binding<Bool>, tokens: Tokens) -> some View {
        let active = isOn.wrappedValue
        return Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(active ? tokens.primaryFg : tokens.fgMuted)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(active ? tokens.primary : tokens.control, in: Capsule())
        }
        .buttonStyle(PressButtonStyle(chrome: false))
        .pointerCursor()
    }
}
