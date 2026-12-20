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
}
