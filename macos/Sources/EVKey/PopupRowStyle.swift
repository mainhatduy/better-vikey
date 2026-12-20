import SwiftUI

/// Hàng bấm toàn chiều rộng của popup: rê chuột thì nền `brand-fill` chữ trắng (như menu macOS), bấm thì lún nhẹ.
struct PopupRowStyle: ButtonStyle {
    var leadingInset: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        PopupRowHighlight(pressed: configuration.isPressed, leadingInset: leadingInset) {
            configuration.label
        }
    }
}

private struct PopupRowHighlight<Content: View>: View {
    let pressed: Bool
    let leadingInset: CGFloat
    let content: Content

    @State private var hovered = false
    @ObservedObject private var appearance = GlassAppearance.shared
    @Environment(\.colorScheme) private var scheme

    init(pressed: Bool, leadingInset: CGFloat, @ViewBuilder content: () -> Content) {
        self.pressed = pressed
        self.leadingInset = leadingInset
        self.content = content()
    }

    var body: some View {
        let tokens = Tokens(scheme)
        let monochrome = appearance.accent == .graphite
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        content
            .foregroundStyle(hovered ? (monochrome ? tokens.primaryFg : Color.white) : tokens.fg)
            .padding(.leading, leadingInset)
            .padding(.trailing, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if hovered {
                    if monochrome {
                        shape.fill(tokens.primary)
                    } else {
                        BrandFill().clipShape(shape).shadow(color: appearance.accent.shadow, radius: 5, y: 2)
                    }
                }
            }
            .contentShape(Rectangle())
            .scaleEffect(pressed ? 0.97 : 1)
            .onHover { hovered = $0 }
            .motion(.easeOut(duration: 0.12), value: hovered)
            .motion(pressed ? Motion.press : Motion.bounce, value: pressed)
    }
}
