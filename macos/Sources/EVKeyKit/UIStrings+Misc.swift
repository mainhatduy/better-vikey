import Foundation

/// Strings of the welcome screen, the Advanced sections and the backup/import rows. Same shape as the main table in
/// `UIStrings.swift`, kept apart so the two can change independently. Texts mirror crates/app/ui/i18n.js.
extension UIStrings {
    /// Returns the text for `key` in the current `language`. `args` fill `%@`/`%ld` placeholders in order.
    public static func misc(_ key: String, _ args: CVarArg...) -> String {
        guard let pair = miscTable[key] else {
            assertionFailure("Missing UI string: \(key)")
            return key
        }
        let text = language == .en ? pair.en : pair.vi
        return args.isEmpty ? text : String(format: text, arguments: args)
    }

    private static let miscTable: [String: (vi: String, en: String)] = [
        "advanced": ("Nâng cao", "Advanced"),
        // Welcome screen
        "welcome.title": ("Chào mừng đến Better-ViKey", "Welcome to Better-ViKey"),
        "welcome.sub": (
            "Thiết lập nhanh trong 3 bước.",
            "Quick setup in 3 steps."),
        "welcome.stepInput": ("Kiểu gõ", "Input method"),
        "welcome.stepToggle": ("Chuyển Việt ⇄ Anh", "Switch V ⇄ E"),
        "welcome.toggleLine": (
            "Nhấn %@ bất cứ lúc nào.", "Press %@ anytime."),
        "welcome.toggleNone": (
            "Nhấn icon Better-ViKey trên thanh menu để chuyển.",
            "Click the Better-ViKey menu bar icon to switch."),
        "welcome.stepTry": ("Gõ thử", "Try typing"),
        "welcome.tryTelex": ("vieejt nam → việt nam", "vieejt nam → việt nam"),
        "welcome.tryVni": ("vie65t nam → việt nam", "vie65t nam → việt nam"),
        "welcome.skip": ("Bỏ qua", "Skip"),
        "welcome.start": ("Bắt đầu", "Get started"),

        // Macro import (UniKey / OpenKey)
        "macroImport.title": ("Nhập UniKey / OpenKey", "Import UniKey / OpenKey"),
        "macroImport.replace": ("Thay toàn bộ", "Replace all"),
        "macroImport.button": ("Nhập…", "Import…"),
        "macroImport.done": ("Đã nhập %ld gõ tắt", "Imported %ld macros"),
        "macroImport.confirm": (
            "Xóa toàn bộ gõ tắt hiện có rồi nhập?", "Delete all current macros and import?"),
        "macroImport.replaceAction": ("Thay toàn bộ", "Replace all"),

        // Backup
        "backup.heading": ("Sao lưu", "Backup"),
        "backup.exportTitle": ("Xuất cấu hình", "Export config"),
        "backup.exportButton": ("Xuất", "Export"),
        "backup.exportDone": ("Đã lưu %@", "Saved %@"),
        "backup.importTitle": ("Nhập cấu hình", "Import config"),
        "backup.importButton": ("Chọn file…", "Choose file…"),
        "backup.importConfirm": (
            "Thay toàn bộ cài đặt và gõ tắt?", "Replace all settings and macros?"),
        "backup.importDone": ("Đã nhập cấu hình", "Config imported"),
        "backup.importAction": ("Thay thế", "Replace"),
        "backup.readFailed": ("Không đọc được file: %@", "Read failed: %@"),
        "backup.writeFailed": ("Không ghi được file: %@", "Write failed: %@"),
    ]
}
