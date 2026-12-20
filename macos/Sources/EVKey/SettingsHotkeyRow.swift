import AppKit
import EVKeyKit
import SwiftUI

/// Inline hotkey recorder row for a grouped Form. Click to record; Esc cancels; × clears to `none`.
struct SettingsHotkeyRow: View {
    let id: String
    let title: String
    @Binding var chord: String
    @Binding var recorder: String?
    var others: [String] = []
    var conflictNames: [String: String] = [:]
    var allowsModifierOnly = false

    @ObservedObject private var state = AppState.shared
    @State private var message: String?
    @State private var monitor: Any?

    private var recording: Bool { recorder == id }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            LabeledContent(title) {
                HStack(spacing: Space.xs) {
                    Button(action: toggleRecording) {
                        fieldContent
                    }
                    .buttonStyle(.bordered)
                    .overlay {
                        if recording {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.accentColor, lineWidth: 1.5)
                        }
                    }

                    if chord != "none" {
                        Button(action: clear) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(UIStrings.tr("hotkey.clear"))
                    }
                }
            }

            if let message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .onChange(of: recorder) { _ in
            if !recording { removeMonitor() }
        }
        .onDisappear(perform: stopRecording)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopRecording()
        }
    }

    @ViewBuilder
    private var fieldContent: some View {
        if recording {
            Text(UIStrings.tr("hotkey.recording"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(minWidth: 108)
        } else if chord == "none" {
            Text(UIStrings.tr("hotkey.unset"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(minWidth: 108)
        } else {
            HStack(spacing: Space.xs) {
                ForEach(Array(HotkeyCapture.labels(chord).enumerated()), id: \.offset) { _, part in
                    Text(part)
                        .font(.system(size: 12, weight: .semibold))
                }
            }
            .frame(minWidth: 108)
        }
    }

    private func toggleRecording() {
        if recording { stopRecording() } else { startRecording() }
    }

    private func startRecording() {
        message = nil
        var peak: NSEvent.ModifierFlags = []
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            let flags = event.modifierFlags.intersection(HotkeyChord.modifierMask)
            if event.type == .flagsChanged {
                if !flags.isEmpty {
                    if HotkeyChord.modifierCount(flags) > HotkeyChord.modifierCount(peak) { peak = flags }
                    return nil
                }
                guard !peak.isEmpty else { return nil }
                if allowsModifierOnly && HotkeyChord.modifierCount(peak) >= 2 {
                    commit(HotkeyChord.modifierOnly(peak))
                } else {
                    message = UIStrings.tr(HotkeyChord.modifierCount(peak) < 2 ? "hotkey.modifierOnly" : "hotkey.needKey")
                }
                peak = []
                return nil
            }
            if event.keyCode == 53 && flags.isEmpty {
                stopRecording()
                return nil
            }
            if event.isARepeat { return nil }
            guard !flags.isEmpty else {
                message = UIStrings.tr("hotkey.needModifier")
                return nil
            }
            switch HotkeyCapture.capture(
                keycode: event.keyCode,
                control: flags.contains(.control),
                option: flags.contains(.option),
                shift: flags.contains(.shift),
                command: flags.contains(.command)
            ) {
            case .chord(let captured):
                commit(captured)
            case .needsModifier:
                message = UIStrings.tr("hotkey.needModifier")
            case .badKey:
                message = UIStrings.tr("hotkey.badKey")
            }
            return nil
        }
        HotkeyRecording.setActive(true)
        recorder = id
    }

    private func commit(_ captured: String) {
        if let other = others.first(where: { HotkeyChord.same($0, captured) }) {
            message = conflictNames[other].map { UIStrings.tr("hotkey.takenBy", $0) } ?? UIStrings.tr("hotkey.taken")
        } else {
            chord = captured
            message = nil
        }
        stopRecording()
    }

    private func stopRecording() {
        removeMonitor()
        if recorder == id { recorder = nil }
    }

    private func removeMonitor() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        HotkeyRecording.setActive(false)
    }

    private func clear() {
        stopRecording()
        message = nil
        chord = "none"
    }
}
