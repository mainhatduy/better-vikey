import AppKit
import Foundation

/// A running app: its bundle ID and display name.
public struct RunningAppInfo: Hashable, Identifiable {
    public let bundleID: String
    public let name: String

    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// Shared state for the menu bar, popup, settings window and banner. Owns the core session, the keyboard tap and
/// the watchers. Config edits go through `AppState+Config.swift`.
@MainActor
public final class AppState: ObservableObject {
    public static let shared = AppState()

    @Published public var isEnglish = false
    @Published public var settings = EVSettings.defaults {
        didSet { UIStrings.language = settings.uiLanguage }
    }
    @Published public var macros: [String: String] = [:]
    @Published public var configError: String?
    @Published public var accessibilityTrusted = false
    /// nil = Secure Input off; "" = on with an unknown holder; otherwise the holder's name.
    @Published public var secureHolder: String?
    @Published public var lastApp: RunningAppInfo?
    @Published public var autostart = LaunchAgent.isInstalled
    @Published public var autostartRequiresApproval = LaunchAgent.requiresApproval

    public var configDir: String { SettingsStore.defaultDirectory }
    public var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev" }

    private var core: CoreSession?
    private var tapHost: EventTapHost?
    private var secure: SecureInputMonitor?
    private var secureTimer: Timer?
    private let foreground = ForegroundWatcher()
    private let omnibox = ChromeOmniboxDetector()
    private let spotlight = SpotlightDetector()
    private var lastForegroundGeneration: UInt64 = 0
    private var startupForegroundGeneration: UInt64 = 0

    private init() {
        UIStrings.language = settings.uiLanguage
    }

    /// Starts the tap, the watchers and polling. Idempotent.
    public func start() {
        guard core == nil, let session = CoreSession(directory: configDir) else { return }
        core = session
        reload()
        LaunchAgent.migrateLegacyIfNeeded()
        refreshAutostart()
        isEnglish = session.isEnglish

        let monitor = SecureInputMonitor(core: session) { holder in
            Task { @MainActor in AppState.shared.secureHolder = holder }
        }
        secure = monitor
        secureTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
            monitor.refresh()
        }

        let host = EventTapHost(
            core: session,
            secure: monitor,
            omnibox: omnibox,
            spotlight: spotlight,
            onHotkeyToggle: { isEnglish in
                Task { @MainActor in
                    let state = AppState.shared
                    state.syncMode()
                    state.playSwitchSound(isEnglish: isEnglish, isAutomaticAppSwitch: false)
                }
            },
            onAccessibility: { trusted in Task { @MainActor in AppState.shared.setTrusted(trusted) } }
        )
        spotlight.start(core: session) { app, generation in
            Task { @MainActor in
                let state = AppState.shared
                guard generation >= state.lastForegroundGeneration else { return }
                let isInitial = generation <= state.startupForegroundGeneration
                state.lastForegroundGeneration = generation
                state.lastApp = app
                let previous = state.isEnglish
                // set_foreground may have restored Spotlight's or the workspace app's remembered Mode.
                state.syncMode()
                if !isInitial && state.isEnglish != previous {
                    state.playSwitchSound(isEnglish: state.isEnglish, isAutomaticAppSwitch: true)
                }
            }
        }
        foreground.start(omnibox: omnibox, spotlight: spotlight)
        startupForegroundGeneration = spotlight.currentGeneration

        tapHost = host
        host.start()
    }

    public func setEnglish(_ on: Bool) {
        let previous = isEnglish
        guard core?.isEnglish != on else { return }
        core?.setEnglish(on)
        syncMode()
        if isEnglish != previous {
            playSwitchSound(isEnglish: isEnglish, isAutomaticAppSwitch: false)
        }
    }

    public func toggleMode() {
        let previous = isEnglish
        core?.toggle()
        syncMode()
        if isEnglish != previous {
            playSwitchSound(isEnglish: isEnglish, isAutomaticAppSwitch: false)
        }
    }

    func playSwitchSound(isEnglish: Bool, isAutomaticAppSwitch: Bool) {
        SwitchSoundPlayer.shared.play(
            mode: settings.toggleSoundMode,
            isEnglish: isEnglish,
            isAutomaticAppSwitch: isAutomaticAppSwitch,
            soundOnAppSwitch: settings.toggleSoundOnAppSwitch
        )
    }

    public func previewSwitchSound(_ cue: SwitchSoundCue) {
        SwitchSoundPlayer.shared.preview(cue)
    }

    /// Reloads settings and macros from disk. A malformed file keeps the current values and sets `configError`.
    public func reload() {
        do {
            let loaded = try SettingsStore.load(directory: configDir)
            settings = loaded.settings
            macros = loaded.macros
            configError = nil
        } catch {
            configError = (error as? CoreError)?.message ?? error.localizedDescription
        }
    }

    func syncMode() {
        if let core { isEnglish = core.isEnglish }
    }

    func setTrusted(_ trusted: Bool) {
        guard accessibilityTrusted != trusted else { return }
        accessibilityTrusted = trusted
        omnibox.activate(trusted ? NSWorkspace.shared.frontmostApplication : nil)
        spotlight.setTrusted(trusted)
    }
}
