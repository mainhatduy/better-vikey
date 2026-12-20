import AppKit

/// Reports the frontmost app to the core (for excluded apps). EVKey itself is ignored.
final class ForegroundWatcher {
    static let ownBundleID = "com.mainhatduy.bettervikey"

    private var observer: NSObjectProtocol?
    private var deactivation: NSObjectProtocol?

    /// `onChange` receives each frontmost app that is not EVKey. Call on the main thread.
    func start(core: CoreSession, omnibox: ChromeOmniboxDetector, onChange: @escaping (RunningAppInfo) -> Void) {
        deactivation = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main
        ) { _ in omnibox.activate(nil) }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            omnibox.activate(app)
            Self.handle(app, core: core, onChange: onChange)
        }
        let app = NSWorkspace.shared.frontmostApplication
        omnibox.activate(app)
        Self.handle(app, core: core, onChange: onChange)
    }

    private static func handle(_ app: NSRunningApplication?, core: CoreSession, onChange: (RunningAppInfo) -> Void) {
        guard let app, let id = app.bundleIdentifier, id != ownBundleID else { return }
        core.setForeground(id)
        onChange(RunningAppInfo(bundleID: id, name: app.localizedName ?? id))
    }
}
