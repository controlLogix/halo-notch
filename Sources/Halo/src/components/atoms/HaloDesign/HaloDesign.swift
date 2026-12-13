import SwiftUI

/// Shared visual decisions. Update docs/design alongside changes to these values.
enum HaloDesign {
    static let periwinkle = Color(red: 0.57, green: 0.58, blue: 1)
    static let blue = Color(red: 0.25, green: 0.46, blue: 1)
    static let violet = Color(red: 0.93, green: 0.48, blue: 1)
    static let spectrum = LinearGradient(colors: [blue, periwinkle, violet], startPoint: .leading, endPoint: .trailing)
    static let ink = Color(red: 0.025, green: 0.035, blue: 0.07)
    static let opaqueInk = Color(white: 0.065)

    enum Accent {
        static let today = Color(red: 0.54, green: 0.72, blue: 1)
        static let clipboard = Color(red: 0.42, green: 0.77, blue: 1)
        static let shelf = Color(red: 1, green: 0.69, blue: 0.39)
        static let ask = Color.mint
        static let actions = Color.pink
        static let extensions = Color(red: 0.75, green: 0.64, blue: 1)
    }

    static let title = Font.system(size: 22, weight: .bold, design: .rounded)
    static let control = Font.system(size: 12, weight: .medium)
    static let controlInsets = EdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
    static let cardRadius: CGFloat = 13
    static let panelRadius: CGFloat = 38
    static let panelGap: CGFloat = 14
    static let selection = Animation.easeOut(duration: 0.14)
    static let press = Animation.spring(response: 0.25, dampingFraction: 0.7)
}
