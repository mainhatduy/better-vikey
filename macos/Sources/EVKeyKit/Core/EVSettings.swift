import Foundation

// Mirrors crates/engine/src/settings.rs. Raw values are the serde spellings; keep both in sync.

public enum InputKind: String, Codable, Equatable, CaseIterable {
    case telex
    case vni
    case simpleTelex1 = "simple_telex1"
    case simpleTelex2 = "simple_telex2"
}

public enum TonePlacement: String, Codable, Equatable, CaseIterable {
    case new
    case old
}

public enum CodeTable: String, Codable, Equatable, CaseIterable {
    case unicode
    case tcvn3
    case vniWindows = "vni_windows"
    case unicodeCompound = "unicode_compound"
}

public enum TempOffKey: String, Codable, Equatable, CaseIterable {
    case none
    case ctrl
    case alt
}

/// Display language of every EVKey screen; not the V/E Chế độ.
public enum UILanguage: String, Codable, Equatable, CaseIterable {
    case vi
    case en
}

public enum ToggleSoundMode: String, Codable, Equatable, CaseIterable {
    case off
    case single
    case perLanguage = "per_language"

    public var rawUInt8: UInt8 {
        switch self {
        case .off: return 0
        case .single: return 1
        case .perLanguage: return 2
        }
    }

    public init(clamping value: UInt8) {
        switch value {
        case 1: self = .single
        case 2: self = .perLanguage
        default: self = .off
        }
    }
}

public struct EVSettings: Codable, Equatable {
    public var inputType: InputKind
    public var tonePlacement: TonePlacement
    public var codeTable: CodeTable
    public var freeMark: Bool
    public var checkSpelling: Bool
    public var restoreIfWrongSpelling: Bool
    /// Beta: common English words Telex changed are put back as typed at the word end.
    public var restoreEnglish: Bool
    /// Own words also restored, and built-in words never restored, by `restoreEnglish`.
    public var englishWordsExtra: [String]
    public var englishWordsExcluded: [String]
    /// Backspace right after a restore brings the Telex form back.
    public var undoEnglishRestore: Bool
    public var quickTelex: Bool
    public var quickStartConsonant: Bool
    public var quickEndConsonant: Bool
    public var upperCaseFirstChar: Bool
    /// Which places capitalize the next letter when `upperCaseFirstChar` is on.
    public var upperCaseAfterPunct: Bool
    public var upperCaseAfterEnter: Bool
    public var upperCaseFirstLetter: Bool
    public var allowConsonantZfwj: Bool
    public var autoCapsMacro: Bool
    /// Esc while a word is composing restores the typed keys and stops conversion for that word.
    public var undoWord: Bool
    /// Each app keeps its own Chế độ V/E; the core stores the records in `app_modes.toml`.
    public var rememberAppMode: Bool
    /// Plays a short sound on user-initiated V/E switches.
    public var toggleSound: Bool
    /// Sound mode on V/E switch (`off`, `single`, `per_language`).
    public var toggleSoundMode: ToggleSoundMode
    /// Play switch sound on automatic per-app and Spotlight mode switches.
    public var toggleSoundOnAppSwitch: Bool
    /// Letters a-z accepted as syllable starts while `allowConsonantZfwj` is on (engine `custom_consonants`).
    public var customConsonants: [String]
    /// Windows executable names. Not edited on macOS, but kept so a save does not drop them.
    public var excludedApps: [String]
    /// macOS bundle identifiers where EVKey never converts keys.
    public var excludedAppsMacos: [String]
    public var tempOffKey: TempOffKey
    public var toggleHotkey: String
    public var bannerOpacity: Int
    public var bannerBlur: Int
    public var bannerBg: String
    public var bannerBorder: String
    public var bannerText: String
    /// Gradient end colours (`#rrggbb`); empty keeps the matching colour solid.
    public var bannerBgEnd: String
    public var bannerBorderEnd: String
    public var bannerTextEnd: String
    public var uiLanguage: UILanguage
    public var autoCheckUpdates: Bool
    /// Version the user chose to skip; its update popup is not shown again.
    public var skippedUpdate: String

    /// Engine defaults, read from the core (the hotkey default depends on the platform).
    public static let defaults: EVSettings = SettingsStore.engineDefaults()

    enum CodingKeys: String, CodingKey {
        case inputType = "input_type"
        case tonePlacement = "tone_placement"
        case codeTable = "code_table"
        case freeMark = "free_mark"
        case checkSpelling = "check_spelling"
        case restoreIfWrongSpelling = "restore_if_wrong_spelling"
        case restoreEnglish = "restore_english"
        case englishWordsExtra = "english_words_extra"
        case englishWordsExcluded = "english_words_excluded"
        case undoEnglishRestore = "undo_english_restore"
        case quickTelex = "quick_telex"
        case quickStartConsonant = "quick_start_consonant"
        case quickEndConsonant = "quick_end_consonant"
        case upperCaseFirstChar = "upper_case_first_char"
        case upperCaseAfterPunct = "upper_case_after_punct"
        case upperCaseAfterEnter = "upper_case_after_enter"
        case upperCaseFirstLetter = "upper_case_first_letter"
        case allowConsonantZfwj = "allow_consonant_zfwj"
        case autoCapsMacro = "auto_caps_macro"
        case undoWord = "undo_word"
        case rememberAppMode = "remember_app_mode"
        case toggleSound = "toggle_sound"
        case toggleSoundMode = "toggle_sound_mode"
        case toggleSoundOnAppSwitch = "toggle_sound_on_app_switch"
        case customConsonants = "custom_consonants"
        case excludedApps = "excluded_apps"
        case excludedAppsMacos = "excluded_apps_macos"
        case tempOffKey = "temp_off_key"
        case toggleHotkey = "toggle_hotkey"
        case bannerOpacity = "banner_opacity"
        case bannerBlur = "banner_blur"
        case bannerBg = "banner_bg"
        case bannerBorder = "banner_border"
        case bannerText = "banner_text"
        case bannerBgEnd = "banner_bg_end"
        case bannerBorderEnd = "banner_border_end"
        case bannerTextEnd = "banner_text_end"
        case uiLanguage = "ui_language"
        case autoCheckUpdates = "auto_check_updates"
        case skippedUpdate = "skipped_update"
    }
}
