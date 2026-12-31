import Foundation

/// The faces of the study page: a painted road that a thread of light walks along with his time, a night sky in which a constellation is lit star by star, and the round clock.
enum StudyLook: String, CaseIterable, Identifiable {
    case road, sky, dial
    var id: String { rawValue }
    var title: String { self == .road ? Lang.t("Journeys") : self == .sky ? Lang.t("Night sky") : Lang.t("The dial") }
    var symbol: String { self == .road ? "safari" : self == .sky ? "moon.stars" : "clock" }
}

/// A place on the way, or a star: how far along it lies (0 to 1), and what it is called.
struct RoadPlace: Equatable {
    var at: Double
    var en: String
    var ar: String
    /// Stars only: which one of the constellation, and how many light years away.
    var star: Int? = nil
    var ly: Double? = nil
    var name: String { Lang.isArabic ? ar : en }
}

/// One way for the light to go: a painted road, a stage of a long journey, or a constellation.
struct Road: Identifiable {
    struct Said: Decodable, Equatable {
        var en: String
        var ar: String
        var name: String { Lang.isArabic ? ar : en }
    }
    struct Star: Decodable {
        var en: String
        var ar: String
        var ra: Double
        var dec: Double
        var ly: Double
    }
    /// A line between two stars, and when the light walks along it.
    struct Step {
        var a: Int
        var b: Int
        var from: Double
        var to: Double
    }

    var id: String
    var en: String
    var ar: String
    var places: [RoadPlace] = []
    var say: Said? = nil

    // a painted road: what is measured on the way, the colour of the light, what hangs in the air, how thick the thread is at both ends, and the points it goes through
    var way = ""
    var unit = ""
    var from = 0.0
    var to = 0.0
    var light = "#ffffff"
    var air = ""
    var near = 5.0
    var far = 2.0
    var ratio = 1.77683
    var path: [[Double]] = []
    /// The picture, without its ending.
    var pic = ""

    // a stage of a long journey: which one it belongs to, the how manyth it is, and whether pictures were painted for it and for whoever walks there
    var long: String? = nil
    var n = 0
    var stages = 0
    var painted = false
    var walk = false

    // a constellation
    var stars: [Star] = []
    var steps: [Step] = []

    var name: String { Lang.isArabic ? ar : en }
    var isSky: Bool { !stars.isEmpty }
    /// Where he rests at the end of a stage.
    var camp: RoadPlace? { long == nil ? nil : places.last }
    /// The last place he has come by (nil: not even the first).
    func place(at share: Double) -> Int? { places.lastIndex { share >= $0.at - 1e-6 } }
}

/// Six roads, one behind the other, each with a resting place at its end.
struct LongRoad: Identifiable {
    var id: String
    var en: String
    var ar: String
    var stages: [Road]
    var name: String { Lang.isArabic ? ar : en }
}

/// Where he is: the road he walks on now, the how manyth it is (from 0) of how many (nil: without an end), and how much of it is behind him.
struct RoadStage: Equatable {
    var id: String?
    var i: Int
    var n: Int?
    var share: Double
}

/// How often he was on a road, how often to its end, and for how long.
struct RoadTold: Equatable {
    var times = 0
    var whole = 0
    var seconds = 0.0
}

/// Where he stands on a long journey: how many stages lie behind him since he last set off, how often he reached its end, and how long he has walked.
struct LongAt: Equatable {
    var stage = 0
    var whole = 0
    var seconds = 0.0
}

/// The roads and the skies, and the rules they follow. The laptop reads the same three files and has the same rules (windows/src/model/roads.js).
enum Roads {
    static let roads: [Road] = file("roads").roads?.map(road) ?? []
    static let skies: [Road] = file("sky").skies?.map(sky) ?? []
    /// "silk.3" is the third stage of the silk road.
    static let longs: [LongRoad] = file("long").long?.map(journey) ?? []
    private static let known: [String: Road] = {
        let all: [Road] = roads + skies + longs.flatMap(\.stages)
        return Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }()

    static func road(_ id: String) -> Road? { known[id] }
    static func long(_ id: String) -> LongRoad? {
        let first = id.components(separatedBy: ".")[0]
        return longs.first { $0.id == first }
    }

    // MARK: How far

    static let hour = 3600.0
    private static let most = 8

    /// One road up to an hour and a half; after that about one for every hour. Without an end, one for every hour.
    /// `all`: how long the whole way is, or nil when the clock has no end.
    static func stage(_ l: [String], active: Double, all: Double?, complete: Bool) -> RoadStage {
        let n: Int? = all.map { $0 <= 1.5 * hour ? 1 : Int(($0 / hour).rounded()) }
        var each = hour
        if let all, let n { each = max(1, all / Double(n)) }
        let a = max(0, active)
        var i = Int((a / each + 1e-9).rounded(.down))
        if let n { i = complete ? n - 1 : min(n - 1, i) }
        let share = complete ? 1 : min(1, a / each - Double(i))
        return RoadStage(id: l.isEmpty ? nil : l[i % l.count], i: i, n: n, share: share)
    }

    /// What stands in the record: every road he was on and how much of it, "fjord:1,abyss:0.42".
    static func travelled(_ l: [String], _ s: RoadStage) -> String? {
        guard !l.isEmpty else { return nil }
        var out: [String] = []
        for i in 0...min(s.i, 40) {
            let x = i < s.i ? 1 : (s.share * 100).rounded() / 100
            if x >= 0.02 { out.append("\(l[i % l.count]):" + (x == 1 ? "1" : "\(x)")) }
        }
        return out.isEmpty ? nil : out.joined(separator: ",")
    }

    static func read(_ text: String?) -> [(id: String, share: Double)] {
        (text ?? "").components(separatedBy: ",").compactMap { w in
            let p = w.components(separatedBy: ":")
            guard known[p[0]] != nil else { return nil }
            let x = p.count > 1 ? Double(p[1]) ?? 0 : 0
            return (id: p[0], share: min(1, max(0, x)))
        }
    }

    // MARK: A day on a long journey

    /// Five hours, eight or ten, breaks and all; 0 goes on until he stops.
    static let days = [5, 8, 10, 0]
    static func dayPlan(_ hours: Int, _ id: String) -> Pomodoro {
        switch hours {
        case 5: return Pomodoro(focus: 90 * 60, rest: 15 * 60, rounds: 3, goesOn: true, road: id)
        case 8: return Pomodoro(focus: 85 * 60, rest: 10 * 60, rounds: 5, goesOn: true, longRest: 25 * 60, every: 3, road: id)
        case 10: return Pomodoro(focus: 90 * 60, rest: 10 * 60, rounds: 6, goesOn: true, longRest: 20 * 60, every: 3, road: id)
        default: return Pomodoro(focus: 90 * 60, rest: 15 * 60, rounds: 0, goesOn: true, longRest: 30 * 60, every: 3, road: id)
        }
    }

    // MARK: Where he has been

    /// One sitting can be several records, and all of them tell of the same way: it is walked once.
    private static func key(_ s: StudySession) -> String { (s.sitting?.id ?? s.id).uuidString + (s.road ?? "") }

    /// Every road and constellation he was on.
    static func travels(_ sessions: [StudySession]) -> [String: RoadTold] {
        var m: [String: RoadTold] = [:], seen = Set<String>()
        for s in sessions where s.road?.isEmpty == false {
            let l = read(s.road), k = key(s), all = l.reduce(0.0) { $0 + $1.share }, new = !seen.contains(k)
            for (id, x) in l {
                var o = m[id] ?? RoadTold()
                if new {
                    o.times += 1
                    if x >= 0.995 { o.whole += 1 }
                }
                if all > 0 { o.seconds += s.activeSeconds * x / all }
                m[id] = o
            }
            seen.insert(k)
        }
        return m
    }

    static func longAt(_ id: String, _ sessions: [StudySession]) -> LongAt {
        var o = LongAt(), l: [(at: Date, ways: [(id: String, share: Double)])] = [], seen = Set<String>()
        guard let j = long(id) else { return o }
        for s in sessions where s.road?.contains(id + ".") == true {
            let r = read(s.road), all = r.reduce(0.0) { $0 + $1.share }, k = key(s)
            for (id_, x) in r where id_.hasPrefix(id + ".") && all > 0 { o.seconds += s.activeSeconds * x / all }
            if seen.insert(k).inserted { l.append((at: s.startedAt, ways: r)) }
        }
        l.sort { $0.at < $1.at }
        for w in l {
            for (id_, x) in w.ways where id_.hasPrefix(id + ".") && x >= 0.995 {
                o.stage = road(id_)?.n ?? 0
                if o.stage >= j.stages.count { o.whole += 1; o.stage = 0 }
            }
        }
        return o
    }

    /// The way for a session: the one he picked first, then those he has seen the least.
    static func ways(_ look: StudyLook, startedAt: Date, pick: String, sessions: [StudySession]) -> [String] {
        if look == .road, let j = long(pick) {
            let at = longAt(j.id, sessions).stage
            return j.stages.indices.map { j.stages[(at + $0) % j.stages.count].id }
        }
        let l = look == .sky ? skies : roads, t = travels(sessions), seed = Int(startedAt.timeIntervalSince1970.rounded(.down))
        let order = l.enumerated().map { i, x in (id: x.id, times: x.id == pick ? -1 : t[x.id]?.times ?? 0, luck: Quest.luck(seed, i)) }
        return order.sorted { $0.times != $1.times ? $0.times < $1.times : $0.luck < $1.luck }.prefix(most).map(\.id)
    }

    // MARK: The files

    /// As it stands in them.
    private struct Written: Decodable {
        struct Place: Decodable { var at: Double; var en: String; var ar: String }
        var id: String?
        var en: String?
        var ar: String?
        var way: String?
        var unit: String?
        var from: Double?
        var to: Double?
        var light: String?
        var air: String?
        var near: Double?
        var far: Double?
        var ratio: Double?
        var path: [[Double]]?
        var places: [Place]?
        var pic: String?
        var painted: Bool?
        var walk: Bool?
        var stages: [Written]?
        var say: Road.Said?
        var stars: [Road.Star]?
        var lines: [[Int]]?
    }
    private struct Sheet: Decodable {
        var roads: [Written]?
        var skies: [Written]?
        var long: [Written]?
    }

    /// The folder is in the app as it is.
    static func url(_ name: String, _ ending: String) -> URL? { Bundle.main.url(forResource: name, withExtension: ending, subdirectory: "Roads") }

    private static func file(_ name: String) -> Sheet {
        guard let u = url(name, "json"), let d = try? Data(contentsOf: u), let s = try? JSONDecoder().decode(Sheet.self, from: d) else { return Sheet() }
        return s
    }

    private static func road(_ w: Written) -> Road {
        var r = Road(id: w.id ?? "", en: w.en ?? "", ar: w.ar ?? "")
        r.places = (w.places ?? []).map { RoadPlace(at: $0.at, en: $0.en, ar: $0.ar) }
        r.say = w.say
        r.way = w.way ?? ""
        r.unit = w.unit ?? ""
        r.from = w.from ?? 0
        r.to = w.to ?? 0
        r.light = w.light ?? r.light
        r.air = w.air ?? ""
        r.near = w.near ?? r.near
        r.far = w.far ?? r.far
        r.ratio = w.ratio ?? r.ratio
        r.path = w.path ?? []
        r.pic = w.pic ?? r.id
        return r
    }

    private static func journey(_ w: Written) -> LongRoad {
        let id = w.id ?? "", l = w.stages ?? [], from = w.from ?? 0, to = w.to ?? 0
        let stages: [Road] = l.enumerated().map { i, x in
            var r = road(x)
            r.id = "\(id).\(i + 1)"
            r.en = w.en ?? ""
            r.ar = w.ar ?? ""
            r.way = w.way ?? ""
            r.unit = w.unit ?? ""
            r.from = from + (to - from) * Double(i) / Double(l.count)
            r.to = from + (to - from) * Double(i + 1) / Double(l.count)
            r.light = w.light ?? r.light
            r.near = w.near ?? r.near
            r.far = w.far ?? r.far
            r.pic = x.pic ?? "\(id)\(i + 1)"
            r.long = id
            r.n = i + 1
            r.stages = l.count
            r.painted = w.painted ?? false
            r.walk = w.walk ?? false
            return r
        }
        return LongRoad(id: id, en: w.en ?? "", ar: w.ar ?? "", stages: stages)
    }

    /// How far two stars stand from each other.
    private static func apart(_ a: Road.Star, _ b: Road.Star) -> Double {
        let r = Double.pi / 180
        let x = sin(a.dec * r) * sin(b.dec * r) + cos(a.dec * r) * cos(b.dec * r) * cos((a.ra - b.ra) * 15 * r)
        return acos(min(1, max(-1, x)))
    }

    /// When each star of a constellation is lit: the light walks from star to star, longer for the far ones.
    private static func sky(_ w: Written) -> Road {
        var r = road(w)
        r.stars = w.stars ?? []
        let lines = w.lines ?? []
        let long = lines.map { 0.04 + apart(r.stars[$0[0]], r.stars[$0[1]]) }
        let all = long.reduce(0, +)
        var at = 0.0
        r.steps = lines.enumerated().map { i, l in
            let from = at / all
            at += long[i]
            return Road.Step(a: l[0], b: l[1], from: from, to: at / all)
        }
        guard let first = r.steps.first else { return r }
        r.steps[r.steps.count - 1].to = 1
        var lit: [(star: Int, at: Double)] = [(star: first.a, at: 0)]
        for s in r.steps {
            if !lit.contains(where: { $0.star == s.a }) { lit.append((star: s.a, at: s.from)) }
            if !lit.contains(where: { $0.star == s.b }) { lit.append((star: s.b, at: s.to)) }
        }
        r.places = lit.enumerated().sorted { $0.element.at != $1.element.at ? $0.element.at < $1.element.at : $0.offset < $1.offset }.map { _, p in
            let s = r.stars[p.star]
            return RoadPlace(at: p.at, en: s.en, ar: s.ar, star: p.star, ly: s.ly)
        }
        return r
    }
}

extension SessionEngine {
    /// How long the whole way is, or nil when the clock has no end.
    private var wayLength: Double? {
        if isWaiting { return activeSeconds + remaining }
        if isCountdown { return target }
        if hasSlides { return pagesPlanned.flatMap { $0 > 0 ? Double($0) * target : nil } }
        return estimate.flatMap { $0 > 0 ? $0 : nil }
    }
    /// Where he is on his way.
    var way: RoadStage { Roads.stage(road ?? [], active: activeSeconds, all: wayLength, complete: isComplete) }
}

/// What was counted from the history, until there is more of it.
@MainActor
private enum RoadMemo {
    static weak var store: Store?
    static var count = -1
    static var travels: [String: RoadTold]?
    static var long: [String: LongAt] = [:]

    static func open(_ s: Store) {
        guard store !== s || count != s.sessions.count else { return }
        store = s
        count = s.sessions.count
        travels = nil
        long = [:]
    }
}

extension Store {
    var travels: [String: RoadTold] {
        RoadMemo.open(self)
        if let t = RoadMemo.travels { return t }
        let t = Roads.travels(sessions)
        RoadMemo.travels = t
        return t
    }

    func longAt(_ id: String) -> LongAt {
        RoadMemo.open(self)
        if let l = RoadMemo.long[id] { return l }
        let l = Roads.longAt(id, sessions)
        RoadMemo.long[id] = l
        return l
    }

    func ways(_ look: StudyLook, startedAt: Date, pick: String = "") -> [String] { Roads.ways(look, startedAt: startedAt, pick: pick, sessions: sessions) }
}
