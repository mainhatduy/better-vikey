import Foundation

/// Every user-visible string of the macOS app, keyed by a stable id.
/// Labels that read the same in both languages (Telex, VNI, Unicode, ⌘, ...) stay literal at the call site.
public enum UIStrings {
    /// Language the UI is drawn in. `AppState` keeps this in step with `EVSettings.uiLanguage`.
    public static var language: UILanguage = .vi

    /// Returns the text for `key` in the current `language`. `args` fill `%@` placeholders in order.
    public static func tr(_ key: String, _ args: CVarArg...) -> String {
        guard let pair = table[key] else {
            assertionFailure("Missing UI string: \(key)")
            return key
        }
        let text = language == .en ? pair.en : pair.vi
        return args.isEmpty ? text : String(format: text, arguments: args)
    }

    private static let table: [String: (vi: String, en: String)] = [
        // Shared
        "common.cancel": ("Hủy", "Cancel"),
        "common.openSettings": ("Mở cài đặt", "Open settings"),

        // Window and tabs
        "tab.typing": ("Gõ tiếng Việt", "Typing"),
        "tab.macro": ("Gõ tắt", "Macros"),
        "tab.apps": ("Ứng dụng", "Apps"),
        "tab.system": ("Hệ thống", "System"),

        // Menu bar popup
        "popup.header": ("Gõ tiếng Việt", "Vietnamese"),
        "popup.codeTable": ("Bảng mã", "Encoding"),
        "popup.excluded": ("Loại trừ: %@", "Excluded: %@"),
        "popup.macros": ("Gõ tắt…", "Macros…"),
        "popup.controlPanel": ("Cài đặt…", "Settings…"),
        "popup.quit": ("Thoát", "Quit"),
        "codeTable.unicodeCompound": ("Unicode tổ hợp", "Unicode compound"),

        // Typing tab
        "typing.access.granted": ("Đã cấp quyền Trợ năng", "Accessibility granted"),
        "typing.access.missing": ("Chưa có quyền Trợ năng", "Accessibility required"),
        "typing.access.missingDetail": ("Cần quyền Trợ năng để gõ tiếng Việt.", "Needed to type Vietnamese."),
        "typing.inputMethod": ("Kiểu gõ", "Input method"),
        "typing.tonePlacement": ("Vị trí dấu", "Tone placement"),
        "typing.tone.modern": ("Mới (hòa)", "New (hòa)"),
        "typing.tone.classic": ("Cũ (hoà)", "Old (hoà)"),
        "typing.codeTable": ("Bảng mã", "Encoding"),
        "typing.freeTone": ("Đặt dấu tự do", "Free tone placement"),

        // Hotkeys
        "keys.toggle": ("Chuyển Việt / Anh", "Switch V / E"),
        "keys.tempOff": ("Phím tạm tắt", "Pause key"),
        "keys.tempOff.none": ("Không", "None"),
        "keys.hotkey.none": ("Tắt", "Off"),

        // Smart typing & capitalization
        "smart.heading": ("Gõ thông minh", "Smart typing"),
        "smart.spellCheck": ("Kiểm tra chính tả", "Spell check"),
        "smart.restore": ("Khôi phục từ không phải tiếng Việt", "Restore non-Vietnamese words"),
        "smart.english": ("Khôi phục từ tiếng Anh", "Restore English words"),
        "smart.englishUndo": ("Backspace hoàn tác khôi phục", "Backspace undoes restore"),
        "smart.englishExtra": ("Từ bổ sung", "Extra words"),
        "smart.englishExcluded": ("Bỏ qua", "Never restore"),
        "smart.quickTelex": ("Telex nhanh", "Quick Telex"),
        "smart.quickStart": ("Phụ âm đầu", "Initial consonants"),
        "smart.quickEnd": ("Phụ âm cuối", "Final consonants"),
        "smart.customConsonants": ("Phụ âm thêm", "Extra consonants"),
        "smart.perApp": ("Nhớ chế độ theo ứng dụng", "Remember mode per app"),
        "smart.escUndo": ("Esc hoàn tác từ", "Undo word with Esc"),
        "smart.autoCapitalize": ("Tự viết hoa đầu câu", "Auto-capitalize"),
        "smart.capsPunct": ("Sau . ? !", "After . ? !"),
        "smart.capsEnter": ("Sau Enter", "After Enter"),
        "smart.capsFirst": ("Đầu dòng", "Line start"),
        "smart.macroCase": ("Tự viết hoa theo từ viết tắt", "Match letter case"),

        // Macros tab
        "macro.key": ("Viết tắt", "Abbreviation"),
        "macro.value": ("Thay thế", "Replacement"),
        "macro.delete": ("Xóa", "Delete"),
        "macro.rowIncomplete": ("Dòng %@: nhập đủ cả hai ô hoặc xóa.", "Row %@: fill both fields or delete."),
        "macro.save": ("Lưu", "Save"),
        "macro.add": ("+ Thêm", "+ Add"),

        // Excluded apps tab
        "apps.excludedHeading": ("Ứng dụng loại trừ", "Excluded apps"),
        "apps.excludedFooter": ("Tự tắt tiếng Việt trong các ứng dụng này.", "Vietnamese typing pauses automatically in these apps."),
        "apps.excludedEmpty": ("Chưa có ứng dụng nào.", "No excluded apps."),
        "apps.addHeading": ("Thêm ứng dụng", "Add app"),
        "apps.addRunning": ("+ Ứng dụng đang chạy", "+ Running apps"),
        "apps.addRecent": ("+ Vừa dùng", "+ Last used"),
        "apps.add": ("Thêm", "Add"),
        "apps.empty": ("Chưa ghi nhận ứng dụng nào.", "No recent app recorded."),

        // Consonant chips
        "consonant.placeholder": ("a–z", "a–z"),
        "consonant.error.invalid": ("Nhập một chữ cái a–z không dấu.", "Enter one a–z letter without accents."),
        "consonant.error.duplicate": ("\"%@\" đã có.", "\"%@\" already exists."),

        // System tab
        "system.generalHeading": ("Chung", "General"),
        "system.uiLanguage": ("Ngôn ngữ", "Language"),
        "system.launchAtLogin": ("Mở khi đăng nhập", "Start at login"),
        "system.launchAtLogin.requiresApproval": (
            "Cần cho phép Better-ViKey trong Cài đặt hệ thống > Cài đặt chung > Mục đăng nhập.",
            "Allow Better-ViKey in System Settings > General > Login Items."
        ),
        "system.speakOnSwitch": ("Âm thanh khi chuyển chế độ", "Sound on mode switch"),
        "system.soundMode.off": ("Tắt", "Off"),
        "system.soundMode.single": ("1 âm chung (VI & EN)", "Single (VI & EN)"),
        "system.soundMode.perLanguage": ("Âm riêng (VI / EN)", "Separate (VI / EN)"),
        "system.soundPreview.shared": ("Nghe thử", "Test sound"),
        "system.soundPreview.vi": ("Nghe thử VI", "Test VI"),
        "system.soundPreview.en": ("Nghe thử EN", "Test EN"),
        "system.soundOnAppSwitch": ("Phát khi tự chuyển theo ứng dụng", "Play on automatic app switch"),
        "system.configFiles": ("Cấu hình", "Config"),
        "system.openFolder": ("Mở thư mục", "Open folder"),
        "system.reset": ("Đặt lại mặc định", "Reset defaults"),
        "system.reset.title": ("Đặt lại toàn bộ cài đặt và gõ tắt?", "Reset all settings and macros?"),
        "system.reset.message": ("Cài đặt và gõ tắt hiện có sẽ bị ghi đè.", "Current settings and macros will be overwritten."),
        "system.reset.confirm": ("Đặt lại", "Reset"),

        // Secure Input banner
        "banner.title": ("Tạm tắt trong ô mật khẩu", "Paused in password field"),
        "banner.anApp": ("một ứng dụng", "an app"),

        // Appearance
        "glass.theme": ("Chủ đề", "Appearance"),
        "glass.theme.system": ("Hệ thống", "System"),
        "glass.theme.light": ("Sáng", "Light"),
        "glass.theme.dark": ("Tối", "Dark"),
        "pin.unpin": ("Bỏ ghim", "Unpin"),
        "pin.pin": ("Ghim cửa sổ", "Keep on top"),

        // Settings window notices
        "settings.accessNotice": ("Cần quyền Trợ năng trong Cài đặt hệ thống > Quyền riêng tư & Bảo mật > Trợ năng.", "Accessibility permission required in System Settings > Privacy & Security > Accessibility."),
        "settings.openAccessibility": ("Mở cài đặt", "Open settings"),
        "settings.reset": ("Đặt lại", "Reset"),

        // Errors
        "alert.saveFailed": ("Không lưu được cài đặt", "Could not save settings"),
        "error.configRead": ("Không đọc được cấu hình", "Could not read config"),
        "error.macroEmpty": ("Từ viết tắt trống.", "Abbreviation cannot be empty."),
        "error.macroDuplicate": ("Trùng từ viết tắt: %@", "Duplicate abbreviation: %@"),


        // Hotkey recorder
        "hotkey.recording": ("Nhấn phím… (Esc: hủy)", "Press keys… (Esc: cancel)"),
        "hotkey.unset": ("Chưa đặt", "Not set"),
        "hotkey.clear": ("Xoá phím tắt", "Clear hotkey"),
        "hotkey.needModifier": ("Giữ ⌃ ⌥ ⇧ hoặc ⌘ cùng một phím.", "Hold ⌃ ⌥ ⇧ or ⌘ with a key."),
        "hotkey.modifierOnly": ("Giữ ít nhất 2 phím bổ trợ hoặc thêm phím thường.", "Hold 2+ modifiers or add a key."),
        "hotkey.needKey": ("Thêm một phím thường.", "Add a regular key."),
        "hotkey.badKey": ("Chỉ nhận chữ, số, Space, F1–F12.", "Only letters, digits, Space, F1–F12."),
        "hotkey.taken": ("Phím này đã dùng cho phím tắt khác.", "Already used by another hotkey."),
        "hotkey.takenBy": ("Đã dùng cho “%@”.", "Already used by “%@”."),

        // Hero / Status row
        "hero.vietnamese": ("Tiếng Việt · %@", "Vietnamese · %@"),
        "hero.english": ("Tiếng Anh", "English"),
    ]
}
