import SwiftUI
import ServiceManagement

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General", actions = "Actions", clipboard = "Clipboard", ask = "Ask", extensions = "Extensions", api = "API"
    var id: String { rawValue }
    var icon: String {
        switch self { case .general: "gearshape"; case .actions: "square.grid.2x2.fill"; case .clipboard: "doc.on.clipboard"; case .ask: "sparkles"; case .extensions: "puzzlepiece.extension"; case .api: "network" }
    }
}

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?
    static let selection = SettingsSelection()

    static func show(tab: SettingsTab = .general) {
        selection.tab = tab
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 750, height: 600),
                             styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            if Demo.on { w.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 4) }
            w.title = "Halo Settings"
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView().environmentObject(selection))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

final class SettingsSelection: ObservableObject { @Published var tab: SettingsTab = .general }

struct SettingsView: View {
    @EnvironmentObject var sel: SettingsSelection

    var body: some View {
        NavigationSplitView {
            List(SettingsTab.allCases, selection: Binding(get: { sel.tab }, set: { if let v = $0 { sel.tab = v } })) { t in
                Label(t.rawValue, systemImage: t.icon).padding(.vertical, 4).tag(t)
            }
            .safeAreaInset(edge: .top) {
                HStack(spacing: 6) {
                    Image(nsImage: HaloMark.artwork).resizable().frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                    Text("Halo").font(HaloDesign.title)
                    Spacer()
                }.padding(.horizontal, 10).padding(.vertical, 6)
            }
            .navigationSplitViewColumnWidth(172)
        } detail: {
            ScrollView {
                Group {
                    switch sel.tab {
                    case .general: GeneralSettings()
                    case .actions: ActionsSettings()
                    case .clipboard: ClipboardSettings()
                    case .ask: AskSettings()
                    case .extensions: ExtensionSettings()
                    case .api: APISettings()
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 620, minHeight: 480)
    }
}

struct GeneralSettings: View {
    @AppStorage("today.power") var power = false
    @AppStorage("today.downloads") var downloads = false
    @AppStorage("panel.display") var display = ""
    @AppStorage(Pref.hoverDelay) var hoverDelay = 0.12
    @AppStorage(Pref.screenshotToasts) var screenshotToasts = true
    @AppStorage(Pref.screenshotFolder) var screenshotFolder = ""
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Toggle("Open at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, on in
                    do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { launchAtLogin = SMAppService.mainApp.status == .enabled }
                }
            Picker("Panel display", selection: $display) {
                Text("Automatic").tag("")
                ForEach(NSScreen.screens, id: \.self) { screen in
                    Text(screen.localizedName).tag(NotchController.screenKey(screen))
                }
            }.onChange(of: display) { NotchController.shared.layout() }
            LabeledContent("Hover delay") {
                Slider(value: $hoverDelay, in: 0...0.8) { Text("") }
                Text("\(Int(hoverDelay * 1000)) ms").monospacedDigit().frame(width: 60)
            }
            Toggle("Power connection and low battery alerts", isOn: $power)
                .onChange(of: power) { LiveStatus.shared.configure() }
            Toggle("Alert when files appear in Downloads", isOn: $downloads)
                .onChange(of: downloads) {
                    if !downloads { NotchState.shared.latestDownload = nil }
                    LiveStatus.shared.configure()
                }
            Toggle("Show a notch alert when a screenshot or recording is saved", isOn: $screenshotToasts)
            LabeledContent("Screenshot folder") {
                TextField("Uses the macOS setting", text: $screenshotFolder)
                    .onSubmit { ShelfStore.shared.watchCaptures() }
                Text(Paths.screenshotFolder.path).font(.caption).foregroundStyle(.secondary)
            }
            Section("Shortcuts") {
                LabeledContent("Open Today", value: "⌃⌘T")
                LabeledContent("Open clipboard", value: "⌃⌘V")
                LabeledContent("Open shelf", value: "⌃⌘S")
                LabeledContent("Open actions", value: "⌃⌘K")
                LabeledContent("Ask about an area", value: "⌃⇧⌘U")
                LabeledContent("Ask about screen", value: "⌃⌘U")
                LabeledContent("Open Ask", value: "⌃⌘J")
                LabeledContent("Open extensions", value: "⌃⌘E")
            }
        }
        .formStyle(.grouped)
    }
}

struct ClipboardSettings: View {
    @AppStorage(Pref.historyLimit) var historyLimit = 500
    @AppStorage(Pref.ignoredApps) var ignoredApps = ""
    @AppStorage(Pref.pasteDirectly) var pasteDirectly = true
    @State private var trusted = Paster.isTrusted

    var body: some View {
        Form {
            Stepper("Keep \(historyLimit) unpinned items", value: $historyLimit, in: 50...5000, step: 50)
            Toggle("Paste straight into the app you were using", isOn: $pasteDirectly)
            if pasteDirectly && !trusted {
                HStack {
                    Text("Needs Accessibility permission to send ⌘V.").font(.caption)
                    Button("Grant…") { Paster.requestTrust() }
                    Button("Recheck") { trusted = Paster.isTrusted }
                }
            }
            Section("Never record copies from these apps") {
                Text(ClipboardStore.defaultIgnoredBundles.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                TextField("More bundle IDs, comma separated", text: $ignoredApps)
                Text("Copies marked concealed or transient (password managers do this) are always skipped.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Button("Clear unpinned history", role: .destructive) { ClipboardStore.shared.clearUnpinned() }
            }
        }
        .formStyle(.grouped)
    }
}

struct ExtensionSettings: View {
    @ObservedObject var mgr = ExtensionManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Open extensions folder") { NSWorkspace.shared.open(Paths.extensions) }
                Button("Reload") { mgr.reload() }
                Spacer()
                Text("Format: docs/extensions.md in the repo").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(mgr.loadErrors, id: \.self) { Text($0).font(.caption).foregroundStyle(.orange) }
            ForEach(mgr.extensions) { e in ExtensionSettingsRow(ext: e) }
        }
    }
}

struct ExtensionSettingsRow: View {
    let ext: ExtManifest
    @ObservedObject var mgr = ExtensionManager.shared
    @State private var values: [String: String] = [:]

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(ext.name, systemImage: ext.icon ?? "puzzlepiece").font(.headline)
                    if ext.usesShell { Text("runs shell commands").font(.caption2).padding(3).background(.orange.opacity(0.25), in: Capsule()) }
                    Spacer()
                    Toggle("", isOn: Binding(get: { mgr.isEnabled(ext) }, set: { mgr.setEnabled(ext, $0) })).toggleStyle(.switch).labelsHidden()
                }
                if let d = ext.description { Text(d).font(.caption).foregroundStyle(.secondary) }
                ForEach(ext.secrets ?? []) { s in
                    HStack {
                        Text(s.label).frame(width: 170, alignment: .leading)
                        SecureField(mgr.secret(ext, s.key) == nil ? "Not set" : "Saved in Keychain", text: Binding(
                            get: { values[s.key] ?? "" }, set: { values[s.key] = $0 }))
                        Button("Save") { mgr.setSecret(ext, s.key, values[s.key]); values[s.key] = "" }
                            .disabled((values[s.key] ?? "").isEmpty)
                        if mgr.secret(ext, s.key) != nil {
                            Button("Remove") { mgr.setSecret(ext, s.key, nil); values[s.key] = "" }
                        }
                    }
                    if let h = s.help { Text(h).font(.caption2).foregroundStyle(.secondary) }
                }
            }
            .padding(4)
        }
    }
}

struct APISettings: View {
    @AppStorage(Pref.apiEnabled) var enabled = true
    @AppStorage(Pref.apiPort) var port = 48620
    @State private var revealed = false

    var body: some View {
        Form {
            Toggle("Local API on 127.0.0.1", isOn: $enabled).onChange(of: enabled) { _, _ in LocalAPIServer.shared.start() }
            TextField("Port", value: $port, format: .number.grouping(.never)).onSubmit { LocalAPIServer.shared.start() }
            LabeledContent("Status", value: LocalAPIServer.shared.running ? "Listening on \(LocalAPIServer.shared.port)" : "Off")
            LabeledContent("Token") {
                Text(revealed ? LocalAPIServer.shared.token : String(repeating: "•", count: 24)).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                Button(revealed ? "Hide" : "Show") { revealed.toggle() }
                Button("Copy") {
                    ClipboardStore.copyConcealed(LocalAPIServer.shared.token, to: .general)
                }
            }
            Text("Token file: \(Paths.apiTokenFile.path)").font(.caption).foregroundStyle(.secondary)
            Section("Example") {
                Text(#"""
                HALO_PORT=\#(port) scripts/halo notify "Build finished" "All tests passed"
                """#).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
    }
}
