import AppKit
import EVKeyKit
import SwiftUI

/// Appearance preference for EVKey windows: follow macOS, or force Light / Dark.
@MainActor
final class GlassAppearance: ObservableObject {
    static let shared = GlassAppearance()

    enum Theme: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }
        var label: String {
            switch self {
            case .system: UIStrings.tr("glass.theme.system")
            case .light: UIStrings.tr("glass.theme.light")
            case .dark: UIStrings.tr("glass.theme.dark")
            }
        }
        /// nil follows the system.
        var appearance: NSAppearance? {
            switch self {
            case .system: nil
            case .light: NSAppearance(named: .aqua)
            case .dark: NSAppearance(named: .darkAqua)
            }
        }
    }

    @Published var theme: Theme {
        didSet {
            defaults.set(theme.rawValue, forKey: "glass.theme")
            NSApp.appearance = theme.appearance
        }
    }

    private let defaults = UserDefaults.standard

    private init() {
        theme = Theme(rawValue: defaults.string(forKey: "glass.theme") ?? "") ?? .system
    }

    /// Applies the saved theme; call once at launch.
    func applyTheme() { NSApp.appearance = theme.appearance }

    func reset() {
        theme = .system
    }
}

extension View {
    /// Hides the initial keyboard-focus ring when a window opens (macOS 14+).
    @ViewBuilder func noFocusRing() -> some View {
        if #available(macOS 14.0, *) { focusEffectDisabled() } else { self }
    }
}
