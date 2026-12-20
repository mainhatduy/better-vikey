import EVKeyKit
import SwiftUI

/// Action panel menu: monochrome SF Symbols, muted AI pills, rewrite/convert/text chip groups, and Gemini setup link.
struct ActionMenuView: View {
    let run: (PanelAction) -> Void
    let setup: () -> Void
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    private static let tones: [(String, PanelAction)] = [GeminiAction.rewriteFormal, .rewriteShorter, .rewriteFriendly]
        .map { ("actions.\($0.rawValue)", .ai($0)) }
    private static let conversions: [(String, PanelAction)] = [
        ("actions.convert_unicode", .text("convert")),
        ("actions.convert_tcvn3", .text("convert_tcvn3")),
        ("actions.convert_vni", .text("convert_vni")),
    ]
    private static let textTools: [(String, PanelAction)] = ["strip_marks", "case_upper", "case_lower", "case_title"]
        .map { ("actions.\($0)", .text($0)) }

    var body: some View {
        let tokens = Tokens(scheme)
        let ai = state.geminiKeySaved
        VStack(alignment: .leading, spacing: 2) {
            Text(UIStrings.tr("actions.title").uppercased())
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(tokens.fgMuted)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(WindowDragArea())
            ActionMenuRow(symbol: "globe", title: UIStrings.tr("actions.translate")) { run(.ai(.translate)) }
            ActionMenuRow(symbol: "character", title: UIStrings.tr("actions.add_diacritics"), ai: true, enabled: ai) { run(.ai(.addDiacritics)) }
            ActionMenuRow(symbol: "checkmark", title: UIStrings.tr("actions.fix_spelling"), ai: true, enabled: ai) { run(.ai(.fixSpelling)) }
            chipGroup(symbol: "pencil", title: "actions.rewrite", chips: Self.tones, enabled: ai, tokens: tokens)
            chipGroup(symbol: "arrow.left.arrow.right", title: "actions.convert", chips: Self.conversions, enabled: true, tokens: tokens)
            chipGroup(symbol: "textformat", title: "actions.text", chips: Self.textTools, enabled: true, tokens: tokens)
            if !ai {
                Button(action: setup) {
                    Text(UIStrings.tr("actions.setup_gemini"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.fgMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(tokens.control, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(tokens.cardBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressButtonStyle(chrome: false))
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    private func chipGroup(symbol: String, title: String, chips: [(String, PanelAction)], enabled: Bool, tokens: Tokens) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tokens.fgMuted)
                .frame(width: 18, height: 18)
                .padding(.top, 2)
            Text(UIStrings.tr(title))
                .font(.system(size: 13))
                .foregroundStyle(tokens.fg)
                .lineLimit(1)
                .frame(width: 68, alignment: .leading)
                .padding(.top, 2)
            ActionChipFlow(chips: chips, run: run)
                .disabled(!enabled)
                .opacity(enabled ? 1 : 0.4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
    }
}
