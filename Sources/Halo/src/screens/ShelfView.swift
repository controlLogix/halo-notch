import SwiftUI
import UniformTypeIdentifiers

struct ShelfView: View {
    @EnvironmentObject private var state: NotchState
    var dropTargeted: Bool
    @ObservedObject var shelf = ShelfStore.shared

    private func chooseFiles() {
        let picker = NSOpenPanel()
        picker.allowsMultipleSelection = true
        picker.canChooseDirectories = true
        NotchController.shared.collapse()
        NSApp.activate(ignoringOtherApps: true)
        picker.begin { response in
            if response == .OK { shelf.add(urls: picker.urls) }
            NotchController.shared.expand(tab: .shelf, viaKeyboard: true)
        }
    }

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

            section("File shelf", trailing: AnyView(HStack {
                if let latest = state.latestDownload {
                    Button("Latest download") { NSWorkspace.shared.activateFileViewerSelecting([latest]) }
                        .buttonStyle(.haloGlass).help(latest.lastPathComponent)
                }
                Button(action: chooseFiles) { Label("Add files", systemImage: "plus") }.buttonStyle(.haloGlass)
                if !shelf.dropped.isEmpty { Button("Clear") { shelf.clearDropped() }.buttonStyle(.haloGlass) }
            })) {
                if shelf.dropped.isEmpty {
                    Button(action: chooseFiles) {
                        VStack(spacing: 7) {
                            Image(systemName: dropTargeted ? "tray.and.arrow.down.fill" : "square.stack.3d.up.fill")
                                .font(.system(size: 28)).foregroundStyle(.tint)
                            Text(dropTargeted ? "Release to add files" : "Drop files here or click to browse")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Drag them out to share anytime").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.tint.opacity(dropTargeted ? 0.18 : 0.05), in: RoundedRectangle(cornerRadius: 21))
                        .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
                            .foregroundStyle(.tint.opacity(dropTargeted ? 1 : 0.44)))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                } else {
                    tiles(shelf.dropped, removable: true)
                }
            }
        }
    }

    private func section<C: View>(_ title: String, trailing: AnyView, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 15, weight: .semibold, design: .rounded))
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
        .frame(height: 124)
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
            .frame(width: 138, height: 86)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(file.name.hasPrefix("Screenshot ") ? String(file.name.dropFirst(11)) : file.name).font(.system(size: 10)).lineLimit(1).truncationMode(.middle).frame(width: 138)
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
            if !removable { Button("Keep on shelf") { ShelfStore.shared.add(urls: [file.url]) } }
            if UTType(filenameExtension: file.url.pathExtension)?.conforms(to: .image) == true {
                Button("Copy text from image") { TextRecognition.copy(from: file.url) }
            }
            let formats = ShelfConversion.targets(for: file.url)
            if !formats.isEmpty {
                Menu("Convert a copy") {
                    ForEach(formats, id: \.self) { format in
                        Button(format.rawValue.uppercased()) { format.export(file.url) }
                    }
                }
            }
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
