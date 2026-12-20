import AppKit
import EVKeyKit
import SwiftUI

/// Excluded apps tab: clean app list with name, muted monospace bundle ID, and delete button.
struct SettingsAppsTab: View {
    @ObservedObject private var state = AppState.shared
    @State private var manualBundleID = ""
    @State private var notice: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let tokens = Tokens(scheme)
        SettingsPage(title: UIStrings.tr("tab.apps")) {
            SettingsGroup {
                if !state.settings.excludedAppsMacos.isEmpty {
                    SettingsCard {
                        ForEach(Array(state.settings.excludedAppsMacos.enumerated()), id: \.element) { index, bundleID in
                            if index > 0 { SettingsDivider() }
                            appRow(bundleID: bundleID, tokens: tokens)
                        }
                    }
                }

                SettingsCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            TextField("com.apple.Safari", text: $manualBundleID)
                                .font(.system(size: 12, design: .monospaced))
                                .textFieldStyle(.roundedBorder)
                                .onSubmit(addManual)
                            Button(UIStrings.tr("apps.add"), action: addManual)
                                .buttonStyle(PressButtonStyle())
                                .disabled(manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        HStack(spacing: 10) {
                            Menu(UIStrings.tr("apps.addRunning")) {
                                ForEach(state.runningApps()) { app in
                                    Button(app.name) { add(app.bundleID) }
                                }
                            }
                            .fixedSize()
                            Button(UIStrings.tr("apps.addRecent"), action: addLastApp)
                                .buttonStyle(PressButtonStyle())
                            Spacer()
                        }
                    }
                    .padding(12)
                }
            }

            if let notice {
                Text(notice)
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.fgMuted)
            }
        }
    }

    private func appRow(bundleID: String, tokens: Tokens) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(appName(for: bundleID))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.fg)
                Text(bundleID)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(tokens.fgMuted)
            }
            Spacer(minLength: 8)
            Button {
                remove(bundleID)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tokens.fgMuted)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointerCursor()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func appName(for bundleID: String) -> String {
        if let running = state.runningApps().first(where: { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }) {
            return running.name
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path)
        }
        return bundleID
    }

    private func addManual() {
        let trimmed = manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        add(trimmed)
        manualBundleID = ""
    }

    private func add(_ bundleID: String) {
        notice = nil
        var list = state.settings.excludedAppsMacos
        if !list.contains(where: { $0.caseInsensitiveCompare(bundleID) == .orderedSame }) {
            list.append(bundleID)
            state.updateSettings { $0.excludedAppsMacos = list }
        }
    }

    private func remove(_ bundleID: String) {
        state.updateSettings { $0.excludedAppsMacos.removeAll { $0 == bundleID } }
    }

    private func addLastApp() {
        guard let app = state.lastApp else {
            notice = UIStrings.tr("apps.empty")
            return
        }
        add(app.bundleID)
    }
}
