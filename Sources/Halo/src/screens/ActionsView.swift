import SwiftUI

struct ActionsView: View {
    @EnvironmentObject var state: NotchState
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HStack {
                    Button { searchFocused = true } label: { Image(systemName: "magnifyingglass") }
                        .buttonStyle(.plain).keyboardShortcut("f").accessibilityLabel("Search actions")
                    TextField("Find an action", text: $query).textFieldStyle(.plain).focused($searchFocused)
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }.padding(.horizontal, 12).padding(.vertical, 9).haloGlass(Capsule())
                Button {
                    NotchController.shared.collapse()
                    SettingsWindow.show(tab: .actions)
                } label: { Label("Edit actions", systemImage: "slider.horizontal.3") }
                .buttonStyle(.haloGlassProminent)
            }
            let matches = state.actions.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
            if matches.isEmpty {
                ContentUnavailableView("No actions", systemImage: "square.grid.2x2",
                                       description: Text("Edit your actions or try a different search."))
            } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                        ForEach(matches) { action in
                            Button { action.run(openCamera: CameraWindow.show) } label: {
                                VStack(alignment: .leading, spacing: 16) {
                                    HStack {
                                        Image(systemName: action.icon).font(.system(size: 20, weight: .medium))
                                            .frame(width: 40, height: 40).background(.tint.opacity(0.17), in: Circle())
                                            .foregroundStyle(.tint)
                                        Spacer()
                                        if state.actions.prefix(2).contains(action) {
                                            Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                    Text(action.title).font(.system(size: 14, weight: .semibold, design: .rounded))
                                        .lineLimit(1).truncationMode(.middle)
                                }.padding(15).contentShape(Rectangle())
                            }.buttonStyle(.plain).haloCard().help(action.title)
                        }
                        if query.isEmpty {
                            Button {
                                NotchController.shared.collapse(restoreFocus: false)
                                SettingsWindow.show(tab: .actions)
                            } label: {
                                VStack(spacing: 8) {
                                    Image(systemName: "slider.horizontal.3").font(.title2)
                                    Text("Customize").font(.system(size: 13, weight: .medium))
                                }
                                .frame(maxWidth: .infinity).frame(height: 103)
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 5])))
                                .foregroundStyle(.secondary).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }.padding(2)
                }
            }
            Text("The first two actions also appear beside the notch.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct ActionsSettings: View {
    @ObservedObject private var state = NotchState.shared
    @State private var draft = QuickAction(.camera)
    @State private var names = [String]()
    @State private var loading = false
    @State private var menuItems: [ApplicationMenu.Entry] = []
    @State private var path = [String]()
    @State private var editing = false
    @State private var resetting = false
    @State private var message = ""
    private var isNew: Bool { !state.actions.contains { $0.id == draft.id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Quick Actions").font(.title2.bold())
                Spacer()
                Button { draft = QuickAction(.open); editing = true } label: {
                    Label("Add action", systemImage: "plus")
                }.buttonStyle(.borderedProminent).tint(.pink)
            }
            Text("Use the arrows to reorder. The first two buttons stay in the notch toolbar.").foregroundStyle(.secondary)
            ForEach(Array(state.actions.enumerated()), id: \.element.id) { index, action in
                HStack {
                    Image(systemName: action.icon).foregroundStyle(.pink)
                        .frame(width: 34, height: 34).background(.pink.opacity(0.13), in: Circle())
                    VStack(alignment: .leading) {
                        Text(action.title).font(.headline).lineLimit(1)
                        Text(action.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    if index < 2 { Image(systemName: "pin.fill").foregroundStyle(.pink).help("Pinned in toolbar") }
                    Button { state.actions.swapAt(index, index - 1) } label: { Image(systemName: "chevron.up") }
                        .disabled(index == 0).accessibilityLabel("Move up")
                    Button { state.actions.swapAt(index, index + 1) } label: { Image(systemName: "chevron.down") }
                        .disabled(index + 1 == state.actions.count).accessibilityLabel("Move down")
                    Button("Edit") { draft = action; editing = true }
                    Button(role: .destructive) { state.actions.removeAll { $0.id == action.id } } label: {
                        Image(systemName: "minus.circle")
                    }.accessibilityLabel("Remove button")
                }
                Divider()
            }
            Button("Restore default actions…") { resetting = true }
                .confirmationDialog("Replace all your action buttons?", isPresented: $resetting) {
                    Button("Restore defaults", role: .destructive) { state.actions = QuickAction.defaults }
                    Button("Cancel", role: .cancel) {}
                }
        }
        .sheet(isPresented: $editing, onDismiss: { path = []; message = ""; menuItems = [] }) { editor }
    }

    private var menuEditor: some View {
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.bundleIdentifier != Bundle.main.bundleIdentifier
        }.sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Choose a running app and follow its menu to a command. Only unique, accessible menu items are listed.")
                .font(.caption).foregroundStyle(.secondary)
            Menu(apps.first(where: { $0.bundleIdentifier == draft.target })?.localizedName ?? "Choose running app") {
                ForEach(apps, id: \.processIdentifier) { app in
                    Button(app.localizedName ?? "Application") {
                        draft.target = app.bundleIdentifier ?? ""
                        draft.menuPath = nil
                        path = []
                    }
                }
            }
            if let saved = draft.menuPath { Text(saved.joined(separator: " › ")).font(.headline) }
            if !path.isEmpty {
                Button("‹ " + path.joined(separator: " › ")) { path.removeLast() }
            }
            if !draft.target.isEmpty {
                Menu(loading ? "Loading…" : "Choose menu item") {
                    ForEach(menuItems, id: \.self) { item in
                        Button(item.title + (item.submenu ? "  ›" : "")) {
                            if item.submenu { path.append(item.title) }
                            else { draft.menuPath = path + [item.title]; draft.title = item.title }
                        }
                    }
                }.disabled(menuItems.isEmpty || loading)
                if !message.isEmpty { Text(message).font(.caption) }
                if !Paster.isTrusted { Button("Request Accessibility access") { Paster.requestTrust() } }
            }
        }
        .task(id: [draft.target] + path) {
            menuItems = []
            message = ""
            guard let app = apps.first(where: { $0.bundleIdentifier == draft.target }) else { return }
            loading = true
            defer { loading = false }
            do {
                let entries = try await ApplicationMenu.entries(pid: app.processIdentifier, path: path)
                try Task.checkCancellation()
                menuItems = entries
                if entries.isEmpty { message = "No commands available here. Try another menu." }
            } catch { if !Task.isCancelled { message = error.localizedDescription } }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add action" : "Edit action").font(.title2.bold())
            Picker("Action", selection: Binding(get: { draft.kind }, set: { kind in
                let id = draft.id
                draft = QuickAction(kind)
                draft.id = id
            })) {
                ForEach(QuickAction.Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            switch draft.kind {
            case .menu:
                menuEditor
            case .open:
                Button("Choose app, file or folder…") {
                    let picker = NSOpenPanel()
                    picker.canChooseDirectories = true
                    picker.directoryURL = URL(fileURLWithPath: "/Applications")
                    if picker.runModal() == .OK, let url = picker.url {
                        draft.target = url.path
                        draft.title = url.deletingPathExtension().lastPathComponent
                        draft.icon = url.pathExtension == "app" ? "app.fill" : "folder.fill"
                    }
                }
                Text(draft.target).font(.caption).lineLimit(2).truncationMode(.middle)
            case .shortcut:
                HStack {
                    TextField("Shortcut name", text: $draft.target)
                    Menu(loading ? "Loading…" : "Choose") {
                        ForEach(names, id: \.self) { name in
                            Button(name) { draft.target = name; draft.title = name }
                        }
                    }.fixedSize().disabled(names.isEmpty)
                }
                Text(message).font(.caption).foregroundStyle(.secondary)
                Button("Open Shortcuts to create an action…") { NSWorkspace.shared.open(URL(string: "shortcuts://")!) }
            case .link:
                TextField("URL or registered app link", text: $draft.target)
                Text("Use a trusted link. Don’t include passwords or tokens.").font(.caption)
                if !draft.target.isEmpty && draft.destination == nil {
                    Text("Enter a full URL including the scheme.").foregroundStyle(.orange)
                }
            case .camera:
                Text("Opens a live camera preview. You decide when to take and save a photo.")
            default: EmptyView()
            }
            TextField("Button title", text: $draft.title)
            Picker("Symbol", selection: $draft.icon) {
                ForEach(Array(Set(QuickAction.Kind.allCases.map(\.icon) + ["app.fill", "bolt.fill", "star.fill", "music.note", "message.fill", "heart.fill"])).sorted(), id: \.self) {
                    Label($0.replacingOccurrences(of: ".", with: " ").capitalized, systemImage: $0).tag($0)
                }
            }
            HStack {
                Spacer()
                Button("Cancel") { editing = false }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    if draft.kind == .link { draft.target = draft.target.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if let i = state.actions.firstIndex(where: { $0.id == draft.id }) { state.actions[i] = draft }
                    else { state.actions.append(draft) }
                    editing = false
                }.keyboardShortcut(.defaultAction).disabled(!draft.valid)
            }
        }
        .padding(25).frame(width: 450)
        .task(id: draft.kind) {
            guard draft.kind == .shortcut else { return }
            names = []
            message = "Choose a saved shortcut or enter its exact name."
            loading = true
            defer { loading = false }
            do {
                names = try await QuickAction.shortcutNames()
                if names.isEmpty { message = "No shortcuts found. Enter a name or create a shortcut." }
            }
            catch { message = "Couldn’t load Shortcuts. Enter its exact name." }
        }
    }
}
