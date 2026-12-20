import SwiftUI

/// Thanh chọn 2–3 lựa chọn ngắn: viên `brand-fill` trượt giữa các ô (340ms), chữ đang chọn màu trắng.
struct SettingsSegmented<Value: Hashable>: View {
    let choices: [ChoiceOption<Value>]
    @Binding var selection: Value

    @Namespace private var thumb
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var appearance = GlassAppearance.shared

    var body: some View {
        let tokens = Tokens(scheme)
        let monochrome = appearance.accent == .graphite
        HStack(spacing: 0) {
            ForEach(choices) { choice in
                let selected = selection == choice.value
                Text(choice.label)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(selected ? (monochrome ? tokens.primaryFg : Color.white) : tokens.fg)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background {
                        if selected {
                            Group {
                                if monochrome {
                                    Capsule().fill(tokens.primary)
                                } else {
                                    BrandFill()
                                        .clipShape(Capsule())
                                        .shadow(color: appearance.accent.shadow, radius: 4, y: 2)
                                }
                            }
                            .matchedGeometryEffect(id: "thumb", in: thumb)
                        }
                    }
                    .contentShape(Rectangle())
                    .pointerCursor()
                    .onTapGesture { selection = choice.value }
            }
        }
        .padding(3)
        .background(appearance.material == .glass ? tokens.lgBtn : tokens.control, in: Capsule())
        .motion(Motion.slide(), value: selection)
    }
}
