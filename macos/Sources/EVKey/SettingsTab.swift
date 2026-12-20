import EVKeyKit
import Foundation

/// Sidebar sections of Settings, in sidebar order.
enum SettingsTab: String, CaseIterable, Identifiable {
    case typing, macro, apps, system

    var id: String { rawValue }

    /// Maps `EVKEY_DEBUG_TAB` values, routing legacy `keys` to `.typing`.
    static func fromDebug(_ raw: String) -> SettingsTab? {
        if raw == "keys" { return .typing }
        return SettingsTab(rawValue: raw)
    }

    var title: String {
        switch self {
        case .typing: UIStrings.tr("tab.typing")
        case .macro: UIStrings.tr("tab.macro")
        case .apps: UIStrings.tr("tab.apps")
        case .system: UIStrings.tr("tab.system")
        }
    }

    var symbol: String {
        switch self {
        case .typing: "keyboard"
        case .macro: "text.badge.plus"
        case .apps: "app.dashed"
        case .system: "gearshape"
        }
    }
}
