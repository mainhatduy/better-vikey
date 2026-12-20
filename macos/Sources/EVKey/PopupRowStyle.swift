import SwiftUI

/// Full-width popup row button style: highlights with system accent color on hover.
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

    init(pressed: Bool, leadingInset: CGFloat, @ViewBuilder content: () -> Content) {
        self.pressed = pressed
        self.leadingInset = leadingInset
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        content
            .foregroundStyle(hovered ? Color.white : Color.primary)
            .padding(.leading, leadingInset)
            .padding(.trailing, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if hovered {
                    shape.fill(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
            .opacity(pressed ? 0.85 : 1)
            .onHover { hovered = $0 }
    }
}
