import AppKit
import CryptoKit

// MARK: - Manifest format (see docs/extensions.md)

/// Any JSON value, so request bodies and headers can be written as plain JSON in a manifest.
enum JSONValue: Codable, Equatable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .object(let o): try c.encode(o)
        case .array(let a): try c.encode(a)
        case .null: try c.encodeNil()
        }
    }

    /// Applies `f` to every string leaf (used for {{template}} substitution without breaking JSON escaping).
    func mapStrings(_ f: (String) -> String) -> JSONValue {
        switch self {
        case .string(let s): return .string(f(s))
        case .object(let o): return .object(o.mapValues { $0.mapStrings(f) })
        case .array(let a): return .array(a.map { $0.mapStrings(f) })
        default: return self
        }
    }

    var any: Any {
        switch self {
        case .string(let s): return s
        case .number(let n): return n == n.rounded() && abs(n) < 1e15 ? Int(n) as Any : n
        case .bool(let b): return b
        case .object(let o): return o.mapValues(\.any)
        case .array(let a): return a.map(\.any)
        case .null: return NSNull()
        }
    }
}

struct RunSpec: Codable, Equatable {
    /// http | shell | open | copy | notify
    var type: String
    var method: String?
    var url: String?
    var headers: [String: String]?
    var body: JSONValue?
    var command: String?
    var text: String?
    /// Dotted path into a JSON response, e.g. `content[type=text].text` or `data.0.name`.
    var resultPath: String?
    var timeout: Double?
}

struct ExtAction: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var icon: String?
    /// When set, the UI shows an input box with this placeholder; the text is `{{input}}` / $HALO_INPUT.
    var input: String?
    var run: RunSpec
}

struct ExtSecret: Codable, Equatable, Identifiable {
    var key: String
    var label: String
    var help: String?
    var id: String { key }
}

struct ExtWidget: Codable, Equatable {
    var title: String?
    var run: RunSpec
    var refreshSeconds: Double?
}

struct ExtManifest: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var icon: String?
    var description: String?
    var version: String?
    var secrets: [ExtSecret]?
    var actions: [ExtAction]
    var widget: ExtWidget?

    var usesShell: Bool {
        actions.contains { $0.run.type == "shell" } || widget?.run.type == "shell"
    }
}

struct ActionResult {
    var output: String
    var isError: Bool
}

// MARK: - Manager

@MainActor
final class ExtensionManager: ObservableObject {
    static let shared = ExtensionManager()

    @Published private(set) var extensions: [ExtManifest] = []
    @Published private(set) var loadErrors: [String] = []
    @Published var widgetText: [String: String] = [:]
    @Published var running: Set<String> = []
    @Published var lastResult: [String: ActionResult] = [:]

    private var widgetTimers: [String: Timer] = [:]
    private var folderSource: DispatchSourceFileSystemObject?

    private init() {
        installDefaults()
        reload()
        watchFolder()
    }

    private var fingerprints: [String: String] = [:]
    private var bundledIDs: Set<String> = []

    // MARK: Loading

    /// Copies the bundled extensions into the user's folder on first run (never overwrites edits).
    private func installDefaults() {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("DefaultExtensions"),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        let seeded = Demo.on ? [] : Set(UserDefaults.standard.stringArray(forKey: "seededExtensions") ?? [])
        var nowSeeded = seeded
        for f in files where f.pathExtension == "json" && !seeded.contains(f.lastPathComponent) {
            let dest = Paths.extensions.appendingPathComponent(f.lastPathComponent)
            if !FileManager.default.fileExists(atPath: dest.path) { try? FileManager.default.copyItem(at: f, to: dest) }
            nowSeeded.insert(f.lastPathComponent)
        }
        if !Demo.on { UserDefaults.standard.set(Array(nowSeeded), forKey: "seededExtensions") }
    }

    func reload() {
        var out: [ExtManifest] = []
        fingerprints.removeAll()
        bundledIDs.removeAll()
        var errs: [String] = []
        let files = (try? FileManager.default.contentsOfDirectory(at: Paths.extensions, includingPropertiesForKeys: nil)) ?? []
        for f in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let manifestURL: URL
            if f.hasDirectoryPath { manifestURL = f.appendingPathComponent("manifest.json") }
            else if f.pathExtension == "json" { manifestURL = f }
            else { continue }
            guard let data = try? Data(contentsOf: manifestURL) else { continue }
            do {
                let manifest = try JSONDecoder().decode(ExtManifest.self, from: data)
                guard Self.validID(manifest.id), fingerprints[manifest.id] == nil else {
                    errs.append("Invalid or duplicate extension ID in " + f.lastPathComponent)
                    continue
                }
                fingerprints[manifest.id] = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                if let original = Bundle.main.resourceURL?.appendingPathComponent("DefaultExtensions/").appendingPathComponent(manifest.id + ".json"),
                   (try? Data(contentsOf: original)) == data { bundledIDs.insert(manifest.id) }
                out.append(manifest)
            }
            catch { errs.append("\(f.lastPathComponent): \(error.localizedDescription)") }
        }
        extensions = out
        loadErrors = errs
        scheduleWidgets()
    }

    private func watchFolder() {
        let fd = open(Paths.extensions.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .main)
        src.setEventHandler { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.reload() }
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        folderSource = src
    }

    // MARK: Enable state

    nonisolated static func validID(_ id: String) -> Bool {
        id.range(of: "^[A-Za-z0-9_-][A-Za-z0-9._-]{0,95}$", options: .regularExpression) != nil
            && !id.contains(where: { $0.isWhitespace })
    }

    /// Only unchanged bundled files or explicitly approved revisions can run.
    func isEnabled(_ m: ExtManifest) -> Bool {
        let d = UserDefaults.standard
        if Demo.on { return true }
        if d.object(forKey: "ext.enabled.\(m.id)") as? Bool == false { return false }
        guard let fingerprint = fingerprints[m.id] else { return false }
        return bundledIDs.contains(m.id) || d.string(forKey: "ext.approved.\(m.id)") == fingerprint
    }

    func setEnabled(_ m: ExtManifest, _ on: Bool) {
        UserDefaults.standard.set(on ? fingerprints[m.id] : nil, forKey: "ext.approved.\(m.id)")
        UserDefaults.standard.set(on, forKey: "ext.enabled.\(m.id)")
        objectWillChange.send()
        scheduleWidgets()
    }

    var enabledExtensions: [ExtManifest] { extensions.filter(isEnabled) }

    /// Saves a manifest sent over the local API. It starts disabled.
    func install(_ m: ExtManifest) throws {
        guard Self.validID(m.id), !extensions.contains(where: { $0.id == m.id }) else {
            throw AskError("Choose a new, valid extension ID.")
        }
        let target = Paths.extensions.appendingPathComponent(m.id + ".json")
        guard !FileManager.default.fileExists(atPath: target.path) else { throw AskError("Extension already exists.") }
        let data = try JSONEncoder.pretty.encode(m)
        UserDefaults.standard.set(false, forKey: "ext.enabled.\(m.id)")
        try data.write(to: target, options: .withoutOverwriting)
        reload()
        NotchState.shared.showToast(icon: "puzzlepiece.extension", title: "Extension added: \(m.name)",
                                    body: "Turn it on in Settings › Extensions", tab: .extensions)
    }

    // MARK: Secrets

    func secret(_ ext: ExtManifest, _ key: String) -> String? { Demo.on ? nil : Keychain.get("\(ext.id).\(key)") }
    func setSecret(_ ext: ExtManifest, _ key: String, _ value: String?) { Keychain.set(value, for: "\(ext.id).\(key)"); scheduleWidgets() }
    func hasAllSecrets(_ ext: ExtManifest) -> Bool { (ext.secrets ?? []).allSatisfy { !(secret(ext, $0.key) ?? "").isEmpty } }

    // MARK: Running

    func run(_ ext: ExtManifest, _ action: ExtAction, input: String) async -> ActionResult {
        let key = "\(ext.id)/\(action.id)"
        running.insert(key)
        defer { running.remove(key) }
        guard isEnabled(ext) else { return ActionResult(output: "Extension is turned off", isError: true) }
        let r = await ActionRunner.run(action.run, ext: ext, input: input, secrets: secretsDict(ext))
        lastResult[key] = r
        return r
    }

    private func secretsDict(_ ext: ExtManifest) -> [String: String] {
        var d: [String: String] = [:]
        for s in ext.secrets ?? [] { if let v = secret(ext, s.key) { d[s.key] = v } }
        return d
    }

    private func scheduleWidgets() {
        widgetTimers.values.forEach { $0.invalidate() }
        widgetTimers = [:]
        for ext in enabledExtensions {
            guard let w = ext.widget, hasAllSecrets(ext) else { continue }
            refreshWidget(ext, w)
            let every = max(30, w.refreshSeconds ?? 300)
            widgetTimers[ext.id] = Timer.scheduledTimer(withTimeInterval: every, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshWidget(ext, w) }
            }
        }
    }

    func refreshWidget(_ ext: ExtManifest, _ w: ExtWidget) {
        Task {
            let r = await ActionRunner.run(w.run, ext: ext, input: "", secrets: secretsDict(ext))
            widgetText[ext.id] = r.isError ? "⚠︎ " + r.output.prefix(140) : r.output
        }
    }
}

extension JSONEncoder {
    static var pretty: JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return e
    }
}

// MARK: - Runner

enum ActionRunner {
    // Resolve only tokens from the manifest. Inserted user data must stay literal.
    static func expand(_ template: String, input: String, clipboard: String, secrets: [String: String]) -> String {
        var output = ""
        var rest = template[...]
        while let start = rest.range(of: "{{"), let end = rest[start.upperBound...].range(of: "}}") {
            output += rest[..<start.lowerBound]
            let token = rest[start.upperBound..<end.lowerBound]
            if token == "input" { output += input }
            else if token == "clipboard" { output += clipboard }
            else if token.hasPrefix("secret:"), let value = secrets[String(token.dropFirst(7))] { output += value }
            else { output += rest[start.lowerBound..<end.upperBound] }
            rest = rest[end.upperBound...]
        }
        return output + rest
    }

    @MainActor
    static func run(_ spec: RunSpec, ext: ExtManifest, input: String, secrets: [String: String]) async -> ActionResult {
        let board = NSPasteboard.general
        let wantsClipboard = spec.command?.contains("HALO_CLIPBOARD") == true ||
            (try? JSONEncoder().encode(spec)).map { String(decoding: $0, as: UTF8.self).contains("{{clipboard}}") } == true
        let clipboard = wantsClipboard && ClipboardStore.permitsImport(board.types ?? []) ? board.string(forType: .string) ?? "" : ""
        let subst: (String) -> String = { s in
            expand(s, input: input, clipboard: clipboard, secrets: secrets)
        }
        switch spec.type {
        case "http":
            return await http(spec, subst: subst)
        case "shell":
            var env = shellEnvironment(ProcessInfo.processInfo.environment)
            env["HALO_INPUT"] = input
            env["HALO_CLIPBOARD"] = spec.command?.contains("HALO_CLIPBOARD") == true ? clipboard : ""
            for (k, v) in secrets { env["HALO_SECRET_\(k)"] = v }
            return await shell(spec.command ?? "", env: env, timeout: spec.timeout ?? 180)
        case "open":
            guard let s = spec.url.map(subst), let u = URL(string: s) else { return .init(output: "Bad URL", isError: true) }
            NSWorkspace.shared.open(u)
            return .init(output: "Opened", isError: false)
        case "copy":
            let text = subst(spec.text ?? "")
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            return .init(output: text, isError: false)
        case "notify":
            NotchState.shared.showToast(icon: ext.icon ?? "bell", title: subst(spec.text ?? ext.name))
            return .init(output: "Shown", isError: false)
        default:
            return .init(output: "Unknown run type \(spec.type)", isError: true)
        }
    }

    static func shellEnvironment(_ source: [String: String]) -> [String: String] {
        let allowed = ["HOME", "USER", "LOGNAME", "PATH", "LANG", "TMPDIR", "TERM"]
        var env = source.filter { allowed.contains($0.key) }
        env["PATH"] = ["/opt/homebrew/bin", "/usr/local/bin", NSHomeDirectory() + "/.local/bin",
                       env["PATH"] ?? "/usr/bin:/bin"].joined(separator: ":")
        return env
    }

    private static func http(_ spec: RunSpec, subst: (String) -> String) async -> ActionResult {
        guard let urlStr = spec.url.map(subst), let url = URL(string: urlStr), url.scheme?.lowercased() == "https" else {
            return .init(output: "Bad URL", isError: true)
        }
        var req = URLRequest(url: url, timeoutInterval: spec.timeout ?? 120)
        req.httpMethod = spec.method ?? (spec.body == nil ? "GET" : "POST")
        for (k, v) in spec.headers ?? [:] { req.setValue(subst(v), forHTTPHeaderField: k) }
        if let body = spec.body {
            switch body.mapStrings(subst) {
            case .string(let s): req.httpBody = Data(s.utf8)
            case let other:
                req.httpBody = try? JSONSerialization.data(withJSONObject: other.any)
                if req.value(forHTTPHeaderField: "Content-Type") == nil {
                    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                }
            }
        }
        do {
            let session = URLSession(configuration: .ephemeral)
            defer { session.invalidateAndCancel() }
            let (data, resp) = try await session.data(for: req, delegate: NoRedirect())
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let text = String(data: data, encoding: .utf8) ?? ""
            if !(200..<300).contains(code) { return .init(output: "HTTP \(code)", isError: true) }
            guard let json = try? JSONSerialization.jsonObject(with: data) else { return .init(output: text, isError: false) }
            if let path = spec.resultPath {
                return .init(output: extract(json, path: path), isError: false)
            }
            let pretty = (try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]))
                .flatMap { String(data: $0, encoding: .utf8) } ?? text
            return .init(output: pretty, isError: false)
        } catch {
            return .init(output: error.localizedDescription, isError: true)
        }
    }

    /// Walks `a.b.0.c`, `items[*].name` (all), and `content[type=text].text` (first match).
    static func extract(_ json: Any, path: String) -> String {
        var current: [Any] = [json]
        var multi = false
        for raw in path.split(separator: ".").map(String.init) {
            var key = raw
            var filter: (String, String)?
            var all = false
            if let open = raw.firstIndex(of: "["), raw.hasSuffix("]") {
                key = String(raw[..<open])
                let inner = String(raw[raw.index(after: open)..<raw.index(before: raw.endIndex)])
                if inner == "*" { all = true }
                else if let eq = inner.firstIndex(of: "=") {
                    filter = (String(inner[..<eq]), String(inner[inner.index(after: eq)...]))
                }
            }
            var next: [Any] = []
            for node in current {
                var v: Any? = node
                if !key.isEmpty {
                    if let d = node as? [String: Any] { v = d[key] }
                    else if let a = node as? [Any], let i = Int(key), a.indices.contains(i) { v = a[i] }
                    else { v = nil }
                }
                guard let value = v else { continue }
                if let (fk, fv) = filter, let arr = value as? [Any] {
                    let matches = arr.filter { ($0 as? [String: Any])?[fk].map { "\($0)" } == fv }
                    next.append(contentsOf: matches)
                    multi = true
                } else if all, let arr = value as? [Any] {
                    next.append(contentsOf: arr)
                    multi = true
                } else {
                    next.append(value)
                }
            }
            current = next
        }
        let strings = current.map { v -> String in
            if let s = v as? String { return s }
            if JSONSerialization.isValidJSONObject(v),
               let d = try? JSONSerialization.data(withJSONObject: v, options: [.prettyPrinted]) {
                return String(data: d, encoding: .utf8) ?? "\(v)"
            }
            return "\(v)"
        }
        return multi ? strings.joined(separator: "\n") : (strings.first ?? "")
    }

    private static func shell(_ command: String, env: [String: String], timeout: Double) async -> ActionResult {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/bin/zsh")
                p.arguments = ["-f", "-c", command]
                p.environment = env
                p.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
                let pipe = Pipe()
                p.standardOutput = pipe
                p.standardError = FileHandle.nullDevice
                p.standardInput = FileHandle.nullDevice
                do { try p.run() } catch {
                    cont.resume(returning: .init(output: error.localizedDescription, isError: true)); return
                }
                let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                killer.cancel()
                let out = String(data: data, encoding: .utf8) ?? ""
                let timedOut = p.terminationReason == .uncaughtSignal
                cont.resume(returning: .init(output: timedOut ? out + "\n(stopped after \(Int(timeout)) s)" : out.trimmingCharacters(in: .whitespacesAndNewlines),
                                             isError: p.terminationStatus != 0))
            }
        }
    }
}
