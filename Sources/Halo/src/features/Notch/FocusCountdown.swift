import Foundation

/// Uses a deadline so sleep and delays on the UI thread don't cause drift.
struct FocusCountdown {
    private(set) var end: Date?
    private(set) var pausedSeconds: Int?
    var active: Bool { end != nil || pausedSeconds != nil }

    mutating func start(minutes: Int, at now: Date = Date()) {
        end = now.addingTimeInterval(Double(minutes) * 60)
        pausedSeconds = nil
    }

    func expired(at now: Date) -> Bool { end.map { $0 <= now } ?? false }

    func remaining(at now: Date) -> Int {
        pausedSeconds ?? max(0, Int(ceil(end?.timeIntervalSince(now) ?? 0)))
    }

    func label(at now: Date) -> String {
        let seconds = remaining(at: now)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    mutating func togglePause(at now: Date = Date()) {
        if let pausedSeconds {
            end = now.addingTimeInterval(Double(pausedSeconds))
            self.pausedSeconds = nil
        } else if end != nil && !expired(at: now) {
            pausedSeconds = remaining(at: now)
            end = nil
        }
    }
}
