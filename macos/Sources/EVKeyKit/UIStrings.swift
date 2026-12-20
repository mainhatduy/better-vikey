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
        "window.title": ("Better-ViKey", "Better-ViKey"),
        "tab.typing": ("Gõ tiếng Việt", "Typing"),
        "tab.macro": ("Gõ tắt", "Macros"),
        "tab.apps": ("Ứng dụng", "Apps"),
        "tab.translate": ("Dịch & AI", "Translate & AI"),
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
        "smart.spellCheck": ("Kiểm tra chính tả", "Spell check"),
        "smart.restore": ("Giữ từ không phải tiếng Việt", "Keep non-Vietnamese words"),
        "smart.english": ("Khôi phục từ tiếng Anh", "Restore English words"),
        "smart.englishUndo": ("Backspace hoàn tác khôi phục", "Backspace undoes restore"),
        "smart.englishExtra": ("Từ thêm", "Extra words"),
        "smart.englishExcluded": ("Không khôi phục", "Never restore"),
        "smart.quickTyping": ("Gõ nhanh", "Quick typing"),
        "smart.quickTelex": ("Telex nhanh", "Quick Telex"),
        "smart.quickStart": ("Phụ âm đầu nhanh", "Quick initial consonants"),
        "smart.quickEnd": ("Phụ âm cuối nhanh", "Quick final consonants"),
        "smart.customConsonants": ("Phụ âm thêm (Z, F, W, J)", "Extra consonants (Z, F, W, J)"),
        "smart.perApp": ("Nhớ chế độ theo ứng dụng", "Remember mode per app"),
        "smart.escUndo": ("Hoàn tác bằng Esc", "Undo with Esc"),
        "smart.capitalize": ("Viết hoa", "Capitalize"),
        "smart.autoCapitalize": ("Tự viết hoa đầu câu", "Capitalize sentences"),
        "smart.capsPunct": ("Sau . ? !", "After . ? !"),
        "smart.capsEnter": ("Sau Enter", "After Enter"),
        "smart.capsFirst": ("Chữ đầu tiên", "First letter"),
        "smart.macroCase": ("Theo kiểu chữ viết tắt", "Match letter case"),

        // Macros tab
        "macro.key": ("Viết tắt", "Abbreviation"),
        "macro.value": ("Thay thế", "Replacement"),
        "macro.delete": ("Xóa", "Delete"),
        "macro.rowIncomplete": ("Dòng %@: nhập đủ cả hai ô hoặc xóa.", "Row %@: fill both fields or delete."),
        "macro.save": ("Lưu", "Save"),
        "macro.add": ("+ Thêm", "+ Add"),

        // Excluded apps tab
        "apps.addRunning": ("+ Ứng dụng đang chạy", "+ Running apps"),
        "apps.addRecent": ("+ Vừa dùng", "+ Last used"),
        "apps.add": ("Thêm", "Add"),
        "apps.empty": ("Chưa ghi nhận ứng dụng nào.", "No recent app recorded."),

        // Consonant chips
        "consonant.placeholder": ("a–z", "a–z"),
        "consonant.error.invalid": ("Nhập một chữ cái a–z không dấu.", "Enter one a–z letter without accents."),
        "consonant.error.duplicate": ("\"%@\" đã có.", "\"%@\" already exists."),

        // System tab
        "system.uiLanguage": ("Ngôn ngữ", "Language"),
        "system.launchAtLogin": ("Mở khi đăng nhập", "Start at login"),
        "system.speakOnSwitch": ("Âm thanh khi chuyển chế độ", "Sound on mode switch"),
        "system.lookHeading": ("Giao diện", "Appearance"),
        "system.systemHeading": ("Hệ thống", "System"),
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
        "glass.theme": ("Chủ đề", "Theme"),
        "glass.needsMacOS26": ("Liquid Glass cần macOS 26+; bản cũ dùng nền mờ.", "Liquid Glass requires macOS 26+; older macOS uses blur."),
        "glass.theme.system": ("Hệ thống", "System"),
        "glass.theme.light": ("Sáng", "Light"),
        "glass.theme.dark": ("Tối", "Dark"),
        "glass.accent": ("Màu nhấn", "Accent"),
        "glass.material": ("Chất liệu", "Material"),
        "glass.transparency": ("Độ trong", "Transparency"),
        "material.plain": ("Phẳng", "Plain"),
        "material.glass": ("Liquid Glass", "Liquid Glass"),
        "accent.ocean": ("Đại dương", "Ocean"),
        "accent.orchid": ("Lan tím", "Orchid"),
        "accent.sunset": ("Hoàng hôn", "Sunset"),
        "accent.mint": ("Bạc hà", "Mint"),
        "accent.graphite": ("Đơn sắc", "Monochrome"),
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

        // Translation
        "translate.hotkey": ("Phím tắt dịch", "Translate hotkey"),
        "translate.action": ("Sau khi dịch", "After translating"),
        "translate.action.show": ("Chỉ hiện", "Show only"),
        "translate.action.copy": ("Sao chép", "Copy"),
        "translate.action.replace": ("Thay thế", "Replace"),
        "translate.displayTime": ("Thời gian hiện", "Display time"),
        "translate.unit.ms": ("ms", "ms"),
        "translate.unit.s": ("giây", "s"),
        "translate.unit.never": ("Không đóng", "Never"),
        "translate.service": ("Dịch vụ", "Service"),
        "translate.loading": ("Đang dịch…", "Translating…"),
        "translate.error.noSelection": ("Chưa chọn văn bản.", "No text selected."),
        "translate.error.tooLong": ("Văn bản quá dài.", "Text is too long."),
        "translate.error.failed": ("Lỗi dịch: %@", "Translate failed: %@"),

        // Action panel
        "actions.hotkey": ("Phím tắt bảng hành động", "Action panel hotkey"),
        "actions.title": ("Hành động", "Actions"),
        "actions.translate": ("Dịch thuật", "Translate"),
        "actions.add_diacritics": ("Thêm dấu", "Add diacritics"),
        "actions.fix_spelling": ("Sửa chính tả", "Fix spelling"),
        "actions.rewrite": ("Viết lại", "Rewrite"),
        "actions.rewrite_formal": ("Trang trọng", "Formal"),
        "actions.rewrite_shorter": ("Ngắn gọn", "Shorter"),
        "actions.rewrite_friendly": ("Thân thiện", "Friendly"),
        "actions.copy": ("Sao chép", "Copy"),
        "actions.close": ("Đóng", "Close"),
        "actions.convert": ("Chuyển mã", "Convert"),
        "actions.convert_unicode": ("Unicode", "Unicode"),
        "actions.convert_tcvn3": ("TCVN3", "TCVN3"),
        "actions.convert_vni": ("VNI", "VNI"),
        "actions.text": ("Chữ", "Text"),
        "actions.strip_marks": ("Bỏ dấu", "Remove marks"),
        "actions.case_upper": ("HOA", "UPPER"),
        "actions.case_lower": ("thường", "lower"),
        "actions.case_title": ("Hoa Đầu Từ", "Title Case"),
        "actions.loading.text": ("Đang xử lý…", "Working…"),
        "actions.loading.translate": ("Đang dịch…", "Translating…"),
        "actions.loading.add_diacritics": ("Đang thêm dấu…", "Adding diacritics…"),
        "actions.loading.fix_spelling": ("Đang sửa chính tả…", "Fixing spelling…"),
        "actions.loading.rewrite": ("Đang viết lại…", "Rewriting…"),
        "actions.loading.convert": ("Đang chuyển mã…", "Converting…"),
        "actions.setup_gemini": ("Cài API key Gemini để dùng AI…", "Set up Gemini API key for AI…"),
        "actions.error.tooLong": ("Văn bản quá dài.", "Text is too long."),
        "actions.error.convert": ("Không chuyển mã được.", "Could not convert text."),

        // Gemini
        "gemini.key": ("API key Gemini", "Gemini API key"),
        "gemini.key.save": ("Lưu", "Save"),
        "gemini.key.delete": ("Xóa", "Delete"),
        "gemini.key.placeholderSet": ("Đã lưu (nhập để thay)", "Saved (enter to replace)"),
        "gemini.key.placeholderUnset": ("Dán API key", "Paste API key"),
        "gemini.key.statusSet": ("Đã lưu trong Keychain.", "Saved in Keychain."),
        "gemini.key.statusUnset": ("Chưa có key.", "No key saved."),
        "gemini.key.checking": ("Đang kiểm tra…", "Checking…"),
        "gemini.key.saved": ("Đã lưu API key", "API key saved"),
        "gemini.key.deleted": ("Đã xóa API key", "API key deleted"),
        "gemini.error.refused": ("Gemini từ chối yêu cầu", "Gemini refused the request"),
        "gemini.error.noContent": ("Gemini không trả về nội dung", "Gemini returned no content"),
        "gemini.error.invalidKey": ("API key không hợp lệ", "Invalid Gemini API key"),
        "gemini.error.quota": ("Hết quota Gemini", "Gemini quota exceeded"),
        "gemini.error.generic": ("Lỗi Gemini", "Gemini error"),
        "gemini.error.invalidResponse": ("Phản hồi không hợp lệ", "Invalid Gemini response"),
        "gemini.error.network": ("Lỗi mạng khi gọi Gemini", "Network error reaching Gemini"),
        "gemini.error.noText": ("Không có văn bản", "No text to process"),
        "gemini.error.emptyKey": ("API key trống", "API key is empty"),
        "gemini.error.noKey": ("Chưa lưu API key Gemini", "No Gemini API key saved"),
        "gemini.error.keychainSave": ("Không lưu được vào Keychain", "Could not save to Keychain"),
        "gemini.error.keychainDelete": ("Không xóa được khỏi Keychain", "Could not delete from Keychain"),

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
        "typing.toneHeading": ("Bỏ dấu & Phím tắt", "Tones & Keys"),
    ]
}
