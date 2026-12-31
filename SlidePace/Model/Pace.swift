import Foundation

/// Learns how long a slide takes you, from every session where you said how many slides you did, and says how long the next ones will take.
///
/// It thinks in proportions (twice as slow counts as much as twice as fast), trusts what you did lately more than what you did long ago,
/// and starts from what it knows best: this file, then this lecturer, then this subject and way of studying, then all your subjects.
struct PaceModel {
    struct Seen: Equatable {
        var subject: UUID
        var file: String
        var ways: Set<String>
        var date: Date
        var pages: Double
        var seconds: Double
        /// Who gave that lecture (empty: not known).
        var who = ""
        /// Log of the seconds one slide took.
        var log: Double { Foundation.log(seconds / pages) }
    }

    /// How much there is to go by: hours in this subject with their slides written down.
    enum Level: Equatable {
        case rough, good, sharp
        static let hours = (good: 10.0, sharp: 20.0)
        init(_ seconds: Double) { self = seconds >= Self.hours.sharp * 3600 ? .sharp : seconds >= Self.hours.good * 3600 ? .good : .rough }
    }

    struct Forecast: Equatable {
        /// The time it expects, and the range it will most likely fall in.
        var seconds: Double
        var low: Double
        var high: Double
        var slides: Int
        /// Seconds a slide, over all the files together.
        var perSlide: Double { slides > 0 ? seconds / Double(slides) : 0 }
        /// What it knows about this subject.
        var learned: Double
        var seen: Int
        var level: Level { Level(learned) }
        /// Whole minutes, for the clock.
        var minutes: Int { max(1, Int((seconds / 60).rounded(.up))) }
    }

    let seen: [Seen]
    let now: Date
    /// Who gives each lecture, by its `key`, as the timetables say.
    let teachers: [String: String]

    init(seen: [Seen], now: Date = Date(), teachers: [String: String] = [:]) {
        // less than 4 seconds or more than an hour a slide is a slip of the finger, not a pace
        self.seen = seen.filter { $0.pages > 0 && $0.seconds > 0 && (4...3600).contains($0.seconds / $0.pages) }.map { s in
            var s = s
            s.who = teachers[Self.key(s.subject, s.file)] ?? ""
            return s
        }
        self.now = now
        self.teachers = teachers
    }

    init(sessions: [StudySession], now: Date = Date(), teachers: [String: String] = [:]) {
        self.init(seen: StudySession.withWords(sessions).flatMap { s -> [Seen] in
            guard s.source != .forest else { return [] }
            let ways = Set((s.method ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
            return s.shares.compactMap { p in p.pages.map { Seen(subject: s.subjectID, file: p.name.lowercased(), ways: ways, date: s.startedAt, pages: Double($0), seconds: p.seconds) } }
        }, now: now, teachers: teachers)
    }

    /// A lecture in the timetables: its subject, and its name in small letters.
    static func key(_ subject: UUID, _ file: String) -> String { subject.uuidString + file.lowercased() }

    /// Slides count, up to a point. What you did long ago counts less than last week, but it is never forgotten: a quarter of it still speaks.
    private func weight(_ s: Seen) -> Double { min(60, s.pages) * (0.25 + 0.75 * pow(0.5, max(0, now.timeIntervalSince(s.date)) / (45 * 86400))) }

    /// The mean of what was seen, pulled towards `prior` as if that had been seen `strength` slides long.
    private func mean(_ l: [(x: Double, w: Double)], prior: Double, strength: Double) -> Double {
        (l.reduce(prior * strength) { $0 + $1.x * $1.w }) / (l.reduce(strength) { $0 + $1.w })
    }

    func learned(subject: UUID) -> Double { seen.filter { $0.subject == subject }.reduce(0) { $0 + $1.seconds } }

    /// Log-seconds a slide takes, and how much that varies from one sitting to the next.
    func pace(subject: UUID, file: String = "", ways: Set<String> = [], fallback: Double) -> (log: Double, spread: Double) {
        let start = Foundation.log(max(4, fallback))
        let general = mean(seen.map { ($0.log, weight($0)) }, prior: start, strength: 4)
        let all = seen.filter { $0.subject == subject }, again = ways.contains(StudySession.again)
        // what is new sets the pace; how much faster it goes the second time is measured against it
        let here = all.filter { !$0.ways.contains(StudySession.again) }
        var mine = mean(here.map { ($0.log, weight($0)) }, prior: general, strength: 12)
        // one odd evening must not bend everything: what lies far off counts as if it lay at the edge
        let edge = 1.1
        func held(_ s: Seen, _ m: Double) -> Double { min(m + edge, max(m - edge, s.log)) }
        mine = mean(here.map { (held($0, mine), weight($0)) }, prior: general, strength: 12)
        let w = here.reduce(0) { $0 + weight($1) }
        let usual = 0.32, strength = 25.0
        let variance = (here.reduce(usual * usual * strength) { $0 + weight($1) * pow(held($1, mine) - mine, 2) }) / (w + strength)
        // each lecturer has slides of their own kind, in every committee
        if !file.isEmpty, let who = teachers[Self.key(subject, file)], !who.isEmpty {
            let theirs = here.filter { $0.who == who }
            mine += mean(theirs.map { (held($0, mine) - mine, weight($0)) }, prior: 0, strength: 10)
        }
        // questions take longer than reading: how far this way of studying lies from the rest
        let plain = mine
        if !ways.isEmpty {
            let same = again ? all.filter { $0.ways.contains(StudySession.again) } : here.filter { !$0.ways.isDisjoint(with: ways) }
            mine += mean(same.map { (held($0, mine) - mine, weight($0)) }, prior: again ? Foundation.log(0.5) : 0, strength: 30)
        }
        // and what it already knows about this very file
        if !file.isEmpty {
            // a slow lecture is slow the second time too: its first reading is held against first readings, not against revisions
            let f = (again ? all : here).filter { $0.file == file.lowercased() }
            mine += mean(f.map { s -> (x: Double, w: Double) in let m = again && !s.ways.contains(StudySession.again) ? plain : mine; return (held(s, m) - m, weight(s)) }, prior: 0, strength: 8)
        }
        // knowing little makes the range wider
        return (mine, (variance * (1 + 14 / (w + 14))).squareRoot())
    }

    /// How long these files will take. Files without a number of slides can't be foreseen.
    func forecast(subject: UUID, parts: [StudyPart], loose: Int? = nil, ways: [StudyWay] = [], fallback: Double) -> Forecast? {
        let files = parts.isEmpty ? [StudyPart(name: "", pages: loose)] : parts
        let set = Set(ways.map(\.name))
        var sum = 0.0, low = 0.0, high = 0.0, slides = 0
        for f in files {
            guard let n = f.pages, n > 0 else { continue }
            let p = pace(subject: f.subject ?? subject, file: f.name, ways: f.again ? set.union([StudySession.again]) : set, fallback: fallback)
            let typical = Double(n) * exp(p.log)
            sum += typical * exp(p.spread * p.spread / 2)      // the average, a little above the middle: the slow evenings are longer than the fast ones are short
            low += typical * exp(-0.84 * p.spread)
            high += typical * exp(0.84 * p.spread)
            slides += n
        }
        guard slides > 0 else { return nil }
        let here = seen.filter { $0.subject == subject }
        return Forecast(seconds: sum, low: low, high: high, slides: slides, learned: here.reduce(0) { $0 + $1.seconds }, seen: Int(here.reduce(0) { $0 + $1.pages }))
    }

    /// While you study: the time still needed for the slides that are left, from what was expected and how it is going today.
    static func left(expected perSlide: Double, done: Int, of slides: Int, after active: Double) -> Double {
        guard slides > done else { return 0 }
        guard done > 0, active > 0 else { return Double(slides - done) * perSlide }
        let trust = 8.0, today = max(4, active / Double(done))
        let blend = exp((trust * Foundation.log(max(4, perSlide)) + Double(done) * Foundation.log(today)) / (trust + Double(done)))
        return Double(slides - done) * blend
    }

    /// Your pace over time in one subject, oldest first: for the picture of it.
    func history(subject: UUID, last n: Int = 14) -> [(date: Date, perSlide: Double)] {
        var days: [Date: (Double, Double)] = [:]
        for s in seen where s.subject == subject { let d = Calendar.current.startOfDay(for: s.date); let o = days[d] ?? (0, 0); days[d] = (o.0 + s.seconds, o.1 + s.pages) }
        return days.sorted { $0.key < $1.key }.suffix(n).map { ($0.key, $0.value.0 / $0.value.1) }
    }
}

extension Store {
    var paceModel: PaceModel { PaceModel(sessions: sessions, teachers: teachers) }

    /// How far off the last forecasts were, on average (0.1 = 10 %). nil until there are a few that were finished.
    func forecastMiss(subjectID: UUID? = nil, last n: Int = 8) -> (share: Double, count: Int)? {
        let l = sessions.filter { ($0.expectedSeconds ?? 0) > 0 && $0.finishedCountdown && (subjectID == nil || $0.subjectID == subjectID) }.prefix(n)
        guard l.count >= 3 else { return nil }
        return (l.reduce(0) { $0 + abs($1.activeSeconds - Double($1.expectedSeconds!)) / Double($1.expectedSeconds!) } / Double(l.count), l.count)
    }
}
