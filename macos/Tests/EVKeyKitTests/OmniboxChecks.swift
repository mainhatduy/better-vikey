import CoreGraphics
import Foundation
@testable import EVKeyKit

/// The selected suffix has its focus on the left, as in Chromium's inline completion.
/// Use real CGEvents and Rust responses, but never send events to the desktop.
private final class Omnibox {
    var before = ""
    var selected = ""
    var ignoreGuard = false
    var arrows = 0
    var deletes = 0
    var guards = 0
    var pendingKey: Int64?
    var selecting = false

    func receive(_ event: CGEvent) {
        check(event.getIntegerValueField(.eventSourceUserData) == KeyInjector.marker, "marked event")
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        if event.type == .keyUp {
            check(pendingKey == key, "key-up matches key-down")
            pendingKey = nil
            return
        }
        check(pendingKey == nil, "key-down after prior key-up")
        pendingKey = key
        switch key {
        case 0x7B:
            check(event.flags.contains(.maskShift), "selection uses Shift")
            if let ch = before.popLast() { selected = String(ch) + selected }
            arrows += 1
            selecting = true
        case 0x33:
            if selected.isEmpty { _ = before.popLast() } else { selected = "" }
            deletes += 1
        case 0:
            var units = [UInt16](repeating: 0, count: 32)
            var count = 0
            event.keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &count, unicodeString: &units)
            let text = String(decoding: units.prefix(count), as: UTF16.self)
            if text == "\u{202F}" {
                guards += 1
                if ignoreGuard { return }
            }
            if selecting {
                check(event.flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskCommand]).isEmpty,
                      "selected text replacement clears modifiers")
                selecting = false
            }
            before += text
            selected = ""
        default: check(false, "unexpected injected key")
        }
    }

    func type(_ keys: String, session: CoreSession, strategy: KeyInjector.Strategy,
              completion: String = "", backlog: Bool = false) {
        // With a backlog the editor consumes no events until the entire physical burst has arrived.
        var queue: [() -> Void] = []
        func deliver(_ action: @escaping () -> Void) {
            if backlog { queue.append(action) } else { action() }
        }
        let injector = KeyInjector { event in deliver { self.receive(event) } }
        for ch in keys {
            let vk: UInt16 = ch == "\u{8}" ? 8 : UInt16(ch.uppercased().utf8.first!)
            let mods: UInt8 = ch.isUppercase ? 4 : 0
            let reaction = session.onKey(vk: vk, down: true, mods: mods, capsLock: false)
            if let edit = reaction.edit {
                check(reaction.swallow, "tone key suppressed")
                let flags: CGEventFlags = ch.isUppercase ? .maskShift : []
                injector.apply(edit, strategy: edit.canSelect(vk: vk, flags: flags) ? strategy : .standard)
            } else if !reaction.swallow {
                deliver { [self] in
                    if ch == "\u{8}" { _ = before.popLast() } else { before.append(ch) }
                    selected = ""
                    if before == "cai" { selected = completion }
                }
            }
            _ = session.onKey(vk: vk, down: false, mods: mods, capsLock: false)
        }
        queue.forEach { $0() }
        check(pendingKey == nil, "no stuck keys")
    }
}

func runOmniboxChecks() {
    typealias Detector = ChromeOmniboxDetector
    var field = Detector.Field(role: "AXTextField", description: "Address and search bar",
                               ancestors: ["AXGroup", "AXToolbar", "AXWindow"])
    check(field.isOmnibox, "English Chrome")
    field.description = "Thanh địa chỉ và tìm kiếm"
    check(field.isOmnibox, "Vietnamese Chrome")
    field.subrole = "AXSecureTextField"
    check(!field.isOmnibox, "secure fields excluded")
    field.subrole = nil
    field.ancestors.insert("AXWebArea", at: 1)
    check(!field.isOmnibox, "web content excluded even with matching label")
    field.ancestors = ["AXWindow"]
    check(!field.isOmnibox, "toolbar required")
    field.ancestors = ["AXToolbar", "AXWindow"]
    field.description = "Find"
    check(!field.isOmnibox, "other toolbar fields excluded")
    field.identifier = "kOmniboxElementId"
    check(field.isOmnibox, "omnibox identifier")
    var cache = Detector.Cache()
    cache.reset(bundleID: Detector.chromeID, pid: 123)
    cache.complete(cache.revision, matched: true)
    check(cache.matches(target: 123) && !cache.matches(target: 456), "target PID check")
    let old = cache.revision
    cache.invalidate()
    cache.complete(old, matched: true)
    check(!cache.matches(target: 123), "stale focus ignored")
    cache.reset(bundleID: "com.microsoft.edgemac", pid: 456)
    cache.complete(cache.revision, matched: true)
    check(!cache.matches(target: 0), "other browser excluded")

    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    guard let session = CoreSession(directory: dir.path) else { return check(false, "test session") }
    session.setForeground(Detector.chromeID)
    check(SettingsStore.defaultDirectory.hasSuffix("/Application Support/Better-ViKey"), "isolated settings")
    check(LaunchAgent.label == "com.mainhatduy.bettervikey", "isolated login item")
    check(GeminiKeychain.service == LaunchAgent.label + "/gemini", "isolated keychain identity")
    session.setSecure(true)
    let secureBox = Omnibox()
    secureBox.type("cais", session: session, strategy: .chromeOmnibox)
    check(secureBox.before == "cais" && secureBox.arrows == 0, "secure input passes through")
    session.setSecure(false)
    let oldField = Omnibox()
    oldField.ignoreGuard = true
    oldField.type("cais", session: session, strategy: .standard)
    check(oldField.before == "ái" && oldField.deletes == 3, "reproduce missing c when guard is dropped")
    session.mouseClick()
    let standard = Omnibox()
    standard.type("cais", session: session, strategy: .standard)
    check(standard.before == "cái" && standard.guards == 1 && standard.deletes == 3, "standard behavior")

    for completion in ["", "example.test"] {
        for backlog in [false, true] {
            for _ in 0..<100 {
                session.mouseClick()
                let box = Omnibox()
                box.selected = "https://prior.example/" // Cmd+L
                box.type("cais", session: session, strategy: .chromeOmnibox, completion: completion, backlog: backlog)
                check(box.before == "cái" && box.selected.isEmpty, "cais with and without autocomplete")
                check(box.arrows == 2 && box.deletes == 0 && box.guards == 0, "only two Shift+Left")
            }
        }
    }
    for (keys, expected) in [("cas", "cá"), ("dd", "đ"), ("aas", "ấ"), ("uw", "ư"), ("tieengs", "tiếng"),
        ("vieejt", "việt"), ("dduowngf", "đường"), ("xin chaof", "xin chào"), ("Cais", "Cái"),
        ("xin cais", "xin cái"), ("code cais", "code cái"), ("caix\u{8}is", "cái"), ("cass", "cas"), ("cais\u{1b}", "cais")] {
        session.mouseClick()
        let box = Omnibox()
        box.type(keys, session: session, strategy: .chromeOmnibox, backlog: true)
        check(box.before == expected && box.selected.isEmpty, "Telex \(keys.debugDescription) -> \(expected), got \(box.before)")
    }
    session.mouseClick()
    let moved = Omnibox()
    moved.type("cai", session: session, strategy: .chromeOmnibox)
    _ = session.onKey(vk: 0x25, down: true, mods: 0, capsLock: false)
    _ = session.onKey(vk: 0x25, down: false, mods: 0, capsLock: false)
    moved.type("s", session: session, strategy: .chromeOmnibox)
    check(moved.arrows == 0, "navigation resets the word")
    let special = TextEdit(prefixEmptyChar: false, backspaces: 1, text: [0x61], resend: .char(32))
    let macro = Omnibox()
    macro.before = "b"
    KeyInjector(send: macro.receive).apply(special, strategy: .chromeOmnibox)
    check(macro.before == "a " && macro.deletes == 1, "macro and resend unchanged")

    let edit = TextEdit(prefixEmptyChar: true, backspaces: 3, text: Array("ái".utf16), resend: nil)
    check(edit.canSelect(vk: 0x53, flags: .maskShift), "shifted letter")
    check(!edit.canSelect(vk: 0x53, flags: .maskCommand) && !edit.canSelect(vk: 0x1B, flags: []), "shortcuts and Esc")
    if CommandLine.arguments.contains("--bench-omnibox") {
        let sink = KeyInjector { _ in }
        for strategy in [KeyInjector.Strategy.standard, .chromeOmnibox] {
            var samples = [UInt64]()
            for i in 0..<5100 {
                let start = DispatchTime.now().uptimeNanoseconds
                sink.apply(edit, strategy: strategy)
                let elapsed = DispatchTime.now().uptimeNanoseconds - start
                if i >= 100 { samples.append(elapsed) }
            }
            samples.sort()
            print("CGEvent construction \(strategy): p50=\(samples[2500])ns p99=\(samples[4950])ns")
        }
    }
}
