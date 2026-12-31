import Foundation
import CryptoKit

/// Several sessions on one clock: 2 hours of pathology and 1 of pharmacology in a countdown of 3. Each subject keeps its own record;
/// for Forest and for the awards they are one.
struct Sitting: Codable, Hashable {
    var id: UUID
    /// Study time of all of it, and the length that was chosen.
    var seconds: Double
    var target: Int
}

/// What was being studied from a certain moment on, until the next leg begins.
struct StudyLeg: Codable, Hashable {
    var subject: UUID
    var subjectName: String
    /// Empty: no file.
    var file: String
    /// Study time on the clock when it began.
    var from: Double
    var startedAt: Date
    /// It was gone through once more (nil: for the first time).
    var again: Bool? = nil
    var isAgain: Bool { again == true }
}

/// A thought you parked while the clock went on.
struct Jot: Codable, Hashable, Identifiable {
    var text: String
    var at: Date
    var id: String { "\(at.timeIntervalSince1970) \(text)" }
    /// As it stands in the session's note.
    var line: String { "\(Fmt.time(at)) \(text)" }
}

/// A stop: when, how long, and what it was for (if you said).
struct StudyPause: Codable, Hashable, Identifiable {
    var start: Date
    var seconds: Double
    /// Study time before it, in this session.
    var after: Double
    var reason: String? = nil
    var id: Date { start }
    var end: Date { start.addingTimeInterval(seconds) }

    /// Shorter stops are a slip of the finger.
    static let shortest = 10.0
}

extension UUID {
    /// The same words always give the same name: whoever writes the same thing down, here or on another device, writes it once.
    init(naming words: String) {
        var b = Array(SHA256.hash(data: Data(words.utf8)).prefix(16))
        b[6] = b[6] & 0x0F | 0x80
        b[8] = b[8] & 0x3F | 0x80
        self.init(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
}

extension StudySession {
    /// The name of the record of a countdown that began at this moment. The safety copy keeps whole seconds, so nothing finer counts.
    static func bellID(startedAt: Date) -> UUID { UUID(naming: "bell \(Int(startedAt.timeIntervalSince1970.rounded(.down)))") }

    /// Cuts a finished sitting into one record for each subject, in the order they were studied. One subject: one record.
    /// `parts` are the files with what was said about them, `legs` when each was studied.
    func split(legs: [StudyLeg], parts said: [StudyPart]) -> [StudySession] {
        guard legs.count > 1 else {
            var s = self
            if let only = legs.first, said.isEmpty, !only.file.isEmpty { s.fileName = only.file }
            s.fill(with: said)
            return [s]
        }
        // runs of the same subject
        struct Run { var subject: UUID; var again: Bool; var name: String; var from: Double; var to: Double; var start: Date; var end: Date; var files: [(name: String, seconds: Double)] }
        var runs: [Run] = []
        for (i, l) in legs.enumerated() {
            let last = i == legs.count - 1, to = last ? activeSeconds : max(l.from, legs[i + 1].from), end = last ? endedAt : legs[i + 1].startedAt
            let seconds = max(0, to - l.from)
            if let r = runs.last, r.subject == l.subject, r.again == l.isAgain {
                runs[runs.count - 1].to = to
                runs[runs.count - 1].end = end
                if let f = r.files.firstIndex(where: { $0.name.caseInsensitiveCompare(l.file) == .orderedSame }) { runs[runs.count - 1].files[f].seconds += seconds } else { runs[runs.count - 1].files.append((l.file, seconds)) }
            } else {
                runs.append(Run(subject: l.subject, again: l.isAgain, name: l.subjectName, from: l.from, to: to, start: l.startedAt, end: end, files: [(l.file, seconds)]))
            }
        }
        // a wrong tap that was put right at once is no study
        let real = runs.filter { $0.to - $0.from >= 5 }
        if !real.isEmpty {
            // what stood on both sides of it belongs together again
            runs = real.reduce(into: []) { l, r in
                guard let last = l.last, last.subject == r.subject, last.again == r.again else { l.append(r); return }
                l[l.count - 1].to = r.to
                l[l.count - 1].end = r.end
                for f in r.files { if let i = l[l.count - 1].files.firstIndex(where: { $0.name.caseInsensitiveCompare(f.name) == .orderedSame }) { l[l.count - 1].files[i].seconds += f.seconds } else { l[l.count - 1].files.append(f) } }
            }
        }
        let whole = runs.count > 1 ? Sitting(id: id, seconds: activeSeconds, target: targetSeconds) : nil
        return runs.enumerated().map { i, r in
            var s = self
            if i > 0 { s.id = UUID(naming: "\(id.uuidString) \(i)") }
            s.subjectID = r.subject
            s.subjectName = r.name
            s.startedAt = r.start
            s.endedAt = r.end
            s.activeSeconds = r.to - r.from
            s.sitting = whole
            if r.again { s.markAgain() }
            // the whole sitting reached its bell, so each stretch of it is complete
            if whole != nil {
                s.targetSeconds = finishedCountdown ? Int(s.activeSeconds) : mode == .countdown ? max(targetSeconds, Int(s.activeSeconds) + 2) : targetSeconds
                s.expectedSeconds = nil
                var mark = 0.0
                s.laps = laps.filter { lap in mark += lap; return mark > r.from && mark <= r.to + 0.5 }
            }
            s.note = i == runs.count - 1 ? note : ""
            s.pauses = pauses.map { l in l.filter { $0.after >= r.from && ($0.after < r.to || i == runs.count - 1) }.map { StudyPause(start: $0.start, seconds: $0.seconds, after: $0.after - r.from, reason: $0.reason) } }
            let files = r.files.filter { $0.seconds >= 1 || r.files.count == 1 }.map { f -> StudyPart in
                let p = said.first { ($0.subject ?? subjectID) == r.subject && $0.again == r.again && $0.name.caseInsensitiveCompare(f.name) == .orderedSame }
                // studied again later in the sitting: what you got done is written where you left it
                let later = runs[(i + 1)...].contains { n in n.subject == r.subject && n.again == r.again && n.files.contains { $0.name.caseInsensitiveCompare(f.name) == .orderedSame } }
                return StudyPart(name: f.name, pages: p?.pages, done: later ? nil : p?.done, finished: later ? false : p?.finished ?? false, seconds: f.seconds)
            }
            if files.count == 1 {
                s.parts = nil
                s.fileName = files[0].name
                s.pagesPlanned = files[0].pages
                s.pagesDone = files[0].done
            } else {
                s.parts = files
                s.fileName = StudyPart.title(files)
                s.pagesPlanned = StudyPart.pages(files)
                s.pagesDone = StudyPart.done(files)
            }
            return s
        }
    }

    /// The countdown it belonged to was finished: its length (the whole sitting's, if there was one).
    var finishedLength: Int? { finishedCountdown ? sitting?.target ?? targetSeconds : nil }
    /// Study time of the whole sitting.
    var sittingSeconds: Double { sitting?.seconds ?? activeSeconds }
    var pausedSeconds: Double { (pauses ?? []).reduce(0) { $0 + $1.seconds } }
}

// MARK: Why you stop

/// What a stop was for: one of the app's reasons, or one of your own.
struct PauseReason: Codable, Hashable, Identifiable {
    var name: String
    var symbol: String
    /// Time that slipped away, not time you needed.
    var lost = false
    var id: String { name.lowercased() }

    var isOwn: Bool { !Self.builtIn.contains { $0.name == name } }
    var title: String { isOwn ? name : Lang.t(Self.titles[name] ?? name) }

    static let builtIn: [PauseReason] = [
        PauseReason(name: "messages", symbol: "message", lost: true), PauseReason(name: "scrolling", symbol: "iphone", lost: true), PauseReason(name: "talk", symbol: "person.2", lost: true),
        PauseReason(name: "food", symbol: "fork.knife"), PauseReason(name: "coffee", symbol: "cup.and.saucer"), PauseReason(name: "prayer", symbol: "moon.stars"),
        PauseReason(name: "bathroom", symbol: "shower"), PauseReason(name: "rest", symbol: "figure.cooldown"), PauseReason(name: "search", symbol: "magnifyingglass"),
        PauseReason(name: "ai", symbol: "bubble.left.and.text.bubble.right"), PauseReason(name: "errand", symbol: "house"),
    ]
    private static let titles = ["messages": "Messages", "scrolling": "Scrolling", "talk": "Talking to someone", "food": "Eating", "coffee": "Coffee or tea", "prayer": "Prayer", "bathroom": "Bathroom",
                                 "rest": "Tired, a short rest", "search": "Looking something up", "ai": "Asking an AI", "errand": "Something at home"]
    static let symbols = ["phone", "tv", "gamecontroller", "music.note", "bed.double", "car", "cart", "dumbbell", "figure.walk", "pills", "book", "exclamationmark.triangle", "questionmark.circle", "sparkle"]

    @MainActor static var all: [PauseReason] { builtIn + AppSettings.shared.ownReasons }
    @MainActor static func read(_ name: String?) -> PauseReason? {
        guard let name, !name.isEmpty else { return nil }
        return all.first { $0.name == name } ?? PauseReason(name: name, symbol: "tag")
    }
}
