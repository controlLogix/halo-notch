import SwiftUI

/// Liquid Glass on macOS 26+, frosted material on older systems.
extension View {
    @ViewBuilder
    func haloGlass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(Self.makeGlass(tint: tint, interactive: interactive), in: shape)
        } else {
            self.background((tint ?? .clear), in: shape)
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.12), lineWidth: 0.5))
        }
    }

    @available(macOS 26.0, *)
    static func makeGlass(tint: Color?, interactive: Bool) -> Glass {
        var g: Glass = .regular
        if let tint { g = g.tint(tint) }
        if interactive { g = g.interactive() }
        return g
    }

    /// Card surface used by rows and tiles; `selected` draws the tab accent outline.
    func haloCard(selected: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: HaloDesign.cardRadius, style: .continuous)
        return self.background(.white.opacity(0.055), in: shape)
            .background(.tint.opacity(selected ? 0.16 : 0), in: shape)
            .overlay(shape.strokeBorder(.tint.opacity(selected ? 0.48 : 0), lineWidth: 1))
            .animation(HaloDesign.selection, value: selected)
    }
}
