import SwiftUI

/// Minimalist monochrome V/E badge.
struct LogoMark: View {
    var letter = "V"
    var size: CGFloat = 28
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        shape
            .fill(scheme == .dark ? Color(white: 0.92) : Color(white: 0.12))
            .overlay {
                Text(letter)
                    .font(.system(size: size * 0.52, weight: .bold))
                    .foregroundStyle(scheme == .dark ? Color(white: 0.1) : Color.white)
            }
            .frame(width: size, height: size)
    }
}
