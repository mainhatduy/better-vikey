import SwiftUI

/// Switch thương hiệu: bật = `brand-fill`, tắt = `switch-off`. Cỡ thường 40×24, cỡ lớn 54×32 (hero).
/// Núm trắng giãn ngang khi đang bấm rồi nảy sang vị trí mới.
struct SettingsSwitchStyle: ToggleStyle {
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            EmptyView()
        }
        .pointerCursor()
        .buttonStyle(Track(isOn: configuration.isOn, large: large))
    }

    private struct Track: ButtonStyle {
        let isOn: Bool
        let large: Bool
        @Environment(\.colorScheme) private var scheme
        @ObservedObject private var appearance = GlassAppearance.shared

        func makeBody(configuration: Configuration) -> some View {
            let tokens = Tokens(scheme)
            let monochrome = appearance.accent == .graphite
            let width: CGFloat = large ? 48 : 38
            let height: CGFloat = large ? 28 : 22
            let inset: CGFloat = 3
            let knob = height - inset * 2
            let knobWidth = configuration.isPressed ? knob * 1.3 : knob
            let travel = width - inset * 2 - knobWidth
            ZStack(alignment: .leading) {
                Capsule().fill(tokens.switchOff)
                Group {
                    if monochrome {
                        Capsule().fill(tokens.primary)
                    } else {
                        BrandFill().clipShape(Capsule())
                    }
                }
                .opacity(isOn ? 1 : 0)
                Capsule()
                    .fill(isOn && monochrome ? tokens.primaryFg : .white)
                    .shadow(color: .black.opacity(0.18), radius: 1, y: 0.5)
                    .frame(width: knobWidth, height: knob)
                    .offset(x: inset + (isOn ? travel : 0))
            }
            .frame(width: width, height: height)
            .motion(.spring(response: 0.34, dampingFraction: 0.62), value: isOn)
            .motion(.easeOut(duration: 0.14), value: configuration.isPressed)
        }
    }
}
