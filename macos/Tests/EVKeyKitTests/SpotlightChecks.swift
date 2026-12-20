import CoreGraphics
import Foundation
@testable import EVKeyKit

func runSpotlightChecks() {
    // SpotlightDetector.Cache: exact target PID and cached AX focus fallback.
    var cache = SpotlightDetector.Cache()
    check(!cache.matches(target: 0) && !cache.matches(target: 777), "spotlight inactive without PID")

    cache.setPID(777)
    check(cache.matches(target: 777), "exact target PID matches immediately")
    check(!cache.matches(target: 888), "other target PID never matches")
    check(!cache.matches(target: 0), "target 0 waits for AX focus confirmation")

    let oldRev = cache.revision
    cache.invalidate()
    cache.complete(oldRev, matched: true)
    check(!cache.matches(target: 0), "stale AX reply ignored")

    cache.complete(cache.revision, matched: true)
    check(cache.matches(target: 0), "confirmed AX focus matches target 0")
    check(!cache.matches(target: 888), "other target PID still excluded when AX focus is Spotlight")

    cache.setPID(nil)
    check(!cache.matches(target: 0) && !cache.matches(target: 777), "clearing PID disables Spotlight match")

    // KeyInjector .spotlight strategy: paces U+202F and every backspace, unlike .standard/.chromeOmnibox.
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    guard let session = CoreSession(directory: dir.path) else { return check(false, "spotlight test session") }

    var buffer = ""
    var backspaces = 0
    var guards = 0
    var pauses = 0
    let injector = KeyInjector(
        send: { event in
            check(event.getIntegerValueField(.eventSourceUserData) == KeyInjector.marker, "spotlight event marked")
            guard event.type == .keyDown else { return }
            let key = event.getIntegerValueField(.keyboardEventKeycode)
            if key == 0x33 {
                backspaces += 1
                _ = buffer.popLast()
            } else if key == 0 {
                var units = [UInt16](repeating: 0, count: 16)
                var count = 0
                event.keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &count, unicodeString: &units)
                let text = String(decoding: units.prefix(count), as: UTF16.self)
                if text == "\u{202F}" { guards += 1 }
                buffer += text
            }
        },
        pause: { pauses += 1 }
    )

    for ch in "photo" {
        let vk = UInt16(ch.uppercased().utf8.first!)
        let reaction = session.onKey(vk: vk, down: true, mods: 0, capsLock: false)
        if let edit = reaction.edit {
            injector.apply(edit, strategy: .spotlight)
        } else if !reaction.swallow {
            buffer.append(ch)
        }
        _ = session.onKey(vk: vk, down: false, mods: 0, capsLock: false)
    }

    check(buffer == "phôt", "Spotlight Telex photo -> phôt, got \(buffer)")
    check(guards == 1 && backspaces == 3, "Spotlight sends 1 guard + 3 backspaces, got \(guards) + \(backspaces)")
    check(pauses == 4, "Spotlight pauses after guard and each backspace (expected 4, got \(pauses))")

    var standardPauses = 0
    let edit = TextEdit(prefixEmptyChar: true, backspaces: 3, text: Array("ôt".utf16), resend: nil)
    KeyInjector(send: { _ in }, pause: { standardPauses += 1 }).apply(edit, strategy: .standard)
    KeyInjector(send: { _ in }, pause: { standardPauses += 1 }).apply(edit, strategy: .chromeOmnibox)
    check(standardPauses == 0, "standard and chromeOmnibox do not pause")
}
