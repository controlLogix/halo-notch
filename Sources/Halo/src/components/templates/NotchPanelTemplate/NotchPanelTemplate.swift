import SwiftUI

/// Layout of the open notch panel: a header slot above a content slot, drawn on the
/// notch-shaped dark surface tinted with the current tab's accent. When `notchSize` is
/// set, the hardware cutout is painted black so the panel reads as growing out of it.
struct NotchPanelTemplate<Header: View, Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    let size: CGSize
    let accent: Color
    let notchSize: CGSize?
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content

    var body: some View {
        let shape = NotchShape(topRadius: 10, bottomRadius: HaloDesign.panelRadius)
        VStack(spacing: HaloDesign.panelGap) {
            header
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 18)
        .frame(width: size.width - 20, height: size.height - 16)
        .accentColor(accent)
        .tint(accent)
        .background {
            ZStack {
                if opaque || contrast == .increased {
                    shape.fill(HaloDesign.opaqueInk)
                } else {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(HaloDesign.ink.opacity(0.68))
                    shape.fill(RadialGradient(colors: [accent.opacity(0.30), .clear],
                                              center: .bottomLeading, startRadius: 0, endRadius: 440))
                    shape.fill(RadialGradient(colors: [.indigo.opacity(0.35), .clear],
                                              center: .trailing, startRadius: 0, endRadius: 390))
                }
                shape.fill(LinearGradient(colors: [.black, .black.opacity(0.75), .clear],
                                          startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.23)))
                shape.stroke(LinearGradient(colors: [.white.opacity(0.13), accent.opacity(0.65),
                                                    .white.opacity(0.14), .white.opacity(0.42)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.9)
            }
        }
        .shadow(color: .black.opacity(0.32), radius: 8, y: 6)
        .overlay(alignment: .top) {
            if let notchSize {
                NotchShape(topRadius: 6, bottomRadius: 12).fill(.black)
                    .frame(width: notchSize.width, height: notchSize.height)
            }
        }
        .foregroundStyle(.white)
    }
}
