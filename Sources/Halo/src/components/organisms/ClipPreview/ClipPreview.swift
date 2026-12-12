import SwiftUI

/// Detail pane for the selected clipboard item. Pure presentation: no store access.
struct ClipPreview: View {
    let item: ClipItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let item {
                HStack {
                    Label(item.kind.rawValue.capitalized, systemImage: item.icon).font(.system(size: 11, weight: .semibold))
                    Spacer()
                    if item.useCount > 0 { Text("used \(item.useCount)×").font(.system(size: 10)).foregroundStyle(.secondary) }
                }
                Divider().opacity(0.3)
                switch item.kind {
                case .image:
                    if let url = item.imageURL, let img = NSImage(contentsOf: url) {
                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Text("\(Int(img.size.width)) × \(Int(img.size.height))").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                case .file:
                    ForEach(item.files ?? [], id: \.self) { f in
                        Text(f).font(.system(size: 10, design: .monospaced)).lineLimit(2).truncationMode(.middle)
                    }
                default:
                    ScrollView {
                        Text(item.text ?? "").font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let t = item.text {
                        let count = t.split(whereSeparator: \.isWhitespace).count
                        Text("\(t.count) characters · \(count) \(count == 1 ? "word" : "words")")
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            } else {
                Spacer()
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .haloCard()
    }
}
