import Foundation

/// A short, in-memory status supplied by a local hook. It cannot run commands.
struct AgentActivity: Identifiable {
    enum Status: String { case working, waiting, done, failed }
    let id: String
    let agent: String
    let status: Status
    let progress: Int?
    let updated = Date()

    init?(_ json: [String: Any]) {
        guard let id = json["id"] as? String, (1...100).contains(id.count),
              let agent = json["agent"] as? String, ["Claude Code", "Codex", "Cursor", "Other"].contains(agent),
              let status = Status(rawValue: json["status"] as? String ?? "") else { return nil }
        self.id = id
        self.agent = agent
        self.status = status
        self.progress = (json["progress"] as? Int).flatMap { (0...100).contains($0) ? $0 : nil }
    }
}
