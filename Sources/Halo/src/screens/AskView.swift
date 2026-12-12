import SwiftUI

struct AskView: View {
    @ObservedObject private var session = AskSession.shared
    @FocusState private var focused: Bool
    @State private var zoomed = false
    @State private var installed = Set<Assistant>()
    @State private var keyAvailable = false
    private var ready: Bool {
        switch session.route {
        case .device: session.deviceReady
        case .client: installed.contains(provider)
        case .api: keyAvailable
        }
    }
    private var name: String {
        session.route == .device ? "Apple Intelligence" : session.useAPI ? provider.apiName : provider.rawValue
    }
    private var connection: String {
        switch session.route {
        case .device: ready ? "On-device model ready" : "Apple Intelligence unavailable"
        case .api: "\(provider.apiName) · \(provider.model)"
        case .client: ready ? "\(provider.rawValue) CLI detected" : "Install \(provider.command) to continue"
        }
    }

    private func settings() {
        NotchController.shared.collapse()
        SettingsWindow.show(tab: .ask)
    }

    private func refreshKey() {
        keyAvailable = session.useAPI && !Demo.on && Keychain.get(provider.account) != nil
    }
    private var busy: Bool { session.task != nil }
    private var provider: Assistant { session.provider }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Connection", selection: Binding(get: { session.useAPI }, set: { session.route = $0 ? .api : .client })) {
                    Text("Local").tag(false)
                    Text("API").tag(true)
                }
                .labelsHidden().pickerStyle(.segmented)
                .padding(.bottom, 5)
                ForEach(Assistant.allCases, id: \.self) { client in
                    Button {
                        if !session.useAPI { session.route = .client }
                        session.provider = client
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: client == .claude ? "sun.max.fill" : client == .grok ? "bolt.fill" : "chevron.left.forwardslash.chevron.right")
                                .foregroundStyle(client == .claude ? Color.orange : client == .grok ? .white : .mint)
                                .frame(width: 22)
                            Text(session.useAPI ? client.apiName : client.rawValue)
                            Spacer()
                            if session.route != .device && provider == client { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                        .font(.system(size: 13, weight: .medium))
                        .padding(11).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).haloCard(selected: session.route != .device && provider == client)
                }
                if !session.useAPI, #available(macOS 26, *) {
                    Button { session.route = .device } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "apple.logo").frame(width: 22)
                            Text("On device")
                            Spacer()
                            if session.route == .device { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                        .font(.system(size: 13, weight: .medium))
                        .padding(11).contentShape(Rectangle())
                    }.buttonStyle(.plain).haloCard(selected: session.route == .device)
                    .help("Use Apple Intelligence on this Mac")
                }
                Spacer()
                Menu {
                    Button("Selection or window   ⌃⌘U") { session.attach(.automatic) }
                    Button("Selected text only") { session.attach(.selection) }
                    Button("Front window") { session.attach(.window) }
                    Button("Choose area…   ⌃⇧⌘U") { session.attach(.area) }
                } label: {
                    Label("Ask about screen", systemImage: "viewfinder").frame(maxWidth: .infinity)
                }
                .menuStyle(.borderlessButton).padding(8).haloCard(selected: session.context != nil)
                .disabled(Demo.on)
                Button(action: settings) {
                    Label("Connections", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity)
                }
                .buttonStyle(.haloGlass)
            }
            .padding(10).frame(width: 185)
            .background(.black.opacity(0.16), in: RoundedRectangle(cornerRadius: 22))
            .disabled(busy)
            VStack(spacing: 10) {
                HStack {
                    Circle().fill(ready ? Color.mint : .orange).frame(width: 7, height: 7)
                    Text(connection)
                        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Spacer()
                    if session.useAPI && !keyAvailable {
                        Button("Add key", action: settings).buttonStyle(.haloGlass)
                    }
                    if session.context != nil || session.result != nil || !session.prompt.isEmpty {
                        Button("Clear") { session.context = nil; session.result = nil; session.prompt = "" }.disabled(busy)
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }
                if let context = session.context {
                    HStack {
                        Image(systemName: "paperclip").foregroundStyle(.mint)
                        Text(context.label).lineLimit(1)
                        Spacer()
                        if case .image = context {
                            if !busy && session.result == nil {
                                Button { zoomed.toggle() } label: {
                                    Image(systemName: zoomed ? "minus.magnifyingglass" : "plus.magnifyingglass")
                                }.buttonStyle(.plain).help(zoomed ? "Fit image" : "Inspect full size")
                            }
                            Text(session.textOnly ? "OCR text only" : "JPEG").foregroundStyle(.secondary)
                        }
                        Text(session.route == .device ? "On device" : "May go to cloud").foregroundStyle(.secondary)
                        if session.result != nil {
                            Button("Preview") { session.result = nil }.disabled(busy)
                        }
                        Button { session.context = nil } label: { Image(systemName: "xmark.circle.fill") }
                            .help("Remove attachment").disabled(busy)
                    }.font(.system(size: 11, weight: .medium)).padding(.horizontal, 8)
                }
                Group {
                    if let result = session.result {
                        ScrollView {
                            Text(result.output).textSelection(.enabled)
                                .foregroundStyle(result.isError ? Color.orange : .white)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        }
                    } else if busy {
                        ProgressView(session.capturing ? "Preparing preview…" : "Waiting for \(name)…").controlSize(.small)
                    } else {
                        VStack(spacing: 10) {
                            if let context = session.context {
                                switch context {
                                case .selection(_, let text):
                                    ScrollView {
                                        Text(text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10)
                                    }
                                case .image(_, let data):
                                    if let image = NSImage(data: data) {
                                        Group {
                                            if zoomed {
                                                ScrollView([.horizontal, .vertical]) { Image(nsImage: image).fixedSize() }
                                            } else {
                                                Image(nsImage: image).resizable().scaledToFit()
                                            }
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        .padding(.top, 6)
                                        .onTapGesture { zoomed.toggle() }
                                    }
                                }
                            } else {
                                ZStack {
                                    Circle().fill(.mint.opacity(0.18)).blur(radius: 12)
                                    ForEach(0..<6) { i in
                                        Ellipse()
                                            .stroke(AngularGradient(colors: [.mint, .cyan, .indigo, .mint], center: .center),
                                                    lineWidth: 1.3)
                                            .frame(width: 74, height: 46)
                                            .rotationEffect(.degrees(Double(i) * 30))
                                    }
                                    Image(systemName: "sparkles").font(.system(size: 19, weight: .medium))
                                }.frame(width: 78, height: 78).accessibilityHidden(true)
                                Text("Ask \(name)")
                                    .font(.system(size: 22, weight: .bold, design: .rounded))
                                Text(session.route == .device ? (ready ? "Runs on this Mac using Apple Intelligence." : "Enable Apple Intelligence in System Settings to use this model.") : session.useAPI ? "Uses your API key. Usage may incur charges." : "Uses your installed client. Prompts may go to the cloud.")
                                    .font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                            HStack {
                                ForEach(AskDraft.allCases, id: \.self) { action in
                                    Button(action.rawValue) {
                                        session.prompt = action.apply(to: session.prompt)
                                        focused = true
                                    }.buttonStyle(.haloGlass)
                                }
                            }.padding(.vertical, 3)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RadialGradient(colors: [.mint.opacity(0.10), .clear], center: .center, startRadius: 0, endRadius: 195))
                .background(.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 22))
                HStack(spacing: 8) {
                    TextField("Write a prompt…", text: $session.prompt, axis: .vertical)
                        .textFieldStyle(.plain).lineLimit(1...3).focused($focused).disabled(busy)
                    Button {
                        let board = NSPasteboard.general
                        if !ClipboardStore.permitsImport(board.types ?? []) {
                            session.result = ActionResult(output: "Protected clipboard content was skipped.", isError: true)
                        } else if let value = board.string(forType: .string) {
                            session.prompt += value
                        }
                    } label: { Image(systemName: "doc.on.clipboard") }
                    .help("Append clipboard text").disabled(busy)
                    if busy {
                        Button("Stop") { session.task?.cancel() }
                    } else {
                        Button { session.submit() } label: { Image(systemName: "arrow.up").fontWeight(.bold) }
                            .buttonStyle(.haloGlassProminent).keyboardShortcut(.return, modifiers: .command)
                            .help("Send (⌘Return)")
                            .disabled(session.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                      !ready)
                    }
                }
                .buttonStyle(.haloGlass).padding(10).haloGlass(RoundedRectangle(cornerRadius: 20))
                HStack {
                    Text(session.context == nil ? "⌃⌘U  Ask about screen     ⌘↩  Send" : "Attached until removed     ⌘↩  Send").foregroundStyle(.secondary)
                    Spacer()
                    if let result = session.result, !result.isError {
                        Button { ClipboardStore.shared.addAndCopy(text: result.output) } label: {
                            Label("Copy answer", systemImage: "doc.on.doc")
                        }.buttonStyle(.plain)
                    }
                }.font(.system(size: 11)).frame(height: 15)
            }
        }
        .onChange(of: session.capturing) { zoomed = false }
        .onChange(of: session.provider) { session.result = nil; refreshKey() }
        .onChange(of: session.route) { session.result = nil; refreshKey() }
        .onAppear { focused = true; refreshKey() }
        .task {
            installed = await Task.detached {
                Set(Assistant.allCases.filter { $0.executable() != nil })
            }.value
        }
    }
}

struct AskSettings: View {
    @State private var provider: Assistant = AskSession.shared.provider
    @State private var key = ""
    @State private var model = ""
    @State private var status = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Ask").font(.title2.bold())
            Picker("Client", selection: $provider) {
                ForEach(Assistant.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            Text(provider.executable()?.path ?? "Install \(provider.command) and sign in using Terminal.")
                .font(.caption).textSelection(.enabled)
            Text("Local CLI uses the client’s account and permissions. It may send prompts to its service. Grok may save session history. Halo never switches to the API automatically.")
                .foregroundStyle(.secondary)
            Divider()
            Text("\(provider.apiName) API").font(.headline)
            SecureField("API key (leave blank to keep existing)", text: $key)
            TextField("Model ID", text: $model)
            HStack {
                Button("Save") {
                    let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !value.isEmpty && !Keychain.set(value, for: provider.account) {
                        status = "Keychain save failed"
                        return
                    }
                    UserDefaults.standard.set(model.trimmingCharacters(in: .whitespacesAndNewlines), forKey: provider.modelKey)
                    refresh()
                }.buttonStyle(.borderedProminent)
                Button("Remove key", role: .destructive) {
                    if Keychain.set(nil, for: provider.account) { refresh() }
                    else { status = "Keychain removal failed" }
                }
                Text(status).font(.caption)
            }.disabled(Demo.on)
        }
        .onAppear { provider = AskSession.shared.provider; refresh() }
        .onChange(of: provider) { refresh() }
    }

    private func refresh() {
        key = ""
        model = provider.model
        status = !Demo.on && Keychain.get(provider.account) != nil ? "Key saved in Keychain" : "No key saved"
    }
}
