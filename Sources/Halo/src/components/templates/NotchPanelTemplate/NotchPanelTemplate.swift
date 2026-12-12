import SwiftUI

/// Layout of the open notch panel: a header slot above a content slot, drawn on the
/// notch-shaped dark surface tinted with the current tab's accent. When `notchSize` is
/// set, the hardware cutout is painted black so the panel reads as growing out of it.
struct NotchPanelTemplate<Header: View, Content: View>: View {
    let size: CGSize
    let accent: Color
    let notchSize: CGSize?
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content

    var body: some View {
        let shape = NotchShape(topRadius: 10, bottomRadius: 32)
        VStack(spacing: 10) {
            header
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 14)
        .frame(width: size.width - 20, height: size.height - 16)
        .accentColor(accent)
        .tint(accent)
        .background {
            ZStack {
                shape.fill(Color(white: 0.043).opacity(0.96))
                shape.fill(RadialGradient(colors: [accent.opacity(0.16), .clear],
                                          center: .bottomLeading, startRadius: 0, endRadius: 420))
                shape.stroke(.white.opacity(0.14), lineWidth: 0.8)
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
