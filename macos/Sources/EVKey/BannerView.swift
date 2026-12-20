import EVKeyKit
import SwiftUI

/// Secure Input banner: single-line floating capsule with lock icon and active app name.
struct BannerView: View {
    let settings: EVSettings
    let appName: String

    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: "lock.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(appName) · \(UIStrings.tr("banner.title"))")
                .font(.callout.weight(.medium))
                .lineLimit(1)
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
        .fixedSize()
        .modifier(BannerSurfaceModifier())
    }
}

private struct BannerSurfaceModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                }
        }
    }
}

/// Panel content: reads live state so text updates without rebuilding the panel.
struct BannerHost: View {
    @ObservedObject private var state = AppState.shared
    @State private var lastHolder = ""

    var body: some View {
        let holder = state.secureHolder ?? (lastHolder.isEmpty ? DebugOptions.bannerApp : lastHolder) ?? ""
        BannerView(settings: state.settings, appName: holder.isEmpty ? UIStrings.tr("banner.anApp") : holder)
            .onReceive(state.$secureHolder) { if let h = $0 { lastHolder = h } }
    }
}
