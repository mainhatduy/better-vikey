import AppKit

/// Reports the frontmost app to the core (for excluded apps). EVKey itself is ignored.
final class ForegroundWatcher {
    static let ownBundleID = "com.mainhatduy.bettervikey"

    private var observer: NSObjectProtocol?
    private var deactivation: NSObjectProtocol?

    /// Routes each non-EVKey, non-Spotlight workspace app activation through `SpotlightDetector` under `transitionLock`.
    func start(omnibox: ChromeOmniboxDetector, spotlight: SpotlightDetector) {
        deactivation = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main
        ) { _ in omnibox.activate(nil) }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            omnibox.activate(app)
            Self.handle(app, spotlight: spotlight)
        }
        let app = NSWorkspace.shared.frontmostApplication
        omnibox.activate(app)
        Self.handle(app, spotlight: spotlight)
    }

    private static func handle(_ app: NSRunningApplication?, spotlight: SpotlightDetector) {
        guard let app, let id = app.bundleIdentifier, id != ownBundleID,
              !SpotlightDetector.isSpotlightBundleID(id) else { return }
        let info = RunningAppInfo(bundleID: id, name: app.localizedName ?? id)
        spotlight.activateWorkspaceApp(info)
    }
}
