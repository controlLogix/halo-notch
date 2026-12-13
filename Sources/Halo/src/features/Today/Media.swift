import AppKit
import UniformTypeIdentifiers

enum Player: String, CaseIterable {
    case system = "System", spotify = "Spotify", music = "Apple Music"
    var bundle: String? {
        switch self { case .system: nil; case .spotify: "com.spotify.client"; case .music: "com.apple.Music" }
    }
}

struct MediaInfo: Codable {
    var title: String
    var artist: String
    var playing: Bool
    var position: Double
    var duration: Double
    var artwork: String?
}

enum MediaCommand: String {
    case status, previous, toggle, next
    var key: Int {
        switch self { case .previous: 18; case .toggle: 16; case .next: 17; case .status: 0 }
    }
}

@MainActor
final class MediaPanel: ObservableObject {
    static let shared = MediaPanel()
    @Published private(set) var captions: [TimedLine] = []
    private var observed = Date()

    func line(at now: Date) -> String {
        guard let info else { return "" }
        let elapsed = info.playing ? min(6, max(0, now.timeIntervalSince(observed))) : 0
        return captions.last(where: { $0.seconds <= info.position + elapsed })?.text ?? ""
    }

    func clearCaptions() { captions = [] }

    func chooseCaptions() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [UTType(filenameExtension: "lrc") ?? .plainText, .plainText]
        picker.allowsMultipleSelection = false
        let title = info?.title
        NotchController.shared.collapse(restoreFocus: false)
        NSApp.activate(ignoringOtherApps: true)
        picker.begin { [weak self] result in
            guard let self else { return }
            defer { NotchController.shared.expand(tab: .today, viaKeyboard: true) }
            guard result == .OK, let url = picker.url, title == self.info?.title else { return }
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 512_000,
                  let text = try? String(contentsOf: url, encoding: .utf8) else {
                self.message = "Choose a UTF-8 LRC file under 512 KB."
                return
            }
            self.captions = TimedLine.parse(text)
            if self.captions.isEmpty { self.message = "No timed lines found." }
        }
    }

    @Published var player = Player(rawValue: UserDefaults.standard.string(forKey: "today.player") ?? "") ?? .system
    @Published var info: MediaInfo?
    @Published var message = ""
    @Published var busy = false

    func select(_ newPlayer: Player) {
        captions = []
        player = newPlayer
        if !Demo.on { UserDefaults.standard.set(player.rawValue, forKey: "today.player") }
        info = nil
        message = ""
        Task { await perform(.status) }
    }

    func perform(_ command: MediaCommand) async {
        if Demo.on {
            info = MediaInfo(title: "Studio session", artist: "Sample player", playing: false, position: 82, duration: 245)
            return
        }
        if command != .status && busy {
            while busy {
                do { try await Task.sleep(for: .milliseconds(60)) } catch { return }
            }
        }
        guard !busy else { return }
        guard let bundle = player.bundle else {
            guard command != .status else { return }
            for flag in [0xa, 0xb] {
                NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(flag << 8)),
                                   timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
                                   subtype: 8, data1: (command.key << 16) | (flag << 8), data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
            }
            if !AXIsProcessTrusted() { message = "If controls do not respond, allow Accessibility." }
            return
        }
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty else {
            info = nil
            message = "Open \(player.rawValue) to connect."
            return
        }
        busy = true
        defer { busy = false }
        let current = player
        do {
            let result = try await Self.query(bundle, command)
            try Task.checkCancellation()
            guard current == player else { return }
            if info?.title != result.title || info?.artist != result.artist { captions = [] }
            observed = Date()
            info = result
            message = result.title.isEmpty ? "Choose a track in \(player.rawValue)." : ""
        } catch {
            if !Task.isCancelled && current == player {
                info = nil
                message = "Check Automation access for \(player.rawValue), then retry."
            }
        }
    }

    // Arguments are fixed enum values. Only an already running player is queried.
    nonisolated private static func query(_ bundle: String, _ command: MediaCommand) async throws -> MediaInfo {
        let script = """
        function run(args) {
          const a = Application(args[0]);
          if (!a.running()) throw Error('closed');
          if (args[1] === 'toggle') a.playpause();
          if (args[1] === 'next') a.nextTrack();
          if (args[1] === 'previous') a.previousTrack();
          const state = a.playerState();
          const row = {title:'', artist:'', playing:state==='playing', position:0, duration:0};
          try {
            const t = a.currentTrack();
            row.title = t.name() || '';
            row.artist = t.artist() || '';
            row.position = a.playerPosition() || 0;
            row.duration = (t.duration() || 0) / (args[0]==='com.spotify.client' ? 1000 : 1);
            if (args[0]==='com.spotify.client') row.artwork=t.artworkUrl();
          } catch (_) {}
          return JSON.stringify(row);
        }
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-l", "JavaScript", "-e", script, bundle, command.rawValue]
        p.environment = ActionRunner.shellEnvironment(ProcessInfo.processInfo.environment)
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        p.standardOutput = pipe
        try p.run()
        let read = Task.detached { pipe.fileHandleForReading.readDataToEndOfFile() }
        defer {
            if p.isRunning { kill(p.processIdentifier, SIGKILL); p.waitUntilExit() }
        }
        let deadline = ContinuousClock.now + .seconds(15)
        while p.isRunning {
            guard ContinuousClock.now < deadline else { throw URLError(.timedOut) }
            try await Task.sleep(for: .milliseconds(80))
        }
        return try JSONDecoder().decode(MediaInfo.self, from: await read.value)
    }
}
