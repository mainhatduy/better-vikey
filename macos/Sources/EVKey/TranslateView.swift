import EVKeyKit
import SwiftUI

/// The translate popup: translated text, error, or "Translating…" with a 2pt top drain bar.
struct TranslateView: View {
    @ObservedObject var model: TranslateModel
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ms = state.settings.translatePopupMs
        VStack(spacing: 0) {
            DrainBar(active: model.status != .loading && ms > 0, token: model.token, seconds: Double(ms) / 1000)
            ViewThatFits(in: .vertical) {
                padded
                ScrollView { padded }
            }
        }
        .frame(width: 300)
        .glassSurface(cornerRadius: 12)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { TranslateController.shared.close() }
    }

    private var padded: some View {
        content
            .font(.system(size: 14.5, weight: .regular))
            .lineSpacing(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
    }

    @ViewBuilder private var content: some View {
        switch model.status {
        case .loading:
            Text(UIStrings.tr("translate.loading"))
                .foregroundStyle(Tokens(scheme).fgMuted)
        case .ok:
            Text(model.result)
                .foregroundStyle(Tokens(scheme).fg)
        case .failed(let failure):
            Text(failure.message)
                .foregroundStyle(Tokens(scheme).danger)
        }
    }
}

/// 2 pt bar flush with the top edge; drains over the display time.
struct DrainBar: View {
    let active: Bool
    let token: Int
    let seconds: Double
    @State private var drained = false
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var appearance = GlassAppearance.shared

    var body: some View {
        Group {
            if appearance.accent == .graphite {
                Tokens(scheme).fgMuted.opacity(0.6)
            } else {
                BrandLine()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 2)
        .scaleEffect(x: drained ? 0 : 1, anchor: .leading)
        .opacity(active ? 1 : 0)
        .task(id: token) {
            drained = false
            guard active else { return }
            try? await Task.sleep(nanoseconds: 30_000_000)
            withAnimation(.linear(duration: seconds)) { drained = true }
        }
    }
}
