import CoreGraphics
import Foundation
@testable import EVKeyKit

private func applyThroughCore(_ keys: String, session: CoreSession, initial: String = "", selection: CFRange? = nil) -> String {
    var text = initial
    var range = selection ?? CFRange(location: initial.utf16.count, length: 0)
    for ch in keys {
        let vk = UInt16(ch.uppercased().utf8.first!)
        let reaction = session.onKey(vk: vk, down: true, mods: 0, capsLock: false)
        if let edit = reaction.edit {
            guard let next = AXTextEdit.compute(currentText: text, selectedRange: range, edit: edit) else {
                check(false, "AXTextEdit.compute failed for \(keys) at \(text)")
                return text
            }
            text = next.text
            range = CFRange(location: next.caretUTF16, length: 0)
        } else if !reaction.swallow {
            let utf16 = text.utf16
            let start = String.Index(utf16.index(utf16.startIndex, offsetBy: range.location), within: text)!
            let end = String.Index(utf16.index(utf16.startIndex, offsetBy: range.location + range.length), within: text)!
            text.replaceSubrange(start..<end, with: String(ch))
            range = CFRange(location: range.location + String(ch).utf16.count, length: 0)
        }
        _ = session.onKey(vk: vk, down: false, mods: 0, capsLock: false)
    }
    return text
}

func runSpotlightChecks() {
    // 1. Bundle ID matching: Spotlight + macOS 27 Siri AI (com.apple.campo, com.apple.CampoRemoteService), excluding unrelated IDs.
    check(SpotlightDetector.isSpotlightBundleID("com.apple.Spotlight"), "matches com.apple.Spotlight")
    check(SpotlightDetector.isSpotlightBundleID("com.apple.campo"), "matches com.apple.campo")
    check(SpotlightDetector.isSpotlightBundleID("com.apple.CampoRemoteService"), "matches com.apple.CampoRemoteService")
    check(!SpotlightDetector.isSpotlightBundleID("com.google.Chrome"), "excludes Chrome")
    check(!SpotlightDetector.isSpotlightBundleID("com.apple.Safari"), "excludes Safari")
    check(!SpotlightDetector.isSpotlightBundleID(nil), "excludes nil bundle ID")

    // 1a. Canonical Spotlight identity and bundle ID mapping.
    check(SpotlightDetector.canonicalBundleID == "com.apple.Spotlight", "canonical bundle ID is com.apple.Spotlight")
    check(SpotlightDetector.canonicalAppName == "Spotlight", "canonical app name is Spotlight")
    check(SpotlightDetector.canonicalBundleID(for: "com.apple.Spotlight") == "com.apple.Spotlight", "maps Spotlight -> canonical")
    check(SpotlightDetector.canonicalBundleID(for: "com.apple.campo") == "com.apple.Spotlight", "maps campo -> canonical")
    check(SpotlightDetector.canonicalBundleID(for: "com.apple.CampoRemoteService") == "com.apple.Spotlight", "maps CampoRemoteService -> canonical")
    check(SpotlightDetector.canonicalBundleID(for: "com.apple.Safari") == "com.apple.Safari", "preserves non-Spotlight bundle ID")
    check(SpotlightDetector.canonicalBundleID(for: nil) == nil, "preserves nil bundle ID")

    // 1b. Non-activating panel detection when eventTargetUnixProcessID points to underlying app.
    check(
        SpotlightDetector.shouldProbeFocusedElement(target: 4030, isSpotlightTarget: false, hasVisibleWindow: { true }),
        "probes Spotlight focus even when target > 0 is underlying non-Spotlight PID and Spotlight window is visible"
    )
    check(
        !SpotlightDetector.shouldProbeFocusedElement(target: 4030, isSpotlightTarget: false, hasVisibleWindow: { false }),
        "skips AX probe when target > 0 is non-Spotlight PID and no Spotlight window is visible"
    )
    var windowCheckCalled = false
    check(
        SpotlightDetector.shouldProbeFocusedElement(target: 711, isSpotlightTarget: true, hasVisibleWindow: {
            windowCheckCalled = true
            return false
        }),
        "probes directly when target > 0 is Spotlight PID"
    )
    check(!windowCheckCalled, "does not query window list when target > 0 is already a Spotlight PID")
    check(
        SpotlightDetector.shouldProbeFocusedElement(target: 0, isSpotlightTarget: false, hasVisibleWindow: { true }),
        "probes when target <= 0 and Spotlight window is visible"
    )
    check(
        !SpotlightDetector.shouldProbeFocusedElement(target: 0, isSpotlightTarget: false, hasVisibleWindow: { false }),
        "skips probe when target <= 0 and no Spotlight window is visible"
    )

    // 2. p+h+o+t+o with inline autocomplete ("photos", selected range 4..6 -> "phôt").
    let photoEdit = TextEdit(prefixEmptyChar: true, backspaces: 3, text: Array("ôt".utf16), resend: nil)
    let autoComplete = AXTextEdit.compute(
        currentText: "photos",
        selectedRange: CFRange(location: 4, length: 2),
        edit: photoEdit
    )
    check(autoComplete == AXTextEdit(text: "phôt", caretUTF16: 4, trailingVK: nil),
          "inline autocomplete cleared: got \(String(describing: autoComplete))")

    // 3. p+h+o+t+o without selection, d+d -> đ, nhuwngx -> những.
    let noSelection = AXTextEdit.compute(
        currentText: "phot",
        selectedRange: CFRange(location: 4, length: 0),
        edit: photoEdit
    )
    check(noSelection == AXTextEdit(text: "phôt", caretUTF16: 4, trailingVK: nil),
          "no selection photo -> phôt: got \(String(describing: noSelection))")

    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    guard let session = CoreSession(directory: dir.path) else { return check(false, "spotlight test session") }

    session.mouseClick()
    check(applyThroughCore("cais", session: session) == "cái", "CoreSession first-word cais -> cái")
    session.mouseClick()
    check(applyThroughCore("photo", session: session) == "phôt", "CoreSession photo -> phôt")
    session.mouseClick()
    check(applyThroughCore("dd", session: session) == "đ", "CoreSession dd -> đ")
    session.mouseClick()
    check(applyThroughCore("nhuwngx", session: session) == "những", "CoreSession nhuwngx -> những")

    // 4. Mid-string edit ("phot bar", range 4..4 -> "phôt bar") and English restore with .char(0x20).
    let midString = AXTextEdit.compute(
        currentText: "phot bar",
        selectedRange: CFRange(location: 4, length: 0),
        edit: photoEdit
    )
    check(midString == AXTextEdit(text: "phôt bar", caretUTF16: 4, trailingVK: nil),
          "mid-string edit keeps suffix: got \(String(describing: midString))")

    let restoreEdit = TextEdit(prefixEmptyChar: true, backspaces: 5, text: Array("word".utf16), resend: .char(0x20))
    let restored = AXTextEdit.compute(
        currentText: "wơrd",
        selectedRange: CFRange(location: 4, length: 0),
        edit: restoreEdit
    )
    check(restored == AXTextEdit(text: "word ", caretUTF16: 5, trailingVK: nil),
          "English restore appends resend char: got \(String(describing: restored))")

    // 5. Macro {cursor} positioning, emoji UTF-16 prefixes ("😀phot"), and out-of-bounds nil results.
    let macroEdit = TextEdit(prefixEmptyChar: false, backspaces: 2, text: Array("a{cursor}bc".utf16), resend: nil)
    let macroResult = AXTextEdit.compute(
        currentText: "xy",
        selectedRange: CFRange(location: 2, length: 0),
        edit: macroEdit
    )
    check(macroResult == AXTextEdit(text: "abc", caretUTF16: 1, trailingVK: nil),
          "macro {cursor} positions caret: got \(String(describing: macroResult))")

    // "😀" is 2 UTF-16 code units, so "😀phot" has cursor at UTF-16 offset 6.
    let emojiPrefix = AXTextEdit.compute(
        currentText: "😀phot",
        selectedRange: CFRange(location: 6, length: 0),
        edit: photoEdit
    )
    check(emojiPrefix == AXTextEdit(text: "😀phôt", caretUTF16: 6, trailingVK: nil),
          "emoji UTF-16 prefix preserved: got \(String(describing: emojiPrefix))")

    check(AXTextEdit.compute(currentText: "phot", selectedRange: CFRange(location: -1, length: 0), edit: photoEdit) == nil,
          "negative location returns nil")
    check(AXTextEdit.compute(currentText: "phot", selectedRange: CFRange(location: 3, length: 2), edit: photoEdit) == nil,
          "range past end returns nil")
    check(AXTextEdit.compute(currentText: "😀", selectedRange: CFRange(location: 1, length: 0), edit: TextEdit(prefixEmptyChar: false, backspaces: 0, text: [0x61], resend: nil)) == nil,
          "misaligned surrogate pair returns nil")
    check(AXTextEdit.compute(currentText: "t", selectedRange: CFRange(location: 1, length: 0), edit: photoEdit) == nil,
          "fewer chars than deleteChars returns nil")

    let vkResend = AXTextEdit.compute(
        currentText: "ab",
        selectedRange: CFRange(location: 2, length: 0),
        edit: TextEdit(prefixEmptyChar: false, backspaces: 1, text: Array("c".utf16), resend: .vk(0x0D))
    )
    check(vkResend == AXTextEdit(text: "ac", caretUTF16: 2, trailingVK: 0x0D),
          "resend .vk preserved as trailingVK: got \(String(describing: vkResend))")

    // 6. Combining mark merged with prefix ("a" + "\u{0301}" -> caretUTF16 == 2).
    let combiningEdit = TextEdit(prefixEmptyChar: false, backspaces: 0, text: [0x0301], resend: nil)
    let combining = AXTextEdit.compute(
        currentText: "a",
        selectedRange: CFRange(location: 1, length: 0),
        edit: combiningEdit
    )
    check(combining == AXTextEdit(text: "a\u{0301}", caretUTF16: 2, trailingVK: nil),
          "combining mark merges without caret crash: got \(String(describing: combining))")

    // 7. {cursor} clamping when cursorBack reaches or exceeds expandedText.count.
    let clampEdit = TextEdit(prefixEmptyChar: false, backspaces: 0, text: Array("{cursor}ab".utf16), resend: nil)
    let clamped = AXTextEdit.compute(
        currentText: "x",
        selectedRange: CFRange(location: 1, length: 0),
        edit: clampEdit
    )
    check(clamped == AXTextEdit(text: "xab", caretUTF16: 1, trailingVK: nil),
          "{cursor} clamps cleanly at start of expandedText: got \(String(describing: clamped))")

    // 8. State-machine transitions & monotonic generation: enter once (false -> true), exit once (true -> false), unchanged emits nothing.
    let detector = SpotlightDetector()
    let safari = RunningAppInfo(bundleID: "com.apple.Safari", name: "Safari")
    let g1 = detector.activateWorkspaceApp(safari)
    check(g1 == 1, "first workspace activation increments generation to 1")
    check(detector.applyFocusState(false) == nil, "unchanged false -> false emits nothing")

    let enter1 = detector.applyFocusState(true)
    check(enter1?.transition == .entered(RunningAppInfo(bundleID: "com.apple.Spotlight", name: "Spotlight")),
          "false -> true emits entered Spotlight")
    check(enter1?.generation == 2, "Spotlight enter increments generation to 2")
    check(detector.applyFocusState(true) == nil, "unchanged true -> true emits nothing")

    let exit1 = detector.applyFocusState(false)
    check(exit1?.transition == .exited(safari),
          "true -> false emits exited to underlying workspace app")
    check(exit1?.generation == 3, "Spotlight exit increments generation to 3")
    check(detector.applyFocusState(false) == nil, "second exit emits nothing")

    // Workspace activation resets inSpotlight and updates underlying app with monotonic generation.
    let enter2 = detector.applyFocusState(true)
    check(enter2?.generation == 4, "re-enter Spotlight increments generation to 4")
    let terminal = RunningAppInfo(bundleID: "com.apple.Terminal", name: "Terminal")
    let g5 = detector.activateWorkspaceApp(terminal)
    check(g5 == 5, "workspace activation increments generation to 5")
    check(detector.applyFocusState(false) == nil, "workspace activation resets inSpotlight to false")
    let enter3 = detector.applyFocusState(true)
    check(enter3?.transition == .entered(SpotlightDetector.canonicalAppInfo) && enter3?.generation == 6,
          "can re-enter Spotlight after workspace activation with generation 6")
    let exit3 = detector.applyFocusState(false)
    check(exit3?.transition == .exited(terminal) && exit3?.generation == 7,
          "exit returns to latest workspace app with generation 7")

    // 9. Performance gating: 1s armedUntil window, continuous typing after window, and clearing on Spotlight enter.
    let t0: UInt64 = 10_000_000_000
    check(!detector.consumeFocusCheckDecision(now: t0, isShortcut: false), "first key in steady state does not check")
    check(!detector.consumeFocusCheckDecision(now: t0 + 50_000_000, isShortcut: false), "rapid typing (<0.5s) skips check")

    let tShortcut = t0 + 100_000_000
    check(detector.consumeFocusCheckDecision(now: tShortcut, isShortcut: true), "shortcut key arms 1s window and checks")
    check(detector.consumeFocusCheckDecision(now: tShortcut + 100_000_000, isShortcut: false),
          "non-shortcut Shift at +100ms stays armed and checks")
    check(detector.consumeFocusCheckDecision(now: tShortcut + 200_000_000, isShortcut: false),
          "non-shortcut 'c' at +200ms stays armed and checks")
    // Continuous keys every 100ms until past tShortcut + 1.1s.
    var tStep = tShortcut + 300_000_000
    while tStep <= tShortcut + 1_000_000_000 {
        _ = detector.consumeFocusCheckDecision(now: tStep, isShortcut: false)
        tStep += 100_000_000
    }
    check(!detector.consumeFocusCheckDecision(now: tShortcut + 1_100_000_000, isShortcut: false),
          "after 1.1s with continuous typing, armed window expires and skips check")

    // Entering Spotlight clears armedUntil so exiting Spotlight does not remain artificially armed.
    let tReArm = tShortcut + 1_200_000_000
    check(detector.consumeFocusCheckDecision(now: tReArm, isShortcut: true), "shortcut re-arms 1s window")
    _ = detector.applyFocusState(true)
    check(detector.consumeFocusCheckDecision(now: tReArm + 50_000_000, isShortcut: false), "while inSpotlight, keys check for exit")
    _ = detector.applyFocusState(false)
    check(!detector.consumeFocusCheckDecision(now: tReArm + 100_000_000, isShortcut: false),
          "entering Spotlight cleared armedUntil, so post-exit rapid typing skips check")

    // Idle pause >= 0.5s triggers check.
    check(detector.consumeFocusCheckDecision(now: tReArm + 700_000_000, isShortcut: false), "idle pause >= 0.5s triggers check")

    // Shortcut key/modifier classification.
    check(SpotlightDetector.isShortcutKey(keycode: 53, flags: []), "Escape is shortcut key")
    check(SpotlightDetector.isShortcutKey(keycode: 36, flags: []), "Return is shortcut key")
    check(SpotlightDetector.isShortcutKey(keycode: 122, flags: []), "F1 is shortcut key")
    check(SpotlightDetector.isShortcutKey(keycode: 49, flags: .maskCommand), "Cmd+Space is shortcut key")
    check(SpotlightDetector.isShortcutKey(keycode: 49, flags: .maskSecondaryFn), "Fn+Space is shortcut key")
    check(!SpotlightDetector.isShortcutKey(keycode: 0, flags: []), "plain 'a' is not shortcut key")
    check(SpotlightDetector.isShortcutModifier(vk: 0x5B, flags: []), "Command modifier is shortcut modifier")
    check(!SpotlightDetector.isShortcutModifier(vk: 0xA0, flags: .maskShift), "Shift alone is not shortcut modifier")

    // 10. CoreSession per-app mode switching (remember_app_mode = true):
    // normal app Vietnamese -> Spotlight English -> normal app Vietnamese.
    let modeDir = FileManager.default.temporaryDirectory.appendingPathComponent("evkey-spotlight-modes-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: modeDir) }
    do {
        try FileManager.default.createDirectory(at: modeDir, withIntermediateDirectories: true)
        var modeSettings = EVSettings.defaults
        modeSettings.rememberAppMode = true
        try SettingsStore.save(directory: modeDir.path, settings: modeSettings, macros: [:])
        guard let modeSession = CoreSession(directory: modeDir.path) else {
            return check(false, "per-app mode CoreSession init")
        }
        modeSession.setForeground("com.apple.Safari")
        modeSession.setEnglish(false)
        check(applyThroughCore("cais", session: modeSession) == "cái", "normal app types Vietnamese before Spotlight")

        modeSession.setForeground(SpotlightDetector.canonicalBundleID)
        modeSession.setEnglish(true)
        check(applyThroughCore("cais", session: modeSession) == "cais", "Spotlight in English mode passes through")

        modeSession.setForeground("com.apple.Safari")
        check(!modeSession.isEnglish, "returning to Safari restores Vietnamese mode")
        check(applyThroughCore("cais", session: modeSession) == "cái", "Safari resumes Vietnamese typing")

        modeSession.setForeground(SpotlightDetector.canonicalBundleID)
        check(modeSession.isEnglish, "re-entering Spotlight restores Spotlight English mode")
        check(applyThroughCore("cais", session: modeSession) == "cais", "Spotlight keeps English mode on re-entry")

        // Switch Spotlight to Vietnamese mode and verify cais -> cái, photo -> phôt.
        modeSession.setEnglish(false)
        check(applyThroughCore("cais", session: modeSession) == "cái", "Spotlight Vietnamese mode: cais -> cái")
        modeSession.mouseClick()
        check(applyThroughCore("photo", session: modeSession) == "phôt", "Spotlight Vietnamese mode: photo -> phôt")
    } catch {
        check(false, "per-app mode test threw: \(error)")
    }

    // 11. CoreSession exclusion with com.apple.Spotlight in excluded_apps_macos.
    let exclDir = FileManager.default.temporaryDirectory.appendingPathComponent("evkey-spotlight-excl-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: exclDir) }
    do {
        try FileManager.default.createDirectory(at: exclDir, withIntermediateDirectories: true)
        var exclSettings = EVSettings.defaults
        exclSettings.excludedAppsMacos = [SpotlightDetector.canonicalBundleID]
        try SettingsStore.save(directory: exclDir.path, settings: exclSettings, macros: [:])
        guard let exclSession = CoreSession(directory: exclDir.path) else {
            return check(false, "excluded app CoreSession init")
        }
        exclSession.setForeground("com.apple.Safari")
        check(applyThroughCore("cais", session: exclSession) == "cái", "non-excluded normal app converts cais -> cái")

        exclSession.setForeground(SpotlightDetector.canonicalBundleID)
        check(applyThroughCore("cais", session: exclSession) == "cais", "excluded Spotlight passes cais through")

        exclSession.setForeground("com.apple.Safari")
        check(applyThroughCore("cais", session: exclSession) == "cái", "returning to normal app converts cais -> cái again")
    } catch {
        check(false, "excluded app test threw: \(error)")
    }
}
