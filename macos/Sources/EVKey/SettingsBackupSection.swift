import AppKit
import EVKeyKit
import SwiftUI
import UniformTypeIdentifiers

/// Export and import of settings plus macros as one TOML file.
struct SettingsBackupSection: View {
    @ObservedObject private var state = AppState.shared
    @State private var message: String?
    @State private var failed = false

    private static var tomlTypes: [UTType] { [UTType(filenameExtension: "toml") ?? .plainText] }

    var body: some View {
        LabeledContent(UIStrings.misc("backup.heading")) {
            HStack(spacing: Space.sm) {
                Button(UIStrings.misc("backup.exportButton") + "…", action: export)
                Button(UIStrings.misc("backup.importButton"), action: importConfig)
            }
        }
        if let message {
            Text(message)
                .font(.caption)
                .foregroundStyle(failed ? .red : .secondary)
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Better-ViKey-config.toml"
        panel.allowedContentTypes = Self.tomlTypes
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try state.exportConfig(to: url)
            show(UIStrings.misc("backup.exportDone", url.path))
        } catch {
            show(error.localizedDescription, failed: true)
        }
    }

    private func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = Self.tomlTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let alert = NSAlert()
        alert.messageText = UIStrings.misc("backup.importConfirm")
        alert.alertStyle = .warning
        alert.addButton(withTitle: UIStrings.misc("backup.importAction"))
        alert.addButton(withTitle: UIStrings.tr("common.cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try state.importConfig(from: url)
            show(UIStrings.misc("backup.importDone"))
        } catch {
            show(error.localizedDescription, failed: true)
        }
    }

    private func show(_ text: String, failed: Bool = false) {
        message = text
        self.failed = failed
    }
}
