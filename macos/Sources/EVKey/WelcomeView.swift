import EVKeyKit
import SwiftUI

/// First-open card over Bảng điều khiển: pick the input method, see the toggle hotkey, try typing. Same three steps as
/// the Windows welcome screen. The caller decides when it shows (see `WelcomeView.seen`) and what closing does.
struct WelcomeView: View {
    /// UserDefaults flag, set once the card was closed. Same name as the Windows `localStorage` key.
    static let seenKey = "evkey-welcomed"

    static var seen: Bool {
        get { UserDefaults.standard.bool(forKey: seenKey) }
        set { UserDefaults.standard.set(newValue, forKey: seenKey) }
    }

    let onClose: () -> Void
    @ObservedObject private var state = AppState.shared
    @State private var tryText = ""
    @FocusState private var tryFocused: Bool
    @Environment(\.colorScheme) private var scheme

    private static let inputChoices: [ChoiceOption<InputKind>] = [
        ChoiceOption(value: .telex, label: "Telex"),
        ChoiceOption(value: .vni, label: "VNI"),
        ChoiceOption(value: .simpleTelex1, label: "Simple Telex 1"),
        ChoiceOption(value: .simpleTelex2, label: "Simple Telex 2"),
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
            card
        }
        .onAppear { tryFocused = true }
        // The try field has focus and eats Esc before the Skip button's cancel shortcut sees it.
        .onExitCommand(perform: onClose)
    }

    private var card: some View {
        let tokens = Tokens(scheme)
        return VStack(spacing: 6) {
            LogoMark(letter: "V", size: 48)
            Text(UIStrings.misc("welcome.title"))
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(tokens.fg)
                .padding(.top, 6)
            Text(UIStrings.misc("welcome.sub"))
                .font(.system(size: 12.5))
                .foregroundStyle(tokens.fgMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)

            if !state.accessibilityTrusted {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(tokens.warning)
                    SettingsRowLabel(title: UIStrings.tr("typing.access.missing"), subtitle: UIStrings.tr("typing.access.missingDetail"))
                    Spacer(minLength: 8)
                    Button(UIStrings.tr("common.openSettings"), action: state.openAccessibilitySettings)
                        .buttonStyle(PressButtonStyle(primary: true))
                }
                .padding(10)
                .settingsBlock()
                .padding(.bottom, 6)
            }

            VStack(alignment: .leading, spacing: 16) {
                step(1, title: UIStrings.misc("welcome.stepInput")) {
                    SettingsDropdown(choices: Self.inputChoices, selection: state.binding(\.inputType))
                }
                step(2, title: UIStrings.misc("welcome.stepToggle")) {
                    Text(hotkeyLine)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                step(3, title: UIStrings.misc("welcome.stepTry")) {
                    TextField(tryPlaceholder, text: $tryText, axis: .vertical)
                        .lineLimit(2...4)
                        .textFieldStyle(.roundedBorder)
                        .focused($tryFocused)
                }
            }
            .padding(.top, 6)

            HStack {
                Spacer()
                Button(UIStrings.misc("welcome.skip"), action: onClose)
                    .buttonStyle(PressButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button(UIStrings.misc("welcome.start"), action: onClose)
                    .buttonStyle(PressButtonStyle(primary: true))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 18)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .frame(width: 420)
        .background(tokens.window, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tokens.cardBorder, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
    }

    private var hotkeyLine: String {
        let hotkey = state.settings.toggleHotkey
        if hotkey == "none" { return UIStrings.misc("welcome.toggleNone") }
        return UIStrings.misc("welcome.toggleLine", HotkeyChord.label(hotkey))
    }

    private var tryPlaceholder: String {
        UIStrings.misc(state.settings.inputType == .vni ? "welcome.tryVni" : "welcome.tryTelex")
    }

    /// A numbered step: the number badge on the left, bold title and the control on the right.
    private func step<Content: View>(
        _ number: Int, title: String, @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(Tokens(scheme).primaryFg)
                .frame(width: 22, height: 22)
                .background(Tokens(scheme).primary, in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(minHeight: 28, alignment: .leading)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
