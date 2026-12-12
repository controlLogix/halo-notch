import SwiftUI

struct AskView: View {
    @ObservedObject private var session = AskSession.shared
    @FocusState private var focused: Bool
    @State private var installed = Set<Assistant>()
    @State private var keyAvailable = false
    private var ready: Bool { session.useAPI ? keyAvailable : installed.contains(provider) }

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
                Picker("Connection", selection: $session.useAPI) {
                    Text("Local CLI").tag(false)
                    Text("API").tag(true)
                }
                .labelsHidden().pickerStyle(.segmented)
                .padding(.bottom, 5)
                ForEach(Assistant.allCases, id: \.self) { client in
                    Button {
                        session.provider = client
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: client == .claude ? "sun.max.fill" : client == .grok ? "bolt.fill" : "chevron.left.forwardslash.chevron.right")
                                .foregroundStyle(client == .claude ? Color.orange : client == .grok ? .white : .mint)
                                .frame(width: 22)
                            Text(session.useAPI ? client.apiName : client.rawValue)
                            Spacer()
                            if provider == client { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                        .font(.system(size: 13, weight: .medium))
                        .padding(11).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).haloCard(selected: provider == client)
                }
                Spacer()
                Button(action: settings) {
                    Label("Connections", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity)
                }
                .buttonStyle(.haloGlass)
            }
            .disabled(busy).frame(width: 164)
            VStack(spacing: 10) {
                HStack {
                    Circle().fill(ready ? Color.mint : .orange).frame(width: 7, height: 7)
                    Text(session.useAPI ? "\(provider.apiName) · \(provider.model)" : ready ? "\(provider.rawValue) CLI detected" : "Install \(provider.command) to continue")
                        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Spacer()
                    if session.useAPI && !keyAvailable {
                        Button("Add key", action: settings).buttonStyle(.haloGlass)
                    }
                    if session.result != nil || !session.prompt.isEmpty {
                        Button("Clear") { session.result = nil; session.prompt = "" }.disabled(busy)
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }
                Group {
                    if let result = session.result {
                        ScrollView {
                            Text(result.output).textSelection(.enabled)
                                .foregroundStyle(result.isError ? Color.orange : .white)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        }
                    } else if busy {
                        ProgressView("Waiting for \(session.useAPI ? provider.apiName : provider.rawValue)…").controlSize(.small)
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 28, weight: .medium))
                                .foregroundStyle(.linearGradient(colors: [.white, .mint, .cyan], startPoint: .top, endPoint: .bottomTrailing))
                            Text("Ask \(session.useAPI ? provider.apiName : provider.rawValue)")
                                .font(.system(size: 19, weight: .semibold, design: .rounded))
                            Text(session.useAPI ? "Uses your API key. Usage may incur charges." : "Uses your installed client. Prompts may go to the cloud.")
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 16))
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
                .buttonStyle(.haloGlass).padding(9).haloCard()
                HStack {
                    Text("⌘↩  Send").foregroundStyle(.secondary)
                    Spacer()
                    if let result = session.result, !result.isError {
                        Button { ClipboardStore.shared.addAndCopy(text: result.output) } label: {
                            Label("Copy answer", systemImage: "doc.on.doc")
                        }.buttonStyle(.plain)
                    }
                }.font(.system(size: 11)).frame(height: 15)
            }
        }
        .onChange(of: session.provider) { session.result = nil; refreshKey() }
        .onChange(of: session.useAPI) { session.result = nil; refreshKey() }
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
