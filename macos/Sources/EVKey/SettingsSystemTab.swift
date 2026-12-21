import AppKit
import EVKeyKit
import SwiftUI

/// System tab: native grouped Form with General settings and collapsible Advanced (config folder, backup, reset).
struct SettingsSystemTab: View {
    @ObservedObject private var state = AppState.shared
    @ObservedObject private var appearance = GlassAppearance.shared
    @State private var showAdvanced = false

    var body: some View {
        Form {
            Section(UIStrings.tr("system.generalHeading")) {
                Picker(UIStrings.tr("glass.theme"), selection: $appearance.theme) {
                    ForEach(GlassAppearance.Theme.allCases) { theme in
                        Text(theme.label).tag(theme)
                    }
                }
                .pickerStyle(.segmented)

                Picker(UIStrings.tr("system.uiLanguage"), selection: state.binding(\.uiLanguage)) {
                    Text("Tiếng Việt").tag(UILanguage.vi)
                    Text("English").tag(UILanguage.en)
                }
                .pickerStyle(.segmented)

                Toggle(
                    UIStrings.tr("system.launchAtLogin"),
                    isOn: Binding(
                        get: { state.autostart },
                        set: { value in
                            state.perform {
                                try state.setAutostart(value)
                                if value && state.autostartRequiresApproval {
                                    promptLoginItemsApproval(openSettings: state.openLoginItemsSettings)
                                }
                            }
                        }
                    )
                )

                if state.autostartRequiresApproval {
                    HStack(alignment: .center, spacing: Space.sm) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(UIStrings.tr("system.launchAtLogin.requiresApproval"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(UIStrings.tr("common.openSettings")) {
                            state.openLoginItemsSettings()
                        }
                        .controlSize(.small)
                    }
                }

                Picker(UIStrings.tr("system.speakOnSwitch"), selection: state.binding(\.toggleSoundMode)) {
                    Text(UIStrings.tr("system.soundMode.off")).tag(ToggleSoundMode.off)
                    Text(UIStrings.tr("system.soundMode.single")).tag(ToggleSoundMode.single)
                    Text(UIStrings.tr("system.soundMode.perLanguage")).tag(ToggleSoundMode.perLanguage)
                }

                if state.settings.toggleSoundMode == .single {
                    HStack {
                        Spacer()
                        Button(UIStrings.tr("system.soundPreview.shared")) {
                            state.previewSwitchSound(.shared)
                        }
                        .controlSize(.small)
                    }
                } else if state.settings.toggleSoundMode == .perLanguage {
                    HStack(spacing: Space.sm) {
                        Spacer()
                        Button(UIStrings.tr("system.soundPreview.vi")) {
                            state.previewSwitchSound(.vietnamese)
                        }
                        .controlSize(.small)
                        Button(UIStrings.tr("system.soundPreview.en")) {
                            state.previewSwitchSound(.english)
                        }
                        .controlSize(.small)
                    }
                }

                if state.settings.toggleSoundMode != .off {
                    Toggle(
                        UIStrings.tr("system.soundOnAppSwitch"),
                        isOn: state.binding(\.toggleSoundOnAppSwitch)
                    )
                }
            }

            Section {
                DisclosureGroup(UIStrings.misc("advanced"), isExpanded: $showAdvanced) {
                    LabeledContent(UIStrings.tr("system.configFiles")) {
                        HStack(spacing: Space.sm) {
                            Text(state.configDir)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            Button(UIStrings.tr("system.openFolder"), action: state.openConfigDir)
                        }
                    }

                    SettingsBackupSection()

                    HStack {
                        Spacer()
                        Button(UIStrings.tr("system.reset"), role: .destructive) {
                            if confirmResetConfig() { state.perform { try state.resetConfig() } }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .onAppear { state.refreshAutostart() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshAutostart()
        }
    }
}

@MainActor
private func promptLoginItemsApproval(openSettings: () -> Void) {
    let alert = NSAlert()
    alert.messageText = UIStrings.tr("system.launchAtLogin")
    alert.informativeText = UIStrings.tr("system.launchAtLogin.requiresApproval")
    alert.alertStyle = .informational
    alert.addButton(withTitle: UIStrings.tr("common.openSettings"))
    alert.addButton(withTitle: UIStrings.tr("common.cancel"))
    if alert.runModal() == .alertFirstButtonReturn {
        openSettings()
    }
}

/// Asks before the config is replaced by defaults. Returns true when the user confirms.
@MainActor
func confirmResetConfig() -> Bool {
    let alert = NSAlert()
    alert.messageText = UIStrings.tr("system.reset.title")
    alert.informativeText = UIStrings.tr("system.reset.message")
    alert.alertStyle = .warning
    alert.addButton(withTitle: UIStrings.tr("system.reset.confirm"))
    alert.addButton(withTitle: UIStrings.tr("common.cancel"))
    return alert.runModal() == .alertFirstButtonReturn
}
