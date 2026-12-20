import AppKit
import EVKeyKit
import SwiftUI

/// Selected sidebar tab, shared between the window and callers that want a specific tab.
final class SettingsNavigation: ObservableObject {
    @Published var tab: SettingsTab = DebugOptions.tab.flatMap(SettingsTab.fromDebug) ?? .typing
}

/// Owns the Settings window. Created once and reused; closing only hides it.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private let navigation = SettingsNavigation()
    private let window: NSWindow

    private init() {
        let hosting = NSHostingController(rootView: SettingsView(navigation: navigation))
        window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.setContentSize(NSSize(width: 680, height: 520))
        window.contentMinSize = NSSize(width: 640, height: 460)
        window.isReleasedWhenClosed = false
        window.center()
        window.level = .normal
    }

    /// Shows the window, optionally jumping to a tab. `nil` keeps the current tab.
    func show(tab: SettingsTab?) {
        if let tab { navigation.tab = tab }
        window.title = navigation.tab.title
        NSApp.activate(ignoringOtherApps: true)
        let opening = !window.isVisible
        if opening { window.alphaValue = 0 }
        window.makeKeyAndOrderFront(nil)
        if opening {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                window.animator().alphaValue = 1
            }
        }
    }

    var nsWindow: NSWindow { window }

    /// Whether the window currently floats above others.
    var isPinned: Bool { window.level == .floating }

    /// Keeps the window above other windows, or returns it to the normal level. Not persisted.
    func setPinned(_ pinned: Bool) {
        window.level = pinned ? .floating : .normal
    }
}
