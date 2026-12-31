import Foundation

/// One of the files (lectures, PDFs) of a session: how many slides it has, and how far you got in this session.
/// Everything but the name can be left out.
struct StudyPart: Codable, Hashable, Identifiable {
    var name: String
    /// Slides in it, if you said so.
    var pages: Int? = nil
    /// Slides done in this session (nil: you didn't say).
    var done: Int? = nil
    /// You finished it.
    var finished = false
    /// Its subject, when it is not the one the session began with.
    var subject: UUID? = nil
    var subjectName: String? = nil
    /// The study time that went into it, measured by the clock (nil: it was not measured, only estimated from the slides).
    var seconds: Double? = nil
    /// Gone through once more after it was finished. Never kept on a saved record.
    var again = false
    var id: String { (subject?.uuidString ?? "") + name.lowercased() + (again ? "|again" : "") }

    private enum CodingKeys: String, CodingKey {
        case name, pages, done, finished, subject, subjectName, seconds, again
    }

    init(name: String, pages: Int? = nil, done: Int? = nil, finished: Bool = false, subject: UUID? = nil, subjectName: String? = nil, seconds: Double? = nil, again: Bool = false) {
        self.name = name; self.pages = pages; self.done = done; self.finished = finished
        self.subject = subject; self.subjectName = subjectName; self.seconds = seconds; self.again = again
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        pages = try c.decodeIfPresent(Int.self, forKey: .pages)
        done = try c.decodeIfPresent(Int.self, forKey: .done)
        finished = try c.decodeIfPresent(Bool.self, forKey: .finished) ?? false
        subject = try c.decodeIfPresent(UUID.self, forKey: .subject)
        subjectName = try c.decodeIfPresent(String.self, forKey: .subjectName)
        seconds = try c.decodeIfPresent(Double.self, forKey: .seconds)
        again = try c.decodeIfPresent(Bool.self, forKey: .again) ?? false
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(pages, forKey: .pages)
        try c.encodeIfPresent(done, forKey: .done)
        try c.encode(finished, forKey: .finished)
        try c.encodeIfPresent(subject, forKey: .subject)
        try c.encodeIfPresent(subjectName, forKey: .subjectName)
        try c.encodeIfPresent(seconds, forKey: .seconds)
        if again { try c.encode(true, forKey: .again) }
    }

    /// The files' names as one line.
    static func title(_ parts: [StudyPart]) -> String { parts.map(\.name).filter { !$0.isEmpty }.joined(separator: " + ") }
    /// All their slides together (nil when none was given).
    static func pages(_ parts: [StudyPart]) -> Int? { sum(parts.compactMap(\.pages)) }
    static func done(_ parts: [StudyPart]) -> Int? { sum(parts.compactMap(\.done)) }
    private static func sum(_ l: [Int]) -> Int? { l.isEmpty ? nil : l.reduce(0, +) }
}

/// What one file took of a session.
struct StudyShare: Equatable {
    var name: String
    var seconds: Double
    /// Slides done, for the pace (nil: not known).
    var pages: Int?
}

extension StudySession {
    /// The method that says "this was revision". It is written on the record by itself.
    static let again = StudyMethod.revision.rawValue

    var isAgain: Bool {
        guard let method else { return false }
        return method.split(separator: ",").contains { $0.trimmingCharacters(in: .whitespaces) == Self.again }
    }

    mutating func markAgain() {
        guard !isAgain else { return }
        if let m = method?.trimmed, !m.isEmpty { method = m + "," + Self.again } else { method = Self.again }
    }

    /// The files this session was about.
    var fileNames: [String] { parts.map { $0.map(\.name).filter { !$0.isEmpty } } ?? (fileName.isEmpty ? [] : [fileName]) }

    /// A session about several files, file by file. Where the clock measured it, that is what counts. Otherwise the time goes where the slides went;
    /// where you didn't say, it is shared evenly.
    var shares: [StudyShare] {
        if let parts, !parts.isEmpty, parts.allSatisfy({ $0.seconds != nil }) {
            let all = parts.reduce(0) { $0 + ($1.seconds ?? 0) }, k = all > 0 ? activeSeconds / all : 0
            return parts.map { StudyShare(name: $0.name, seconds: ($0.seconds ?? 0) * k, pages: $0.done.flatMap { $0 > 0 ? $0 : nil }) }
        }
        guard let parts, !parts.isEmpty else { return [StudyShare(name: fileName, seconds: activeSeconds, pages: pagesForPace)] }
        if parts.count == 1 { return [StudyShare(name: parts[0].name, seconds: activeSeconds, pages: parts[0].done ?? pagesForPace)] }
        let known = parts.compactMap(\.done).filter { $0 > 0 }.map(Double.init)
        let usual = known.isEmpty ? 1 : known.reduce(0, +) / Double(known.count)
        let weights = parts.map { $0.done.map(Double.init) ?? usual }
        let all = weights.reduce(0, +)
        return zip(parts, weights).map { p, w in
            StudyShare(name: p.name, seconds: activeSeconds * (all > 0 ? w / all : 1 / Double(parts.count)), pages: p.done.flatMap { $0 > 0 ? $0 : nil })
        }
    }

    /// Writes down what you said about the files.
    mutating func fill(with files: [StudyPart]) {
        // only what belongs to this subject, and without saying so each time
        var files = files.filter { ($0.subject ?? subjectID) == subjectID }.map { p in var p = p; p.subject = nil; p.subjectName = nil; return p }
        guard !files.isEmpty else { return }
        if files.allSatisfy(\.again) { markAgain() }
        for i in files.indices { files[i].again = false }
        if files.count > 1 {
            parts = files
            fileName = StudyPart.title(files)
            pagesPlanned = StudyPart.pages(files)
            pagesDone = StudyPart.done(files)
        } else {
            fileName = files[0].name
            pagesPlanned = files[0].pages ?? pagesPlanned
            pagesDone = files[0].done ?? pagesDone
        }
    }

    func share(of name: String) -> StudyShare? {
        guard parts != nil else { return fileName.caseInsensitiveCompare(name) == .orderedSame ? StudyShare(name: fileName, seconds: activeSeconds, pages: pagesForPace) : nil }
        return shares.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// What he said about a record after it was written down stands beside it. Here each record has its words in it, and the words are no records of their own.
    static func withWords(_ sessions: [StudySession]) -> [StudySession] {
        var words: [UUID: [StudySession]] = [:]
        for s in sessions { if let id = s.about { words[id, default: []].append(s) } }
        guard !words.isEmpty else { return sessions }
        return sessions.filter { $0.about == nil }.map { s -> StudySession in
            guard let said = words[s.id] else { return s }
            var out = s
            let slides = said.compactMap(\.pagesDone)
            if !slides.isEmpty { out.pagesDone = max(0, (s.pagesDone ?? 0) + slides.reduce(0, +)) }
            out.parts = s.parts?.map { p -> StudyPart in
                let more = said.flatMap { $0.parts ?? [] }.filter { Store.same($0.name, p.name) }.reduce(0) { $0 + ($1.done ?? 0) }
                guard more != 0 else { return p }
                var q = p
                q.done = max(0, (p.done ?? 0) + more)
                return q
            }
            return out
        }
    }
}

// MARK: How you study

/// A way of studying: one of the app's, or one you added.
struct StudyWay: Codable, Hashable, Identifiable {
    /// "reading", or your own words.
    var name: String
    var symbol: String
    var id: String { name.lowercased() }

    init(name: String, symbol: String) { self.name = name; self.symbol = symbol }
    init(_ m: StudyMethod) { name = m.rawValue; symbol = m.symbol }

    private var builtIn: StudyMethod? { StudyMethod(rawValue: name) }
    var isOwn: Bool { builtIn == nil }
    var title: String { builtIn.map { Lang.t($0.title) } ?? name }

    static let symbols = ["pencil.and.scribble", "brain.head.profile", "person.2", "headphones", "mic", "graduationcap", "stethoscope", "cross.case", "testtube.2", "doc.text.magnifyingglass",
                          "square.stack.3d.up", "list.bullet.clipboard", "lightbulb", "text.book.closed", "highlighter", "laptopcomputer", "globe", "star"]

    @MainActor static var all: [StudyWay] { StudyMethod.allCases.map(StudyWay.init) + AppSettings.shared.ownWays }

    /// How several ways are kept in one line of text ("reading,questions,Group work"), which old versions can still read.
    static func text(_ l: [StudyWay]) -> String? { l.isEmpty ? nil : l.map(\.name).joined(separator: ",") }
    @MainActor static func read(_ text: String?) -> [StudyWay] {
        (text ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            .map { n in all.first { $0.name == n } ?? StudyWay(name: n, symbol: "tag") }
    }
    /// A name of your own, fit to be kept: no commas, not too long.
    static func clean(_ s: String) -> String { String(s.replacingOccurrences(of: ",", with: " ").trimmed.prefix(32)) }
}
