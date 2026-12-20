import AppKit
import EVKeyKit
import SwiftUI

/// Menu bar popup: 256pt dynamic-height popover with native switch, 4-way segmented input picker, encoding disclosure, and actions.
struct PopupView: View {
    @ObservedObject private var state = AppState.shared

    private static let inputChoices: [(InputKind, String)] = [
        (.telex, "Telex"),
        (.vni, "VNI"),
        (.simpleTelex1, "ST1"),
        (.simpleTelex2, "ST2"),
    ]

    private static var tableChoices: [ChoiceOption<CodeTable>] {
        [
            ChoiceOption(value: .unicode, label: "Unicode"),
            ChoiceOption(value: .tcvn3, label: "TCVN3"),
            ChoiceOption(value: .vniWindows, label: "VNI Windows"),
            ChoiceOption(value: .unicodeCompound, label: UIStrings.tr("codeTable.unicodeCompound")),
        ]
    }

    private static let languageChoices: [ChoiceOption<UILanguage>] = [
        ChoiceOption(value: .vi, label: "Tiếng Việt"),
        ChoiceOption(value: .en, label: "English"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.sm) {
                LogoMark(letter: state.isEnglish ? "E" : "V", size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(UIStrings.tr("popup.header"))
                        .font(.headline)
                    Text(state.isEnglish ? UIStrings.tr("hero.english") : currentInputLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: Space.xs)
                Toggle("", isOn: vietnameseBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .padding(.horizontal, Space.sm)
            .padding(.vertical, Space.xs)

            if let app = excludedApp {
                HStack(spacing: Space.xs) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Text(UIStrings.tr("popup.excluded", app))
                        .font(.caption)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.horizontal, Space.sm)
                .padding(.vertical, Space.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: Capsule())
                .padding(.horizontal, Space.xs)
            }

            Picker("", selection: state.binding(\.inputType)) {
                ForEach(Self.inputChoices, id: \.0) { kind, label in
                    Text(label).tag(kind)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .padding(.horizontal, Space.xs)
            .padding(.vertical, Space.xs)

            Divider()
                .padding(.horizontal, Space.sm)

            PopupChoiceSection(
                title: UIStrings.tr("popup.codeTable"),
                systemImage: "textformat.abc",
                choices: Self.tableChoices,
                selected: state.settings.codeTable
            ) { table in
                state.updateSettings { $0.codeTable = table }
            }

            PopupChoiceSection(
                title: UIStrings.tr("system.uiLanguage"),
                systemImage: "globe",
                choices: Self.languageChoices,
                selected: state.settings.uiLanguage
            ) { language in
                state.updateSettings { $0.uiLanguage = language }
            }

            Divider()
                .padding(.horizontal, Space.sm)

            PopupRow(title: UIStrings.tr("popup.macros"), systemImage: "text.badge.plus") { openSettings(.macro) }
            PopupRow(title: UIStrings.tr("popup.controlPanel"), systemImage: "gearshape", hint: "⌘,") { openSettings(nil) }
            PopupRow(title: UIStrings.tr("popup.quit"), systemImage: "power", hint: "⌘Q") { NSApp.terminate(nil) }
        }
        .padding(Space.sm)
        .frame(width: 256)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(PopoverSurfaceModifier())
        .background(shortcuts)
        .noFocusRing()
    }

    private var vietnameseBinding: Binding<Bool> {
        Binding(get: { !state.isEnglish }, set: { state.setEnglish(!$0) })
    }

    private var currentInputLabel: String {
        Self.inputChoices.first { $0.0 == state.settings.inputType }?.1 ?? ""
    }

    private var excludedApp: String? {
        guard let app = state.lastApp else { return nil }
        let canonical = SpotlightDetector.canonicalBundleID(for: app.bundleID) ?? app.bundleID
        let excluded = state.settings.excludedAppsMacos.contains {
            (SpotlightDetector.canonicalBundleID(for: $0) ?? $0)
                .caseInsensitiveCompare(canonical) == .orderedSame
        }
        guard excluded else { return nil }
        return SpotlightDetector.isSpotlightBundleID(canonical) ? SpotlightDetector.canonicalAppName : app.name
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
        .opacity(0)
        .allowsHitTesting(false)
    }
}

private struct PopoverSurfaceModifier: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        if DebugOptions.screenshotPath != nil {
            content
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.95), in: shape)
                .overlay {
                    shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                }
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                }
        }
    }
}
