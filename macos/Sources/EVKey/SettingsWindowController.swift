import AppKit
import Combine
import EVKeyKit
import SwiftUI

/// Selected sidebar tab, shared between the window and callers that want a specific tab.
final class SettingsNavigation: ObservableObject {
    @Published var tab: SettingsTab = DebugOptions.tab.flatMap(SettingsTab.fromDebug) ?? .typing
}

/// Owns the Settings window. Created once and reused; closing only hides it.
@MainActor
final class SettingsWindowController: NSObject, NSToolbarDelegate {
    static let shared = SettingsWindowController()

    nonisolated private static let pinItemID = NSToolbarItem.Identifier("SettingsPinItem")

    private let navigation = SettingsNavigation()
    private let window: NSWindow
    private var pinItem: NSToolbarItem?
    private var cancellables = Set<AnyCancellable>()

    private override init() {
        let hosting = NSHostingController(rootView: SettingsView(navigation: navigation))
        window = NSWindow(contentViewController: hosting)
        super.init()
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        let toolbar = NSToolbar(identifier: "SettingsToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.toolbarStyle = .unified
        window.setContentSize(NSSize(width: 680, height: 520))
        window.contentMinSize = NSSize(width: 640, height: 460)
        window.isReleasedWhenClosed = false
        window.center()
        window.level = .normal

        Publishers.CombineLatest(
            navigation.$tab,
            AppState.shared.$settings.map(\.uiLanguage).removeDuplicates()
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] tab, _ in
            self?.window.title = tab.title
            self?.refreshPinItem()
        }
        .store(in: &cancellables)
    }

    /// Shows the window, optionally jumping to a tab. `nil` keeps the current tab.
    func show(tab: SettingsTab?) {
        if let tab { navigation.tab = tab }
        window.title = navigation.tab.title
        refreshPinItem()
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
        refreshPinItem()
    }

    @objc private func togglePin() {
        setPinned(!isPinned)
    }

    private func refreshPinItem() {
        guard let item = pinItem else { return }
        let pinned = isPinned
        let symbol = pinned ? "pin.fill" : "pin"
        let tip = pinned ? UIStrings.tr("pin.unpin") : UIStrings.tr("pin.pin")
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
        item.toolTip = tip
        item.label = tip
    }

    // MARK: - NSToolbarDelegate

    nonisolated func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.pinItemID]
    }

    nonisolated func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.pinItemID]
    }

    nonisolated func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard itemIdentifier == Self.pinItemID else { return nil }
        return MainActor.assumeIsolated {
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.target = self
            item.action = #selector(togglePin)
            self.pinItem = item
            self.refreshPinItem()
            return item
        }
    }
}
