import XCTest
@testable import Halo

final class TodayTests: XCTestCase {
    func testOnlySupportedMeetingLinks() {
        for (url, label) in [("https://meet.google.com/abc-defg-hij", "Meet"),
                             ("https://teams.microsoft.com/l/meetup-join/123", "Teams"),
                             ("https://work.zoom.us/j/123?pwd=hello", "Zoom"),
                             ("https://test.webex.com/meet/user", "Webex")] {
            let link = Appointment.joinURL(in: "Agenda https://example.org/info\nJoin: \(url)")
            XCTAssertEqual(link?.absoluteString, url)
            XCTAssertEqual(link.flatMap(Appointment.provider), label)
        }
        for url in ["https://zoom.us.example.org/j/123", "https://evilzoom.us/j/1",
                    "https://foo@teams.microsoft.com/join", "http://meet.google.com/x", "file:///tmp/document"] {
            XCTAssertNil(URL(string: url).flatMap(Appointment.provider))
        }
    }

    func testShelfExportLeavesOriginalIntact() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Brand/Ribbon.png")
        let original = try Data(contentsOf: url)
        XCTAssertEqual(ShelfConversion.targets(for: url), [.jpg, .pdf])
        XCTAssertEqual(Array(try ShelfConversion.jpg.convert(url).prefix(2)), [255, 216])
        XCTAssertTrue(try ShelfConversion.pdf.convert(url).starts(with: Data("%PDF".utf8)))
        XCTAssertEqual(try Data(contentsOf: url), original)
    }

    func testTimedTextAcceptsMultipleTimestamps() {
        let captions = TimedLine.parse("[ar:fixture]\n[01:02.10][00:09] sample\n[00:61] bad")
        XCTAssertEqual(captions.map(\.seconds), [9, 62.1])
        XCTAssertEqual(captions.map(\.text), ["sample", "sample"])
    }

    func testOnlyKnownAgentStates() {
        XCTAssertNil(AgentActivity(["id": "one", "agent": "Claude Code", "status": "approve"]))
        let update = AgentActivity(["id": "two", "agent": "Codex", "status": "waiting", "progress": 300])
        XCTAssertEqual(update?.status, .waiting)
        XCTAssertNil(update?.progress)
    }

    func testFourFocusRoundsAndBreaks() throws {
        var timer = FocusCountdown()
        let now = Date(timeIntervalSince1970: 1000)
        timer.startPomodoro(at: now)
        for i in 1...4 {
            XCTAssertEqual(timer.round, i)
            XCTAssertFalse(timer.onBreak)
            let end = try XCTUnwrap(timer.end)
            _ = timer.advance(at: end)
            if i < 4 {
                XCTAssertTrue(timer.onBreak)
                XCTAssertEqual(timer.remaining(at: end), 300)
                _ = timer.advance(at: end.addingTimeInterval(300))
            }
        }
        XCTAssertFalse(timer.active)
        timer.startPomodoro()
        timer.start(minutes: 15)
        XCTAssertEqual(timer.round, 0)
    }
}
