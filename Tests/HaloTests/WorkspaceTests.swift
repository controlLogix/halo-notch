import XCTest
import AppKit
@testable import Halo

final class WorkspaceTests: XCTestCase {
    func testCountdownPauseAndResume() {
        var clock = FocusCountdown()
        let start = Date(timeIntervalSince1970: 100)
        clock.start(minutes: 25, at: start)
        XCTAssertEqual(clock.label(at: start), "25:00")
        clock.togglePause(at: start.addingTimeInterval(65))
        XCTAssertEqual(clock.label(at: start.addingTimeInterval(4000)), "23:55")
        XCTAssertFalse(clock.expired(at: start.addingTimeInterval(4000)))
        clock.togglePause(at: start.addingTimeInterval(4000))
        XCTAssertTrue(clock.expired(at: start.addingTimeInterval(5435)))
        XCTAssertEqual(clock.label(at: start.addingTimeInterval(6000)), "00:00")
    }

    func testCountdownDoesNotPauseAfterExpiry() {
        var clock = FocusCountdown()
        let start = Date()
        clock.start(minutes: 5, at: start)
        clock.togglePause(at: start.addingTimeInterval(301))
        XCTAssertTrue(clock.expired(at: start.addingTimeInterval(301)))
        clock.start(minutes: 15, at: start)
        XCTAssertEqual(clock.remaining(at: start.addingTimeInterval(1.2)), 899)
    }

    func testDraftSwapsInstructionWithoutStacking() {
        let content = "A line\n{{clipboard}} 🌎"
        let draft = AskDraft.explain.apply(to: content)
        XCTAssertTrue(draft.hasSuffix(content))
        XCTAssertEqual(AskDraft.summarize.apply(to: draft), AskDraft.summarize.apply(to: content))
        XCTAssertEqual(AskDraft.explain.apply(to: draft), draft)
    }

    @MainActor func testOnDeviceTextRecognition() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: url) }
        let image = NSImage(size: NSSize(width: 800, height: 180))
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(origin: .zero, size: image.size).fill()
        ("Halo Clipboard" as NSString).draw(at: NSPoint(x: 48, y: 45),
            withAttributes: [.font: NSFont.systemFont(ofSize: 76), .foregroundColor: NSColor.black])
        image.unlockFocus()
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: XCTUnwrap(image.tiffRepresentation)))
        try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: url)
        let text = try await TextRecognition.recognize(url)
        XCTAssertTrue(text.localizedCaseInsensitiveContains("Clipboard"))
        let jpeg = try XCTUnwrap(bitmap.representation(using: .jpeg, properties: [:]))
        let (question, imageData) = try await ScreenContext.image("Test", jpeg).prepare("Explain", textOnly: true)
        XCTAssertTrue(question.localizedCaseInsensitiveContains("Clipboard"))
        XCTAssertNil(imageData)
    }
}

final class QuickActionTests: XCTestCase {
    func testSavedOrderAndCommands() throws {
        var actions = QuickAction.defaults
        XCTAssertEqual(actions.first?.kind, .camera)
        actions.swapAt(0, 1)
        var menu = QuickAction(.menu, title: "New Window", target: "com.apple.finder")
        XCTAssertFalse(menu.valid)
        menu.menuPath = ["File", "New Finder Window"]
        actions.append(menu)
        XCTAssertTrue(actions.allSatisfy(\.valid))
        let data = try JSONEncoder().encode(actions)
        XCTAssertEqual(try JSONDecoder().decode([QuickAction].self, from: data), actions)
    }

    func testShortcutNameRoundTrip() throws {
        let name = "Today & tomorrow #1 🗓"
        let item = QuickAction(.shortcut, target: name)
        let url = try XCTUnwrap(item.destination)
        XCTAssertEqual(url.host, "run-shortcut")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                       [URLQueryItem(name: "name", value: name)])
    }

    func testInvalidTargets() {
        for target in ["javascript:alert()", "file:///tmp/foo", "relative", "https://name:password@example.com"] {
            XCTAssertFalse(QuickAction(.link, target: target).valid)
        }
        XCTAssertTrue(QuickAction(.link, target: "https://example.com").valid)
        XCTAssertFalse(QuickAction(.shortcut, target: "  ").valid)
        XCTAssertFalse(QuickAction(.open, target: "relative").valid)
        XCTAssertFalse(QuickAction(.camera, title: " ").valid)
    }
}
