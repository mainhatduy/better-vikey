import AppKit
import EVKeyKit

/// Owns the app's surfaces: menu bar item, popup, control panel and secure-input banner.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: StatusItemController?
    private var banner: BannerController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // claim() is true when another copy is already running; that copy has been asked to open Bảng điều khiển, so this one quits.
        if DebugOptions.show == nil && SingleInstance.claim() {
            NSApp.terminate(nil)
            return
        }

        GlassAppearance.shared.applyTheme()
        AppState.shared.start()
        if DebugOptions.screenshotPath != nil || DebugOptions.show != nil,
           let debugLang = DebugOptions.language {
            AppState.shared.settings.uiLanguage = debugLang
            UIStrings.language = debugLang
        }
        statusItem = StatusItemController()
        banner = BannerController()
        banner?.start()

        SingleInstance.observeActivationRequests {
            SettingsWindowController.shared.show(tab: nil)
        }

        if DebugOptions.opensSettingsAtLaunch {
            SettingsWindowController.shared.show(tab: nil)
        }
        if DebugOptions.show == "popup" {
            PopupController.shared.showSticky()
        }
        if let path = DebugOptions.screenshotPath {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let targetWindow: NSWindow? = if DebugOptions.show == "popup" {
                    PopupController.shared.panel
                } else {
                    SettingsWindowController.shared.nsWindow
                }
                if let targetWindow {
                    DebugOptions.capture(targetWindow, to: path)
                }
                NSApp.terminate(nil)
            }
        }
    }
}
