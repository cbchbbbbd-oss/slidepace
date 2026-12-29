import Foundation

/// Something small that both devices can say: nothing, yes or no, a number, or a text.
enum TwinValue: Equatable, Codable {
    case none, flag(Bool), number(Double), text(String)

    init(from d: Decoder) throws {
        let c = try d.singleValueContainer()
        if c.decodeNil() { self = .none } else if let b = try? c.decode(Bool.self) { self = .flag(b) } else if let n = try? c.decode(Double.self) { self = .number(n) } else { self = .text(try c.decode(String.self)) }
    }
    func encode(to e: Encoder) throws {
        var c = e.singleValueContainer()
        switch self {
        case .none: try c.encodeNil()
        case .flag(let b): try c.encode(b)
        case .number(let n): if n == n.rounded(), abs(n) < 9e15 { try c.encode(Int64(n)) } else { try c.encode(n) }
        case .text(let s): try c.encode(s)
        }
    }
    /// A value out of a record that was written as JSON. Lists and the like become a text that is always written the same way.
    init(json: Any?) {
        switch json {
        case nil, is NSNull: self = .none
        case let n as NSNumber: self = CFGetTypeID(n) == CFBooleanGetTypeID() ? .flag(n.boolValue) : .number(n.doubleValue)
        case let s as String: self = .text(s)
        default: self = (try? JSONSerialization.data(withJSONObject: json!, options: .sortedKeys)).flatMap { String(data: $0, encoding: .utf8) }.map { .text(TwinValue.list + $0) } ?? .none
        }
    }
    /// And back.
    var json: Any? {
        switch self {
        case .none: return nil
        case .flag(let b): return b
        case .number(let n): return n == n.rounded() && abs(n) < 9e15 ? Int(n) as Any : n as Any
        case .text(let s): return s.hasPrefix(TwinValue.list) ? try? JSONSerialization.jsonObject(with: Data(s.dropFirst(TwinValue.list.count).utf8)) : s
        }
    }
    private static let list = "json:"
    var string: String? { if case .text(let s) = self { return s }; return nil }
}

/// What was said last about one field, and when: `[1798243200000, "maple"]`.
struct TwinWord: Equatable, Codable {
    /// Milliseconds since 1970. 0: it has always been like that.
    var at: Double
    var value: TwinValue
    init(_ at: Double, _ value: TwinValue) { self.at = at; self.value = value }
    init(from d: Decoder) throws { var c = try d.unkeyedContainer(); at = try c.decode(Double.self); value = c.isAtEnd ? .none : try c.decode(TwinValue.self) }
    func encode(to e: Encoder) throws { var c = e.unkeyedContainer(); try c.encode(Int64(at)); try c.encode(value) }
}

/// Everything that can change, by what it belongs to and which field of it: "lesson:4F…" → "doneAt" → when, and what.
typealias TwinWords = [String: [String: TwinWord]]
typealias TwinState = [String: [String: TwinValue]]

/// The iPad's half of a pair. Records (what was studied) are only ever added and travel by themselves. This is for all that can change:
/// for every single field the newest word counts, whichever device it was said on. It finds out by itself what he has changed, by comparing what is with what was.
@MainActor
final class Twin {
    /// What the twin sees of its device, and how it changes something there.
    struct Side {
        /// Everything as it is at this moment. A field that is empty is there too, as `none`: what is missing here is simply not known on this device.
        var state: () -> TwinState
        /// Takes over these fields. Returns those that cannot be taken over yet: the background isn't here, or the lecture.
        var apply: (_ what: String, _ fields: [String: TwinValue]) -> Set<String>
    }
    private struct File: Codable { var known: TwinWords = [:]; var here: [String] = []; var waiting: [String: TwinValue] = [:]; var begun = false; var said: Int?; var told: Int? }

    private(set) var known: TwinWords = [:]
    private var here = Set<String>()
    /// Said by the other device and not possible here yet; and how it was here at that time.
    private(set) var waiting: [String: TwinValue] = [:]
    private var begun = false
    /// How often this device had something new to say, and how much of that has been passed on.
    private(set) var said = 0
    private var told = 0
    /// Something was changed here that the other device cannot know yet. It stays like that until it has really been passed on, whatever happens in between.
    var owes: Bool { said != told }
    private let url: URL?
    /// On first sight: which device is believed. The laptop says 1.
    private let first: Double

    init(url: URL?, first: Double = 2) {
        self.url = url
        self.first = first
        if let url, let d = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(File.self, from: d) { known = f.known; here = Set(f.here); waiting = f.waiting; begun = f.begun; said = f.said ?? 0; told = f.told ?? 0 }
    }
    /// `n`: what `said` was when the words were read that have arrived now.
    func passedOn(_ n: Int) {
        guard told != n else { return }
        told = n
        save()
    }
    private func save() {
        guard let url else { return }
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        try? e.encode(File(known: known, here: here.sorted(), waiting: waiting, begun: begun, said: said, told: told)).write(to: url, options: .atomic)
    }

    /// Subjects, committees and lectures come over as records first; everything else exists only by being said.
    private static func carried(_ what: String) -> Bool { !["subject:", "committee:", "lesson:"].contains { what.hasPrefix($0) } }
    private static func path(_ what: String, _ field: String) -> String { what + "\u{1}" + field }

    /// Looks what he has changed since the last time. True if there is something new to say.
    @discardableResult
    func scan(_ side: Side, now: Double = Date().timeIntervalSince1970 * 1000) -> Bool {
        var new = false, late: [(String, [String: TwinValue])] = [], changed = false
        let state = side.state(), moment = now.rounded()
        for (what, fields) in state {
            var k = known[what] ?? [:]
            let isNew = here.insert(what).inserted
            var owed: [String: TwinValue] = [:]
            for (f, v) in fields {
                if let w = k[f] {
                    if w.value == v { if waiting.removeValue(forKey: Self.path(what, f)) != nil { changed = true }; continue }
                    // it came in only now, and the other device had already said something about it
                    if isNew, w.at > 0 { owed[f] = w.value; continue }
                    if let then = waiting[Self.path(what, f)] { if then == v { owed[f] = w.value; continue }; waiting[Self.path(what, f)] = nil }
                    k[f] = TwinWord(max(moment, w.at + 1), v); new = true; changed = true
                } else {
                    let at = !Self.carried(what) ? 0 : begun ? moment : first
                    k[f] = TwinWord(at, v); changed = true
                    if at > 0 { new = true }
                }
            }
            known[what] = k
            if !owed.isEmpty { late.append((what, owed)) }
        }
        // a picture he has thrown away
        for what in here where state[what] == nil && what.hasPrefix("picture:") {
            here.remove(what)
            for (f, w) in known[what] ?? [:] where w.value != .none { known[what]?[f] = TwinWord(max(moment, w.at + 1), .none); new = true }
            changed = true
        }
        if !begun { begun = true; changed = true }
        if !late.isEmpty { take(late, side); changed = true }
        if new { said += 1 }
        if changed { save() }
        return new
    }

    /// A complete copy brings records, plans and settings with it before its words are heard. What stands here because of that was said over there, at that hour: it is not a new word of this device.
    /// Otherwise an old copy would win over everything the other device has said since.
    private func recognize(_ words: TwinWords, _ side: Side, now: Double) -> Bool {
        let state = side.state()
        var some = false
        for (what, fields) in words where what.count < 200 {
            guard let mine = state[what] else { continue }
            for (f, w) in fields where w.at < now + 86_400_000 && mine[f] == w.value {
                if let k = known[what]?[f], k.value == w.value || k.at >= w.at { continue }
                known[what, default: [:]][f] = w
                waiting[Self.path(what, f)] = nil
                some = true
            }
        }
        return some
    }

    /// Takes over what the other device has said since, and tells whether anything changed here.
    @discardableResult
    func absorb(_ words: TwinWords, _ side: Side, now: Double = Date().timeIntervalSince1970 * 1000) -> Bool {
        let some = recognize(words, side, now: now)
        scan(side, now: now)
        var news: [(String, [String: TwinValue])] = []
        for (what, fields) in words where what.count < 200 {
            var fresh: [String: TwinValue] = [:]
            // a clock that runs a day ahead would win for ever
            for (f, w) in fields where w.at > (known[what]?[f]?.at ?? -1) && w.at < now + 86_400_000 {
                known[what, default: [:]][f] = w
                waiting[Self.path(what, f)] = nil
                fresh[f] = w.value
            }
            if !fresh.isEmpty { news.append((what, fresh)) }
        }
        guard !news.isEmpty else { if some { save() }; return false }
        take(news, side)
        save()
        return true
    }

    private func take(_ list: [(String, [String: TwinValue])], _ side: Side) {
        let before = side.state(), order = ["committee:", "subject:", "lesson:", "current", "picture:", "settings"]
        var stay: [String: Set<String>] = [:]
        for (what, fields) in list.sorted(by: { a, b in let r = { (s: String) in order.firstIndex { s.hasPrefix($0) } ?? order.count }; return (r(a.0), a.0) < (r(b.0), b.0) }) { stay[what] = side.apply(what, fields) }
        // what stands there now is what was said, even if this device writes it a little differently
        let after = side.state()
        for (what, fields) in list {
            guard let mine = after[what] else { continue }
            here.insert(what)
            for f in fields.keys {
                if stay[what]?.contains(f) == true { waiting[Self.path(what, f)] = before[what]?[f] ?? TwinValue.none } else if let v = mine[f], let w = known[what]?[f] { known[what]?[f] = TwinWord(w.at, v); waiting[Self.path(what, f)] = nil }
            }
        }
    }

    /// Fields that came with a new version, as long as nobody has chosen anything here: the other device's word is taken, and without one they have always been like this.
    func catchUp(_ what: String, _ fields: [String], _ side: Side) {
        guard let mine = side.state()[what], !fields.isEmpty else { return }
        var owed: [String: TwinValue] = [:]
        for f in fields {
            if let w = known[what]?[f], w.at > 0 { if mine[f] != w.value { owed[f] = w.value } } else { known[what, default: [:]][f] = TwinWord(0, mine[f] ?? .none) }
        }
        if !owed.isEmpty { take([(what, owed)], side) }
        save()
    }

    /// Something that had to be fetched first is here now, and this is how this device writes it.
    func settle(_ what: String, _ field: String, _ value: TwinValue) {
        guard let w = known[what]?[field] else { return }
        known[what]?[field] = TwinWord(w.at, value)
        waiting[Self.path(what, field)] = nil
        if value == .none { here.remove(what) } else { here.insert(what) }
        save()
    }

    /// All that was ever said, by either of the two: whoever reads it knows everything.
    var words: TwinWords { known.compactMapValues { f in let l = f.filter { $0.value.at > 0 }; return l.isEmpty ? nil : l } }
}
