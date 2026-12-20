import EVKeyKit
import SwiftUI

/// Native macOS sidebar: compact brand header, 4 navigation tabs, and subtle version · GitHub footer.
struct SettingsSidebar: View {
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject private var state = AppState.shared

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.sm) {
                LogoMark(letter: state.isEnglish ? "E" : "V", size: 22)
                Text("Better-ViKey")
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.lg)
            .padding(.top, Space.sm)
            .padding(.bottom, Space.sm)

            List(SettingsTab.allCases, selection: $navigation.tab) { tab in
                Label {
                    Text(tab.title)
                } icon: {
                    Image(systemName: tab.symbol)
                        .foregroundStyle(.secondary)
                }
                .tag(tab)
            }
            .listStyle(.sidebar)

            Divider()

            footer
        }
    }

    private var footer: some View {
        let versionLabel = state.version.first?.isNumber == true ? "v\(state.version)" : state.version
        return HStack(spacing: Space.xs) {
            Text(versionLabel)
                .foregroundStyle(.secondary)
            Text("·")
                .foregroundStyle(.tertiary)
            Button("GitHub", action: state.openGitHub)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .pointerCursor()
            Spacer(minLength: 0)
        }
        .font(.caption)
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
    }
}
