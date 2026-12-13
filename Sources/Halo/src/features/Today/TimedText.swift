import Foundation

/// Optional local LRC captions. The player provides timing only.
struct TimedLine: Equatable {
    let seconds: Double
    let text: String

    static func parse(_ source: String) -> [TimedLine] {
        var result: [TimedLine] = []
        for raw in source.split(whereSeparator: \.isNewline) {
            var line = raw[...]
            var times: [Double] = []
            while line.first == "[", let stop = line.firstIndex(of: "]") {
                let parts = line[line.index(after: line.startIndex)..<stop].split(separator: ":")
                guard parts.count == 2, let m = Int(parts[0]), (0...999).contains(m),
                      let s = Double(parts[1]), (0..<60).contains(s) else { break }
                times.append(Double(m * 60) + s)
                line = line[line.index(after: stop)...]
            }
            let value = String(line.trimmingCharacters(in: .whitespaces).prefix(500))
            result.append(contentsOf: times.map { TimedLine(seconds: $0, text: value) })
        }
        return result.sorted { $0.seconds < $1.seconds }
    }
}
