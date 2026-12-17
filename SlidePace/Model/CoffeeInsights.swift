import Foundation

/// How studying goes in the hours after a coffee, compared with the same hours on days without one.
struct CoffeeInsight: Equatable {
    struct Slot: Equatable, Identifiable {
        let id: String          // morning, afternoon, evening, night
        let cups: Int
        let after: Double       // average study seconds in the window after a cup
        let baseline: Double?   // same time of day, days without coffee
        var change: Double? { baseline.flatMap { $0 > 60 ? (after - $0) / $0 : nil } }
    }
    let cups: Int
    let after: Double
    let baseline: Double?
    let slots: [Slot]
    /// After a coffee from 21:00 on: how long you usually kept studying.
    let lateKeepsGoing: Double?
    let lateCups: Int
    var change: Double? { baseline.flatMap { $0 > 60 ? (after - $0) / $0 : nil } }
    var best: Slot? { slots.filter { $0.cups >= 2 && $0.change != nil }.max { ($0.change ?? 0) < ($1.change ?? 0) } }

    static let window: TimeInterval = 3 * 3600
    static let minimumCups = 5
}

extension Store {
    /// Study seconds between two moments (a session's active time is spread evenly over its length).
    func studySeconds(from start: Date, to end: Date) -> Double {
        var total = 0.0
        for s in sessions where s.startedAt < end {
            let sEnd = max(s.endedAt, s.startedAt.addingTimeInterval(1))
            guard sEnd > start else { continue }
            let wall = sEnd.timeIntervalSince(s.startedAt)
            let overlap = min(sEnd, end).timeIntervalSince(max(s.startedAt, start))
            if overlap > 0 { total += min(s.activeSeconds, wall) * overlap / wall }
        }
        return total
    }

    /// The cups that still count (a −1 correction removes that day's latest cup).
    func countedCups(calendar cal: Calendar = AppCalendar.current) -> [Date] {
        var byDay: [Date: [CoffeeEntry]] = [:]
        for e in coffee { byDay[cal.startOfDay(for: e.date), default: []].append(e) }
        var out: [Date] = []
        for (_, list) in byDay {
            var plus = list.filter { $0.delta > 0 }.map(\.date).sorted()
            let minus = list.filter { $0.delta < 0 }.count
            plus.removeLast(min(minus, plus.count))
            out += plus
        }
        return out.sorted()
    }

    nonisolated static func slotName(hour: Int) -> String {
        switch hour {
        case 5..<12: return "morning"
        case 12..<17: return "afternoon"
        case 17..<21: return "evening"
        default: return "night"
        }
    }

    func coffeeInsight(now: Date = Date(), days: Int = 180) -> CoffeeInsight? {
        let cal = AppCalendar.current
        let since = cal.date(byAdding: .day, value: -days, to: cal.startOfDay(for: now))!
        let cups = countedCups(calendar: cal).filter { $0 >= since && $0.addingTimeInterval(CoffeeInsight.window) <= now }
        guard cups.count >= CoffeeInsight.minimumCups, let first = cups.first else { return nil }

        // days in the period with no coffee at all: the comparison
        let coffeeDays = Set(countedCups(calendar: cal).map { cal.startOfDay(for: $0) })
        var plainDays: [Date] = []
        var d = cal.startOfDay(for: first)
        let today = cal.startOfDay(for: now)
        while d < today {
            if !coffeeDays.contains(d) { plainDays.append(d) }
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        var baselineCache: [Int: Double] = [:]   // minute of the day → average
        func baseline(for cup: Date) -> Double? {
            guard !plainDays.isEmpty else { return nil }
            let c = cal.dateComponents([.hour, .minute], from: cup)
            let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0) / 30 * 30
            if let b = baselineCache[minute] { return b }
            let total = plainDays.reduce(0.0) { sum, day in
                let s = day.addingTimeInterval(Double(minute) * 60)
                return sum + studySeconds(from: s, to: s.addingTimeInterval(CoffeeInsight.window))
            }
            let b = total / Double(plainDays.count)
            baselineCache[minute] = b
            return b
        }

        var afters: [Double] = [], bases: [Double] = []
        var bySlot: [String: (n: Int, after: Double, base: Double, baseN: Int)] = [:]
        var lateKeeps: [Double] = []
        for cup in cups {
            let after = studySeconds(from: cup, to: cup.addingTimeInterval(CoffeeInsight.window))
            afters.append(after)
            let b = baseline(for: cup)
            if let b { bases.append(b) }
            let hour = cal.component(.hour, from: cup)
            let name = Store.slotName(hour: hour)
            var e = bySlot[name] ?? (0, 0, 0, 0)
            e.n += 1; e.after += after
            if let b { e.base += b; e.baseN += 1 }
            bySlot[name] = e
            if hour >= 21 || hour < 4 {
                // how long studying went on: the end of the last session that started within 6 hours
                let ends = sessions.filter { $0.startedAt >= cup.addingTimeInterval(-1800) && $0.startedAt < cup.addingTimeInterval(6 * 3600) }
                    .map { $0.endedAt }.max()
                lateKeeps.append(max(0, (ends ?? cup).timeIntervalSince(cup)))
            }
        }
        let slots = ["morning", "afternoon", "evening", "night"].compactMap { name -> CoffeeInsight.Slot? in
            guard let e = bySlot[name] else { return nil }
            return .init(id: name, cups: e.n, after: e.after / Double(e.n), baseline: e.baseN > 0 ? e.base / Double(e.baseN) : nil)
        }
        return CoffeeInsight(cups: cups.count, after: afters.reduce(0, +) / Double(afters.count),
                             baseline: bases.isEmpty ? nil : bases.reduce(0, +) / Double(bases.count),
                             slots: slots,
                             lateKeepsGoing: lateKeeps.isEmpty ? nil : lateKeeps.reduce(0, +) / Double(lateKeeps.count),
                             lateCups: lateKeeps.count)
    }
}
