import AppKit
import Foundation

public extension AppState {
    /// Writes `settings` and keeps the macros currently on disk.
    func saveSettings() throws {
        settings.toggleSound = settings.toggleSoundMode != .off
        let current = try SettingsStore.load(directory: configDir)
        try SettingsStore.save(directory: configDir, settings: settings, macros: current.macros)
        macros = current.macros
        configError = nil
    }

    /// Validates the rows like the Windows settings window, then writes them and keeps the settings on disk.
    func saveMacros(_ rows: [(key: String, value: String)]) throws {
        var map: [String: String] = [:]
        for row in rows {
            let key = row.key.trimmingCharacters(in: .whitespacesAndNewlines)
            if key.isEmpty { throw CoreError(UIStrings.tr("error.macroEmpty")) }
            if map.updateValue(row.value, forKey: key) != nil {
                throw CoreError(UIStrings.tr("error.macroDuplicate", key))
            }
        }
        let current = try SettingsStore.load(directory: configDir)
        try SettingsStore.save(directory: configDir, settings: current.settings, macros: map)
        macros = map
    }

    /// Restores the engine defaults and removes all macros, as the Windows reset does.
    func resetConfig() throws {
        try SettingsStore.save(directory: configDir, settings: EVSettings.defaults, macros: [:])
        reload()
    }

    func refreshAutostart() {
        autostart = LaunchAgent.isInstalled
        autostartRequiresApproval = LaunchAgent.requiresApproval
    }

    func setAutostart(_ on: Bool) throws {
        defer { refreshAutostart() }
        try LaunchAgent.set(on)
    }

    func openLoginItemsSettings() {
        LaunchAgent.openLoginItemsSettings()
    }

    func openConfigDir() {
        try? FileManager.default.createDirectory(atPath: configDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: configDir))
    }

    func openGitHub() {
        guard let url = URL(string: "https://github.com/mainhatduy/better-vikey") else { return }
        NSWorkspace.shared.open(url)
    }

    func requestAccessibility() {
        Accessibility.prompt()
    }

    func openAccessibilitySettings() {
        Accessibility.openSettings()
    }

    /// Regular (Dock) apps plus Spotlight for the excluded-app picker, sorted by name. EVKey is left out.
    func runningApps() -> [RunningAppInfo] {
        var seen = Set<String>()
        var apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> RunningAppInfo? in
                guard let id = app.bundleIdentifier, id != ForegroundWatcher.ownBundleID,
                      seen.insert(id).inserted else { return nil }
                return RunningAppInfo(bundleID: id, name: app.localizedName ?? id)
            }
        if seen.insert(SpotlightDetector.canonicalBundleID).inserted {
            apps.append(RunningAppInfo(
                bundleID: SpotlightDetector.canonicalBundleID,
                name: SpotlightDetector.canonicalAppName
            ))
        }
        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
