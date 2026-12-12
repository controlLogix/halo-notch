import Foundation
import Combine
import FoundationModels

enum Assistant: String, CaseIterable {
    case claude = "Claude", grok = "Grok", codex = "Codex"

    var command: String { rawValue.lowercased() }
    var apiName: String {
        switch self { case .claude: "Anthropic"; case .grok: "xAI"; case .codex: "OpenAI" }
    }
    var defaultModel: String {
        switch self { case .claude: "claude-sonnet-4-6"; case .grok: "grok-4.3"; case .codex: "gpt-4.1-mini" }
    }
    var account: String { "ask-\(command)" }
    var modelKey: String { "ask.model.\(command)" }
    var model: String {
        let saved = UserDefaults.standard.string(forKey: modelKey) ?? ""
        return saved.isEmpty ? defaultModel : saved
    }

    func executable(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                    systemPaths: [String] = ["/opt/homebrew/bin", "/usr/local/bin", "/Applications/Codex.app/Contents/Resources"],
                    path: String = ProcessInfo.processInfo.environment["PATH"] ?? "") -> URL? {
        let directories = [".local/bin", ".grok/bin", ".npm-global/bin", ".bun/bin", ".volta/bin", ".local/share/mise/shims", ".asdf/shims", "bin"].map {
            home.appendingPathComponent($0).path
        } + systemPaths
          + path.split(separator: ":").map(String.init)
        for directory in directories where directory.hasPrefix("/") {
            let file = URL(fileURLWithPath: directory).appendingPathComponent(command)
            if FileManager.default.isExecutableFile(atPath: file.path),
               (try? file.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
                return file
            }
        }
        return nil
    }

    var arguments: [String] {
        switch self {
        case .claude: ["-p", "--safe-mode", "--tools", "", "--no-session-persistence"]
        case .grok: ["--prompt-file", "prompt.txt", "--tools", "", "--no-subagents",
                     "--disable-web-search", "--max-turns", "1", "--verbatim", "--output-format", "plain"]
        case .codex: ["exec", "--disable", "shell_tool", "--color", "never", "--ignore-user-config", "--ignore-rules", "--ephemeral",
                      "--skip-git-repo-check", "--sandbox", "read-only", "-"]
        }
    }

    private func content(_ prompt: String, image: Data?) -> Any {
        guard let image else { return prompt }
        let encoded = image.base64EncodedString()
        let block: [String: Any]
        if self == .claude {
            block = ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": encoded]]
        } else {
            block = ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + encoded]]
        }
        return [block, ["type": "text", "text": prompt]]
    }

    func local(_ prompt: String, executable: URL, image: Data? = nil, timeout: TimeInterval = 180) async throws -> String {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: dir) }
        let input = dir.appendingPathComponent("prompt.txt")
        let output = dir.appendingPathComponent("answer.txt")
        let diagnostic = dir.appendingPathComponent("error.txt")
        var payload = Data(prompt.utf8)
        var args = arguments
        if let image {
            switch self {
            case .claude:
                let message: [String: Any] = ["role": "user", "content": content(prompt, image: image)]
                payload = try JSONSerialization.data(withJSONObject: ["type": "user", "message": message])
                payload.append(10)
                args += ["--input-format", "stream-json", "--output-format", "stream-json", "--verbose"]
            case .codex:
                let file = dir.appendingPathComponent("context.jpg")
                guard fm.createFile(atPath: file.path, contents: image, attributes: [.posixPermissions: 0o600]) else {
                    throw AskError("Cannot prepare a private attachment.")
                }
                args = Array(args.dropLast()) + ["--image", file.lastPathComponent, "-"]
            case .grok: throw AskError("Grok CLI needs recognized text.")
            }
        }
        for file in [input, output, diagnostic] {
            guard fm.createFile(atPath: file.path, contents: file == input ? payload : nil,
                                attributes: [.posixPermissions: 0o600]) else { throw AskError("Cannot create private client files.") }
        }
        let reader = try FileHandle(forReadingFrom: input)
        let writer = try FileHandle(forWritingTo: output)
        let errors = try FileHandle(forWritingTo: diagnostic)
        defer { try? reader.close(); try? writer.close(); try? errors.close() }
        // Unlink open files immediately unless the CLI needs to open the path itself.
        if self != .grok { try fm.removeItem(at: input) }
        let answer = try FileHandle(forReadingFrom: output)
        let log = try FileHandle(forReadingFrom: diagnostic)
        defer { try? answer.close(); try? log.close() }
        try fm.removeItem(at: output)
        try fm.removeItem(at: diagnostic)

        let process = Process()
        process.executableURL = executable
        process.currentDirectoryURL = dir
        process.arguments = args
        process.standardInput = self == .grok ? FileHandle.nullDevice : reader
        process.standardOutput = writer
        process.standardError = errors
        let allowed = ["HOME", "USER", "LOGNAME", "PATH", "LANG", "TMPDIR", "TERM", "CODEX_HOME"]
        var env = ProcessInfo.processInfo.environment.filter { allowed.contains($0.key) || $0.key.hasPrefix("LC_") }
        env["PATH"] = [executable.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin",
                       env["PATH"] ?? "/usr/bin:/bin"].joined(separator: ":")
        process.environment = env
        try Task.checkCancellation()
        try process.run()
        let deadline = ContinuousClock.now + .seconds(timeout)
        defer {
            if process.isRunning {
                let pid = process.processIdentifier
                // Only signal a separate group owned by this client.
                kill(getpgid(pid) == pid ? -pid : pid, SIGKILL)
                process.waitUntilExit()
            }
        }
        while process.isRunning {
            if ContinuousClock.now >= deadline { throw AskError("The client timed out. Check its sign-in in Terminal.") }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard process.terminationStatus == 0 else {
            // Classify diagnostics without displaying potentially sensitive raw output.
            let detail = String(decoding: try log.read(upToCount: 8192) ?? Data(), as: UTF8.self).lowercased()
            if detail.contains("not signed in") || detail.contains("login") || detail.contains("authenticate") {
                let login = self == .claude ? "claude auth login" : command + " login"
                throw AskError("Sign in first. Run “\(login)” in Terminal, then try again.")
            }
            if detail.contains("unknown option") || detail.contains("unexpected argument") {
                throw AskError("Update \(command) in Terminal. This version does not support the requested options.")
            }
            throw AskError("Client exited with code \(process.terminationStatus). Check \(command) in Terminal.")
        }
        let data = try answer.read(upToCount: Self.limit + 1) ?? Data()
        guard data.count <= Self.limit else { throw AskError("Reply exceeds 1 MiB. Ask for a shorter answer.") }
        if self == .claude, image != nil {
            for line in data.split(separator: 10).reversed() {
                guard let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                      event["type"] as? String == "result" else { continue }
                if event["is_error"] as? Bool == false, let result = event["result"] as? String { return result }
                break
            }
            throw AskError("Claude could not read this image. Check sign-in or try a smaller area.")
        }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func request(_ prompt: String, key: String, model: String, image: Data? = nil) throws -> URLRequest {
        guard !key.isEmpty else { throw AskError("Add your \(apiName) API key in Settings → Ask.") }
        let endpoint: String
        switch self {
        case .claude: endpoint = "https://api.anthropic.com/v1/messages"
        case .grok: endpoint = "https://api.x.ai/v1/chat/completions"
        case .codex: endpoint = "https://api.openai.com/v1/chat/completions"
        }
        var request = URLRequest(url: URL(string: endpoint)!, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: Any] = ["model": model, "messages": [["role": "user", "content": content(prompt, image: image)]]]
        if self == .claude {
            request.setValue(key, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            body["max_tokens"] = 4096
        } else {
            request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    static let limit = 1_048_576

    func response(_ data: Data, status: Int) throws -> String {
        guard (200..<300).contains(status) else {
            let hint = switch status {
            case 401, 403: "Verify the key and account access in Settings → Ask."
            case 400, 404: "Check model ID, image support and prompt length."
            case 429: "Check usage limits or wait before retrying."
            default: "Check your connection or try again later."
            }
            throw AskError("\(apiName) returned HTTP \(status). \(hint)")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            throw AskError("Unexpected response format from \(apiName).")
        }
        let path = self == .claude ? "content[type=text].text" : "choices.0.message.content"
        let answer = ActionRunner.extract(json, path: path)
        guard !answer.isEmpty, answer != "<null>" else { throw AskError("No text in the API response. Check the model and try again.") }
        return answer
    }
}

struct AskError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

@MainActor
final class AskSession: ObservableObject {
    static let shared = AskSession()
    @Published var provider: Assistant = .claude
    enum Route { case client, device, api }
    @Published var route: Route = .client
    var useAPI: Bool { route == .api }

    var deviceReady: Bool {
        if #available(macOS 26, *) { return SystemLanguageModel.default.isAvailable }
        return false
    }
    @Published var context: ScreenContext?
    @Published var capturing = false
    @Published var prompt = ""
    @Published var result: ActionResult?
    @Published var task: Task<Void, Never>?

    nonisolated private static func collect(_ bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            guard data.count < Assistant.limit else { throw AskError("Reply exceeds 1 MiB. Ask for a shorter answer.") }
            data.append(byte)
        }
        return data
    }

    func submit() {
        guard task == nil, !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        result = nil
        task = Task { [provider, route, prompt, context, textOnly] in
            defer {
                task = nil
                if let result, !NotchState.shared.expanded, NotchState.shared.toast == nil {
                    NotchState.shared.showToast(icon: result.isError ? "exclamationmark.circle" : "sparkles",
                                                title: result.isError ? "Ask needs attention" : "Your answer is ready",
                                                tab: .ask, seconds: 2.5)
                }
            }
            do {
                let (question, image) = try await context?.prepare(prompt, textOnly: textOnly) ?? (prompt, nil)
                try Task.checkCancellation()
                let answer: String
                if Demo.on {
                    answer = "Demo only. No prompt was sent."
                } else if route == .device {
                    guard #available(macOS 26, *), deviceReady else {
                        throw AskError("Enable Apple Intelligence and wait for the model to finish downloading.")
                    }
                    let session = LanguageModelSession()
                    answer = try await session.respond(to: question).content
                } else if route == .api {
                    let request = try provider.request(question, key: Keychain.get(provider.account) ?? "", model: provider.model, image: image)
                    let session = URLSession(configuration: .ephemeral)
                    defer { session.invalidateAndCancel() }
                    let (bytes, response) = try await session.bytes(for: request, delegate: NoRedirect())
                    let data = try await Self.collect(bytes)
                    answer = try provider.response(data, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
                } else {
                    guard let file = provider.executable() else { throw AskError("Install \(provider.command) and sign in first.") }
                    answer = try await provider.local(question, executable: file, image: image)
                }
                try Task.checkCancellation()
                guard !answer.isEmpty else { throw AskError("No text returned. Check the selected client or model.") }
                result = ActionResult(output: answer, isError: false)
            } catch {
                if !Task.isCancelled { result = ActionResult(output: error.localizedDescription, isError: true) }
            }
        }
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Draft transforms are local and never submit a request.
enum AskDraft: String, CaseIterable {
    case summarize = "Summarize", explain = "Explain", rewrite = "Rewrite"

    private var prefix: String {
        switch self {
        case .summarize: "Summarize the key points and explain what matters.\n\n"
        case .explain: "Explain this in plain language.\n\n"
        case .rewrite: "Rewrite this for clarity while preserving the meaning.\n\n"
        }
    }

    func apply(to input: String) -> String {
        let previous = Self.allCases.first { input.hasPrefix($0.prefix) }
        return prefix + input.dropFirst(previous?.prefix.count ?? 0)
    }
}
