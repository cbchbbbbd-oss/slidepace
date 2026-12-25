import Foundation

/// The time a book is about: a week from Monday to Sunday, a month, or a year.
struct ReviewPeriod: Hashable, Identifiable {
    enum Kind: String, CaseIterable, Identifiable {
        case week, month, year
        var id: String { rawValue }
        var unit: Calendar.Component { self == .week ? .weekOfYear : self == .month ? .month : .year }
    }
    let kind: Kind
    let start: Date
    let end: Date

    /// Weeks begin on Monday here, whatever the iPad says.
    static var calendar: Calendar {
        var c = AppCalendar.current
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }

    init(_ kind: Kind, containing date: Date) {
        let i = Self.calendar.dateInterval(of: kind.unit, for: date)!
        self.kind = kind
        start = i.start
        end = i.end
    }

    var interval: DateInterval { DateInterval(start: start, end: end) }
    var previous: ReviewPeriod { ReviewPeriod(kind, containing: start.addingTimeInterval(-3600)) }
    var next: ReviewPeriod { ReviewPeriod(kind, containing: end.addingTimeInterval(3600)) }
    func isOver(_ now: Date = Date()) -> Bool { now >= end }
    var days: Int { Self.calendar.dateComponents([.day], from: start, to: end).day ?? 7 }

    var id: String { "\(kind.rawValue)-\(AppSettings.dayStamp(start))" }
    init?(id: String) {
        let p = id.split(separator: "-", maxSplits: 1).map(String.init)
        guard p.count == 2, let k = Kind(rawValue: p[0]), let d = AppSettings.date(from: p[1]) else { return nil }
        self.init(k, containing: d.addingTimeInterval(3600))
    }

    var number: Int { Self.calendar.component(kind == .week ? .weekOfYear : kind == .month ? .month : .year, from: start.addingTimeInterval(kind == .week ? 3 * 86400 : 0)) }
    var year: Int { Self.calendar.component(kind == .week ? .yearForWeekOfYear : .year, from: start.addingTimeInterval(3 * 86400)) }

    /// "Week 52", "December", "2026".
    var title: String {
        switch kind {
        case .week: return Lang.f("Week %@", Fmt.num(number))
        case .month: return Lang.date("LLLL", start)
        case .year: return Fmt.num(year)
        }
    }
    /// "21 – 27 December 2026", "2026", "the whole year".
    var dates: String {
        let last = end.addingTimeInterval(-3600), cal = Self.calendar
        switch kind {
        case .week:
            let same = cal.component(.month, from: start) == cal.component(.month, from: last)
            return Lang.span(same ? Fmt.num(cal.component(.day, from: start)) : Lang.date("d MMMM", start), Lang.date("d MMMM yyyy", last))
        case .month: return Fmt.num(year)
        case .year: return Lang.span(Lang.date("d MMMM", start), Lang.date("d MMMM", last))
        }
    }

    /// Every period of this kind with something in it, the newest first. The one that is on comes too.
    @MainActor static func all(_ kind: Kind, store: Store, now: Date = Date()) -> [ReviewPeriod] {
        guard let first = store.sessions.map(\.startedAt).min() else { return [] }
        let days = store.daySeconds().filter { $0.value >= 60 }.keys
        var out: [ReviewPeriod] = [], p = ReviewPeriod(kind, containing: now)
        while p.end > first, out.count < 600 {
            if days.contains(where: { $0 >= p.start && $0 < p.end }) { out.append(p) }
            p = p.previous
        }
        return out
    }
}

/// Everything a book tells, counted once.
struct Review {
    struct Share: Identifiable { var id: UUID; var name: String; var color: Int; var seconds: Double; var sessions: Int; var slides: Int; var before: Double }
    struct Day: Identifiable { var date: Date; var seconds: Double; var top: UUID?; var id: Date { date } }
    struct Sitting { var seconds: Double; var date: Date; var subject: String; var id: UUID }
    enum Bird: String { case rooster, sun, moon, owl }
    struct Record: Identifiable { var picture: String; var title: String; var value: String; var id: String { title } }

    let period: ReviewPeriod
    let now: Date
    /// It is not over yet.
    var soFar: Bool { !period.isOver(now) }

    var seconds = 0.0
    /// The period before it (up to the same moment, while this one is still on).
    var before = 0.0
    var sessions = 0
    var slides = 0
    var days: [Day] = []
    var best: Day?
    var subjects: [Share] = []
    var hours = [Double](repeating: 0, count: 24)
    var longest: Sitting?
    var stops: StopInsight
    var cups = 0
    var cupDays: [Date: Int] = [:]
    var finished: [PlannedLesson] = []
    var awards: [UnlockedAchievement] = []
    var trees = 0
    /// Longest run of days inside it, and the run it ended with.
    var streak = 0
    var goalDays = 0
    var ways: [(way: StudyWay, seconds: Double)] = []
    var records: [Record] = []
    var words: [(date: Date, text: String)] = []
    /// How much faster (below 0) or slower a slide went than before, in the main subject.
    var pace: Double?
    /// What waits in the next period: lectures by day.
    var ahead: [(day: Date, count: Int)] = []
    var exam: (name: String, days: Int)?
    /// The parts of a longer period: weeks of a month, months of a year.
    var parts: [(title: String, seconds: Double)] = []

    var studied: Int { days.filter { $0.seconds >= 60 }.count }
    /// Days that have come so far.
    var past: Int { soFar ? min(period.days, max(1, (ReviewPeriod.calendar.dateComponents([.day], from: period.start, to: now).day ?? 0) + 1)) : period.days }
    var perDay: Double { seconds / Double(max(1, past)) }
    var change: Double { seconds - before }
    var isEmpty: Bool { seconds < 60 }
    /// The three hours in a row with the most study.
    var peak: Int { (0..<24).max { a, b in three(a) < three(b) } ?? 20 }
    private func three(_ h: Int) -> Double { (0..<3).reduce(0) { $0 + hours[(h + $1) % 24] } }
    var peakShare: Double { let all = hours.reduce(0, +); return all > 0 ? three(peak) / all : 0 }
    var bird: Bird {
        let all = max(1, hours.reduce(0, +)), night = ([22, 23, 0, 1, 2, 3].reduce(0) { $0 + hours[$1] }) / all, dawn = ((4..<9).reduce(0) { $0 + hours[$1] }) / all
        if night >= 0.34 { return .owl }
        if dawn >= 0.25 { return .rooster }
        return (6..<15).contains(peak) ? .sun : .moon
    }

    @MainActor init(period: ReviewPeriod, now: Date) {
        self.period = period
        self.now = now
        stops = StopInsight(sessions: [])
    }
}

extension Store {
    /// The period, told in numbers.
    func review(_ p: ReviewPeriod, now: Date = Date()) -> Review {
        let cal = ReviewPeriod.calendar, i = p.interval
        var r = Review(period: p, now: now)
        let buckets = hourBuckets(calendar: cal)
        // hours belong to the day they were studied on, also when a session passed midnight
        var days: [Date: [UUID: Double]] = [:], all: [Date: Double] = [:]
        for (h, by) in buckets {
            let d = cal.startOfDay(for: h), sum = by.values.reduce(0, +)
            all[d, default: 0] += sum
            guard h >= i.start, h < i.end else { continue }
            r.hours[cal.component(.hour, from: h)] += sum
            for (id, s) in by { days[d, default: [:]][id, default: 0] += s }
        }
        var d = i.start
        while d < i.end {
            let by = days[d] ?? [:]
            r.days.append(Review.Day(date: d, seconds: by.values.reduce(0, +), top: by.max { $0.value < $1.value }?.key))
            d = cal.date(byAdding: .day, value: 1, to: d) ?? i.end
        }
        r.seconds = r.days.reduce(0) { $0 + $1.seconds }
        r.best = r.days.filter { $0.seconds >= 60 }.max { $0.seconds < $1.seconds }

        let last = p.previous, upTo = r.soFar ? min(last.end, last.start.addingTimeInterval(now.timeIntervalSince(p.start))) : last.end
        var earlier: [UUID: Double] = [:]
        for (h, by) in buckets where h >= last.start && h < upTo { for (id, s) in by { earlier[id, default: 0] += s } }
        r.before = earlier.values.reduce(0, +)

        let mine = sessions.filter { $0.startedAt >= i.start && $0.startedAt < i.end }
        r.sessions = Set(mine.map { $0.sitting?.id ?? $0.id }).count
        func pages(_ s: StudySession) -> Int { s.shares.reduce(0) { $0 + ($1.pages ?? 0) } }
        r.slides = mine.reduce(0) { $0 + pages($1) }
        var sums: [UUID: Double] = [:]
        for by in days.values { for (id, s) in by { sums[id, default: 0] += s } }
        r.subjects = sums.map { id, s in
            let own = mine.filter { $0.subjectID == id }
            return Review.Share(id: id, name: displayName(id, fallback: own.first?.subjectName ?? "?"), color: colorIndex(for: id), seconds: s, sessions: own.count, slides: own.reduce(0) { $0 + pages($1) }, before: earlier[id] ?? 0)
        }.sorted { ($0.seconds, $1.name) > ($1.seconds, $0.name) }
        if let s = mine.max(by: { $0.sittingSeconds < $1.sittingSeconds }) { r.longest = Review.Sitting(seconds: s.sittingSeconds, date: s.startedAt, subject: s.shownSubject, id: s.id) }
        r.stops = StopInsight(sessions: mine)

        r.cupDays = coffeeByDay(calendar: cal).filter { $0.key >= i.start && $0.key < i.end && $0.value > 0 }
        r.cups = r.cupDays.values.reduce(0, +)
        r.finished = lessons.filter { $0.counts && ($0.doneAt.map { $0 >= i.start && $0 < i.end } ?? false) }.sorted { $0.doneAt! < $1.doneAt! }
        // challenges of a day are many; the book keeps what is rare
        r.awards = achievements.filter { a in a.date >= i.start && a.date < i.end && !a.key.hasPrefix(Quest.prefix) && !["lesson-done", "daily-challenge", "quest-day"].contains(a.key) }
        r.trees = mine.reduce(0) { n, s in n + (s.source == .forest ? (s.withered ? 0 : 1) : sync.forestPushed[s.id]?.count ?? 0) }
        let inside = Dictionary(uniqueKeysWithValues: r.days.map { ($0.date, $0.seconds) })
        r.streak = longestStreak(days: inside)
        let goal = AppSettings.shared.dailyGoalSeconds
        r.goalDays = r.days.filter { $0.seconds >= goal }.count
        var ways: [String: Double] = [:]
        for s in mine { let l = StudyWay.read(s.method); for w in l { ways[w.name, default: 0] += s.activeSeconds / Double(l.count) } }
        r.ways = ways.compactMap { n, s in StudyWay.read(n).first.map { ($0, s) } }.sorted { $0.1 > $1.1 }
        r.words = mine.filter { !$0.note.trimmed.isEmpty && $0.source != .forest }.map { ($0.startedAt, $0.note.trimmed) }.sorted { $0.0 < $1.0 }

        // the pace of the main subject against everything before
        if let main = r.subjects.first(where: { $0.slides >= 10 }) {
            func rate(_ l: [StudySession]) -> Double? {
                let s = l.filter { $0.subjectID == main.id }.flatMap(\.shares).filter { ($0.pages ?? 0) > 0 }, n = s.reduce(0) { $0 + ($1.pages ?? 0) }
                return n >= 10 ? s.reduce(0) { $0 + $1.seconds } / Double(n) : nil
            }
            if let a = rate(mine), let b = rate(sessions.filter { $0.startedAt < i.start }) { r.pace = a / b - 1 }
        }

        // records count only when there is something to beat
        let old = all.filter { $0.key < i.start }
        if old.filter({ $0.value >= 600 }).count >= 5 {
            if let b = r.best, b.seconds > (old.values.max() ?? 0) { r.records.append(.init(picture: "trophy", title: Lang.t("The best day ever"), value: Fmt.duration(b.seconds))) }
            if let l = r.longest, l.seconds > sessions.filter({ $0.startedAt < i.start }).map(\.sittingSeconds).max() ?? 0 { r.records.append(.init(picture: "shoe", title: Lang.t("The longest sitting ever"), value: Fmt.duration(l.seconds))) }
            let more = ReviewPeriod.all(p.kind, store: self, now: i.start.addingTimeInterval(-1)).map { q in all.filter { $0.key >= q.start && $0.key < q.end }.values.reduce(0, +) }
            if more.count >= 2, r.seconds > (more.max() ?? 0) {
                r.records.append(.init(picture: "crown", title: Lang.t(p.kind == .week ? "The best week ever" : p.kind == .month ? "The best month ever" : "The best year ever"), value: Fmt.duration(r.seconds)))
            }
            let slides = Dictionary(grouping: sessions) { cal.startOfDay(for: $0.startedAt) }.mapValues { $0.reduce(0) { $0 + pages($1) } }
            if let top = slides.filter({ $0.key >= i.start && $0.key < i.end }).values.max(), top >= 20, top > slides.filter({ $0.key < i.start }).values.max() ?? 0 {
                r.records.append(.init(picture: "rocket", title: Lang.t("Most slides in a day"), value: Fmt.num(top)))
            }
        }

        // what waits
        let n = p.next, from = AppSettings.dayStamp(max(n.start, r.soFar ? now : n.start)), to = AppSettings.dayStamp(n.start.addingTimeInterval(Double(min(7, n.days)) * 86400))
        let due = Dictionary(grouping: lessons.filter { $0.committeeID == currentCommitteeID && $0.counts && !$0.isDone && ($0.day.map { $0 >= from && $0 < to } ?? false) }) { $0.day! }
        r.ahead = due.compactMap { k, v in AppSettings.date(from: k).map { ($0, v.count) } }.sorted { $0.0 < $1.0 }
        if let c = currentCommittee, let left = c.daysToExam(from: max(now, i.end.addingTimeInterval(-1))), left >= 0 { r.exam = (c.name, left) }

        if p.kind != .week {
            var q = ReviewPeriod(p.kind == .month ? .week : .month, containing: i.start)
            while q.start < i.end {
                let sum = r.days.filter { $0.date >= q.start && $0.date < q.end }.reduce(0) { $0 + $1.seconds }
                r.parts.append((p.kind == .month ? q.title : Lang.date("LLL", q.start), sum))
                q = q.next
            }
        }
        return r
    }
}

// MARK: The newspaper

/// A headline and what stands under it.
struct Story: Identifiable, Equatable {
    var head: String
    var text: String
    var picture: String
    /// How much of a story it is: the biggest goes on top.
    var weight: Double
    var id: String { head }
}

extension Review {
    private var main: Share? { subjects.first }
    /// A day as it is written in a sentence: "Tuesday", in a longer period "Tuesday, 15 December".
    func day(_ d: Date) -> String { Lang.date(period.kind == .week ? "EEEE" : "EEEE, d MMMM", d) }
    var span: String { Lang.t(period.kind == .week ? "week" : period.kind == .month ? "month" : "year") }

    /// The stories of this period, the biggest first.
    @MainActor var stories: [Story] {
        var l: [Story] = []
        func add(_ weight: Double, _ picture: String, _ head: String, _ text: String...) { l.append(Story(head: head, text: text.filter { !$0.isEmpty }.joined(separator: " "), picture: picture, weight: weight)) }
        guard !isEmpty else {
            return [Story(head: Lang.t("Silence in the library"), text: Lang.t("Not a page was turned. The chair is still warm from last time, and the lamp is waiting."), picture: "candle", weight: 1)]
        }
        if let b = best {
            let record = records.contains { $0.picture == "trophy" }, who = b.top.flatMap { t in subjects.first { $0.id == t }?.name } ?? ""
            add(record ? 10 : 5.5, "trophy", record ? Lang.f("%@ breaks every record", day(b.date)) : Lang.f("%@ carries the %@", day(b.date), span),
                Lang.f("%@ of study in one day%@.", Fmt.duration(b.seconds), record ? Lang.t(", more than ever before") : ""),
                who.isEmpty ? "" : Lang.f("Most of it belonged to %@.", who),
                studied > 1 ? Lang.f("The other days brought %@ on average.", Fmt.duration((seconds - b.seconds) / Double(studied - 1))) : "")
        }
        if before >= 1800 {
            let up = change >= 0, share = Int((abs(change) / before * 100).rounded())
            add(share >= 25 ? 7 : 3.5, up ? "peak" : "moon", up ? (share >= 60 ? Lang.t("Hours go through the roof") : Lang.t("The hours are rising")) : (share >= 40 ? Lang.f("A quiet %@", span) : Lang.t("A little slower")),
                Lang.f("%@ in all, %@ %@ than the time before.", Fmt.duration(seconds), Fmt.duration(abs(change)), Lang.t(up ? "more" : "less")),
                Lang.f("That is %@ a day.", Fmt.duration(perDay)))
        } else {
            add(4, "peak", Lang.f("%@ on the clock", Fmt.duration(seconds)), Lang.f("That is %@ a day, over %@ days of study.", Fmt.duration(perDay), Fmt.num(studied)))
        }
        if let m = main, subjects.count > 1 {
            let share = Int((m.seconds / seconds * 100).rounded()), second = subjects[1]
            add(share >= 45 ? 6.5 : 4.5, "medal", Lang.f("%@ takes the %@", m.name, span), Lang.f("%@, which is %@ of everything.", Fmt.duration(m.seconds), "\(share)%"), Lang.f("%@ came second with %@.", second.name, Fmt.duration(second.seconds)))
        }
        if let s = longest, s.seconds >= 45 * 60 {
            let record = records.contains { $0.picture == "shoe" }
            add(record ? 8 : s.seconds >= 9000 ? 6 : 3, "hourglass", s.seconds >= 7200 ? Lang.f("%@ without leaving the desk", Fmt.duration(s.seconds)) : Lang.t("The longest sitting"),
                Lang.f("It was %@, and the subject was %@.", day(s.date), s.subject), s.seconds >= 7200 ? "" : Lang.f("It lasted %@.", Fmt.duration(s.seconds)), stops.longestRun >= 1800 ? Lang.f("The longest stretch without a single stop: %@.", Fmt.duration(stops.longestRun)) : "")
        }
        switch bird {
        case .owl: add(4.2, "owl", Lang.t("The lamp burns late"), Lang.f("%@ of the work was done between %@ and %@.", "\(Int((peakShare * 100).rounded()))%", "\(peak):00", "\((peak + 3) % 24):00"), Lang.t("The neighbours report a light behind the curtain."))
        case .rooster: add(5, "rooster", Lang.t("Up before the rooster"), Lang.f("%@ of the work was done between %@ and %@.", "\(Int((peakShare * 100).rounded()))%", "\(peak):00", "\((peak + 3) % 24):00"), Lang.t("The rooster has asked for a later shift."))
        default: add(2, bird == .sun ? "sun" : "moon", Lang.f("The best hours: %@ to %@", "\(peak):00", "\((peak + 3) % 24):00"), Lang.f("%@ of the whole %@ fell into those three hours.", "\(Int((peakShare * 100).rounded()))%", span))
        }
        if stops.lost >= 600, let g = stops.groups.first(where: { $0.reason?.lost == true }), let reason = g.reason {
            add(stops.lost >= 3600 ? 6 : 4, "magnifier", Lang.f("%@ missing", Fmt.duration(stops.lost)), Lang.f("It slipped away in %@ stops.", Fmt.num(stops.groups.filter { $0.reason?.lost == true }.reduce(0) { $0 + $1.count })), Lang.f("The main suspect: %@.", reason.title))
        } else if stops.count > 0, stops.studied >= 3600, stops.perHour < 4 {
            add(4.4, "shield", Lang.t("Hardly a stop"), Lang.f("%@ of stops for each hour studied, no more.", Fmt.duration(max(60, stops.perHour * 60))), Lang.t("The chair has not complained."))
        }
        if cups >= 3 {
            let top = cupDays.max { ($0.value, $1.key) < ($1.value, $0.key) }
            add(cups >= 15 ? 4.6 : 3, "coffee", Lang.t("The coffee house is busy"), Lang.f("%@ cups were poured.", Fmt.num(cups)), top.map { $0.value > 1 ? Lang.f("%@ of them on %@.", Fmt.num($0.value), day($0.key)) : "" } ?? "")
        }
        if !finished.isEmpty {
            add(finished.count >= 5 ? 5.8 : 3.8, "notebook", finished.count == 1 ? Lang.t("A lecture laid to rest") : Lang.f("%@ lectures laid to rest", Fmt.num(finished.count)), Lang.f("Among them: %@.", Lang.list(finished.suffix(3).map(\.name))))
        }
        if streak >= 5 { add(streak >= 7 ? 5.2 : 3.4, "flame", Lang.f("%@ days without a gap", Fmt.num(streak)), Lang.t("Nobody has seen the flame go out.")) }
        let medals = awards.compactMap { AchievementInfo.info($0.key) }
        if !medals.isEmpty { add(medals.count >= 3 ? 5.4 : 4.1, "crown", Lang.t("Medals handed out"), Lang.f("Awarded: %@.", Lang.list(medals.prefix(4).map { Lang.t($0.title) }))) }
        if let p = pace, abs(p) >= 0.07, let m = subjects.first(where: { $0.slides >= 10 }) {
            add(abs(p) >= 0.2 ? 5.6 : 3.6, p < 0 ? "rocket" : "windmill", Lang.t(p < 0 ? "Slides fly by" : "Slides take their time"), Lang.f(p < 0 ? "A slide of %@ took %@ less time than usual." : "A slide of %@ took %@ more time than usual.", m.name, "\(Int((abs(p) * 100).rounded()))%"))
        }
        return l.sorted { $0.weight > $1.weight }
    }

    /// The small ads at the foot of the page.
    @MainActor var ads: [(head: String, text: String)] {
        var l: [(String, String)] = []
        if stops.lost >= 600 { l.append((Lang.t("Lost"), Lang.f("%@, last seen near a phone. The finder may keep it.", Fmt.duration(stops.lost)))) }
        if let w = stops.worstHours { l.append((Lang.t("Wanted"), Lang.f("One quiet hour between %@ and %@. Will pay in chocolate.", "\(w.from):00", "\((w.from + 3) % 24):00"))) }
        if cups >= 3 { l.append((Lang.t("For sale"), Lang.f("%@ empty cups, hardly used.", Fmt.num(cups)))) }
        if let free = days.first(where: { $0.seconds < 60 && $0.date < now }) { l.append((Lang.t("To let"), Lang.f("%@. Nobody has studied in it.", day(free.date)))) }
        if streak >= 3 { l.append((Lang.t("Found"), Lang.f("%@ days in a row. The owner refuses to put them down.", Fmt.num(streak)))) }
        if slides >= 50 { l.append((Lang.t("Moving house"), Lang.f("%@ slides, all of them now living in one head.", Fmt.num(slides)))) }
        if goalDays > 0 { l.append((Lang.t("Thanks"), Lang.f("To the %@ days that reached the goal. You know who you are.", Fmt.num(goalDays)))) }
        l.append((Lang.t("Lessons"), Lang.t("Sitting down and starting, for beginners. Every day, any hour.")))
        return Array(l.prefix(4))
    }

    /// A way to picture the hours. The same book always tells the same one.
    var picture: String {
        let hours = seconds / 3600, beats = Int(seconds / 60 * 70 / 1000) * 1000, all = [
            Lang.f("Your heart beat about %@ times meanwhile.", Lang.grouped(beats)),
            Lang.f("As long as %@ football matches.", Fmt.num(max(1, Int((hours / 1.5).rounded())))),
            Lang.f("You breathed in and out about %@ times over your slides.", Lang.grouped(Int(seconds / 60 * 14 / 1000) * 1000)),
            Lang.f("That is %@ of the time you were awake.", "\(max(1, Int((seconds / (Double(past) * 16 * 3600) * 100).rounded())))%"),
        ]
        return all[abs(period.number + period.kind.unitIndex) % all.count]
    }
}

private extension ReviewPeriod.Kind { var unitIndex: Int { self == .week ? 0 : self == .month ? 1 : 3 } }

extension Lang {
    /// Dates in a fixed order, day first, as books write them.
    static func date(_ pattern: String, _ d: Date) -> String {
        let f = DateFormatter()
        f.calendar = AppCalendar.current
        f.timeZone = .current
        f.locale = locale
        f.dateFormat = isArabic ? pattern.replacingOccurrences(of: ", ", with: " ") : pattern
        return f.string(from: d)
    }
    /// "A, B and C"
    static func list(_ l: [String]) -> String {
        guard l.count > 1 else { return l.first ?? "" }
        return isArabic ? l.map { "\u{2068}\($0)\u{2069}" }.joined(separator: " و") : l.dropLast().joined(separator: ", ") + " and " + l.last!
    }
    /// "21 – 27 December"
    static func span(_ a: String, _ b: String) -> String { isArabic ? "\u{2068}\(a)\u{2069} – \u{2068}\(b)\u{2069}" : "\(a) – \(b)" }
    /// 133,000
    static func grouped(_ n: Int) -> String {
        var out = "", s = String(abs(n))
        while s.count > 3 { out = "," + s.suffix(3) + out; s = String(s.dropLast(3)) }
        return (n < 0 ? "-" : "") + s + out
    }
}
