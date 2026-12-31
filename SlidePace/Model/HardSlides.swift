import Foundation

/// One thing said about the slides that were hard. Written once, never changed and never deleted.
///
///     hard     id, lesson, slide, at    the slide was hard, in the lecture with this id
///     seen     of, at                   you have seen the slide of that mark again; with `on` false you have not after all
struct HardEvent: Codable, Identifiable, Hashable {
    var k: String
    var id: String
    var lesson: String? = nil
    var slide: Int? = nil
    var of: String? = nil
    var on: Bool? = nil
    /// "2026-12-31T08:00:00Z", as it was written down.
    var at: String

    init(k: String, id: String, lesson: String? = nil, slide: Int? = nil, of: String? = nil, on: Bool? = nil, at: String) {
        self.k = k; self.id = id; self.lesson = lesson; self.slide = slide; self.of = of; self.on = on; self.at = at
    }

    /// Something that makes no sense is kept as far as it can be read, and passed over by the rules: one bad line must never cost a whole backup.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys) -> T? { try? c.decodeIfPresent(T.self, forKey: key) }
        k = read(.k) ?? ""
        id = read(.id) ?? ""
        lesson = read(.lesson)
        slide = read(.slide)
        of = read(.of)
        on = read(.on)
        at = read(.at) ?? ""
    }
}

/// The slides you marked as hard, to be seen once more before the exam.
/// Nothing here keeps anything or looks at a clock. The events go in; what to show, and the one event to add, come out.
/// The same events in any order, also twice, give the same here and on the laptop (windows/src/model/hard.js).
enum HardSlides {
    private static let most = 9999

    /// What may be kept: it is told apart by its id and stands in time.
    static func fits(_ e: HardEvent) -> Bool {
        guard !e.id.isEmpty, moment(e.at) != nil else { return false }
        return e.k == "hard" ? !(e.lesson ?? "").isEmpty && e.slide != nil : e.k == "seen" && !(e.of ?? "").isEmpty
    }
    static func fresh(_ events: [HardEvent], after existing: [HardEvent] = []) -> [HardEvent] {
        var have = Set(existing.map(\.id))
        return events.filter { fits($0) && have.insert($0.id).inserted }
    }

    // MARK: What was said

    private struct Word {
        var at: Int
        var on: Bool
    }

    /// The last word about each thing.
    private static func words(_ events: [HardEvent], _ kind: String) -> [String: Word] {
        var out: [String: Word] = [:]
        for e in events where e.k == kind {
            guard let of = e.of, !of.isEmpty, let at = moment(e.at) else { continue }
            let on = e.on ?? true
            if let old = out[of], at < old.at || (at == old.at && !on) { continue }
            out[of] = Word(at: at, on: on)
        }
        return out
    }

    private static let whole: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f }()
    private static let fine: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
    /// Milliseconds, as the laptop counts them.
    private static func moment(_ s: String) -> Int? { (whole.date(from: s) ?? fine.date(from: s)).map(count) }
    private static func count(_ d: Date) -> Int { Int((d.timeIntervalSince1970 * 1000).rounded()) }

    /// A slide that was ever marked, once.
    struct Slide: Identifiable, Hashable {
        /// Its newest mark.
        var id: String
        /// The lecture's id.
        var lesson: String
        var slide: Int
        /// When it was marked, and the last word about it, in milliseconds.
        var at: Int
        var seen = false
        var said: Int
    }

    /// Every slide that was ever marked. It is seen when you said so after its newest mark: marked again later, it is hard again.
    static func slides(_ events: [HardEvent]) -> [Slide] {
        var marks: [String: Slide] = [:]
        for e in events where e.k == "hard" && !e.id.isEmpty {
            guard let lesson = e.lesson, !lesson.isEmpty, let n = e.slide, n >= 1, n <= most, let at = moment(e.at) else { continue }
            // of two marks with one id the earlier one counts, whichever came in first
            if let old = marks[e.id], (old.at, old.lesson, old.slide) <= (at, lesson, n) { continue }
            marks[e.id] = Slide(id: e.id, lesson: lesson, slide: n, at: at, said: at)
        }
        let seen = words(events, "seen")
        return Dictionary(grouping: marks.values) { "\($0.slide) \($0.lesson)" }.values.map { l -> Slide in
            var out = l.max { ($0.at, $0.id) < ($1.at, $1.id) }!
            var last: Word?
            for m in l {
                guard let w = seen[m.id] else { continue }
                // a word about a mark came after it, also when the clock of the other device was behind
                let at = max(w.at, m.at)
                out.said = max(out.said, at)
                guard at >= out.at else { continue }
                if let old = last, at < old.at || (at == old.at && !w.on) { continue }
                last = Word(at: at, on: w.on)
            }
            out.seen = last?.on ?? false
            return out
        }
    }

    // MARK: The list before the exam

    struct Lecture: Identifiable, Hashable {
        var lesson: PlannedLesson
        var slides: [Slide]
        /// Slides that wait to be seen again.
        var open: Int { slides.filter { !$0.seen }.count }
        var id: UUID { lesson.id }
    }
    struct Block: Identifiable, Hashable {
        /// nil: a committee that is not here yet.
        var committee: Committee?
        /// Days to its exam, below zero when it is over.
        var days: Int?
        var lectures: [Lecture]
        var open: Int { lectures.reduce(0) { $0 + $1.open } }
        var id: String { committee?.id.uuidString ?? "" }
    }

    /// Committee by committee, the one with the nearest exam first, then those without a date, then those whose exam is over.
    /// A lecture that was taken off the plan is not in the list, and is there again if it comes back.
    static func list(_ events: [HardEvent], lessons: [PlannedLesson], committees: [Committee], now: Date, calendar cal: Calendar = AppCalendar.current) -> [Block] {
        let by = Dictionary(grouping: slides(events), by: \.lesson)
        var blocks: [String: Block] = [:]
        for p in lessons where p.counts {
            guard let mine = by[p.id.uuidString] else { continue }
            let c = committees.first { $0.id == p.committeeID }
            let days = c?.examDate.flatMap { cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: $0)).day }
            blocks[c?.id.uuidString ?? "", default: Block(committee: c, days: days, lectures: [])].lectures.append(Lecture(lesson: p, slides: mine.sorted { $0.slide < $1.slide }))
        }
        func place(_ b: Block) -> (Int, Int, Date, String) {
            (b.days.map { $0 >= 0 ? 0 : 2 } ?? 1, abs(b.days ?? 0), b.committee?.createdAt ?? .distantFuture, b.id)
        }
        // in the order of the timetable, then as they were added
        func taught(_ x: Lecture) -> (String, String, Date, String) { (x.lesson.day ?? "", x.lesson.start ?? "", x.lesson.createdAt, x.lesson.id.uuidString) }
        return blocks.values.sorted { place($0) < place($1) }.map { b in
            var b = b
            b.lectures.sort { taught($0) < taught($1) }
            return b
        }
    }

    // MARK: While you study

    /// The slide of the lecture you are at. `before`: done of it in earlier sessions, `done`: in this one, `pages`: how many it has, if that is known.
    /// Gone through once, it begins again.
    static func slideNow(before: Int = 0, done: Int = 0, pages: Int? = nil) -> Int {
        guard let pages, pages > 0 else { return max(1, min(most, before + done + 1)) }
        return max(1, min(pages, before % pages + done + 1))
    }
    /// How many slides the slide timer has counted for the file that is on now. Its marks and the legs of the session both stand in seconds of study.
    static func flipped(_ marks: [Double], legs: [StudyLeg]) -> Int {
        guard let on = legs.last else { return 0 }
        return marks.filter { m in
            guard let l = legs.last(where: { $0.from < m }) else { return false }
            return l.subject == on.subject && Store.same(l.file, on.file)
        }.count
    }

    // MARK: What you do becomes an event

    /// Later than all that was said about it before, also on a device whose clock is a little behind.
    private static func after(_ said: Int, _ now: Date) -> String {
        whole.string(from: Date(timeIntervalSince1970: Double(max(count(now), said + 1000) / 1000)))
    }
    /// The button while you study: the slide is hard, or, once it is on the list, it is not after all. `slides`: what `slides(_:)` gave.
    static func press(_ slides: [Slide], lesson: UUID, slide: Int, now: Date = Date(), id: String = UUID().uuidString) -> HardEvent {
        let s = slides.first { $0.lesson == lesson.uuidString && $0.slide == slide }
        if let s, !s.seen { return tick(s, now: now, id: id) }
        return HardEvent(k: "hard", id: id, lesson: lesson.uuidString, slide: slide, at: after(s?.said ?? 0, now))
    }
    /// A tick in the list, and the second one that takes it back.
    static func tick(_ s: Slide, now: Date = Date(), id: String = UUID().uuidString) -> HardEvent {
        HardEvent(k: "seen", id: id, of: s.id, on: s.seen ? false : nil, at: after(s.said, now))
    }
}

extension Store {
    /// Like the kingdom and the goals, these are records: only ever added, and they travel in both backups.
    @discardableResult
    func adopt(hard events: [HardEvent]) -> Int {
        let fresh = HardSlides.fresh(events, after: hardEvents)
        guard !fresh.isEmpty else { return 0 }
        hardEvents.append(contentsOf: fresh)
        appendLines(fresh.map { LedgerLine(hard: $0) })
        return fresh.count
    }

    func addHardEvents(_ events: [HardEvent]) {
        if adopt(hard: events) > 0 { save() }
    }
}
