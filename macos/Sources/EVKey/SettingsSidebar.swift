import EVKeyKit
import SwiftUI

/// Sidebar chữ thuần của Bảng điều khiển: logo, 6 mục (pill gradient trượt giữa các mục), chân trang gồm phiên bản và GitHub.
struct SettingsSidebar: View {
    @ObservedObject var navigation: SettingsNavigation
    let onSelect: (SettingsTab) -> Void
    @ObservedObject private var state = AppState.shared
    @ObservedObject private var appearance = GlassAppearance.shared
    @Environment(\.colorScheme) private var scheme
    @Namespace private var pill

    var body: some View {
        let tokens = Tokens(scheme)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 9) {
                LogoMark(letter: state.isEnglish ? "E" : "V", size: 28)
                Text("Better-ViKey")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.fg)
            }
            .padding(.top, 36)
            .padding(.horizontal, 12)
            .padding(.bottom, 14)

            ForEach(SettingsTab.allCases) { tab in
                item(tab, tokens: tokens)
            }

            Spacer(minLength: 12)
            footer(tokens: tokens)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            if appearance.material == .plain {
                tokens.sidebar.ignoresSafeArea()
            }
        }
        .motion(Motion.slide(), value: navigation.tab)
    }

    private func item(_ tab: SettingsTab, tokens: Tokens) -> some View {
        let selected = navigation.tab == tab
        let monochrome = appearance.accent == .graphite
        return Button {
            onSelect(tab)
        } label: {
            Text(tab.title)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? (monochrome ? tokens.primaryFg : Color.white) : tokens.fg)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.clear)
                            .background {
                                if monochrome {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tokens.primary)
                                } else {
                                    BrandFill().clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressButtonStyle(chrome: false))
    }

    private func footer(tokens: Tokens) -> some View {
        let versionLabel = state.version.first?.isNumber == true ? "v\(state.version)" : state.version
        return HStack(spacing: 8) {
            Text(versionLabel)
                .foregroundStyle(tokens.fgMuted)
            Text("·")
                .foregroundStyle(tokens.fgMuted.opacity(0.6))
            footerLink("GitHub", tokens: tokens, action: state.openGitHub)
            Spacer(minLength: 0)
        }
        .font(.system(size: 11.5))
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .overlay(alignment: .top) { Rectangle().fill(tokens.separator).frame(height: 1) }
    }

    private func footerLink(_ title: String, tokens: Tokens, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).contentShape(Rectangle()) }
            .buttonStyle(FooterLinkStyle(tokens: tokens))
    }
}

/// Chữ phụ, rê chuột thì sáng lên, bấm thì lún nhẹ.
private struct FooterLinkStyle: ButtonStyle {
    let tokens: Tokens

    func makeBody(configuration: Configuration) -> some View {
        FooterLinkLabel(label: configuration.label, pressed: configuration.isPressed, tokens: tokens)
    }
}

private struct FooterLinkLabel<Label: View>: View {
    let label: Label
    let pressed: Bool
    let tokens: Tokens
    @State private var hovered = false

    var body: some View {
        label
            .foregroundStyle(hovered ? tokens.fg : tokens.fgMuted)
            .scaleEffect(pressed ? 0.97 : 1)
            .onHover { hovered = $0 }
            .pointerCursor()
            .motion(.easeOut(duration: 0.12), value: hovered)
    }
}
