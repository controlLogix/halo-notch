import Foundation
import Network
import AppKit

/// A small HTTP API on 127.0.0.1 so scripts, Claude Code hooks, Codex, Shortcuts or anything
/// else on this Mac can drive the notch. Every call except /v1/health needs the bearer token
/// stored in ~/Library/Application Support/Halo/api-token (mode 600).
@MainActor
final class LocalAPIServer {
    static let shared = LocalAPIServer()

    private var listener: NWListener?
    private(set) var port: UInt16 = 0
    private(set) var running = false

    lazy var token: String = {
        if let t = try? String(contentsOf: Paths.apiTokenFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
           t.count >= 32, !t.contains(where: { $0.isWhitespace }) {
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Paths.apiTokenFile.path)
            return t
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { return "" }
        let t = bytes.map { String(format: "%02x", $0) }.joined()
        guard FileManager.default.createFile(atPath: Paths.apiTokenFile.path, contents: Data(t.utf8),
                                             attributes: [.posixPermissions: 0o600]) else { return "" }
        return t
    }()

    func start() {
        stop()
        guard UserDefaults.standard.bool(forKey: Pref.apiEnabled), !token.isEmpty else { return }
        let p = Demo.on ? 48621 : UInt16(clamping: UserDefaults.standard.integer(forKey: Pref.apiPort))
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: p)!)
        params.allowLocalEndpointReuse = true
        do {
            let l = try NWListener(using: params)
            l.newConnectionHandler = { [weak self] conn in
                Task { @MainActor in self?.accept(conn) }
            }
            l.stateUpdateHandler = { [weak self] st in
                Task { @MainActor in
                    if case .ready = st { self?.running = true }
                    if case .failed = st { self?.running = false }
                }
            }
            l.start(queue: .main)
            listener = l
            port = p
        } catch {
            NSLog("Halo API failed to start: \(error)")
        }
    }

    func stop() { listener?.cancel(); listener = nil; running = false }

    // MARK: HTTP plumbing

    private func accept(_ c: NWConnection) {
        c.start(queue: .main)
        receive(c, buffer: Data())
    }

    private func receive(_ c: NWConnection, buffer: Data) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, done, err in
            Task { @MainActor in
                guard let self else { return }
                var buf = buffer
                if let data { buf.append(data) }
                if buf.count > 8 << 20 { self.respond(c, 413, ["error": "too large"]); return }
                if let req = HTTPRequest(buf) {
                    await self.handle(req, c)
                } else if done || err != nil {
                    c.cancel()
                } else {
                    self.receive(c, buffer: buf)
                }
            }
        }
    }

    private func respond(_ c: NWConnection, _ status: Int, _ body: Any) {
        let data = (try? JSONSerialization.data(withJSONObject: body, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])) ?? Data()
        let reason = [200: "OK", 201: "Created", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden",
                      404: "Not Found", 413: "Payload Too Large", 500: "Internal Server Error"][status] ?? "OK"
        var head = "HTTP/1.1 \(status) \(reason)\r\nContent-Type: application/json\r\nContent-Length: \(data.count)\r\nConnection: close\r\n\r\n"
        head += ""
        c.send(content: Data(head.utf8) + data, completion: .contentProcessed { _ in c.cancel() })
    }

    // MARK: Routes

    private func handle(_ r: HTTPRequest, _ c: NWConnection) async {
        let path = r.path
        if r.method == "GET" && path == "/v1/health" { respond(c, 200, ["ok": true, "app": "Halo"]); return }

        // Browsers can reach localhost too; refuse anything that looks like a web page calling in.
        if r.headers["origin"] != nil { respond(c, 403, ["error": "browser requests are not allowed"]); return }
        guard r.headers["authorization"] == "Bearer \(token)" else { respond(c, 401, ["error": "missing or wrong token"]); return }

        let json = (try? JSONSerialization.jsonObject(with: r.body)) as? [String: Any] ?? [:]
        let state = NotchState.shared
        let clip = ClipboardStore.shared
        let ext = ExtensionManager.shared
        let parts = path.split(separator: "/").map(String.init) // ["v1", ...]

        switch (r.method, parts) {
        case ("GET", ["v1", "clipboard"]):
            let limit = Int(r.query["limit"] ?? "") ?? 20
            respond(c, 200, ["items": clip.items.prefix(limit).map(Self.clipJSON)])

        case ("POST", ["v1", "clipboard"]):
            guard let text = json["text"] as? String else { respond(c, 400, ["error": "text is required"]); return }
            clip.addAndCopy(text: text)
            respond(c, 200, ["copied": true])

        case ("GET", ["v1", "shelf"]):
            respond(c, 200, ["dropped": ShelfStore.shared.dropped.map(\.path),
                             "captures": ShelfStore.shared.captures.prefix(20).map(\.path)])

        case ("POST", ["v1", "shelf"]):
            let paths = (json["paths"] as? [String]) ?? ((json["path"] as? String).map { [$0] } ?? [])
            let urls = paths.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
            ShelfStore.shared.add(urls: urls)
            respond(c, 200, ["added": urls.count])

        case ("POST", ["v1", "agents"]):
            guard let update = AgentActivity(json) else { respond(c, 400, ["error": "Invalid agent status"]); return }
            state.activity = [update] + state.activity.filter { $0.id != update.id }.prefix(11)
            if update.status != .working {
                state.showToast(icon: update.status == .waiting ? "hand.raised.fill" : "sparkles",
                                title: update.agent, body: update.status == .waiting ? "Review in your client" : update.status.rawValue,
                                tab: .today)
            }
            respond(c, 200, ["ok": true])
        case ("POST", ["v1", "notify"]):
            let title = json["title"] as? String ?? "Notification"
            state.showToast(icon: json["icon"] as? String ?? "bell.fill", title: title,
                            body: json["body"] as? String, seconds: json["seconds"] as? Double ?? 5)
            respond(c, 200, ["shown": true])

        case ("POST", ["v1", "open"]):
            let tab = (json["tab"] as? String).flatMap(NotchState.Tab.init(rawValue:))
            NotchController.shared.expand(tab: tab, viaKeyboard: true)
            respond(c, 200, ["opened": true])

        case ("GET", ["v1", "extensions"]):
            respond(c, 200, ["extensions": ext.extensions.map { m in
                ["id": m.id, "name": m.name, "enabled": ext.isEnabled(m),
                 "actions": m.actions.map { ["id": $0.id, "title": $0.title, "takesInput": $0.input != nil] }] as [String: Any]
            }])

        case ("POST", ["v1", "extensions"]):
            do {
                let m = try JSONDecoder().decode(ExtManifest.self, from: r.body)
                try ext.install(m)
                respond(c, 201, ["installed": m.id, "enabled": false,
                                 "note": "Turn it on in Halo Settings › Extensions before it can run."])
            } catch {
                respond(c, 400, ["error": "invalid manifest: \(error.localizedDescription)"])
            }

        case ("POST", let p) where p.count == 5 && p[0] == "v1" && p[1] == "extensions" && p[3] == "actions":
            guard let m = ext.extensions.first(where: { $0.id == p[2] }),
                  let a = m.actions.first(where: { $0.id == p[4] }) else { respond(c, 404, ["error": "no such action"]); return }
            guard ext.isEnabled(m) else { respond(c, 403, ["error": "extension is turned off"]); return }
            let res = await ext.run(m, a, input: json["input"] as? String ?? "")
            respond(c, res.isError ? 500 : 200, ["output": res.output, "error": res.isError])

        default:
            respond(c, 404, ["error": "unknown route \(r.method) \(path)"])
        }
    }

    private static func clipJSON(_ i: ClipItem) -> [String: Any] {
        var d: [String: Any] = ["id": i.id.uuidString, "kind": i.kind.rawValue, "pinned": i.pinned,
                                "date": ISO8601DateFormatter().string(from: i.date)]
        if let t = i.text { d["text"] = t }
        if let f = i.files { d["files"] = f }
        if let u = i.imageURL { d["image"] = u.path }
        if let s = i.sourceApp { d["source"] = s }
        return d
    }
}

/// Parses one complete HTTP/1.1 request, or returns nil if more bytes are needed.
struct HTTPRequest {
    var method: String
    var path: String
    var query: [String: String]
    var headers: [String: String]
    var body: Data

    init?(_ buf: Data) {
        guard let sep = buf.range(of: Data("\r\n\r\n".utf8)),
              let head = String(data: buf[..<sep.lowerBound], encoding: .utf8) else { return nil }
        var lines = head.components(separatedBy: "\r\n")
        let first = lines.removeFirst().split(separator: " ")
        guard first.count >= 2 else { return nil }
        method = String(first[0]).uppercased()
        let target = String(first[1])
        var h: [String: String] = [:]
        for l in lines {
            guard let i = l.firstIndex(of: ":") else { continue }
            h[l[..<i].lowercased()] = l[l.index(after: i)...].trimmingCharacters(in: .whitespaces)
        }
        headers = h
        guard let length = Int(h["content-length"] ?? "0"), length >= 0 else { return nil }
        let bodyStart = sep.upperBound
        guard buf.count - bodyStart >= length else { return nil }
        body = buf.subdata(in: bodyStart..<(bodyStart + length))
        let comps = URLComponents(string: target)
        path = comps?.path ?? target
        var q: [String: String] = [:]
        for item in comps?.queryItems ?? [] { q[item.name] = item.value ?? "" }
        query = q
    }
}
