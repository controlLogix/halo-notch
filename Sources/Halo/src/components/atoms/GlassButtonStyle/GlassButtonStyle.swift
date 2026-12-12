import SwiftUI

struct GlassButtonStyleCompat: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HaloDesign.control)
            .padding(HaloDesign.controlInsets)
            .haloGlass(Capsule(), tint: prominent ? Color.accentColor.opacity(0.6) : nil, interactive: true)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : HaloDesign.press, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == GlassButtonStyleCompat {
    static var haloGlass: GlassButtonStyleCompat { GlassButtonStyleCompat() }
    static var haloGlassProminent: GlassButtonStyleCompat { GlassButtonStyleCompat(prominent: true) }
}
