import SwiftUI

/// Local specimen window. Does not start Halo's stores, hotkeys or server.
struct DesignGuideView: View {
    private let samples: [(String, Color)] = [
        ("Clipboard", HaloDesign.Accent.clipboard), ("Shelf", HaloDesign.Accent.shelf),
        ("Ask", HaloDesign.Accent.ask), ("Actions", HaloDesign.Accent.actions),
        ("Extensions", HaloDesign.Accent.extensions), ("Today", HaloDesign.Accent.today)
    ]
    @State private var active = 2
    @State private var selected = true
    @State private var disabledSample = false

    private var accent: Color { samples[active].1 }
    private func heading(_ label: String) -> some View {
        Text(label.uppercased()).tracking(1.8).font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 12) {
                Image(nsImage: HaloMark.artwork).resizable().frame(width: 96, height: 96)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Halo").font(.system(size: 38, weight: .bold, design: .rounded))
                    Text("Ribbon  /  Design system  2.1").foregroundStyle(.secondary)
                }
                Spacer()
                HaloMark().fill(HaloDesign.spectrum).frame(width: 56, height: 56)
                HaloMark().fill(.white).frame(width: 32, height: 32)
                Image(nsImage: HaloMark.menuImage()).frame(width: 24)
            }
            Divider()
            heading("01   Tab accents")
            HStack(spacing: 10) {
                ForEach(samples.indices, id: \.self) { index in
                    Button { active = index } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            RoundedRectangle(cornerRadius: 7).fill(samples[index].1).frame(height: 32)
                            HStack {
                                Text(samples[index].0).font(HaloDesign.control)
                                Spacer()
                                if active == index { Image(systemName: "checkmark") }
                            }
                        }.padding(10).contentShape(Rectangle())
                    }.buttonStyle(.plain).haloCard(selected: active == index)
                        .accessibilityAddTraits(active == index ? .isSelected : [])
                }
            }
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    heading("02   Type")
                    Text("Panel title").font(HaloDesign.title)
                    Text("Body  ·  System").font(.body)
                    Text("Control  ·  Medium 12").font(HaloDesign.control)
                    KeyCap(key: "⌃⌘U")
                }.frame(width: 224, alignment: .leading)
                VStack(alignment: .leading, spacing: 14) {
                    heading("03   Controls")
                    HStack {
                        Label(samples[active].0, systemImage: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(.tint)
                        Spacer()
                        Text(selected ? "Selected" : "Resting").foregroundStyle(.secondary)
                    }.padding(14).haloCard(selected: selected)
                    HStack {
                        Button(selected ? "Deselect" : "Select") { selected.toggle() }.buttonStyle(.haloGlassProminent).disabled(disabledSample)
                        Button("Reset") { active = 2; selected = true; disabledSample = false }.buttonStyle(.haloGlass)
                        Spacer()
                        Toggle("Disabled", isOn: $disabledSample).toggleStyle(.switch).controlSize(.small)
                    }
                }
            }
        }
        .padding(32).frame(width: 740)
        .background(RadialGradient(colors: [accent.opacity(0.14), .clear], center: .bottomTrailing,
                                   startRadius: 0, endRadius: 530))
        .background(HaloDesign.ink)
        .tint(accent).accentColor(accent)
        .preferredColorScheme(.dark)
    }
}
