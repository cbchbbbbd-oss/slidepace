import Foundation

/// A missing key leaves the field alone. A null clears it, including on the other device.
enum GoalValue: Codable, Equatable {
    case null, text(String), number(Double), flag(Bool), list([GoalValue]), object([String: GoalValue])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .flag(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .text(s) }
        else if let a = try? c.decode([GoalValue].self) { self = .list(a) }
        else { self = .object(try c.decode([String: GoalValue].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .text(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .flag(let b): try c.encode(b)
        case .list(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }

    var string: String? { if case .text(let s) = self { return s }; return nil }
    var value: Double? { if case .number(let n) = self { return n }; return nil }
    var day: Int? { string.flatMap(GoalDay.number) }
    static func date(_ d: Int) -> GoalValue { .text(GoalDay.stamp(d)) }
}

typealias GoalFields = [String: GoalValue]

struct GoalEvent: Codable, Equatable, Identifiable {
    var fields: GoalFields
    var id: String { fields["id"]?.string ?? "" }
    var kind: String { fields["kind"]?.string ?? "" }
    var at: String { fields["at"]?.string ?? "" }

    init(_ fields: GoalFields) { self.fields = fields }
    init(from decoder: Decoder) throws { fields = try GoalFields(from: decoder) }
    func encode(to encoder: Encoder) throws { try fields.encode(to: encoder) }

    private var sorted: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(fields) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    var valid: Bool {
        !id.isEmpty && id.utf16.count < 60 && fields["kind"]?.string != nil && fields["at"]?.string != nil && (1..<20000).contains(sorted.utf16.count)
    }

    static func ordered(_ events: [GoalEvent]) -> [(event: GoalEvent, ms: Int64)] {
        let plain = ISO8601DateFormatter(), precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var byID: [String: (event: GoalEvent, ms: Int64)] = [:]
        for e in events where !e.id.isEmpty {
            guard ["goal", "change", "time", "step", "did", "sleep", "wake", "off", "drop", "back"].contains(e.kind),
                  let date = precise.date(from: e.at) ?? plain.date(from: e.at) else { continue }
            let ms = Int64((date.timeIntervalSince1970 * 1000).rounded())
            if let old = byID[e.id], old.ms < ms || (old.ms == ms && !e.sorted.utf16.lexicographicallyPrecedes(old.event.sorted.utf16)) { continue }
            byID[e.id] = (e, ms)
        }
        return byID.values.sorted { $0.ms == $1.ms ? $0.event.id.utf16.lexicographicallyPrecedes($1.event.id.utf16) : $0.ms < $1.ms }
    }

    static func write(_ lines: [GoalFields], last: Int64, now: Date = Date()) -> [GoalEvent] {
        let ms = Int64((now.timeIntervalSince1970 * 1000).rounded(.down))
        let first = last < ms + 86400000 ? max(ms, last + 1) : ms
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return lines.enumerated().map { i, line in
            var f = line
            f["id"] = .text(UUID().uuidString)
            f["at"] = .text(iso.string(from: Date(timeIntervalSince1970: Double(first + Int64(i)) / 1000)))
            return GoalEvent(f)
        }
    }
}

/// Day numbers are counted in UTC. Only the caller decides which day it is here.
enum GoalDay {
    static func number(_ s: String) -> Int? {
        guard s.utf8.count == 10, let date = ScheduleDates.date(s), ScheduleDates.stamp(date, utc: true) == s else { return nil }
        return Int(floor(date.timeIntervalSince1970 / 86400))
    }

    static func stamp(_ d: Int) -> String {
        ScheduleDates.stamp(Date(timeIntervalSince1970: Double(d) * 86400), utc: true)
    }

    static func weekday(_ d: Int) -> Int { ((d + 4) % 7 + 7) % 7 + 1 }
    static func week(_ d: Int, _ first: Int) -> Int { d - (weekday(d) - first + 7) % 7 }
    static func tidy(_ x: Double) -> Double { (x * 10000).rounded() / 10000 }
}

struct GoalFacts: Codable, Equatable {
    struct Exam: Codable, Equatable { var id: String; var name: String; var day: Int }
    struct Study: Codable, Equatable { var day: Int; var subject: String; var hours = 0.0; var lectures = 0.0 }
    struct Subject: Codable, Equatable, Identifiable { var id: String; var name: String }
    var exams: [Exam] = []
    var study: [Study] = []
    var subjects: [Subject] = []
    var week: [Double]?
    var studyHours = 0.0
    var lecture = 2.0
    var weekStart = 2
}

struct GoalTime {
    var week = Array(repeating: 3.0, count: 7)
    var said = false
    var days: [Int: Double] = [:]
    var keep = false
    var offs = Set<Int>()

    mutating func take(_ e: GoalEvent) {
        let f = e.fields
        if e.kind == "off" {
            guard let d = f["day"]?.day else { return }
            let end = min(f["to"]?.day ?? d, d + 370)
            if end >= d {
                if f["on"] == .flag(false) { offs.subtract(d...end) } else { offs.formUnion(d...end) }
            }
            return
        }
        if case .list(let a) = f["week"], a.count == 7 {
            let hours = a.compactMap(\.value).filter { (0...24).contains($0) }
            if hours.count == 7 { week = hours; said = true }
        }
        if let day = f["day"]?.day, let h = f["hours"] { days[day] = h.value.flatMap { (0...24).contains($0) ? $0 : nil } }
        if case .flag(let b) = f["keep"] { keep = b }
    }

    func free(_ d: Int) -> Double { offs.contains(d) ? 0 : min(960, ((days[d] ?? week[GoalDay.weekday(d) - 1]) * 60).rounded()) }

    func changes(from old: GoalTime, day: Int?) -> [GoalFields] {
        var lines: [GoalFields] = []
        if week != old.week || (day == nil && !old.said) {
            lines.append(["kind": .text("time"), "week": .list(week.map(GoalValue.number))])
        }
        if let day {
            if days[day] != old.days[day] {
                lines.append(["kind": .text("time"), "day": .date(day), "hours": days[day].map(GoalValue.number) ?? .null])
            }
        } else {
            if keep != old.keep { lines.append(["kind": .text("time"), "keep": .flag(keep)]) }
        }
        for on in [true, false] {
            let changed = (on ? offs.subtracting(old.offs) : old.offs.subtracting(offs)).sorted()
            var i = 0
            while i < changed.count {
                let a = changed[i]
                while i + 1 < changed.count && changed[i + 1] == changed[i] + 1 && changed[i] < a + 370 { i += 1 }
                lines.append(["kind": .text("off"), "day": .date(a), "to": .date(changed[i]), "on": .flag(on)])
                i += 1
            }
        }
        return lines
    }
}

enum GoalUnit: String, CaseIterable {
    case pages, lectures, hours, weekly, money, done

    func minutes(_ lecture: Double) -> Double {
        switch self {
        case .pages: return 3
        case .lectures: return lecture * 60
        case .hours, .done: return 60
        case .weekly: return 45
        case .money: return 0
        }
    }
}

struct Goal: Identifiable {
    struct Step: Identifiable { var id: String; var name = ""; var done: Int?; var gone = false }
    struct Did: Identifiable { var id: String; var day: Int; var amount: Double }

    let id: String
    var born: Int?
    var start: Int { born ?? 0 }
    var name = "", why = ""
    var unit = GoalUnit.done
    var target: Double?, end: Int?, subject: String?, part: String?
    var rest = 0, minutes: Double?, most: Double?, days: [Int]?, auto = false
    var steps: [Step] = [], dids: [Did] = [], corrections: [String: Double] = [:]
    var sleeps: [Range<Int>] = [], wakes: [Int] = [], naps: [Range<Int>] = []
    var dropped = false
    var byDay: [Int: Double] = [:]
    var today = 0.0, done = 0.0, whole: Double?, left: Double?, usual: Double?, minutesEach = 0.0
    var doneOn: Int?, until: Int?, weekOf: Double?, weekDone = 0.0
    var pressure = 0.0
    var state = "on", wants = 0.0, tap = 0.0
    var inStudy: Bool { auto && subject != nil }
    var span: Int {
        guard let end else { return 3 }
        let length = end - start + 1
        return length <= 10 ? 0 : length <= 45 ? 1 : length <= 135 ? 2 : 3
    }

    mutating func take(_ e: GoalEvent) {
        let f = e.fields, day = f["day"]?.day
        func words(_ key: String, _ length: Int) -> String? {
            guard let s = f[key]?.string else { return nil }
            return String(decoding: s.trimmingCharacters(in: .whitespacesAndNewlines).utf16.prefix(length), as: UTF16.self)
        }
        func number(_ key: String, _ max: Double, _ old: Double?) -> Double? {
            if f[key] == .null { return nil }
            guard let n = f[key]?.value, n > 0, n <= max else { return old }
            return n
        }
        switch e.kind {
        case "goal", "change":
            if e.kind == "goal", born == nil { born = day }
            if let s = words("name", 200), !s.isEmpty { name = s }
            if let u = f["unit"]?.string.flatMap(GoalUnit.init(rawValue:)) { unit = u }
            target = number("target", 1e9, target)
            if f["due"] == .null || f["due"]?.day != nil { end = f["due"]?.day }
            if f["subject"] == .null { subject = nil }
            if let s = words("subject", 80), !s.isEmpty { subject = s }
            if f["part"] == .null { part = nil }
            if let p = f["part"]?.string, ["study", "body", "faith", "people", "money", "self"].contains(p) { part = p }
            why = words("why", 600) ?? why
            if let n = f["rest"]?.value, (0...90).contains(n), n.rounded() == n { rest = Int(n) }
            minutes = number("minutes", 6000, minutes)
            most = number("most", 960, most)
            if f["days"] == .null { days = nil }
            if case .list(let a) = f["days"] {
                let l = (1...7).filter { a.contains(.number(Double($0))) }
                if !l.isEmpty { days = l.count == 7 ? nil : l }
            }
            if case .flag(let b) = f["auto"] { auto = b }
        case "step":
            guard let id = f["step"]?.string, !id.isEmpty else { return }
            let i = steps.firstIndex { $0.id == id } ?? steps.count
            if i == steps.count { steps.append(Step(id: id)) }
            if let s = words("name", 200), !s.isEmpty { steps[i].name = s }
            if f["done"] != nil { steps[i].done = f["done"]?.day }
            if case .flag(let b) = f["gone"] { steps[i].gone = b }
        case "did":
            guard let n = f["amount"]?.value else { return }
            if let of = f["of"]?.string, !of.isEmpty { corrections[of] = max(0, n) }
            else if let day, n > 0 { dids.append(Did(id: e.id, day: day, amount: n)) }
        case "sleep":
            if let day, (f["until"]?.day ?? .max) > day { sleeps.append(day..<(f["until"]?.day ?? .max)) }
        case "wake":
            guard let day else { return }
            for i in sleeps.indices where sleeps[i].contains(day) { sleeps[i] = sleeps[i].lowerBound..<day }
            wakes.append(day)
        case "drop": dropped = day != nil
        case "back": dropped = false
        default: break
        }
    }

    func awake(_ a: Int, _ b: Int) -> Int {
        guard b >= a else { return 0 }
        return naps.reduce(b - a + 1) { n, r in n - max(0, min(b + 1, r.upperBound) - max(a, r.lowerBound)) }
    }

    mutating func stand(_ day: Int, _ time: GoalTime, _ facts: GoalFacts) {
        var amounts: [Int: Double] = [:]
        func put(_ d: Int, _ n: Double) { amounts[d] = GoalDay.tidy((amounts[d] ?? 0) + n) }
        steps.removeAll { $0.gone || $0.name.isEmpty }
        for i in dids.indices {
            let x = dids[i], amount = corrections[x.id] ?? x.amount
            dids[i].amount = amount
            if amount > 0 { put(min(x.day, day), amount) }
        }
        if auto, unit == .hours || unit == .lectures {
            for x in facts.study where x.day >= start && x.day <= day && (subject == nil || subject == x.subject) {
                let n = unit == .hours ? x.hours : x.lectures
                if n > 0 { put(x.day, n) }
            }
        }
        if unit == .done {
            let over = amounts.keys.min()
            target = Double(max(1, steps.count))
            amounts.removeAll()
            if let over { put(over, target! - Double(steps.filter { ($0.done ?? .max) <= over }.count)) }
            for s in steps {
                if let d = s.done, d <= (over ?? .max) { put(min(d, day), 1) }
            }
        }
        byDay = amounts.filter { $0.value > 0 }
        let dates = byDay.keys.sorted()
        done = GoalDay.tidy(dates.reduce(0.0) { $0 + byDay[$1]! })
        today = byDay[day] ?? 0
        let recent = dates.filter { $0 < day }.suffix(7).compactMap { byDay[$0] }.sorted()
        usual = recent.isEmpty ? nil : recent[recent.count / 2]
        minutesEach = minutes ?? unit.minutes(facts.lecture)

        var breaks = sleeps + time.offs.map { $0..<($0 + 1) }
        let nap = sleeps.first { $0.contains(day) }
        var examEnd: Int?
        if rest > 0 {
            for x in facts.exams.sorted(by: { $0.day < $1.day }) {
                let a = x.day - rest, b = wakes.filter { $0 >= a && $0 <= x.day }.min() ?? x.day + 1
                breaks.append(a..<b)
                if examEnd == nil, (a..<b).contains(day) { examEnd = b }
            }
        }
        until = nap?.upperBound ?? examEnd
        if until == Int.max { until = nil }
        for r in breaks.sorted(by: { $0.lowerBound < $1.lowerBound }) where !r.isEmpty {
            if let last = naps.last, last.upperBound >= r.lowerBound {
                naps[naps.count - 1] = last.lowerBound..<max(last.upperBound, r.upperBound)
            } else { naps.append(r) }
        }

        let all = end.map { awake(start, $0) }
        whole = target
        let remaining = end.map { awake(day, $0) } ?? 0
        if unit == .weekly {
            whole = nil
            if let target {
                if let all { whole = max(1, (target * Double(all) / 7).rounded()) }
                let from = GoalDay.week(day, facts.weekStart), a = max(start, from), b = min(from + 6, end ?? .max)
                let count = awake(a, b)
                let of = (target * Double(count) / 7).rounded()
                weekOf = of
                if from <= b { for d in from...b { weekDone += byDay[d] ?? 0 } }
                pressure = min(2, (of - weekDone) / Double(max(1, awake(day, b))))
                let before = floor(of * Double(awake(a, day - 1)) / Double(max(1, count)))
                if weekDone < of, max(of - Double(awake(day, b)), before) > weekDone { state = "behind" }
                let expected = (of * Double(awake(a, day)) / Double(max(1, count))).rounded()
                if weekDone < of, today == 0, awake(day, day) > 0,
                   of - weekDone >= Double(awake(day, b)) || weekDone < expected { wants = 1 }
            }
        }
        left = whole.map { max(0, GoalDay.tidy($0 - done)) }
        if let total = whole, (left ?? 1) <= 1e-6 {
            var n = 0.0
            doneOn = dates.first { n += byDay[$0]!; return n >= total - 1e-6 }
        } else if unit == .weekly, let end, end < day { doneOn = end }
        let grain = unit == .money ? max(1, (whole ?? 0) / 100) : unit == .hours ? 0.25 : 1
        if unit != .weekly {
            func line(_ d: Int) -> Double? {
                guard let total = whole, let all, let end else { return nil }
                if d < start { return 0 }
                if d >= end || all == 0 { return total }
                return total * Double(awake(start, d)) / Double(all)
            }
            let want = (line(day) ?? done) - done
            if (line(day - 1) ?? done) - done >= grain { state = "behind" }
            else if -want >= grain { state = "ahead" }
            else if whole == nil { state = "open" }
            if awake(day, day) > 0 {
                let each = remaining > 0 ? ((left ?? 0) + today) / Double(remaining) : usual ?? (left ?? 0) / 7
                let least = unit == .money ? max(grain, (usual ?? (whole ?? 0) / 20) * 0.9) : grain
                let share = min(want, min(unit == .money ? .infinity : each, (usual ?? .infinity) * 2) - today)
                if unit == .done && whole == 1 { wants = (end ?? .max) <= day + 2 ? 1 : 0 }
                else if want >= least, share > 0, today == 0 || share >= least { wants = share }
            }
        }
        // The amount field still has a suggestion when the plan asks for nothing.
        let fallback = unit == .pages ? 10.0 : unit == .money ? (whole ?? 1000) / 20 : 1.0
        let x = wants > 0 ? wants : usual ?? fallback
        var step = unit == .hours ? 0.25 : 1.0
        if unit == .pages && x > 30 { step = 5 }
        if unit == .money && x >= 100 { step = pow(10, floor(log10(x)) - 1) }
        tap = GoalDay.tidy(min(left ?? .infinity, max(step, ceil(x / step - 1e-6) * step)))
        if wants > 0 { wants = tap }
        if dropped { state = "dropped" }
        else if doneOn != nil { state = "done" }
        else if nap != nil { state = "later" }
        else if examEnd != nil { state = "exam" }
        else if let end, end < day { state = "late" }
        guard !dropped, doneOn == nil, nap == nil, examEnd == nil else { return }
        if unit != .weekly {
            if state == "late" { pressure = 2 }
            else if let days = daysAtPace(day, dates) { pressure = min(2, days / Double(max(1, remaining))) }
            else { pressure = state == "behind" ? 1.2 : 0.8 }
            if let end { pressure += 1 / Double(1 + max(0, end - day)) }
        }
        if subject != nil || part == "study", facts.exams.contains(where: { $0.day >= day && $0.day - day <= 21 }) { pressure += 2 }
    }

    /// Only a steady enough pace can decide which goal comes first.
    private func daysAtPace(_ day: Int, _ dates: [Int]) -> Double? {
        let quiet = unit == .money ? 35 : unit == .done ? 28 : 14
        guard let left, left > 0, dates.count >= 3, awake((dates.last ?? start) + 1, day) < quiet else { return nil }
        let first = min(start, dates.first ?? start)
        var days: [Double] = []
        var d = today > 0 ? day : day - 1
        while d >= first && days.count < 400 {
            if let n = byDay[d] { days.append(n) }
            else if d > first && awake(d, d) > 0 { days.append(0) }
            d -= 1
        }
        guard days.filter({ $0 > 0 }).count >= 3 else { return nil }
        let weights = days.indices.map { pow(0.5, Double($0) / 21) }
        let total = weights.reduce(0, +)
        let per = days.indices.reduce(0.0) { $0 + days[$1] * weights[$1] } / total
        let size = total * total / weights.reduce(0.0) { $0 + $1 * $1 }
        let variance = days.indices.reduce(0.0) { sum, i in
            let delta = days[i] - per
            return sum + weights[i] * (delta * delta)
        } / total * (size / max(1, size - 1))
        let vary = max(variance, (0.35 * per) * (0.35 * per)), n = left / per
        let off = 1.28 * (1 + 2 / size) * sqrt(n * vary + n * n * vary / size) / per / n
        return n <= 1100 && off <= 1.1 ? n : nil
    }

    func event(_ kind: String, _ fields: GoalFields = [:]) -> GoalFields {
        fields.merging(["goal": .text(id), "kind": .text(kind)]) { _, new in new }
    }

    /// Leave everything he did not touch to the other device.
    private var editable: GoalFields {
        let timed = unit != .hours && unit != .money
        let counts = inStudy && (unit == .hours || unit == .lectures)
        return ["name": .text(name.trimmed), "unit": .text(unit.rawValue), "why": .text(why.trimmed),
                "target": unit == .done ? .null : target.map(GoalValue.number) ?? .null,
                "due": end.map(GoalValue.date) ?? .null, "subject": subject.map(GoalValue.text) ?? .null,
                "part": part.map(GoalValue.text) ?? .null, "rest": .number(Double(rest)), "auto": .flag(counts),
                "minutes": timed ? .number(minutes ?? minutesEach) : .null, "most": most.map(GoalValue.number) ?? .null,
                "days": days.map { .list($0.map { .number(Double($0)) }) } ?? .null]
    }

    func changes(from old: Goal?, today: Int) -> [GoalFields] {
        var lines: [GoalFields] = []
        if let old {
            let was = old.editable
            let changed = editable.filter { was[$0.key] != $0.value }
            if !changed.isEmpty { lines.append(event("change", changed)) }
        } else {
            var fields = editable
            fields["day"] = .date(today)
            lines.append(event("goal", fields))
        }
        for s in steps {
            let before = old?.steps.first { $0.id == s.id }
            let key = GoalValue.text(s.id)
            if s.gone {
                if before != nil { lines.append(event("step", ["step": key, "gone": .flag(true)])) }
                continue
            }
            if before == nil { lines.append(event("step", ["step": key, "name": .text(s.name)])) }
            if before?.done != s.done { lines.append(event("step", ["step": key, "done": s.done.map(GoalValue.date) ?? .null])) }
        }
        return lines
    }

    func tick(_ step: Step, _ day: Int) -> GoalFields {
        event("step", ["step": .text(step.id), "done": step.done == nil ? .date(day) : .null])
    }

    func undo(_ did: Did) -> GoalFields { event("did", ["of": .text(did.id), "amount": .number(0)]) }

    func turn(_ day: Int) -> GoalFields? {
        if inStudy { return nil }
        if today > 0 && wants == 0 {
            if let x = dids.last(where: { $0.day == day && $0.amount > 0 }) { return undo(x) }
            if unit == .done, let s = steps.last(where: { $0.done == day }) { return tick(s, day) }
            return nil
        }
        if unit == .done, let s = steps.first(where: { $0.done == nil }) { return tick(s, day) }
        return event("did", ["day": .date(day), "amount": .number(unit == .done ? 1 : tap)])
    }

    func skip(_ day: Int) -> GoalFields { event("sleep", ["day": .date(day), "until": .date(day + 1)]) }
}

struct Goals {
    let today: Int
    var last: Int64 = 0
    var time = GoalTime()
    var on: [Goal] = [], later: [Goal] = [], done: [Goal] = [], dropped: [Goal] = []
    let plan: GoalPlan
    var first: Goal? {
        guard !time.offs.contains(today) else { return nil }
        return on.filter { $0.state != "exam" && $0.wants > 0 }.min { a, b in
            if a.pressure != b.pressure { return a.pressure > b.pressure }
            if a.end != b.end { return (a.end ?? .max) < (b.end ?? .max) }
            return a.id.utf16.lexicographicallyPrecedes(b.id.utf16)
        }
    }

    /// Leave studying and today's first goal alone. Waiting only helps if the limit is not the obstacle.
    var load: (id: String, wait: Goal?)? {
        let short = plan.order.filter { plan.by[$0]?.fits == false }
        guard let id = short.first(where: { plan.by[$0]?.ways != nil }) ?? short.first,
              let row = plan.by[id], let goal = on.first(where: { $0.id == id }) else { return nil }
        if row.ways?.most != nil { return (id, nil) }
        let last = max(goal.end ?? today + 6, today + 6), start = first?.id
        var minutes: [String: Double] = [:]
        for day in plan.days where day.id <= last {
            for item in day.items { minutes[item.id, default: 0] += item.minutes }
        }
        func keep(_ g: Goal) -> Bool { g.part == "faith" || g.part == "people" }
        let others = on.filter { g in
            g.id != id && g.id != start && g.subject == nil && g.part != "study" && (minutes[g.id] ?? 0) > 0
        }.sorted { a, b in
            if keep(a) != keep(b) { return !keep(a) }
            if a.end != b.end { return (a.end ?? .max) > (b.end ?? .max) }
            if minutes[a.id] != minutes[b.id] { return minutes[a.id]! > minutes[b.id]! }
            return a.id.utf16.lexicographicallyPrecedes(b.id.utf16)
        }
        guard let head = others.first else { return (id, nil) }
        let choices = others.filter { keep($0) == keep(head) }
        let enough = choices.first { minutes[$0.id]! >= row.short }
        return (id, enough ?? choices.max { minutes[$0.id]! < minutes[$1.id]! })
    }

    var daily: [Goal] {
        on.filter { $0.state != "exam" && ($0.wants > 0 || $0.today > 0) } + done.filter { $0.today > 0 && $0.doneOn == today }
    }

    init(_ events: [GoalEvent], today: Int, facts: GoalFacts, trial: Bool = false) {
        self.today = today
        if let week = facts.week, week.count == 7 { time.week = week }
        var goals: [String: Goal] = [:]
        for (e, ms) in GoalEvent.ordered(events) {
            last = max(last, ms)
            if e.kind == "time" || e.kind == "off" { time.take(e); continue }
            guard let id = e.fields["goal"]?.string, !id.isEmpty else { continue }
            goals[id, default: Goal(id: id)].take(e)
        }
        var all: [Goal] = []
        for var g in goals.values where g.born != nil && !g.name.isEmpty {
            g.stand(today, time, facts)
            all.append(g)
        }
        all.sort { a, b in
            if a.span != b.span { return a.span < b.span }
            if a.end != b.end { return (a.end ?? .max) < (b.end ?? .max) }
            if a.start != b.start { return a.start < b.start }
            return a.id.utf16.lexicographicallyPrecedes(b.id.utf16)
        }
        for g in all {
            switch g.state {
            case "later": later.append(g)
            case "done": done.append(g)
            case "dropped": dropped.append(g)
            default: on.append(g)
            }
        }
        done.sort { ($0.doneOn ?? 0) > ($1.doneOn ?? 0) }
        plan = GoalPlan(on, today: today, time: time, facts: facts, trial: trial)
        for i in on.indices {
            let n = plan.by[on[i].id]?.now ?? 0
            on[i].wants = n
            if n > 0 { on[i].tap = GoalDay.tidy(min(n, on[i].left ?? .infinity)) }
        }
    }

    struct Week: Identifiable {
        let goal: Goal
        let done: Double
        let of: Double?
        let over: Bool
        var id: String { goal.id }
    }

    /// Replay the first morning once for each start day. Skipping today cannot shrink the week.
    func weekGoals(_ events: [GoalEvent], facts: GoalFacts) -> [Week] {
        let from = GoalDay.week(today, facts.weekStart)
        let before = events.compactMap { e -> GoalEvent? in
            var f = e.fields
            if let day = f["day"]?.day, day >= from {
                if e.kind == "did", f["of"]?.string == nil { return nil }
                if e.kind == "sleep", let until = f["until"]?.day, until - day <= 1 { return nil }
            }
            if e.kind == "step", let d = f["done"]?.day, d >= from { f["done"] = nil }
            return GoalEvent(f)
        }
        var plans: [Int: GoalPlan] = [:], out: [Week] = []
        let active = on + later.filter { ($0.until ?? .max) <= from + 7 } + done.filter { ($0.doneOn ?? .min) >= from }
        for g in active {
            let n = GoalDay.tidy((from...today).reduce(0.0) { $0 + (g.byDay[$1] ?? 0) })
            var of = g.weekOf ?? g.target ?? 0
            if g.unit != .weekly {
                let d = max(from, min(g.start, today))
                if plans[d] == nil {
                    var first = facts
                    first.study.removeAll { $0.day >= d }
                    plans[d] = Goals(before, today: d, facts: first, trial: true).plan
                }
                let amounts = plans[d]?.by[g.id]?.amounts ?? [:]
                of = GoalDay.tidy((from...(from + 6)).reduce(0.0) { $0 + (amounts[$1] ?? 0) })
            }
            if n > 0 || of > 0 { out.append(Week(goal: g, done: n, of: of > 0 ? of : nil, over: of > 0 && n >= of - 1e-6)) }
        }
        func place(_ w: Week) -> Int { (plan.order.firstIndex(of: w.id) ?? 98) + 1 }
        return out.sorted { a, b in
            if a.over != b.over { return !a.over }
            if place(a) != place(b) { return place(a) < place(b) }
            return a.id.utf16.lexicographicallyPrecedes(b.id.utf16)
        }
    }
}
