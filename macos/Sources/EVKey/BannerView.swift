import EVKeyKit
import SwiftUI

/// Secure Input banner: single-line monochrome pill with lock icon and active app name.
struct BannerView: View {
    let settings: EVSettings
    let appName: String
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var appearance = GlassAppearance.shared

    var body: some View {
        let tokens = Tokens(scheme)
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(tokens.fgMuted)
            Text("\(appName) · \(UIStrings.tr("banner.title"))")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tokens.fg)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .fixedSize()
        .background { surface(tokens: tokens) }
        .overlay {
            Capsule().strokeBorder(tokens.cardBorder, lineWidth: 1)
        }
    }

    @ViewBuilder private func surface(tokens: Tokens) -> some View {
        if appearance.material == .glass {
            if #available(macOS 26.0, *) {
                Color.clear.glassEffect(.regular, in: Capsule())
            } else {
                Capsule().fill(.ultraThinMaterial)
            }
        } else {
            Capsule().fill(tokens.surface)
        }
    }
}

/// Panel content: reads the live state so text and appearance update without rebuilding the panel.
struct BannerHost: View {
    @ObservedObject private var state = AppState.shared
    @State private var lastHolder = ""

    var body: some View {
        let holder = state.secureHolder ?? (lastHolder.isEmpty ? DebugOptions.bannerApp : lastHolder) ?? ""
        BannerView(settings: state.settings, appName: holder.isEmpty ? UIStrings.tr("banner.anApp") : holder)
            .onReceive(state.$secureHolder) { if let h = $0 { lastHolder = h } }
    }
}
