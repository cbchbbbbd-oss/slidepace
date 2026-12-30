import Foundation

/// What came to your mind while you studied and could wait. Each stands as a line with its time in the note of its session; here they are a short list to tick off.
/// The records are only read: what is done is a list of its own among the settings.
struct Thought: Identifiable, Equatable {
    var id: String
    var text: String
    var at: Date
    var line: Int
    var subject: UUID

    static let days = 14.0
    static let most = 12

    static func done(_ text: String) -> Set<String> {
        Set(text.split(separator: ",").map(String.init).filter { $0.range(of: #"^[0-9a-f]{8}\.\d+$"#, options: .regularExpression) != nil })
    }

    /// Of the last two weeks, the newest first.
    static func all(_ sittings: [StudySession], now: Date) -> [Thought] {
        var out: [Thought] = []
        for s in sittings where s.endedAt > now.addingTimeInterval(-days * 86400) && !s.note.isEmpty {
            for (i, l) in s.note.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n").enumerated() {
                guard l.range(of: #"^[0-9][0-9]:[0-9][0-9] .*\S"#, options: .regularExpression) != nil else { continue }
                out.append(Thought(id: "\(s.id.uuidString.prefix(8).lowercased()).\(i)", text: String(l.dropFirst(6)).trimmed, at: s.endedAt, line: i, subject: s.subjectID))
            }
        }
        return out.sorted { $0.at != $1.at ? $0.at > $1.at : $0.line < $1.line }
    }

    static func waiting(_ all: [Thought], done text: String) -> [Thought] {
        let d = done(text)
        return Array(all.filter { !d.contains($0.id) }.prefix(most))
    }

    /// The list after a press. What has left the two weeks is forgotten.
    static func ticked(_ all: [Thought], done text: String, _ id: String, on: Bool) -> String {
        var d = done(text)
        if on { d.insert(id) } else { d.remove(id) }
        return all.map(\.id).filter(d.contains).sorted().joined(separator: ",")
    }
}
