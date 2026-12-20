import EVKeyKit
import SwiftUI

/// Main Settings window: native NavigationSplitView with compact sidebar and grouped form detail.
struct SettingsView: View {
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject private var state = AppState.shared
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var showWelcome = !WelcomeView.seen

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SettingsSidebar(navigation: navigation)
                .navigationSplitViewColumnWidth(188)
        } detail: {
            VStack(spacing: 0) {
                notices
                detail
            }
            .navigationTitle(navigation.tab.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    SettingsPinButton()
                }
            }
        }
        .frame(minWidth: 640, minHeight: 460)
        .overlay {
            if showWelcome {
                WelcomeView(onClose: closeWelcome)
                    .transition(.opacity)
            }
        }
        .noFocusRing()
    }

    private func closeWelcome() {
        WelcomeView.seen = true
        withAnimation(.easeOut(duration: 0.2)) { showWelcome = false }
    }

    @ViewBuilder
    private var notices: some View {
        if !state.accessibilityTrusted {
            SettingsNoticeBanner(
                text: UIStrings.tr("settings.accessNotice"),
                buttonTitle: UIStrings.tr("settings.openAccessibility"),
                action: state.openAccessibilitySettings
            )
        }
        if let error = state.configError {
            SettingsNoticeBanner(text: error, buttonTitle: UIStrings.tr("settings.reset")) {
                if confirmResetConfig() { state.perform { try state.resetConfig() } }
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch navigation.tab {
        case .typing: SettingsTypingTab()
        case .macro: SettingsMacroTab()
        case .apps: SettingsAppsTab()
        case .system: SettingsSystemTab()
        }
    }
}

private struct SettingsNoticeBanner: View {
    let text: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: Space.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(text)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(buttonTitle, action: action)
                .controlSize(.small)
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
        .background(.regularMaterial)
        Divider()
    }
}
