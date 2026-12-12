import SwiftUI

/// A small keyboard-key label such as "⌘1–9" or "esc".
struct KeyCap: View {
    let key: String
    var body: some View {
        Text(key).font(.system(size: 9, weight: .semibold, design: .rounded))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
    }
}
