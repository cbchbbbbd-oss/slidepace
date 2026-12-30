import Foundation

/// The two budgets on a day are separate. A goal counted from lectures uses only lecture time.
struct GoalPlan {
    struct Item: Identifiable, Codable, Equatable {
        var id: String
        var amount: Double
        var minutes: Double
    }

    final class Day: Identifiable {
        let id: Int
        let free: Double, study: Double, open: Double
        var room: Double, within: Double, slack = 15.0
        var items: [Item] = []
        var used = 0.0
        var left: Double { max(0, open - used) }

        init(_ d: Int, time: GoalTime, facts: GoalFacts) {
            id = d
            free = time.free(d)
            let n = time.offs.contains(d) ? 0 : min(960, (facts.studyHours * 60).rounded())
            study = time.keep ? min(free, n) : n
            open = time.keep ? free - study : free
            room = open
            within = study
        }

        func pool(_ g: Goal) -> Double { g.inStudy ? within : room }
        func base(_ g: Goal) -> Double { g.inStudy ? study : open }
        func roomFor(_ g: Goal) -> Double { max(0, min(g.limit, pool(g))) }

        func give(_ g: Goal, _ amount: Double, _ minutes: Double) {
            let rest = pool(g) - minutes
            if rest < 0 { slack = max(0, slack + rest) }
            if g.inStudy { within = max(0, rest) } else { room = max(0, rest) }
            if let i = items.firstIndex(where: { $0.id == g.id }) {
                items[i].amount = GoalDay.tidy(items[i].amount + amount)
                items[i].minutes = (items[i].amount * max(0.1, g.minutesEach)).rounded()
            } else {
                items.append(Item(id: g.id, amount: GoalDay.tidy(amount), minutes: minutes.rounded()))
            }
        }
    }

    struct Ways: Equatable, Codable {
        var later: Int?
        var most: Double?
        var less: Double?
    }

    struct Row {
        private(set) var amounts: [Int: Double] = [:]
        private var order: [Int] = []
        var share = 0.0, now = 0.0, minutes = 0.0, perDay = 0.0
        var ends: Int?, spare: Int?
        var short = 0.0, lack = 0.0
        var late = false, fits = true
        var ways: Ways?

        /// A rounding remainder can add an earlier day last. Sum in the laptop's insertion order.
        mutating func give(_ d: Int, _ n: Double) {
            if amounts[d] == nil { order.append(d) }
            amounts[d] = GoalDay.tidy((amounts[d] ?? 0) + n)
        }

        mutating func tell(_ g: Goal, _ today: Int, open: Bool = false, mine: [Day] = [], need: Double = 0) {
            share = amounts[today] ?? 0
            now = GoalDay.tidy(max(0, share - g.today))
            minutes = (share * g.minutesEach).rounded()
            let last = amounts.keys.max()
            if g.unit != .weekly && !open && short == 0 { ends = last }
            fits = short == 0 && !(g.unit == .money && lack != 0)
            short = short.rounded()
            if !amounts.isEmpty {
                perDay = order.reduce(0.0) { $0 + amounts[$1]! } / Double(amounts.count)
            }
            if let end = g.end, let last, short == 0, !mine.isEmpty {
                var n = 0.0, first = last
                for x in mine {
                    n += max(0, min(g.limit, x.pool(g) + (amounts[x.id] ?? 0) * g.minutesEach))
                    if n >= need { first = x.id; break }
                }
                spare = max(0, end - first)
            }
        }
    }

    let days: [Day]
    let order: [String]
    var by: [String: Row] = [:]
    static let ahead = 400

    init(_ goals: [Goal], today: Int, time: GoalTime, facts: GoalFacts, trial: Bool) {
        let length = min(Self.ahead, max(35, (goals.compactMap(\.end).max() ?? today) - today + 8))
        days = (0..<length).map { Day(today + $0, time: time, facts: facts) }
        let near = facts.exams.contains { $0.day >= today && $0.day - today <= 21 }
        func rank(_ g: Goal) -> Int {
            if g.unit == .weekly { return 0 }
            if g.end == nil { return 3 }
            return near && (g.subject != nil || g.part == "study") ? 1 : 2
        }
        let rows = goals.filter { $0.state != "open" || $0.most != nil || $0.usual != nil }.sorted { a, b in
            if rank(a) != rank(b) { return rank(a) < rank(b) }
            if a.end != b.end { return (a.end ?? .max) < (b.end ?? .max) }
            if a.start != b.start { return a.start < b.start }
            return a.id.utf16.lexicographicallyPrecedes(b.id.utf16)
        }
        order = rows.map(\.id)
        for g in rows {
            let row: Row
            switch g.unit {
            case .weekly: row = weekly(g, today, facts.weekStart)
            case .money: row = money(g, today)
            default: row = spread(g, today)
            }
            by[g.id] = row
        }
        let automatic = Set(rows.filter(\.inStudy).map(\.id))
        for x in days { x.used = x.items.filter { !automatic.contains($0.id) }.reduce(0.0) { $0 + $1.minutes } }
        if trial { return }
        for g in rows.filter({ by[$0.id]?.fits == false }).prefix(3) where g.unit != .weekly && g.unit != .money {
            if let row = by[g.id] {
                let ways = Self.ways(g, row, goals, today, time, facts)
                by[g.id]?.ways = ways
            }
        }
    }

    /// Take the fullest available days first, avoiding consecutive days when possible.
    private func weekly(_ g: Goal, _ today: Int, _ weekStart: Int) -> Row {
        let each = g.minutesEach
        var row = Row(), i = 0
        while i < min(days.count, 35) {
            let from = days[i].id, first = GoalDay.week(from, weekStart)
            let end = min(first + 6, g.end ?? .max)
            var week: [Day] = [], k = i
            while k < days.count && days[k].id <= first + 6 {
                if days[k].id <= end && g.opens(days[k].id) { week.append(days[k]) }
                k += 1
            }
            var done = 0.0
            if first < today { for d in first..<today { done += g.byDay[d] ?? 0 } }
            let all = Double(max(0, 7 - max(0, g.start - first))), target = g.target ?? 0
            let want = max(0, min(Double(week.count), i == 0 ? (target * all / 7).rounded() - done : target))
            var taken = Set<Int>()
            for _ in 0..<Int(ceil(want)) {
                let said = week.first { $0.id == today && g.today > 0 && !taken.contains($0.id) }
                func score(_ x: Day) -> Double {
                    let adjacent = taken.contains(x.id - 1) || taken.contains(x.id + 1)
                    return min(3, x.pool(g) / max(1, each)) - (adjacent ? 3 : 0) - Double(x.id - from) * 0.01
                }
                let fits = week.filter { !taken.contains($0.id) && $0.pool(g) >= each }
                guard let x = said ?? fits.max(by: { score($0) < score($1) }) else { row.lack += 1; continue }
                taken.insert(x.id)
                x.give(g, 1, each)
                row.give(x.id, 1)
            }
            i = k
        }
        row.short = row.lack * each
        row.tell(g, today)
        return row
    }

    private func money(_ g: Goal, _ today: Int) -> Row {
        var row = Row()
        guard let left = g.morning, left > 0, let end = g.end else { return row }
        var weeks: [Day] = []
        for x in days where x.id <= max(end, today) && g.opens(x.id) {
            if let previous = weeks.last, x.id - previous.id < 7 { continue }
            weeks.append(x)
        }
        let step: Double = left >= 1000 ? 10 : left >= 100 ? 5 : 1
        var given = 0.0
        for (i, x) in weeks.enumerated() {
            let upTo = i == weeks.count - 1 ? left : min(left, (left * Double(i + 1) / Double(weeks.count) / step).rounded() * step)
            let n = GoalDay.tidy(upTo - given)
            if n > 0 { given = upTo; row.give(x.id, n); x.give(g, n, 0) }
        }
        if weeks.isEmpty { row.lack = left }
        row.tell(g, today)
        return row
    }

    private func spread(_ g: Goal, _ today: Int) -> Row {
        let each = max(0.1, g.minutesEach), piece = g.piece
        let late = (g.end ?? today) < today, end = late ? today + 13 : (g.end ?? today + days.count - 1)
        let mine = days.filter { $0.id <= end && g.opens($0.id) }
        var row = Row()
        let small = max(piece, ceil(15 / each / piece) * piece)
        guard let left = g.morning, g.end != nil else {
            let a = min(g.most ?? g.usual.map { max(15, $0 * each) } ?? max(each * piece, 30), 960)
            var rest = (g.morning ?? .infinity) * each, owed = 0.0
            for x in mine {
                if rest <= 1e-6 { break }
                owed += min(x.roomFor(g), a, rest - owed)
                let full = floor(owed / each / small + 1e-6) * small
                let n = min(rest / each, full > 0 ? full : rest - owed < 1e-6 ? rest / each : 0)
                guard n > 0 else { continue }
                let whole = rest / each - n < piece ? rest / each : n
                if whole * each > x.roomFor(g) + x.slack { continue }
                x.give(g, whole, whole * each)
                row.give(x.id, whole)
                rest -= whole * each
                owed = 0
            }
            row.tell(g, today, open: rest > 1e-6 && g.left != nil)
            return row
        }

        // Find the same fraction of each day's budget, allowing for days already nearly full.
        let need = left * each, most = mine.reduce(0.0) { $0 + $1.roomFor(g) }
        guard need > 1e-6 else { return row }
        var k = 1.0
        if most > need {
            var a = 0.0, b = 1.0
            for _ in 0..<40 {
                k = (a + b) / 2
                let n = mine.reduce(0.0) { $0 + min($1.roomFor(g), k * $1.base(g)) }
                if n < need { a = k } else { b = k }
            }
            k = b
        }
        let chunk = need / Double(mine.count) >= 15 ? piece : min(left, small)
        let goal = min(left, most / each)
        var sum = 0.0, given = 0.0
        for (i, x) in mine.enumerated() {
            sum += min(x.roomFor(g), k * x.base(g)) / each
            let upTo = i == mine.count - 1 ? goal : min(goal, (sum / chunk + 0.02).rounded() * chunk)
            var n = GoalDay.tidy(upTo - given)
            if n * each > x.roomFor(g) + x.slack { n = floor((x.roomFor(g) + 1e-6) / each / piece) * piece }
            if n <= 0 || (g.unit != .pages && n < piece - 1e-6) { continue }
            let tail = left - given - n
            if tail < piece * 0.999 && tail > 0 && (left - given) * each <= x.roomFor(g) + x.slack { n = left - given }
            given += n
            row.give(x.id, n)
            x.give(g, n, n * each)
        }

        // Rounding can leave a piece out. Try the earliest room, then the longest day for a few minutes.
        func more(_ x: Day, _ n: Double) {
            x.give(g, n, n * each)
            row.give(x.id, n)
            given = GoalDay.tidy(given + n)
        }
        for x in mine {
            if left - given < 1e-6 { break }
            let has = (row.amounts[x.id] ?? 0) * each
            let room = min(g.limit - has, x.pool(g))
            let n = min(left - given, floor((room + 1e-6) / each / piece) * piece)
            if n > 0 { more(x, GoalDay.tidy(n)) }
        }
        let rest = GoalDay.tidy(left - given)
        if rest > 0, rest * each <= 5, !row.amounts.isEmpty, let x = mine.max(by: { $0.free < $1.free }) { more(x, rest) }
        row.lack = GoalDay.tidy(left - given)
        row.short = row.lack * each
        row.late = late
        row.tell(g, today, mine: mine, need: need)
        return row
    }

    /// A suggestion must fit when all the other goals are laid out again too.
    private static func ways(_ g: Goal, _ row: Row, _ goals: [Goal], _ today: Int, _ time: GoalTime, _ facts: GoalFacts) -> Ways {
        guard let end = g.end, let left = g.left, let whole = g.whole else { return Ways() }
        func fits(_ change: (inout Goal) -> Void) -> Bool {
            var other = g
            change(&other)
            let all = goals.map { $0.id == g.id ? other : $0 }
            return GoalPlan(all, today: today, time: time, facts: facts, trial: true).by[g.id]?.fits ?? true
        }
        func least(_ from: Int, _ top: Int, _ works: (Int) -> Bool) -> Int? {
            var no = from, step = 1, yes = min(top, from + 1)
            while !works(yes) {
                if yes >= top { return nil }
                no = yes
                step *= 2
                yes = min(top, no + step)
            }
            while yes - no > 1 {
                let m = (no + yes) / 2
                if works(m) { yes = m } else { no = m }
            }
            return yes
        }
        var result = Ways()
        let cut = Int(ceil(row.lack / g.piece - 1e-6)), most = Int(floor((left - g.piece) / g.piece))
        if g.unit != .done, cut <= most {
            let count = least(cut - 1, most) { n in
                fits {
                    $0.left = GoalDay.tidy(left - Double(n) * g.piece)
                    $0.whole = GoalDay.tidy(whole - Double(n) * g.piece)
                }
            }
            if let count {
                let less = whole - Double(count) * g.piece
                if less >= whole / 3 { result.less = GoalDay.tidy(less) }
            }
        }
        result.later = least(max(end, today), today + ahead - 9) { d in fits { $0.end = d } }
        if let cap = g.most {
            result.most = least(Int(floor(cap / 5)), 96) { n in fits { $0.most = Double(n * 5) } }.map { Double($0 * 5) }
        }
        return result
    }
}

private extension Goal {
    var piece: Double {
        if unit == .lectures { return (most ?? .infinity) < minutesEach / 2 ? 0.1 : 0.5 }
        return unit == .hours ? 0.25 : 1
    }
    var limit: Double { most.map { max($0, piece * minutesEach) } ?? .infinity }
    var morning: Double? { left.map { GoalDay.tidy($0 + today) } }
    func opens(_ d: Int) -> Bool { !naps.contains { $0.contains(d) } && (days?.contains(GoalDay.weekday(d)) ?? true) }
}
