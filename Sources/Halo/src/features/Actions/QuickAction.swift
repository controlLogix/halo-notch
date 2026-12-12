import AppKit

struct QuickAction: Identifiable, Codable, Equatable {
    enum Kind: String, CaseIterable, Codable {
        case camera = "Camera", area = "Capture area", window = "Capture window", record = "Record screen"
        case downloads = "Downloads", settings = "System Settings", shortcuts = "Shortcuts"
        case menu = "App menu command", open = "App, file or folder", shortcut = "Run shortcut", link = "Website or app link"

        var icon: String {
            switch self {
            case .camera: "camera.fill"
            case .area: "viewfinder"
            case .window: "macwindow"
            case .record: "record.circle"
            case .downloads: "arrow.down.circle.fill"
            case .settings: "gearshape.2.fill"
            case .shortcuts, .shortcut: "square.stack.3d.up.fill"
            case .menu: "menubar.rectangle"
            case .open: "folder.fill"
            case .link: "link"
            }
        }
    }

    var id = UUID()
    var kind: Kind
    var title: String
    var target: String
    var icon: String
    var menuPath: [String]?

    init(_ kind: Kind, title: String? = nil, target: String = "") {
        self.kind = kind
        self.title = title ?? kind.rawValue
        self.target = target
        self.icon = kind.icon
    }

    static var defaults: [QuickAction] {
        [.camera, .area, .record, .window, .downloads, .settings, .shortcuts].map { QuickAction($0) }
    }

    var destination: URL? {
        switch kind {
        case .open: return target.hasPrefix("/") ? URL(fileURLWithPath: target) : nil
        case .shortcut:
            guard !target.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            var components = URLComponents()
            components.scheme = "shortcuts"
            components.host = "run-shortcut"
            components.queryItems = [URLQueryItem(name: "name", value: target)]
            return components.url
        case .link:
            guard let url = URL(string: target.trimmingCharacters(in: .whitespacesAndNewlines)), let scheme = url.scheme?.lowercased(),
                  !["javascript", "data", "file"].contains(scheme),
                  url.user == nil, url.password == nil else { return nil }
            if ["http", "https"].contains(scheme), url.host?.isEmpty != false { return nil }
            return url
        case .settings: return URL(string: "x-apple.systempreferences:")
        case .shortcuts: return URL(string: "shortcuts://")
        case .downloads: return FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        default: return nil
        }
    }

    var valid: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        switch kind {
        case .menu: return !target.isEmpty && (menuPath?.count ?? 0) >= 2
        case .open, .link, .shortcut: return destination != nil
        default: return true
        }
    }

    var detail: String {
        switch kind {
        case .camera: "Preview and take a photo"
        case .area: "Select part of the screen"
        case .record: "Open the recording toolbar"
        case .window: "Choose a window to capture"
        case .downloads: "Open Downloads in Finder"
        case .settings: "Open macOS preferences"
        case .shortcuts: "Browse your Shortcuts library"
        case .menu: ([target] + (menuPath ?? [])).joined(separator: " › ")
        case .shortcut: "Run “\(target)”"
        case .open: (target as NSString).abbreviatingWithTildeInPath
        case .link: destination?.host ?? kind.rawValue
        }
    }

    @MainActor func run(openCamera: () -> Void) {
        if Demo.on {
            NotchState.shared.showToast(icon: "info.circle", title: "Demo only", body: title, tab: .actions)
            return
        }
        NotchController.shared.collapse(restoreFocus: kind != .camera && kind != .menu)
        switch kind {
        case .menu:
            Task { @MainActor in
                do {
                    let apps = NSRunningApplication.runningApplications(withBundleIdentifier: target)
                    guard apps.count == 1, let app = apps.first, let menuPath else { throw ApplicationMenu.Failure.missing }
                    app.activate()
                    try await Task.sleep(for: .milliseconds(220))
                    guard app.isActive else { throw ApplicationMenu.Failure.disabled }
                    try await ApplicationMenu.press(pid: app.processIdentifier, path: menuPath)
                } catch {
                    NotchState.shared.showToast(icon: "exclamationmark.triangle", title: "Command unavailable",
                                                body: error.localizedDescription, tab: .actions)
                }
            }
        case .camera: openCamera()
        case .area: ShelfStore.shared.captureArea()
        case .window: ShelfStore.shared.captureWindow()
        case .record: ShelfStore.shared.openRecorder()
        default:
            guard let url = destination, NSWorkspace.shared.open(url) else {
                NotchState.shared.showToast(icon: "exclamationmark.triangle", title: "Couldn’t open \(title)",
                                            body: "Check the target in Settings → Actions.", tab: .actions)
                return
            }
        }
    }

    static let storageKey = "quickActions.v1"
    static func load() -> [QuickAction] {
        guard !Demo.on, let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([QuickAction].self, from: data) else { return defaults }
        return saved.filter(\.valid)
    }

    /// Read the user's library only when they open the shortcut picker.
    static func shortcutNames() async throws -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["list"]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        defer {
            if process.isRunning {
                kill(process.processIdentifier, SIGKILL)
                process.waitUntilExit()
            }
        }
        let read = Task.detached { output.fileHandleForReading.readDataToEndOfFile() }
        let deadline = ContinuousClock.now + .seconds(10)
        while process.isRunning {
            guard ContinuousClock.now < deadline else { throw URLError(.timedOut) }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard process.terminationStatus == 0 else { throw URLError(.cannotOpenFile) }
        return String(decoding: await read.value, as: UTF8.self).components(separatedBy: .newlines)
            .filter { !$0.isEmpty }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}
