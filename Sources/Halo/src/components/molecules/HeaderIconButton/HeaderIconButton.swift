import SwiftUI

/// Borderless SF Symbol button for the notch header, labelled for VoiceOver and tooltips.
struct HeaderIconButton: View {
    let icon: String
    let help: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).frame(width: 26, height: 24)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(0.78))
        .accessibilityLabel(help).help(help)
    }
}
