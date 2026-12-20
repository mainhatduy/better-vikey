import AppKit
import EVKeyKit
import SwiftUI

/// Excluded apps tab: native grouped Form with real app icons, bundle IDs, and add controls.
struct SettingsAppsTab: View {
    @ObservedObject private var state = AppState.shared
    @State private var manualBundleID = ""
    @State private var notice: String?

    var body: some View {
        Form {
            Section {
                if state.settings.excludedAppsMacos.isEmpty {
                    Text(UIStrings.tr("apps.excludedEmpty"))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(state.settings.excludedAppsMacos, id: \.self) { bundleID in
                        appRow(bundleID: bundleID)
                    }
                }
            } header: {
                Text(UIStrings.tr("apps.excludedHeading"))
            } footer: {
                Text(UIStrings.tr("apps.excludedFooter"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section(UIStrings.tr("apps.addHeading")) {
                HStack(spacing: Space.sm) {
                    TextField("", text: $manualBundleID, prompt: Text("com.apple.Safari"))
                        .labelsHidden()
                        .font(.system(.body, design: .monospaced))
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(addManual)
                    Button(UIStrings.tr("apps.add"), action: addManual)
                        .disabled(manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                HStack(spacing: Space.sm) {
                    Menu(UIStrings.tr("apps.addRunning")) {
                        ForEach(state.runningApps()) { app in
                            Button(app.name) { add(app.bundleID) }
                        }
                    }
                    .menuStyle(.button)
                    .fixedSize()

                    Button(UIStrings.tr("apps.addRecent"), action: addLastApp)
                }

                if let notice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func appRow(bundleID: String) -> some View {
        let info = appInfo(for: bundleID)
        return HStack(spacing: Space.md) {
            if let icon = info.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 24, height: 24)
            } else {
                Image(systemName: SpotlightDetector.isSpotlightBundleID(bundleID) ? "magnifyingglass" : "app.dashed")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(info.name)
                    .font(.body)
                Text(bundleID)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: Space.sm)

            Button {
                remove(bundleID)
            } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(UIStrings.tr("macro.delete"))
        }
    }

    private func appInfo(for bundleID: String) -> (name: String, icon: NSImage?) {
        let lookupID = SpotlightDetector.canonicalBundleID(for: bundleID) ?? bundleID
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: lookupID) {
            let name = SpotlightDetector.isSpotlightBundleID(lookupID)
                ? SpotlightDetector.canonicalAppName
                : FileManager.default.displayName(atPath: url.path)
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            return (name, icon)
        }
        if SpotlightDetector.isSpotlightBundleID(lookupID) {
            return (SpotlightDetector.canonicalAppName, nil)
        }
        if let running = state.runningApps().first(where: { $0.bundleID.caseInsensitiveCompare(lookupID) == .orderedSame }) {
            return (running.name, nil)
        }
        return (bundleID, nil)
    }

    private func addManual() {
        let trimmed = manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        add(trimmed)
        manualBundleID = ""
    }

    private func add(_ bundleID: String) {
        notice = nil
        let canonical = SpotlightDetector.canonicalBundleID(for: bundleID) ?? bundleID
        var list = state.settings.excludedAppsMacos
        if !list.contains(where: {
            (SpotlightDetector.canonicalBundleID(for: $0) ?? $0)
                .caseInsensitiveCompare(canonical) == .orderedSame
        }) {
            list.append(canonical)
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
