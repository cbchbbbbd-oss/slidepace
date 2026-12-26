import Foundation

extension StudySession {
    /// The hours it really was on: from start to end, without the stops.
    var spans: [DateInterval] {
        guard endedAt > startedAt else { return [] }
        var out: [DateInterval] = [], t = startedAt
        for p in (pauses ?? []).sorted(by: { $0.start < $1.start }) where p.end > t && p.start < endedAt {
            let from = max(t, p.start)
            if from > t { out.append(DateInterval(start: t, end: from)) }
            t = min(endedAt, max(t, p.end))
        }
        if endedAt > t { out.append(DateInterval(start: t, end: endedAt)) }
        return out.isEmpty ? [DateInterval(start: startedAt, end: endedAt)] : out
    }

    /// Hands out the study time over the clock: calls `take` with each piece of each span, cut at every `unit`.
    func spread(by unit: Calendar.Component, calendar: Calendar, _ take: (Date, Double) -> Void) {
        let spans = spans, wall = spans.reduce(0) { $0 + $1.duration }
        guard wall > 0 else {
            if activeSeconds > 0, let slot = calendar.dateInterval(of: unit, for: startedAt)?.start { take(slot, activeSeconds) }
            return
        }
        let share = min(activeSeconds, wall) / wall
        var steps = 0
        for s in spans {
            var t = s.start
            while t < s.end, steps < 3000, let slot = calendar.dateInterval(of: unit, for: t) {
                let end = min(slot.end, s.end)
                take(slot.start, end.timeIntervalSince(t) * share)
                t = end
                steps += 1
            }
        }
    }

    /// Its stops are known. (Versions before 5.1 didn't count them, and neither does Forest.)
    var knowsStops: Bool { source != .forest && source != .manual && (pauses != nil || endedAt.timeIntervalSince(startedAt) - activeSeconds < 15) }

    /// Study time from one stop to the next, and whether a stop ended it.
    var stretches: [(seconds: Double, stopped: Bool)] {
        var out: [(Double, Bool)] = [], before = 0.0
        for p in (pauses ?? []).sorted(by: { $0.after < $1.after }) {
            out.append((max(0, p.after - before), true))
            before = p.after
        }
        out.append((max(0, activeSeconds - before), false))
        return out.map { (seconds: $0.0, stopped: $0.1) }
    }
}

/// Where the time goes when the clock stands still: how often, how long, when, and what for.
struct StopInsight {
    struct Stop: Identifiable {
        var pause: StudyPause
        var subject: UUID
        var subjectName: String
        var file: String
        var id: Date { pause.start }
    }
    struct Group: Identifiable {
        /// nil: you didn't say.
        var reason: PauseReason?
        var seconds = 0.0
        var count = 0
        var id: String { reason?.id ?? "" }
    }
    struct Row: Identifiable {
        var id: UUID
        var name: String
        var studied: Double
        var stopped: Double
        var count: Int
        /// Minutes of stops for each hour studied.
        var perHour: Double { studied > 0 ? stopped / studied * 60 : 0 }
    }

    /// Study time of the sessions whose stops are known.
    var studied = 0.0
    var stopped = 0.0
    var stops: [Stop] = []
    var groups: [Group] = []
    /// Seconds of stops by the hour of the day.
    var hours = [Double](repeating: 0, count: 24)
    var subjects: [Row] = []
    var lost = 0.0
    var needed = 0.0
    var unsaid: Double { max(0, stopped - lost - needed) }
    /// The longest time you studied without stopping.
    var longestRun = 0.0
    /// After how long you usually stop (nil: too few stops to say).
    var usualRun: Double?

    var count: Int { stops.count }
    var average: Double { stops.isEmpty ? 0 : stopped / Double(stops.count) }
    var longest: Stop? { stops.max { $0.pause.seconds < $1.pause.seconds } }
    var perHour: Double { studied > 0 ? stopped / studied * 60 : 0 }
    /// Three hours in a row with the most stops (nil: spread evenly, or too few).
    var worstHours: (from: Int, share: Double)? {
        guard stops.count >= 5, stopped > 0 else { return nil }
        let best = (0..<24).map { h in (h, (0..<3).reduce(0) { $0 + hours[(h + $1) % 24] }) }.max { $0.1 < $1.1 }!
        return best.1 / stopped >= 0.4 ? (best.0, best.1 / stopped) : nil
    }
    /// A round of study that ends just before you would stop by yourself.
    var goodRound: Int? { usualRun.map { min(90, max(15, Int(($0 / 300).rounded(.down)) * 5)) } }

    @MainActor
    init(sessions: [StudySession]) {
        var by: [String: Group] = [:], rows: [UUID: Row] = [:], runs: [Double] = []
        for s in sessions where s.knowsStops {
            studied += s.activeSeconds
            rows[s.subjectID, default: Row(id: s.subjectID, name: s.shownSubject, studied: 0, stopped: 0, count: 0)].studied += s.activeSeconds
            for p in s.pauses ?? [] {
                stops.append(Stop(pause: p, subject: s.subjectID, subjectName: s.shownSubject, file: s.fileName))
                stopped += p.seconds
                rows[s.subjectID]!.stopped += p.seconds
                rows[s.subjectID]!.count += 1
                let r = PauseReason.read(p.reason), key = r?.id ?? ""
                by[key, default: Group(reason: r)].seconds += p.seconds
                by[key]!.count += 1
                if let r { if r.lost { lost += p.seconds } else { needed += p.seconds } }
                // over the hours it covered
                var t = p.start
                while t < p.end, let slot = AppCalendar.current.dateInterval(of: .hour, for: t) {
                    let end = min(slot.end, p.end)
                    hours[AppCalendar.current.component(.hour, from: t)] += end.timeIntervalSince(t)
                    t = end
                }
            }
            for r in s.stretches {
                longestRun = max(longestRun, r.seconds)
                if r.stopped, r.seconds >= 60 { runs.append(r.seconds) }
            }
        }
        stops.sort { $0.pause.start > $1.pause.start }
        groups = by.values.sorted { a, b in (a.reason == nil ? 1 : 0, -a.seconds) < (b.reason == nil ? 1 : 0, -b.seconds) }
        subjects = rows.values.sorted { $0.stopped > $1.stopped }
        if runs.count >= 5 { runs.sort(); usualRun = runs[runs.count / 2] }
    }
}

extension PauseReason {
    /// Minutes such a stop usually takes, until your own are known.
    private static let typical: [String: Double] = ["messages": 3, "scrolling": 9, "talk": 10, "food": 25, "coffee": 7, "prayer": 12, "bathroom": 4, "rest": 15, "search": 4, "ai": 5, "errand": 20]

    /// All reasons, the likeliest first: what you said before about stops as long as this one, at this time of the day.
    @MainActor static func likely(for seconds: Double, at date: Date = Date(), sessions: [StudySession], limit: Int? = nil) -> [PauseReason] {
        let minutes = max(0.3, seconds / 60), cal = AppCalendar.current, hour = cal.component(.hour, from: date)
        var score: [String: Double] = [:]
        for r in all { score[r.id] = 0.8 * near(minutes, typical[r.name] ?? 10) }
        for s in sessions.prefix(300) {
            for p in s.pauses ?? [] {
                guard let n = p.reason else { continue }
                let apart = abs(cal.component(.hour, from: p.start) - hour), hours = min(apart, 24 - apart)
                score[n.lowercased(), default: 0] += near(minutes, p.seconds / 60) * (hours <= 2 ? 1.4 : 0.6) * pow(0.5, max(0, date.timeIntervalSince(p.start)) / (21 * 86400))
            }
        }
        let l = all.enumerated().sorted { a, b in (score[a.element.id] ?? 0, -a.offset) > (score[b.element.id] ?? 0, -b.offset) }.map(\.element)
        return limit.map { Array(l.prefix($0)) } ?? l
    }
    private static func near(_ a: Double, _ b: Double) -> Double { exp(-abs(log(a / max(0.3, b)))) }

    /// How long you usually stop for this (nil until you did it a few times).
    @MainActor func usual(in sessions: [StudySession]) -> Double? {
        var l: [Double] = []
        for s in sessions.prefix(400) { for p in s.pauses ?? [] where p.reason?.lowercased() == id { l.append(p.seconds) } }
        guard l.count >= 3 else { return nil }
        l.sort()
        return l[l.count / 2]
    }
}
