import EVKeyKit
import SwiftUI

/// First-open card over Settings: pick input method, see toggle hotkey, try typing.
struct WelcomeView: View {
    static let seenKey = "evkey-welcomed"

    static var seen: Bool {
        get { UserDefaults.standard.bool(forKey: seenKey) }
        set { UserDefaults.standard.set(newValue, forKey: seenKey) }
    }

    let onClose: () -> Void
    @ObservedObject private var state = AppState.shared
    @State private var tryText = ""
    @FocusState private var tryFocused: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
            card
        }
        .onAppear { tryFocused = true }
        .onExitCommand(perform: onClose)
    }

    private var card: some View {
        VStack(spacing: Space.sm) {
            HStack {
                Spacer()
                Picker("", selection: state.binding(\.uiLanguage)) {
                    Text("Tiếng Việt").tag(UILanguage.vi)
                    Text("English").tag(UILanguage.en)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
                .fixedSize()
            }

            LogoMark(letter: "V", size: 44)

            Text(UIStrings.misc("welcome.title"))
                .font(.title2.bold())
                .padding(.top, Space.xs)

            Text(UIStrings.misc("welcome.sub"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.bottom, Space.sm)

            if !state.accessibilityTrusted {
                HStack(spacing: Space.md) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(UIStrings.tr("typing.access.missing"))
                            .font(.headline)
                        Text(UIStrings.tr("typing.access.missingDetail"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: Space.sm)
                    Button(UIStrings.tr("common.openSettings"), action: state.openAccessibilitySettings)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
                .padding(Space.md)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            VStack(alignment: .leading, spacing: Space.lg) {
                step(1, title: UIStrings.misc("welcome.stepInput")) {
                    Picker("", selection: state.binding(\.inputType)) {
                        Text("Telex").tag(InputKind.telex)
                        Text("VNI").tag(InputKind.vni)
                        Text("Simple Telex 1").tag(InputKind.simpleTelex1)
                        Text("Simple Telex 2").tag(InputKind.simpleTelex2)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }

                step(2, title: UIStrings.misc("welcome.stepToggle")) {
                    Text(hotkeyLine)
                        .font(.body)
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
            .padding(.top, Space.xs)

            HStack {
                Spacer()
                Button(UIStrings.misc("welcome.skip"), action: onClose)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Button(UIStrings.misc("welcome.start"), action: onClose)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, Space.lg)
        }
        .padding(Space.xxl)
        .frame(width: 420)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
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

    private func step<Content: View>(
        _ number: Int, title: String, @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: Space.md) {
            Text("\(number)")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .background(.quaternary, in: Circle())
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title)
                    .font(.headline)
                content()
            }
        }
    }
}
