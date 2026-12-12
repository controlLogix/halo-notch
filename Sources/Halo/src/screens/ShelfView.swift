import SwiftUI
import UniformTypeIdentifiers

struct ShelfView: View {
    var dropTargeted: Bool
    @ObservedObject var shelf = ShelfStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Recent captures", trailing: AnyView(HStack(spacing: 6) {
                Button("Area") { shelf.captureArea() }.buttonStyle(.haloGlass)
                Button("Window") { shelf.captureWindow() }.buttonStyle(.haloGlass)
                Button("Record") { NotchController.shared.collapse(); shelf.openRecorder() }.buttonStyle(.haloGlassProminent)
                Button { revealInFinder(Paths.screenshotFolder) } label: { Image(systemName: "folder") }.buttonStyle(.haloGlass)
            })) {
                if shelf.captures.isEmpty {
                    empty("No screenshots in \(Paths.screenshotFolder.lastPathComponent) yet")
                } else {
                    tiles(shelf.captures, removable: false)
                }
            }

            section("File shelf", trailing: AnyView(Group {
                if !shelf.dropped.isEmpty { Button("Clear") { shelf.clearDropped() }.buttonStyle(.haloGlass) }
            })) {
                if shelf.dropped.isEmpty {
                    empty("Drag files onto the notch to keep them here, then drag them out anywhere")
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [5]))
                            .foregroundStyle(dropTargeted ? Color.accentColor : .white.opacity(0.25)))
                } else {
                    tiles(shelf.dropped, removable: true)
                }
            }
        }
    }

    private func section<C: View>(_ title: String, trailing: AnyView, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer()
                trailing
            }
            content()
        }
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 90)
    }

    private func tiles(_ files: [ShelfFile], removable: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
                ForEach(files) { f in ShelfTile(file: f, removable: removable) }
            }
            .padding(2).padding(.trailing, 26)
        }
        .mask(LinearGradient(stops: [.init(color: .white, location: 0.95), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
        .frame(height: 112)
    }
}

struct ShelfTile: View {
    let file: ShelfFile
    let removable: Bool
    @State private var thumb: NSImage?
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                if let thumb {
                    Image(nsImage: thumb).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: file.isVideo ? "film" : "doc").font(.system(size: 22)).foregroundStyle(.secondary)
                }
                if file.isVideo {
                    Image(systemName: "play.circle.fill").font(.system(size: 22)).shadow(radius: 3)
                }
            }
            .frame(width: 120, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(file.name.hasPrefix("Screenshot ") ? String(file.name.dropFirst(11)) : file.name).font(.system(size: 10)).lineLimit(1).truncationMode(.middle).frame(width: 120)
        }
        .padding(6)
        .scaleEffect(hovering ? 1.025 : 1)
        .haloCard(selected: hovering)
        .onHover { hovering = $0 }
        .onAppear {
            Thumbnails.shared.image(for: file.url, size: CGSize(width: 240, height: 152)) { thumb = $0 }
        }
        .onDrag { NSItemProvider(contentsOf: file.url) ?? NSItemProvider() }
        .onTapGesture(count: 2) { NSWorkspace.shared.open(file.url) }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(file.url) }
            Button("Copy") { ShelfStore.shared.copyToClipboard(file) }
            Button("Reveal in Finder") { revealInFinder(file.url) }
            Button("Share…") { share(file.url) }
            Button("AirDrop") { NSSharingService(named: .sendViaAirDrop)?.perform(withItems: [file.url]) }
            if removable { Button("Remove from shelf") { ShelfStore.shared.remove(file) } }
            Divider()
            Button("Move to Trash", role: .destructive) { ShelfStore.shared.trash(file) }
        }
    }

    private func share(_ url: URL) {
        guard let view = NotchController.shared.panel.contentView else { return }
        let picker = NSSharingServicePicker(items: [url])
        let loc = view.convert(NSEvent.mouseLocation, from: nil)
        picker.show(relativeTo: NSRect(origin: view.window?.convertPoint(fromScreen: NSEvent.mouseLocation) ?? loc, size: .init(width: 1, height: 1)),
                    of: view, preferredEdge: .minY)
    }
}
