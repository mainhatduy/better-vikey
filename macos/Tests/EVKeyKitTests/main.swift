import CoreGraphics
import Foundation
@testable import EVKeyKit

// Plain self-check: the toolchain has no XCTest or swift-testing macros. Run: swift run EVKeyKitSelfCheck
var failures = 0

func check(_ ok: @autoclosure () -> Bool, _ what: String) {
    if !ok() {
        failures += 1
        print("FAIL: \(what)")
    }
}

// Keycode <-> VK map.
check(KeyMap.vk(forKeycode: 0) == 0x41, "A keycode maps to VK_A")
check(KeyMap.vk(forKeycode: 18) == 0x31, "1 keycode maps to VK_1")
check(KeyMap.vk(forKeycode: 29) == 0x30, "0 keycode maps to VK_0")
check(KeyMap.vk(forKeycode: 122) == 0x70, "F1 is VK_F1")
for (keycode, vk) in KeyMap.vkByKeycode {
    check(KeyMap.keycode(forVK: vk) == keycode, "round trip keycode \(keycode) via VK \(vk)")
}
check(KeyMap.modifier(forKeycode: 59)?.vk == 0xA2, "left Control is VK_LCONTROL")
check(KeyMap.modifier(forKeycode: 62)?.vk == 0xA3, "right Control is VK_RCONTROL")
check(KeyMap.modifier(forKeycode: 55)?.vk == 0x5B, "left Command is VK_LWIN")
check(KeyMap.modBits([.maskControl, .maskShift]) == 1 | 4, "ctrl+shift mod bits")
check(KeyMap.modBits([.maskCommand]) == 8, "command mod bit")

// EVSettings through the real core: save, then load back.
let dir = FileManager.default.temporaryDirectory
    .appendingPathComponent("evkit-check-\(UUID().uuidString)").path
do {
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    var settings = EVSettings.defaults
    settings.bannerOpacity = 55
    settings.bannerBg = "#123456"
    try SettingsStore.save(directory: dir, settings: settings, macros: ["btw": "by the way"])
    let loaded = try SettingsStore.load(directory: dir)
    check(loaded.settings == settings, "EVSettings round-trip through core")
    check(loaded.macros == ["btw": "by the way"], "macros round-trip through core")
} catch {
    check(false, "core settings round-trip threw: \(error)")
}
try? FileManager.default.removeItem(atPath: dir)

// Update check: version compare, notes split, release parsing (mirrors crates/app/src/updater.rs tests).
check(UpdateCheck.isNewer("v2.3.0", than: "2.2.9"), "newer minor compares numerically")
check(UpdateCheck.isNewer("2.10.0", than: "2.9.0"), "2.10 is newer than 2.9")
check(!UpdateCheck.isNewer("v2.2.2", than: "2.2.2"), "same version is not newer")
check(!UpdateCheck.isNewer("2.2.1", than: "2.2.2"), "older version is not newer")
check(!UpdateCheck.isNewer("nightly", than: "2.2.2"), "unparsable version is not newer")
check(UpdateCheck.notes(fromBody: "- Fix A\n- Fix B\n\nSHA256: abc123\n") == "- Fix A\n- Fix B", "SHA256 line removed from notes")
let releaseJSON = #"{"tag_name":"v9.0.0","body":"Notes\nSHA256: aa","assets":[{"name":"EVKey-Setup-9.0.0.exe","browser_download_url":"https://x/a.exe"},{"name":"EVKey-9.0.0-universal.dmg","browser_download_url":"https://x/a.dmg"}]}"#
do {
    let release = try UpdateCheck.latest(fromJSON: Data(releaseJSON.utf8), current: "2.2.2")
    check(release?.version == "9.0.0", "release version strips v")
    check(release?.notes == "Notes", "release notes drop SHA256 line")
    check(release?.downloadURL.absoluteString == "https://x/a.dmg", "dmg asset picked")
    let noDmg = #"{"tag_name":"v9.0.0","body":"","assets":[{"name":"EVKey-Setup-9.0.0.exe","browser_download_url":"https://x/a.exe"}]}"#
    let noDmgRelease = try UpdateCheck.latest(fromJSON: Data(noDmg.utf8), current: "2.2.2")
    check(noDmgRelease == nil, "release without dmg is not offered")
    let same = #"{"tag_name":"v2.2.2","body":"","assets":[]}"#
    let sameRelease = try UpdateCheck.latest(fromJSON: Data(same.utf8), current: "2.2.2")
    check(sameRelease == nil, "current release is not offered")
} catch {
    check(false, "release JSON parse threw: \(error)")
}
// HotkeyCapture: chords as the Rust core reads them.
check(HotkeyCapture.capture(keycode: 0, control: true, option: false, shift: false, command: false) == .chord("ctrl+a"), "Control+A builds ctrl+a")
check(HotkeyCapture.capture(keycode: 0, control: false, option: false, shift: false, command: true) == .chord("win+a"), "Command is win")
check(HotkeyCapture.capture(keycode: 0, control: false, option: false, shift: false, command: false) == .needsModifier, "bare letter needs a modifier")
check(HotkeyCapture.capture(keycode: 122, control: false, option: false, shift: false, command: false) == .chord("f1"), "F1 alone is allowed")
check(HotkeyCapture.capture(keycode: 49, control: true, option: true, shift: false, command: false) == .chord("ctrl+alt+space"), "Space with two modifiers")
check(HotkeyCapture.capture(keycode: 36, control: true, option: false, shift: false, command: false) == .badKey, "Return is not bindable")
check(HotkeyCapture.capture(keycode: 18, control: false, option: true, shift: true, command: false) == .chord("alt+shift+1"), "modifier order is ctrl alt shift win")
check(HotkeyCapture.labels("ctrl+alt+t") == ["⌃", "⌥", "T"], "labels use symbols")

// Editable focus decision (the Accessibility reads themselves need a Mac with a focused app).
check(EditableField.isEditable(.init(role: "AXTextField")), "a text field is editable")
check(EditableField.isEditable(.init(role: "AXTextArea", editableFlag: true)), "a text area is editable")
check(EditableField.isEditable(.init(role: "AXComboBox")), "a combo box is editable")
check(!EditableField.isEditable(.init(role: "AXTextField", subrole: "AXSecureTextField", valueSettable: true)), "a password field is never editable")
check(!EditableField.isEditable(.init(role: "AXTextArea", editableFlag: false)), "a read-only text area is not editable")
check(EditableField.isEditable(.init(role: "AXGroup", valueSettable: true)), "a writable value is editable")
check(EditableField.isEditable(.init(role: "AXGroup", editableFlag: true)), "a contenteditable group is editable")
check(EditableField.isEditable(.init(role: "AXWebArea", hasEditableAncestor: true)), "web content inside an editable ancestor is editable")
check(!EditableField.isEditable(.init(role: "AXStaticText")), "page text is not editable")
check(!EditableField.isEditable(.init()), "no focused role is not editable")

// Convert to Unicode through the core (pairs from crates/engine/tests/convert.rs). Scalars are compared because
// Swift's == treats "e" + U+0301 and "é" as equal.
let composedPair = CodeConvert.transform("Tie\u{0301}ng", id: "convert")
check(composedPair.map { Array($0.unicodeScalars) } == Array("Ti\u{00E9}ng".unicodeScalars), "compound text becomes precomposed")
check(CodeConvert.transform("Hello 123!", id: "convert") == "Hello 123!", "ASCII is untouched by the conversion")
check(CodeConvert.transform("Đường xa", id: "strip_marks") == "Duong xa", "strip marks through the core")
check(CodeConvert.transform("x", id: "nope") == nil, "unknown text tool is rejected")

// Legacy translate & action keys in config.toml load cleanly and are removed on save.
let legacyDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("evkit-check-legacy-\(UUID().uuidString)").path
do {
    try FileManager.default.createDirectory(atPath: legacyDir, withIntermediateDirectories: true)
    let legacyConfig = """
    translate_hotkey = "ctrl+alt+t"
    translate_action = "copy"
    translate_provider = "gemini"
    translate_popup_ms = 5000
    action_hotkey = "ctrl+alt+a"
    quick_telex = true
    """
    try legacyConfig.write(toFile: "\(legacyDir)/config.toml", atomically: true, encoding: .utf8)
    let loaded = try SettingsStore.load(directory: legacyDir)
    check(loaded.settings.quickTelex == true, "legacy config loads settings")
    try SettingsStore.save(directory: legacyDir, settings: loaded.settings, macros: loaded.macros)
    let saved = try String(contentsOfFile: "\(legacyDir)/config.toml", encoding: .utf8)
    for key in ["translate_hotkey", "translate_action", "translate_provider", "translate_popup_ms", "action_hotkey"] {
        check(!saved.contains(key), "saved config removes legacy key \(key)")
    }
} catch {
    check(false, "legacy config round-trip threw: \(error)")
}
try? FileManager.default.removeItem(atPath: legacyDir)

// UI language defaults, live string switching, and persistence.
check(EVSettings.defaults.uiLanguage == .vi, "EVSettings.defaults.uiLanguage defaults to .vi")
check(UIStrings.language == .vi, "UIStrings.language defaults to .vi")
do {
    let previous = UIStrings.language
    defer { UIStrings.language = previous }
    for key in ["tab.typing", "system.uiLanguage", "smart.restore", "popup.quit"] {
        UIStrings.language = .vi
        let vi = UIStrings.tr(key)
        UIStrings.language = .en
        let en = UIStrings.tr(key)
        check(vi != en && !vi.isEmpty && !en.isEmpty, "UIStrings.tr(\"\(key)\") differs between .vi and .en")
    }
}
let langDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("evkit-check-lang-\(UUID().uuidString)").path
do {
    try FileManager.default.createDirectory(atPath: langDir, withIntermediateDirectories: true)
    var settings = EVSettings.defaults
    settings.uiLanguage = .en
    try SettingsStore.save(directory: langDir, settings: settings, macros: [:])
    let reloaded = try SettingsStore.load(directory: langDir)
    check(reloaded.settings.uiLanguage == .en, "uiLanguage = .en survives SettingsStore.save and SettingsStore.load")
} catch {
    check(false, "uiLanguage persistence threw: \(error)")
}
try? FileManager.default.removeItem(atPath: langDir)

runMiscChecks()
runOmniboxChecks()
runSpotlightChecks()
runSwitchSoundChecks()
runLaunchAgentChecks()

if failures > 0 {
    print("\(failures) check(s) failed")
    exit(1)
}
print("EVKeyKit self-check passed")
