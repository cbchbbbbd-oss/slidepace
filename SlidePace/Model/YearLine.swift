import Foundation

/// The committees of the year on one line, from the first lecture of each to its exam: where you are in it, and what comes next. The laptop counts the same way (yearline.js).
struct YearPart: Identifiable, Equatable {
    var id: UUID
    var name: String
    var from: Date
    var to: Date
    /// To the exam; below zero when it is over.
    var days: Int
    /// How much of it is over.
    var share: Double
    var now: Bool

    static let back = 240, ahead = 330, most = 8, usual = 35

    static func gap(_ a: Date, _ b: Date) -> Int { Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0 }

    /// The earliest first. Nothing when there is only one.
    static func line(_ committees: [Committee], lessons: [PlannedLesson], current: UUID?, now: Date) -> [YearPart] {
        let cal = Calendar.current, today = cal.startOfDay(for: now)
        var first: [UUID: Date] = [:]
        for p in lessons where !p.dropped {
            guard let s = p.day, let d = AppSettings.date(from: s) else { continue }
            let day = cal.startOfDay(for: d)
            if let f = first[p.committeeID], f <= day { continue }
            first[p.committeeID] = day
        }
        var l: [(c: Committee, to: Date)] = committees.compactMap { c in c.examDate.map { (c: c, to: cal.startOfDay(for: $0)) } }
            .filter { gap(today, $0.to) >= -back && gap(today, $0.to) <= ahead }
            .sorted { $0.to != $1.to ? $0.to < $1.to : $0.c.name < $1.c.name }
        while l.count > most { if l[0].to < today { l.removeFirst() } else { l.removeLast() } }
        guard l.count > 1 else { return [] }
        var last: Date?
        return l.map { c, to in
            var from = first[c.id] ?? last ?? cal.date(byAdding: .day, value: -usual, to: to)!
            if let last, from < last { from = last }
            if from >= to { from = cal.date(byAdding: .day, value: -7, to: to)! }
            last = to
            return YearPart(id: c.id, name: c.name, from: from, to: to, days: gap(today, to), share: min(1, max(0, Double(gap(from, today)) / Double(gap(from, to)))), now: c.id == current)
        }
    }

    /// How wide each stands: by its days, but never so narrow that its name is lost.
    static func widths(_ l: [YearPart]) -> [Double] {
        let w = l.map { Double(max(21, gap($0.from, $0.to))) }, all = w.reduce(0, +)
        return w.map { $0 / all }
    }
}
