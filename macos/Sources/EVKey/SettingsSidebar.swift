import EVKeyKit
import SwiftUI

/// Sidebar chữ thuần của Bảng điều khiển: logo, 6 mục (pill gradient trượt giữa các mục), chân trang gồm phiên bản và GitHub.
struct SettingsSidebar: View {
    @ObservedObject var navigation: SettingsNavigation
    let onSelect: (SettingsTab) -> Void
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @Namespace private var pill

    var body: some View {
        let tokens = Tokens(scheme)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                LogoMark(letter: state.isEnglish ? "E" : "V", size: 34)
                Text("Better-ViKey")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tokens.fg)
            }
            .padding(.top, 34)
            .padding(.horizontal, 16)
            .padding(.bottom, 14)

            ForEach(SettingsTab.allCases) { tab in
                item(tab, tokens: tokens)
            }

            Spacer(minLength: 12)
            footer(tokens: tokens)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .motion(Motion.slide(), value: navigation.tab)
    }

    private func item(_ tab: SettingsTab, tokens: Tokens) -> some View {
        let selected = navigation.tab == tab
        return Button {
            onSelect(tab)
        } label: {
            Text(tab.title)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Color.white : tokens.fg)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {
                    if selected {
                        BrandFill()
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .shadow(color: GlassAppearance.shared.accent.shadow, radius: 7, y: 3)
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressButtonStyle(chrome: false))
    }

    private func footer(tokens: Tokens) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(UIStrings.tr("sidebar.version", state.version))
                .foregroundStyle(tokens.fgMuted)
            footerLink(UIStrings.tr("info.openGitHub"), tokens: tokens, action: state.openGitHub)
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .overlay(alignment: .top) { Rectangle().fill(tokens.separator).frame(height: 1).padding(.horizontal, 2) }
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
