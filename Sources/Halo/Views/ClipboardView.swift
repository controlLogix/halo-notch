import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject var state: NotchState
    @ObservedObject var store = ClipboardStore.shared
    @FocusState private var searchFocused: Bool

    var body: some View {
        let clips = state.visibleClips
        let selected = clips.indices.contains(state.clipSelection) ? clips[state.clipSelection] : nil

        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search clipboard", text: $state.clipQuery)
                        .textFieldStyle(.plain)
                        .focused($searchFocused)
                        .onChange(of: state.clipQuery) { _, _ in state.clipSelection = 0 }
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .frame(minWidth: 150, maxWidth: .infinity)
                .haloGlass(Capsule())

                // Compact glass chips instead of a segmented control, so the row always fits.
                GlassGroup(spacing: 4) {
                    HStack(spacing: 4) {
                        ForEach(ClipFilter.allCases) { f in
                            Button {
                                state.clipFilter = f
                                state.clipSelection = 0
                            } label: {
                                Text(f.rawValue)
                                    .font(.system(size: 11, weight: state.clipFilter == f ? .semibold : .regular))
                                    .padding(.horizontal, 8).padding(.vertical, 5)
                                    .fixedSize()
                            }
                            .buttonStyle(.plain)
                            .haloGlass(Capsule(), tint: state.clipFilter == f ? Color.accentColor.opacity(0.55) : nil, interactive: true)
                        }
                    }
                }
                .fixedSize()

                Menu {
                    Toggle("Pause recording", isOn: $store.paused)
                    Divider()
                    Button("Clear unpinned history", role: .destructive) { store.clearUnpinned() }
                } label: {
                    Image(systemName: store.paused ? "pause.circle.fill" : "ellipsis")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 24)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .haloGlass(Capsule(), interactive: true)
            }

            if clips.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard").font(.system(size: 28)).foregroundStyle(.secondary)
                    Text(store.items.isEmpty ? "Copy something and it shows up here" : "No matches")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 10) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(Array(clips.enumerated()), id: \.element.id) { idx, item in
                                    ClipRow(item: item, index: idx, selected: idx == state.clipSelection)
                                        .id(item.id)
                                        .onHover { if $0 { state.clipSelection = idx } }
                                        .onTapGesture { NotchController.shared.use(item) }
                                }
                            }
                            .padding(2)
                        }
                        .onChange(of: state.clipSelection) { _, i in
                            if clips.indices.contains(i) { withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(clips[i].id) } }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    ClipPreview(item: selected)
                        .frame(width: 250)
                }
            }

            HStack(spacing: 14) {
                hint("return", "paste")
                hint("shift return", "paste as text")
                hint("cmd 1-9", "quick paste")
                hint("esc", "close")
                Spacer()
                Text("\(store.items.count) items").font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
        .onChange(of: state.searchFocusToken) { _, _ in searchFocused = true }
        .onAppear { if state.searchFocusToken > 0 { searchFocused = true } }
    }

    private func hint(_ key: String, _ what: String) -> some View {
        HStack(spacing: 4) {
            Text(key).font(.system(size: 9, weight: .semibold, design: .rounded))
                .padding(.horizontal, 5).padding(.vertical, 1)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            Text(what).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}

struct ClipRow: View {
    let item: ClipItem
    let index: Int
    let selected: Bool
    @ObservedObject var store = ClipboardStore.shared

    var body: some View {
        HStack(spacing: 10) {
            thumb
            VStack(alignment: .leading, spacing: 2) {
                Text(item.preview.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(size: 12, design: item.kind == .text && looksLikeCode ? .monospaced : .default))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if let app = item.sourceApp { Text(app) }
                    Text(item.date.relative)
                }
                .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if selected {
                HStack(spacing: 4) {
                    small(item.pinned ? "pin.slash" : "pin") { store.togglePin(item) }
                    small("trash") { store.delete(item) }
                }
            } else if item.pinned {
                Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(.tint)
            }
            if index < 9 {
                Text("⌘\(index + 1)").font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .haloCard(selected: selected)
        .contextMenu {
            Button("Paste") { NotchController.shared.use(item) }
            Button("Paste as plain text") { NotchController.shared.use(item, plain: true) }
            Button("Copy") { store.copy(item) }
            Button(item.pinned ? "Unpin" : "Pin") { store.togglePin(item) }
            if let f = item.files?.first { Button("Reveal in Finder") { revealInFinder(URL(fileURLWithPath: f)) } }
            if item.kind == .link, let t = item.text, let u = URL(string: t) { Button("Open link") { NSWorkspace.shared.open(u) } }
            Divider()
            Button("Delete", role: .destructive) { store.delete(item) }
        }
    }

    private var looksLikeCode: Bool {
        let t = item.text ?? ""
        return t.contains("{") || t.contains(";") || t.contains("=>") || t.hasPrefix("$ ") || t.contains("func ")
    }

    @ViewBuilder private var thumb: some View {
        if item.kind == .image, let url = item.imageURL, let img = NSImage(contentsOf: url) {
            Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34).clipShape(RoundedRectangle(cornerRadius: 7))
        } else if item.kind == .color, let c = Color(hex: item.text ?? "") {
            RoundedRectangle(cornerRadius: 7).fill(c).frame(width: 34, height: 34)
        } else if item.kind == .file, let f = item.files?.first {
            Image(nsImage: NSWorkspace.shared.icon(forFile: f)).resizable().frame(width: 34, height: 34)
        } else {
            Image(systemName: item.icon).font(.system(size: 14)).frame(width: 34, height: 34)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
        }
    }

    private func small(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).font(.system(size: 10, weight: .semibold)).frame(width: 20, height: 20) }
            .buttonStyle(.plain)
            .haloGlass(Circle(), interactive: true)
    }
}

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
                        Text("\(t.count) characters · \(t.split(whereSeparator: \.isWhitespace).count) words")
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
        .haloGlass(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
}
