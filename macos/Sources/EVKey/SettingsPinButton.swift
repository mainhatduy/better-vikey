import EVKeyKit
import SwiftUI

/// Compact monochrome toolbar pin button: keeps the Settings window above others when active.
struct SettingsPinButton: View {
    @State private var pinned = false

    var body: some View {
        Button {
            pinned.toggle()
            SettingsWindowController.shared.setPinned(pinned)
        } label: {
            Image(systemName: pinned ? "pin.fill" : "pin")
                .foregroundStyle(pinned ? .primary : .secondary)
        }
        .accessibilityLabel(pinned ? UIStrings.tr("pin.unpin") : UIStrings.tr("pin.pin"))
        .help(pinned ? UIStrings.tr("pin.unpin") : UIStrings.tr("pin.pin"))
        .onAppear { pinned = SettingsWindowController.shared.isPinned }
    }
}
