import Foundation

/// Three quiet views of your time: a day in cells of ten minutes, the year of study on one line, and the days to come by the work that stands on them.
/// Records are only read here. No clock is looked at and nothing is kept: the same records give the same on the laptop (windows/src/model/ledger.js).
enum Ledger {
    private static let cell = 600.0
    private static let small = 60.0
    /// A lecture whose end nobody wrote down.
    private static let lecture = 50.0 * 60

    // MARK: A day in cells

    /// Ten minutes of a day. Of two subjects in them the larger wins; `seconds` is all the time in them.
    struct Cell: Equatable {
        var subject: UUID?
        var seconds: Double
    }
    struct Share: Equatable {
        var subject: UUID?
        var seconds: Double
    }
    struct Side: Equatable {
        /// 144 of them. Less than a minute leaves one empty.
        var cells: [Cell?]
        var seconds: Double
        /// The biggest first.
        var subjects: [Share]
    }

    /// Cuts what lies in the day at every ten minutes of the clock on the wall.
    private static func cut(_ a: Date, _ b: Date, _ day: DateInterval, _ zone: TimeZone) -> [(cell: Int, seconds: Double)] {
        let till = min(b, day.end)
        var out: [(cell: Int, seconds: Double)] = [], t = max(a, day.start)
        while t < till {
            let wall = t.timeIntervalSinceReferenceDate + Double(zone.secondsFromGMT(for: t))
            let begins = (wall / cell).rounded(.down) * cell
            let e = min(till, t.addingTimeInterval(max(0.001, begins + cell - wall)))
            out.append((cellOf(t, zone), e.timeIntervalSince(t)))
            t = e
        }
        return out
    }

    /// Which of the 144 cells of its day a moment lies in.
    private static func cellOf(_ t: Date, _ zone: TimeZone) -> Int {
        let wall = t.timeIntervalSinceReferenceDate + Double(zone.secondsFromGMT(for: t))
        return Int((wall - (wall / 86400).rounded(.down) * 86400) / cell)
    }

    private static func lay(_ pieces: [(subject: UUID?, cell: Int, seconds: Double)]) -> Side {
        var cells = [[UUID?: Double]](repeating: [:], count: 144), by: [UUID?: Double] = [:]
        for p in pieces {
            cells[p.cell][p.subject, default: 0] += p.seconds
            by[p.subject, default: 0] += p.seconds
        }
        func most(_ m: [UUID?: Double]) -> [Share] {
            m.map { Share(subject: $0.key, seconds: $0.value) }.sorted { a, b in
                a.seconds != b.seconds ? a.seconds > b.seconds : (a.subject?.uuidString ?? "") < (b.subject?.uuidString ?? "")
            }
        }
        return Side(cells: cells.map { m in
            let all = m.values.reduce(0, +)
            return all < small ? nil : Cell(subject: most(m)[0].subject, seconds: all)
        }, seconds: by.values.reduce(0, +), subjects: most(by))
    }

    private static func whole(_ day: Date, _ cal: Calendar) -> DateInterval { DateInterval(start: day, end: cal.date(byAdding: .day, value: 1, to: day)!) }

    /// What you really studied on the day that begins at `day`. The stops are left out, and the hours come to what the statistics say.
    static func studied(on day: Date, sessions: [StudySession], calendar cal: Calendar = AppCalendar.current) -> Side {
        let range = whole(day, cal)
        var out: [(subject: UUID?, cell: Int, seconds: Double)] = []
        for s in sessions where s.activeSeconds > 0 && s.startedAt < range.end && max(s.startedAt, s.endedAt) >= range.start {
            let spans = s.spans, wall = spans.reduce(0) { $0 + $1.duration }
            guard wall > 0 else {
                if s.startedAt >= range.start { out.append((s.subjectID, cellOf(s.startedAt, cal.timeZone), s.activeSeconds)) }
                continue
            }
            let share = min(s.activeSeconds, wall) / wall
            for x in spans { for c in cut(x.start, x.end, range, cal.timeZone) { out.append((s.subjectID, c.cell, c.seconds * share)) } }
        }
        return lay(out)
    }

    /// One thing that was planned. Without a subject: the hours of the day, when no lecture was picked.
    struct Block: Equatable {
        var subject: UUID?
        var lesson: UUID?
        var start: Date
        var end: Date
    }
    struct Plan: Equatable {
        enum Source: String {
            /// What you took on for the day, one after the other from the moment you said so, with ten minutes between them, as it goes into the calendar.
            case day
            /// You took on nothing, so its lectures stand where the timetable has them.
            case timetable
        }
        /// nil: there is no plan.
        var source: Source?
        var blocks: [Block]
        var side: Side
    }

    /// `total` says how long a lecture takes in all.
    static func planned(on day: Date, challenges: [DailyChallenge], lessons: [PlannedLesson], sessions: [StudySession],
                        calendar cal: Calendar = AppCalendar.current, total: (PlannedLesson) -> Double) -> Plan {
        let name = stamp(day, cal), range = whole(day, cal), taken = challenges.first { $0.day == name }
        let blocks = taken.map { took($0, lessons: lessons, sessions: sessions, total: total) }
            ?? taught(on: day, lessons.filter { $0.day == name && $0.scheduled && $0.counts }, cal)
        return Plan(source: blocks.isEmpty ? nil : taken == nil ? .timetable : .day, blocks: blocks,
                    side: lay(blocks.flatMap { b in cut(b.start, b.end, range, cal.timeZone).map { (subject: b.subject, cell: $0.cell, seconds: $0.seconds) } }))
    }

    private static func took(_ c: DailyChallenge, lessons: [PlannedLesson], sessions: [StudySession], total: (PlannedLesson) -> Double) -> [Block] {
        let made = c.createdAt, minute = (made.timeIntervalSince1970 / 60).rounded(.down)
        var t = Date(timeIntervalSince1970: (minute / 15).rounded(.up) * 900)
        let list = c.lessonIDs.compactMap { id in lessons.first { $0.id == id } }.filter { p in p.counts && !(p.doneAt.map { $0 <= made } ?? false) }
        if list.isEmpty { return [Block(subject: nil, lesson: nil, start: t, end: t.addingTimeInterval(max(0.5, c.hours) * 3600))] }
        return list.map { p in
            // what had been studied of it before that moment
            let before = sessions.reduce(0.0) { sum, s in
                guard s.startedAt < made, s.subjectID == p.subjectID, s.committeeID == nil || s.committeeID == p.committeeID else { return sum }
                return sum + (s.share(of: p.name)?.seconds ?? 0)
            }
            let b = Block(subject: p.subjectID, lesson: p.id, start: t, end: t.addingTimeInterval(max(1, ((total(p) - before) / 900).rounded(.up)) * 900))
            t = b.end.addingTimeInterval(600)
            return b
        }
    }

    private static func taught(on day: Date, _ list: [PlannedLesson], _ cal: Calendar) -> [Block] {
        func at(_ clock: String) -> Date? {
            let m = ScheduleDates.minutes(clock)
            return cal.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: day)
        }
        return list.compactMap { p -> Block? in
            guard let start = p.start.flatMap(at) else { return nil }
            let end = p.end.flatMap(at) ?? start
            return Block(subject: p.subjectID, lesson: p.id, start: start, end: end > start ? end : start.addingTimeInterval(lecture))
        }
        .sorted { a, b in a.start != b.start ? a.start < b.start : (a.lesson?.uuidString ?? "") < (b.lesson?.uuidString ?? "") }
    }

    /// The hours of the day worth a row: from eight to ten in the evening, and further where anything lies.
    static func hours(_ sides: Side...) -> Range<Int> {
        let used = sides.flatMap { side in side.cells.indices.filter { side.cells[$0] != nil }.map { $0 / 6 } }
        return min(8, used.min() ?? 8)..<max(22, (used.max() ?? 0) + 1)
    }

    // MARK: The year on one line

    /// A committee, counted in days from the first of September. `to` is the day after its last one.
    struct Bar: Equatable, Identifiable {
        let id: UUID
        var from: Int
        var to: Int
        /// nil: it has no date, or lies in the next year.
        var exam: Int?
        var done: Int
        var total: Int
        var lane = 0
    }
    struct Year: Equatable {
        var start: Date
        var days: Int
        var today: Int
        var lanes: Int
        var bars: [Bar]
    }

    /// The year of a student begins with September.
    static func year(of now: Date, calendar cal: Calendar = AppCalendar.current) -> DateInterval {
        let y = cal.component(.year, from: now) - (cal.component(.month, from: now) < 9 ? 1 : 0)
        return DateInterval(start: cal.date(from: DateComponents(year: y, month: 9, day: 1))!, end: cal.date(from: DateComponents(year: y + 1, month: 9, day: 1))!)
    }

    /// Every committee begins with its first lecture, otherwise with its first session, and ends with the exam. Without a date of the exam it goes as far as anything is known of it,
    /// and the one you are in (`current`) at least to today.
    static func yearLine(now: Date, committees: [Committee], lessons: [PlannedLesson], sessions: [StudySession], current: UUID?,
                         calendar cal: Calendar = AppCalendar.current) -> Year {
        let y = year(of: now, calendar: cal), days = daysBetween(y.start, y.end, cal), today = daysBetween(y.start, now, cal)
        func at(_ d: Date) -> Int { daysBetween(y.start, d, cal) }
        var bars: [Bar] = [], ends: [Int] = []
        for c in committees {
            let mine = lessons.filter { $0.committeeID == c.id && $0.counts }
            let taught = mine.compactMap { $0.day.flatMap { date($0, cal) } }.map(at)
            let studied = sessions.filter { $0.committeeID == c.id }.map { at($0.startedAt) }
            let known = !taught.isEmpty ? taught : !studied.isEmpty ? studied : [at(c.createdAt)]
            let exam = c.examDate.map(at)
            let seen = known + studied
            let last = exam ?? max(seen.max()!, c.id == current ? today : seen[0])
            let from = min(last, known.min()!), to = last + 1
            guard to > 0, from < days else { continue }
            bars.append(Bar(id: c.id, from: from, to: to, exam: exam.flatMap { $0 < days ? $0 : nil }, done: mine.filter(\.isDone).count, total: mine.count))
        }
        bars.sort { a, b in a.to != b.to ? a.to < b.to : a.from != b.from ? a.from < b.from : a.id.uuidString < b.id.uuidString }
        for i in bars.indices {
            // what was begun before the last exam was over starts after it, unless most of it would be lost: then it stands below
            if let over = ends.first, over > bars[i].from, (bars[i].to - over) * 2 >= bars[i].to - bars[i].from { bars[i].from = over }
            let lane = ends.firstIndex { $0 <= bars[i].from } ?? ends.count
            if lane == ends.count { ends.append(bars[i].to) } else { ends[lane] = bars[i].to }
            bars[i].lane = lane
            bars[i].from = max(0, bars[i].from)
            bars[i].to = min(days, bars[i].to)
        }
        return Year(start: y.start, days: days, today: today, lanes: ends.count, bars: bars)
    }

    /// The names as they stand under their bars: of "Committee 303" and "Committee 304" the numbers are enough.
    static func brief(_ names: [String]) -> [String] {
        let cuts = names.map { n -> (head: Substring, number: Substring)? in
            guard let gap = n.lastIndex(of: " "), gap > n.startIndex, let first = n[n.index(after: gap)...].first, ("0"..."9").contains(first) else { return nil }
            return (n[..<gap], n[n.index(after: gap)...])
        }
        return names.indices.map { i in
            guard let mine = cuts[i], names.indices.contains(where: { $0 != i && cuts[$0]?.head == mine.head }) else { return names[i] }
            return String(mine.number)
        }
    }

    // MARK: What is coming

    struct Work: Equatable {
        var seconds: Double
        /// In the order of their hours.
        var lessons: [PlannedLesson]
    }
    struct Coming: Equatable {
        struct Day: Equatable {
            var date: Date
            var work: Work
            /// The committees whose exam it is.
            var exams: [UUID]
        }
        var days: [Day]
        var all: Work
        var heaviest: Date?
        /// Left over from before, or never given a day.
        var waiting: Work
    }

    /// The days after today: four weeks of them, or up to the last lecture or exam that is known, but no more than eight weeks.
    /// On a day stand the lectures that the timetable has there and that are not done yet; `left` says how long one of them still takes. With an exam its lectures are over too.
    static func ahead(now: Date, lessons: [PlannedLesson], committees: [Committee], calendar cal: Calendar = AppCalendar.current,
                      left: (PlannedLesson) -> Double) -> Coming {
        let today = cal.startOfDay(for: now)
        var exams: [UUID: Int] = [:]
        for c in committees { if let d = c.examDate { exams[c.id] = daysBetween(today, d, cal) } }
        let open = lessons.filter { $0.counts && !$0.isDone && (exams[$0.committeeID] ?? 0) >= 0 }
            .enumerated().sorted { a, b in (a.element.start ?? "", a.offset) < (b.element.start ?? "", b.offset) }
            .map { p in (lesson: p.element, on: p.element.day.flatMap { date($0, cal) }.map { daysBetween(today, $0, cal) }) }
        func work(_ keep: (Int?) -> Bool) -> Work {
            let l = open.filter { keep($0.on) }
            return Work(seconds: l.reduce(0) { $0 + left($1.lesson) }, lessons: l.map(\.lesson))
        }
        let n = min(56, max(28, exams.values.max() ?? 0, open.compactMap(\.on).max() ?? 0))
        let days = (1...n).map { i in
            Coming.Day(date: cal.date(byAdding: .day, value: i, to: today)!, work: work { $0 == i }, exams: committees.filter { exams[$0.id] == i }.map(\.id))
        }
        var top = days[0]
        for d in days where d.work.seconds > top.work.seconds { top = d }
        return Coming(days: days, all: Work(seconds: days.reduce(0) { $0 + $1.work.seconds }, lessons: days.flatMap(\.work.lessons)),
                      heaviest: top.work.seconds >= small ? top.date : nil, waiting: work { ($0 ?? -1) < 0 })
    }

    /// How dark a day is: all of it with a full day's work, nothing under a minute.
    static func shade(_ seconds: Double, full: Double) -> Double { seconds < small ? 0 : min(1, seconds / full) }

    // MARK: Days

    /// Whole days from the day of `a` to the day of `b`, whatever the clocks did in between.
    private static func daysBetween(_ a: Date, _ b: Date, _ cal: Calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }
    private static func stamp(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    private static func date(_ stamp: String, _ cal: Calendar) -> Date? {
        let p = stamp.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) : nil
    }
}
