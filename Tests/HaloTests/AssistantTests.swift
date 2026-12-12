import AppKit
import XCTest
@testable import Halo

final class AssistantTests: XCTestCase {
    let prompt = "--help\n'$(echo unexpected)' {{clipboard}} {{secret:KEY}} 🦉"

    @MainActor func testTokenCopyIsConcealed() {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        ClipboardStore.copyConcealed("fixture", to: board)
        XCTAssertEqual(board.string(forType: .string), "fixture")
        XCTAssertFalse(ClipboardStore.permitsImport(board.types ?? []))
    }

    func testShellEnvironmentDoesNotInheritKeys() {
        let env = ActionRunner.shellEnvironment(["HOME": "/tmp", "OPENAI_API_KEY": "fixture",
                                                 "ANTHROPIC_AUTH_TOKEN": "fixture", "OTHER": "fixture"])
        XCTAssertEqual(Set(env.keys), ["HOME", "PATH"])
    }

    func testExtensionNames() {
        XCTAssertTrue(ExtensionManager.validID("note-v2.1"))
        for invalid in ["", "../data", "a/b", ".hidden", "two words", "name\n"] {
            XCTAssertFalse(ExtensionManager.validID(invalid))
        }
    }

    func testTemplatesOnlyExpandOnce() {
        XCTAssertEqual(ActionRunner.expand("{{input}} / {{clipboard}} / {{secret:KEY}}", input: prompt,
                                          clipboard: "{{secret:KEY}}", secrets: ["KEY": "test"]),
                       prompt + " / {{secret:KEY}} / test")
    }

    func testRequests() throws {
        for client in Assistant.allCases {
            XCTAssertThrowsError(try client.request(prompt, key: "", model: client.defaultModel))
            let request = try client.request(prompt, key: "test", model: client.defaultModel)
            XCTAssertEqual(request.url?.scheme, "https")
            XCTAssertEqual(request.url?.host, [.claude: "api.anthropic.com", .codex: "api.openai.com", .grok: "api.x.ai"][client])
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), client == .claude ? nil : "Bearer test")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), client == .claude ? "test" : nil)
            let json = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
            XCTAssertEqual(json?["model"] as? String, client.defaultModel)
            XCTAssertEqual(json?["messages"] as? [[String: String]], [["role": "user", "content": prompt]])
        }
    }

    func testResponses() throws {
        let data = Data(#"{"content":[{"type":"thinking"},{"type":"text","text":"one"},{"type":"text","text":"two"}]}"#.utf8)
        XCTAssertEqual(try Assistant.claude.response(data, status: 200), "one\ntwo")
        let chat = Data(#"{"choices":[{"message":{"content":"ok"}}]}"#.utf8)
        for client in [Assistant.grok, .codex] {
            XCTAssertEqual(try client.response(chat, status: 200), "ok")
            XCTAssertThrowsError(try client.response(chat, status: 401))
            XCTAssertThrowsError(try client.response(Data("{}".utf8), status: 200))
        }
    }

    func testLocalClients() async throws {
        let fm = FileManager.default
        let home = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: home) }
        for client in Assistant.allCases {
            XCTAssertNil(client.executable(home: home, systemPaths: [], path: "."))
            let folder = home.appendingPathComponent(client == .grok ? ".grok/bin" : ".local/bin")
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent(client.command)
            let script = """
            #!/bin/sh
            echo diagnostic >&2
            if [ "$1" = "--prompt-file" ]; then cat "$2"; else cat; fi
            """
            try script.write(to: file, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
            let found = try XCTUnwrap(client.executable(home: home, systemPaths: [], path: ""))
            let text = try await client.local(prompt, executable: found)
            XCTAssertEqual(text, prompt)
        }
    }

    func testTimeout() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try "#!/bin/sh\nexec /bin/sleep 10".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        do {
            _ = try await Assistant.claude.local(prompt, executable: file, timeout: 0.05)
            XCTFail("Timeout expected")
        } catch is AskError {}
    }

    func testOpeningAskOverLoopback() throws {
        let body = #"{"tab":"ask"}"#
        let partial = "POST /v1/open HTTP/1.1\r\nContent-Length: \(body.utf8.count)\r\n\r\n"
        XCTAssertNil(HTTPRequest(Data(partial.utf8)))
        let request = try XCTUnwrap(HTTPRequest(Data((partial + body).utf8)))
        XCTAssertEqual(request.path, "/v1/open")
        XCTAssertEqual(request.body, Data(body.utf8))
        XCTAssertNil(HTTPRequest(Data("POST /v1/open HTTP/1.1\r\nContent-Length: -1\r\n\r\n".utf8)))
    }

    func testCancellationCleansUp() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try "#!/bin/sh\nexec /bin/sleep 10".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        let job = Task { try await Assistant.grok.local("draft", executable: file) }
        try await Task.sleep(for: .milliseconds(250))
        job.cancel()
        do {
            _ = try await job.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {}
    }

    @MainActor
    func testClipboardMarkers() {
        XCTAssertTrue(ClipboardStore.permitsImport([.string]))
        for marker in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword"] {
            XCTAssertFalse(ClipboardStore.permitsImport([.string, .init(marker)]))
        }
    }

    func testClientSignInErrorIsSanitized() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try "#!/bin/sh\necho 'Not signed in. private-value' >&2\nexit 1".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        do {
            _ = try await Assistant.grok.local(prompt, executable: file)
            XCTFail("Expected sign-in error")
        } catch let error as AskError {
            XCTAssertTrue(error.localizedDescription.contains("grok login"))
            XCTAssertFalse(error.localizedDescription.contains("private-value"))
        }
    }
}
