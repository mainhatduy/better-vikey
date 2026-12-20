import AppKit
import EVKeyKit
import SwiftUI

/// Compact import button for UniKey / OpenKey macro files.
struct SettingsMacroImportButton: View {
    @ObservedObject private var state = AppState.shared
    let onImported: (Int) -> Void
    let onFailed: (String) -> Void

    var body: some View {
        Menu(UIStrings.misc("macroImport.button")) {
            Button(UIStrings.misc("macroImport.title")) { pick(replace: false) }
            Button(UIStrings.misc("macroImport.replace")) { pick(replace: true) }
        }
        .menuStyle(.button)
        .fixedSize()
        .pointerCursor()
    }

    private func pick(replace: Bool) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if replace {
            let alert = NSAlert()
            alert.messageText = UIStrings.misc("macroImport.confirm")
            alert.alertStyle = .warning
            alert.addButton(withTitle: UIStrings.misc("macroImport.replaceAction"))
            alert.addButton(withTitle: UIStrings.tr("common.cancel"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        do {
            let count = try state.importMacros(from: url, replace: replace)
            onImported(count)
        } catch {
            onFailed(error.localizedDescription)
        }
    }
}
