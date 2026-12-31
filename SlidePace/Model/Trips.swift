import Foundation

// The long journeys he has made, read from the records and from nothing else: what he studied on the way, how long it took him with the rests, how fast he was, and how that compares with the
// journeys before. The laptop follows the same rules (windows/src/model/trips.js).

struct TripFile: Equatable {
    var name: String
    var subject: UUID
    var subjectName: String?
    var again: Bool
    var seconds: Double
    var slides: Int
}

/// A stretch of study between two rests.
struct TripRound: Equatable {
    var id: UUID
    var from: Date
    var to: Date
    var active: Double
    var slides: Int
    var files: [TripFile]
    var pauses: [Double]
    /// Which stages, and how much of each.
    var stages: [(n: Int, share: Double)]
    var all: Double { stages.reduce(0) { $0 + $1.share } }

    static func == (a: TripRound, b: TripRound) -> Bool { a.id == b.id && a.from == b.from && a.active == b.active && a.slides == b.slides }
}

/// A journey: from the day he set off until he arrived, or until he set off again.
struct Trip: Identifiable, Equatable {
    enum Kind { case new, again }
    enum Fact: Equatable {
        case faster(Int, than: Date), slower(Int, than: Date), even(than: Date)
        case best(of: Int), rising
        /// Seconds of rest that belong to an hour of study.
        case moreRest(Double), lessRest(Double)
        case peak(stage: Int, rate: Int), tired(Int)
        case stops(Int, seconds: Double)
    }

    /// Which long journey.
    var road: String
    var id: UUID
    var done: Bool
    var from: Date
    var to: Date
    /// Study, and everything from setting off to arriving without the nights between.
    var active: Double
    var wall: Double
    var days: Int
    var rounds: [TripRound]
    var files: [TripFile]
    var slides: Int
    var rests: (n: Int, seconds: Double)
    var stops: (n: Int, seconds: Double)
    /// Slides in an hour, and whether they were new or gone through again.
    var rate: Double?
    var kind: Kind?
    /// The stage he was on last, and how many he has walked to their end.
    var last: Int
    var whole: Int
    /// On the map, in an hour.
    var speed: Double

    static func == (a: Trip, b: Trip) -> Bool { a.id == b.id && a.rounds == b.rounds && a.slides == b.slides && a.done == b.done }

    static let apart: TimeInterval = 2 * 3600
    /// One way of going through slides is only measured against the same way: new slides against new ones, revision against revision.
    static func rate(_ n: Int, _ seconds: Double) -> Double? { n >= 10 && seconds >= 600 ? Double(n) / (seconds / 3600) : nil }

    init(_ road: LongRoad, _ rounds: [TripRound], done: Bool) {
        var runs: [(Date, Date)] = [], rests: [Double] = [], files: [TripFile] = []
        for r in rounds {
            if let l = runs.last, r.from.timeIntervalSince(l.1) <= Self.apart {
                let gap = r.from.timeIntervalSince(l.1)
                if gap >= 20 { rests.append(gap) }
                runs[runs.count - 1].1 = max(l.1, r.to)
            } else { runs.append((r.from, r.to)) }
            for f in r.files {
                if let i = files.firstIndex(where: { $0.subject == f.subject && $0.again == f.again && Store.same($0.name, f.name) }) { files[i].seconds += f.seconds; files[i].slides += f.slides } else { files.append(f) }
            }
        }
        self.road = road.id
        id = rounds[0].id
        self.done = done
        self.rounds = rounds
        from = rounds[0].from
        to = rounds[rounds.count - 1].to
        let active = rounds.reduce(0) { $0 + $1.active }
        self.active = active
        wall = max(active, runs.reduce(0) { $0 + $1.1.timeIntervalSince($1.0) })
        days = runs.count
        self.files = files.enumerated().sorted { ($1.element.seconds, $0.offset) < ($0.element.seconds, $1.offset) }.map(\.element)
        slides = files.reduce(0) { $0 + $1.slides }
        self.rests = (rests.count, rests.reduce(0, +))
        let stops = rounds.flatMap(\.pauses).filter { $0 >= 60 }
        self.stops = (stops.count, stops.reduce(0, +))
        let stages = rounds.flatMap(\.stages)
        last = stages.last?.n ?? 0
        whole = stages.filter { $0.share >= 0.995 }.count
        speed = active > 0 ? (road.to - road.from) * stages.reduce(0) { $0 + $1.share } / Double(max(1, road.stages.count)) / (active / 3600) : 0
        weighRate()
    }

    private mutating func weighRate() {
        func of(_ again: Bool) -> Double? {
            let l = files.filter { $0.again == again && $0.slides > 0 }
            return Self.rate(l.reduce(0) { $0 + $1.slides }, l.reduce(0) { $0 + $1.seconds })
        }
        let new = of(false), over = of(true)
        rate = new ?? over
        kind = new != nil ? .new : over != nil ? .again : nil
    }

    /// What he has just written beside the record counts at once, though it is saved only when he leaves.
    func with(said: [StudyPart], was: [StudyPart], loose: Int) -> Trip {
        var t = self, more = 0
        for p in said {
            let n = (p.done ?? 0) - (was.first { $0.id == p.id }?.done ?? 0)
            guard n != 0 else { continue }
            more += n
            if let i = t.files.firstIndex(where: { Store.same($0.name, p.name) && $0.again == p.again && (p.subject == nil || p.subject == $0.subject) }) { t.files[i].slides += n }
        }
        if said.isEmpty, loose != 0 {
            more += loose
            if let i = t.files.firstIndex(where: { $0.name.isEmpty }) { t.files[i].slides += loose }
        }
        guard more != 0 else { return self }
        t.slides += more
        t.rounds[t.rounds.count - 1].slides += more
        t.weighRate()
        return t
    }

    /// What there is to say when it is held against the journeys before it.
    func weigh(before: [Trip]) -> [Fact] {
        var out: [Fact] = []
        let was = before.filter(\.done), like = was.filter { $0.kind != nil && $0.kind == kind }
        func off(_ t: Trip) -> Double { (t.wall - t.active) / max(1, t.active) }
        if let near = like.last, let old = near.rate, let rate {
            let p = Int(((rate / old - 1) * 100).rounded())
            out.append(abs(p) < 3 ? .even(than: near.from) : p > 0 ? .faster(p, than: near.from) : .slower(-p, than: near.from))
            if like.count > 1 {
                let rates = like.compactMap(\.rate)
                if rate > (rates.max() ?? 0) { out.append(.best(of: like.count + 1)) } else if rate > old, old > rates[rates.count - 2] { out.append(.rising) }
            }
        }
        if let last = was.last {
            let d = Int(((off(self) - off(last)) * 60).rounded()), now = (off(self) * 60).rounded() * 60
            if abs(d) >= 1 { out.append(d > 0 ? .moreRest(now) : .lessRest(now)) }
        }
        let r = rounds.compactMap { x in Self.rate(x.slides, x.active).map { (n: x.stages.last?.n ?? 0, rate: $0) } }
        if r.count > 2 {
            let top = r.reduce(r[0]) { $1.rate > $0.rate ? $1 : $0 }, end = r[r.count - 1]
            out.append(.peak(stage: top.n, rate: Int(top.rate.rounded())))
            if end.rate < r[0].rate * 0.75 { out.append(.tired(Int(((1 - end.rate / r[0].rate) * 100).rounded()))) }
        }
        if stops.seconds >= 600 { out.append(.stops(stops.n, seconds: stops.seconds)) }
        return out
    }

    /// All long journeys in the order in which he set off. The one he is on is the last that is not done.
    static func all(_ sittings: [StudySession]) -> [Trip] {
        var m: [String: (road: String, round: TripRound)] = [:], pauses: [String: Set<Date>] = [:]
        for s in sittings where s.about == nil {
            let way = Roads.stagesIn(s.road)
            guard let first = way.first else { continue }
            let sitting = s.sitting?.id ?? s.id, k = sitting.uuidString + (s.road ?? "")
            var o = m[k] ?? (road: first.id, round: TripRound(id: sitting, from: s.startedAt, to: s.endedAt, active: 0, slides: 0, files: [], pauses: [], stages: way.map { (n: $0.stage, share: $0.share) }))
            o.round.from = min(o.round.from, s.startedAt)
            o.round.to = max(o.round.to, s.endedAt)
            o.round.active += s.activeSeconds
            for p in s.pauses ?? [] where pauses[k, default: []].insert(p.start).inserted { o.round.pauses.append(p.seconds) }
            for x in s.shares {
                o.round.slides += x.pages ?? 0
                o.round.files.append(TripFile(name: x.name, subject: s.subjectID, subjectName: s.subjectID == Subject.generalID ? nil : s.subjectName, again: s.isAgain, seconds: x.seconds, slides: x.pages ?? 0))
            }
            m[k] = o
        }
        var out: [Trip] = [], open: [String: (rounds: [TripRound], next: Int)] = [:]
        func close(_ id: String, _ done: Bool) {
            guard let o = open.removeValue(forKey: id), let j = Roads.long(id) else { return }
            out.append(Trip(j, o.rounds, done: done))
        }
        for x in m.values.sorted(by: { $0.round.from < $1.round.from }) {
            guard let j = Roads.long(x.road), let first = x.round.stages.first?.n else { continue }
            if let o = open[x.road], first < o.next || o.next == 1 && first == 1 { close(x.road, false) }
            var o = open[x.road] ?? (rounds: [], next: 1)
            o.rounds.append(x.round)
            for s in x.round.stages where s.share >= 0.995 { o.next = s.n + 1 }
            open[x.road] = o
            if o.next > j.stages.count { close(x.road, true) }
        }
        for id in open.keys.sorted() { close(id, false) }
        return out.sorted { $0.from < $1.from }
    }
}

extension Store {
    /// All long journeys, the first one first.
    var trips: [Trip] { Trip.all(sittings) }
}
