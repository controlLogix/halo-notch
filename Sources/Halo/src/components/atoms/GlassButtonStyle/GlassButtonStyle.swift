import SwiftUI

struct GlassButtonStyleCompat: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .haloGlass(Capsule(), tint: prominent ? Color.accentColor.opacity(0.6) : nil, interactive: true)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == GlassButtonStyleCompat {
    static var haloGlass: GlassButtonStyleCompat { GlassButtonStyleCompat() }
    static var haloGlassProminent: GlassButtonStyleCompat { GlassButtonStyleCompat(prominent: true) }
}
