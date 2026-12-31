import Foundation

/// What a day, a week and a year ago ask of him. Keep in step with windows/src/model/quests.js.
enum QuestSpan: String, CaseIterable {
    case day, week, month

    func range(at date: Date) -> DateInterval {
        let cal = AppCalendar.current
        switch self {
        case .day: return cal.dateInterval(of: .day, for: date)!
        case .week: return cal.dateInterval(of: .weekOfYear, for: date)!
        case .month: return cal.dateInterval(of: .month, for: date)!
        }
    }

    func key(at date: Date) -> String {
        (self == .day ? "" : rawValue + ":") + AppSettings.dayStamp(range(at: date).start)
    }
}

extension DailyChallenge {
    var span: QuestSpan { day.hasPrefix("week:") ? .week : day.hasPrefix("month:") ? .month : .day }
    var firstDay: String { span == .day ? day : String(day.dropFirst(span.rawValue.count + 1)) }

    var range: DateInterval? {
        guard let start = AppSettings.date(from: firstDay) else { return nil }
        // A saved week keeps its first day even if the setting changes.
        if span == .week, let end = AppCalendar.current.date(byAdding: .day, value: 7, to: start) {
            return DateInterval(start: start, end: end)
        }
        return span.range(at: start)
    }
}

extension Quest {
    static let prefix = "quest:"
    var recordKey: String { Quest.prefix + id }
    func recordKey(in c: DailyChallenge) -> String {
        c.span == .day ? recordKey : Quest.prefix + c.span.rawValue + "-" + id
    }

    // MARK: What they are called

    var image: String { Quest.look(kind).image }
    static func look(_ k: Kind) -> (title: String, image: String) {
        switch k {
        case .lessons: return ("Lectures done", "notebook")
        case .hours: return ("Hours done", "hourglass")
        case .countdown: return ("Straight to the bell", "alarm")
        case .bells: return ("Bell after bell", "alarm")
        case .subjects: return ("Well mixed", "brain")
        case .early: return ("Early start", "sun")
        case .slides: return ("Slides flipped", "exam")
        case .evening: return ("Evening shift", "moon")
        case .half: return ("Half before the afternoon", "sun")
        case .stretch: return ("In one go", "hourglass")
        case .sittings: return ("Sitting after sitting", "notebook")
        case .both: return ("Morning and evening", "sun")
        case .subject: return ("Not forgotten", "brain")
        case .questions: return ("Questions answered", "exam")
        case .more: return ("More than before", "medal")
        case .read: return ("A few pages", "books")
        case .pile: return ("The pile is smaller", "books")
        case .same: return ("On the very day", "calendar")
        case .beatSelf: return ("Better than a year ago", "trophy")
        case .days: return ("Day after day", "calendar")
        case .mornings: return ("Early mornings", "sun")
        case .evenings: return ("Evenings at the desk", "moon")
        case .best: return ("One big day", "medal")
        case .stretches: return ("Long breath", "hourglass")
        case .wins: return ("Whole days won", "trophy")
        case .weekend: return ("To the end of the week", "medal")
        case .finish: return ("Lectures finished", "notebook")
        }
    }

    @MainActor func title(in store: Store, challenge c: DailyChallenge) -> String {
        let n = Fmt.num(target), d = Fmt.duration(Double(target) * 60)
        func two(_ pair: String, _ many: @autoclosure () -> String) -> String { target == 2 ? Lang.t(pair) : many() }
        switch kind {
        case .lessons: return target == 1 ? Lang.t("Finish today's lecture") : two("Finish 2 lectures", Lang.f("Finish %@ lectures", n))
        case .hours: return Lang.f("Study %@", d)
        case .countdown: return Lang.f("One countdown of %@", d)
        case .bells: return two("Reach the bell twice", Lang.f("Reach the bell %@ times", n))
        case .subjects: return two("Study 2 subjects", Lang.f("Study %@ subjects", n))
        case .early: return Lang.f("%@ in the morning", d)
        case .slides: return Lang.f("Study %@ slides", n)
        case .evening: return Lang.f("%@ in the evening", d)
        case .half: return Lang.f("%@ before %@", d, "\(at ?? 0):00")
        case .stretch: return Lang.f("%@ in one go", d)
        case .sittings: return two("Sit down twice", Lang.f("Sit down %@ times", n))
        case .both: return Lang.t("Morning and evening")
        case .subject: return Lang.f("%@ of %@", d, of.map { store.displayName($0, fallback: "?") } ?? "?")
        case .questions: return Lang.f("%@ of questions", d)
        case .more: return Lang.t((self.each ?? 0) != 0 ? "More than last week" : "More than yesterday")
        case .read: return Lang.f("Read a book for %@", d)
        case .pile: return target == 1 ? Lang.t("One lecture off the pile") : two("Two lectures off the pile", Lang.f("%@ lectures off the pile", n))
        case .same: return Lang.t("Finish one of today's lectures today")
        case .beatSelf:
            switch c.span {
            case .day: return Lang.t("Beat this day a year ago")
            case .week: return Lang.t("Beat this week a year ago")
            case .month: return Lang.t("Beat this month a year ago")
            }
        case .days: return Lang.f("Study on %@ days", n)
        case .mornings: return two("Two early mornings", Lang.f("%@ early mornings", n))
        case .evenings: return two("Two evenings", Lang.f("%@ evenings", n))
        case .best: return Lang.f("One day of %@", d)
        case .stretches: return two("Two long stretches", Lang.f("%@ long stretches", n))
        case .wins: return two("Win two whole days", Lang.f("Win %@ whole days", n))
        case .weekend: return Lang.f("%@ on the last two days of the week", d)
        case .finish: return two("Finish 2 lectures", Lang.f("Finish %@ lectures", n))
        }
    }

    var detail: String {
        let e = Fmt.duration(Double(self.each ?? 0) * 60)
        switch kind {
        case .days: return Lang.f("%@ or more on each", e)
        case .stretches: return Lang.f("%@ or more without stopping", e)
        case .subjects: return (self.each ?? 0) != 0 ? Lang.f("%@ or more of each", e) : Lang.t("20 minutes or more of each")
        case .more, .beatSelf: return Lang.f("Then it was %@", Fmt.duration(Double(target - 1) * 60))
        case .lessons: return Lang.t("Picked to fit the hours you have")
        case .hours, .slides, .half, .best, .weekend: return Lang.t("All subjects together")
        case .countdown: return Lang.t("No stopping before the bell")
        case .bells: return Lang.t("Any length counts")
        case .early: return Lang.t("Between 5 and 12")
        case .evening: return Lang.t("After 18:00")
        case .stretch: return Lang.t("Without stopping")
        case .sittings: return Lang.t("30 minutes or more each time")
        case .both: return Lang.t("30 minutes of each")
        case .subject: return Lang.t("It has waited the longest")
        case .questions: return Lang.t("Marked as questions")
        case .read: return Lang.t("Any book from your library")
        case .pile: return Lang.t("From the days before")
        case .same: return Lang.t("While it is still fresh")
        case .mornings: return Lang.t("30 minutes before 10")
        case .evenings: return Lang.t("45 minutes after 18:00")
        case .wins: return Lang.t("Every challenge of the day")
        case .finish: return Lang.t("Any subject")
        }
    }

    var isTime: Bool {
        [.hours, .early, .evening, .half, .stretch, .subject, .questions, .more, .read, .beatSelf, .best, .weekend].contains(kind)
    }

    // MARK: Which ones a day or a week gets

    struct Standing {
        var day: Int
        var hour: Int
        var hours: Double
        var subjects: Int
        var pages = 0.0
        var left: UUID? = nil
        var asked = false
        var book = false
        var pile = 0
        var given = 0
        var lessons = 0
        var before = 0
    }

    static func luck(_ seed: Int, _ i: Int) -> UInt32 {
        var x = (UInt32(truncatingIfNeeded: seed) &* 7919) &+ ((UInt32(truncatingIfNeeded: i) &+ 1) &* 104729)
        x ^= x >> 15
        x = x &* 0x2c1b3c6d
        x ^= x >> 12
        x = x &* 0x297a2d39
        x ^= x >> 15
        return x
    }

    private static func five(_ v: Double) -> Int { max(5, Int((v / 5).rounded()) * 5) }
    private typealias Make = (Standing, Int) -> Quest?
    // The position in the list is part of the draw, even when the challenge cannot be given.
    private static let daily: [Make] = [
        { c, k in
            let limit = c.hours < 1.5 ? 25 : c.hours < 3 ? 45 : c.hours < 5 ? 90 : 120
            return c.hours >= 1 ? Quest(.countdown, min([45, 60, 90, 60, 120][k % 5], limit)) : nil
        },
        { c, k in Quest(.bells, c.hours >= 5 ? 3 + k % 2 : 2) },
        { c, _ in c.subjects >= 2 && c.hours >= 2 ? Quest(.subjects, c.hours >= 4 ? min(3, c.subjects) : 2) : nil },
        { c, k in c.hour < 10 ? Quest(.early, c.hours >= 5 ? [45, 60, 90][k % 3] : 30) : nil },
        { c, k in c.pages > 0 ? Quest(.slides, min(120, max(10, five(c.pages * [1, 1.1, 1.2][k % 3])))) : nil },
        { c, k in c.hour < 20 && c.hours >= 2 ? Quest(.evening, c.hours >= 5 ? [45, 60, 90][k % 3] : 30) : nil },
        { c, k in c.hour < 12 && c.hours >= 3 ? Quest(.half, five(c.hours * 30), at: 15 + k % 3) : nil },
        { c, k in c.hours >= 1.5 ? Quest(.stretch, c.hours >= 5 ? [50, 60, 75, 90][k % 4] : [30, 40, 45][k % 3]) : nil },
        { c, _ in c.hours >= 2 ? Quest(.sittings, c.hours >= 5 ? 4 : c.hours >= 3 ? 3 : 2) : nil },
        { c, _ in c.hour < 10 && c.hours >= 2 ? Quest(.both, 2) : nil },
        { c, k in c.left != nil && c.hours >= 1.5 ? Quest(.subject, c.hours >= 5 ? [45, 60, 90][k % 3] : 30, of: c.left) : nil },
        { c, k in c.asked ? Quest(.questions, c.hours >= 5 ? [30, 45, 60][k % 3] : 20) : nil },
        { c, _ in c.before >= 60 && Double(c.before) <= c.hours * 70 ? Quest(.more, c.before + 1) : nil },
        { c, k in c.book ? Quest(.read, [10, 15, 20][k % 3]) : nil },
        { c, _ in c.pile > c.lessons && c.hours >= 2 ? Quest(.pile, c.pile > 6 && c.hours >= 6 ? 2 : 1) : nil },
        { c, _ in c.given > 0 && c.hours >= 2 ? Quest(.same, 1) : nil },
    ]
    private static let weekly: [Make] = [
        { c, k in Quest(.days, 5 + k % 2, each: c.hours >= 25 ? 120 : 60) },
        { c, _ in Quest(.bells, min(24, max(3, Int((c.hours / 2.5).rounded())))) },
        { c, _ in c.pile > 2 ? Quest(.finish, min(12, c.pile, max(2, Int((c.hours / 4).rounded())))) : nil },
        { _, k in Quest(.mornings, 2 + k % 3) },
        { _, k in Quest(.evenings, 2 + k % 3) },
        { c, k in c.subjects >= 3 ? Quest(.subjects, min(3 + k % 3, c.subjects), each: 60) : nil },
        { c, _ in Quest(.best, min(10, max(1, Int((c.hours / 7 * 1.5).rounded()))) * 60) },
        { c, k in Quest(.stretches, c.hours >= 25 ? 4 + k % 3 : 2, each: [60, 75, 90][k % 3]) },
        { c, _ in c.pages > 0 ? Quest(.slides, min(600, max(30, five(c.pages * 1.1)))) : nil },
        { _, k in Quest(.wins, 2 + k % 2) },
        { c, _ in c.before >= 300 && Double(c.before) <= c.hours * 72 ? Quest(.more, c.before + 1, each: 7) : nil },
        { c, _ in Quest(.weekend, five(c.hours * 60 * 2 / 7)) },
        { c, _ in c.left != nil ? Quest(.subject, c.hours >= 25 ? 180 : 90, of: c.left) : nil },
        { c, _ in c.asked ? Quest(.questions, c.hours >= 25 ? 120 : 60) : nil },
        { c, _ in c.book ? Quest(.read, 60) : nil },
    ]

    private static func drawn(_ pool: [Make], _ c: Standing, excluding: Set<Kind>) -> [Quest] {
        var out: [(UInt32, Quest)] = []
        for (i, make) in pool.enumerated() {
            if let q = make(c, Int(luck(c.day, i + 100) >> 3)), !excluding.contains(q.kind) {
                out.append((luck(c.day, i), q))
            }
        }
        return out.sorted { $0.0 < $1.0 }.map { $0.1 }
    }

    static func pick(_ c: Standing, lately: Set<Kind> = [], old: [Quest]? = nil) -> [Quest] {
        var out: [Quest] = []
        if c.lessons > 0 { out.append(Quest(.lessons, c.lessons)) }
        out.append(Quest(.hours, max(30, Int((c.hours * 60).rounded()))))
        let kept = (old ?? []).filter { $0.kind != .lessons && $0.kind != .hours }
        if !kept.isEmpty { return out + kept }
        let fresh = drawn(daily, c, excluding: lately)
        let rest = drawn(daily, c, excluding: Set(fresh.map(\.kind)))
        return out + (fresh + rest).prefix(c.hours < 2 ? 2 : 3)
    }

    static func pickWeek(_ c: Standing, have: [Quest], count: Int) -> [Quest] {
        Array(drawn(weekly, c, excluding: Set(have.map(\.kind))).prefix(count))
    }
}

private extension StudySession {
    var isQuestions: Bool {
        (method ?? "").split(separator: ",").contains {
            let word = $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return word == "questions" || word == "أسئلة"
        }
    }

    var questSlides: Int { max(slides, pagesDone ?? 0) }
}

extension Store {
    // MARK: How much a day has to have

    func isClassDay(at date: Date = Date()) -> Bool {
        let stamp = AppSettings.dayStamp(date)
        return lessons.contains { $0.day == stamp && $0.scheduled && $0.counts }
    }

    func leastHours(at date: Date = Date(), settings: AppSettings? = nil) -> Double {
        let s = settings ?? AppSettings.shared
        return Double(isClassDay(at: date) ? s.classDayHours : s.dailyGoalHours)
    }

    // MARK: Where he stands

    /// What earns an award, hour by hour.
    func earnedHours() -> [Date: Double] {
        if let c = earnedCache, c.count == sessions.count { return c.hours }
        let hours = hourSeconds(matching: \.countsForAwards)
        earnedCache = (sessions.count, hours)
        return hours
    }

    func earnedMinutes(_ r: DateInterval, from: Int = 0, to: Int = 24) -> Double {
        let cal = AppCalendar.current
        var seconds = 0.0
        for (h, v) in earnedHours() where h >= r.start && h < r.end {
            let hour = cal.component(.hour, from: h)
            if hour >= from && hour < to { seconds += v }
        }
        return seconds / 60
    }

    /// What follows without a gap is one stretch, counted on the day it began.
    private func stretches(in r: DateInterval) -> [Double] {
        var spans: [DateInterval] = []
        for s in sessions where s.endedAt >= r.start && s.startedAt < r.end && s.source != .manual && !s.withered && s.countsForAwards {
            if s.source == .forest { spans.append(DateInterval(start: s.startedAt, duration: max(0, s.activeSeconds))) }
            else { spans += s.spans }
        }
        var runs: [DateInterval] = []
        for s in spans.sorted(by: { $0.start < $1.start }) {
            if let last = runs.last, s.start.timeIntervalSince(last.end) <= 5 {
                runs[runs.count - 1] = DateInterval(start: last.start, end: max(last.end, s.end))
            } else { runs.append(s) }
        }
        return runs.filter { $0.start >= r.start && $0.start < r.end }.map { $0.duration / 60 }
    }

    /// In the unit of the challenge's target. The end of a span belongs to the next one.
    func progress(_ q: Quest, in c: DailyChallenge, now: Date = Date()) -> Double {
        guard let r = c.range else { return 0 }
        let cal = AppCalendar.current
        func inside(_ t: Date) -> Bool { t >= r.start && t < r.end }
        func list() -> [StudySession] { sessions.filter { $0.countsForAwards && inside($0.startedAt) } }
        func days() -> [Double] {
            var minutes: [Date: Double] = [:]
            for (h, v) in earnedHours() where inside(h) { minutes[cal.startOfDay(for: h), default: 0] += v / 60 }
            return Array(minutes.values)
        }
        func some(_ from: Int, _ to: Int, _ least: Double) -> Double {
            var d = r.start, n = 0.0
            while d < r.end {
                let day = QuestSpan.day.range(at: d)
                if earnedMinutes(day, from: from, to: to) >= least { n += 1 }
                d = day.end
            }
            return n
        }
        func done(_ keep: (PlannedLesson, Date) -> Bool) -> Double {
            Double(lessons.filter { p in
                guard p.counts, let t = p.doneAt, inside(t) else { return false }
                return keep(p, t)
            }.count)
        }
        switch q.kind {
        case .lessons:
            let picked = c.lessonIDs.compactMap { lesson($0) }.filter(\.counts)
            return picked.allSatisfy(\.isDone) ? Double(q.target) : Double(picked.filter(\.isDone).count)
        case .hours, .beatSelf, .more: return earnedMinutes(r)
        case .early: return earnedMinutes(r, from: 5, to: 12)
        case .evening: return earnedMinutes(r, from: 18)
        case .half: return earnedMinutes(r, to: q.at ?? 24)
        case .countdown: return sessions.contains { inside($0.endedAt) && ($0.finishedLength ?? 0) >= q.target * 60 } ? Double(q.target) : 0
        case .bells: return Double(Set(sessions.filter { $0.finishedCountdown && inside($0.endedAt) }.map { $0.sitting?.id ?? $0.id }).count)
        case .subjects:
            var by: [UUID: Double] = [:]
            for s in list() where s.subjectID != Subject.generalID { by[s.subjectID, default: 0] += s.activeSeconds }
            return Double(by.values.filter { $0 >= Double(q.each ?? 20) * 60 }.count)
        case .slides: return Double(list().reduce(0) { $0 + $1.questSlides })
        case .subject: return list().filter { $0.subjectID == q.of }.reduce(0.0) { $0 + $1.activeSeconds } / 60
        case .questions: return list().filter(\.isQuestions).reduce(0.0) { $0 + $1.activeSeconds } / 60
        case .stretch: return stretches(in: r).max() ?? 0
        case .stretches: return Double(stretches(in: r).filter { $0 >= Double(q.each ?? Int.max) }.count)
        case .sittings:
            var by: [UUID: Double] = [:]
            for s in list() { by[s.sitting?.id ?? s.id, default: 0] += s.activeSeconds }
            return Double(by.values.filter { $0 >= 1800 }.count)
        case .both: return (earnedMinutes(r, from: 5, to: 12) >= 30 ? 1 : 0) + (earnedMinutes(r, from: 18) >= 30 ? 1 : 0)
        case .read: return readings.filter { inside($0.startedAt) }.reduce(0.0) { $0 + $1.seconds } / 60
        case .pile:
            let d = AppSettings.dayStamp(r.start)
            return done { p, _ in p.day.map { !$0.isEmpty && $0 < d } ?? false }
        case .same: return done { p, t in p.day == AppSettings.dayStamp(t) }
        case .finish: return done { _, _ in true }
        case .days: return Double(days().filter { $0 >= Double(q.each ?? Int.max) }.count)
        case .best: return days().max() ?? 0
        case .mornings: return some(5, 10, 30)
        case .evenings: return some(18, 24, 45)
        case .weekend: return earnedMinutes(DateInterval(start: cal.date(byAdding: .day, value: -2, to: r.end)!, end: r.end))
        case .wins: return Double(achievements.filter { $0.key == "quest-day" && (AppSettings.date(from: $0.detail).map(inside) ?? false) }.count)
        }
    }

    func isDone(_ q: Quest, in c: DailyChallenge, now: Date = Date()) -> Bool {
        hasAchievement(q.recordKey(in: c), detail: c.firstDay) || progress(q, in: c, now: now) >= Double(q.target)
    }

    // MARK: How things stand when they are handed out

    func standing(now: Date, hours: Double, span: Int) -> Quest.Standing {
        let cal = AppCalendar.current, today = cal.startOfDay(for: now), stamp = AppSettings.dayStamp(today)
        let start = cal.date(byAdding: .day, value: -28, to: today)!
        let recent = sessions.filter { $0.countsForAwards && $0.startedAt >= start && $0.startedAt < today }
        let days = Set(recent.filter { $0.questSlides > 0 }.map { cal.startOfDay(for: $0.startedAt) }).count
        let pages = days == 0 ? 0 : Double(recent.reduce(0) { $0 + $1.questSlides }) / Double(days) * Double(span)
        var last: [UUID: Date] = [:]
        for s in sessions where s.subjectID != Subject.generalID { last[s.subjectID] = max(last[s.subjectID] ?? .distantPast, s.startedAt) }
        let mine = lessons.filter { currentCommitteeID != nil && $0.committeeID == currentCommitteeID && $0.counts && !$0.isDone }
        let waiting = activeSubjects.filter { s in
            guard let t = last[s.id], let ago = cal.dateComponents([.day], from: cal.startOfDay(for: t), to: today).day else { return false }
            return ago >= 3 && (ago <= 60 || mine.contains { $0.subjectID == s.id })
        }.min { a, b in
            if last[a.id] == last[b.id] { return a.id.uuidString < b.id.uuidString }
            return last[a.id]! < last[b.id]!
        }
        let book = books.contains { b in b.done == nil && b.onShelf && readings.contains { $0.book == b.id } }
        return Quest.Standing(day: cal.ordinality(of: .day, in: .era, for: now) ?? 0, hour: cal.component(.hour, from: now),
                              hours: hours, subjects: activeSubjects.count, pages: pages, left: waiting?.id, asked: recent.contains(where: \.isQuestions),
                              book: book, pile: mine.filter { ($0.day ?? "") < stamp }.count, given: mine.filter { $0.day == stamp }.count)
    }

    func dayStanding(now: Date, hours: Double, lessons: Int) -> Quest.Standing {
        var c = standing(now: now, hours: hours, span: 1)
        let yesterday = AppCalendar.current.date(byAdding: .day, value: -1, to: AppCalendar.current.startOfDay(for: now))!
        c.lessons = lessons
        c.before = Int(earnedMinutes(QuestSpan.day.range(at: yesterday)))
        return c
    }

    func latelyAsked(now: Date) -> Set<Quest.Kind> {
        let cal = AppCalendar.current, today = cal.startOfDay(for: now)
        let last = [1, 2].map { AppSettings.dayStamp(cal.date(byAdding: .day, value: -$0, to: today)!) }
        return Set(dailyChallenges.filter { last.contains($0.day) }.flatMap { ($0.quests ?? []).map(\.kind) })
    }

    // MARK: The week

    func challenge(_ span: QuestSpan, now: Date = Date()) -> DailyChallenge? {
        let key = span.key(at: now)
        return dailyChallenges.first { $0.day == key }
    }

    func weekGoal(now: Date = Date(), settings: AppSettings? = nil) -> Double {
        challenge(.week, now: now)?.hours ?? Double((settings ?? AppSettings.shared).weeklyGoalHours)
    }

    @discardableResult
    func putChallenge(_ c: DailyChallenge, now: Date) -> DailyChallenge {
        dailyChallenges.removeAll { $0.day == c.day }
        dailyChallenges.append(c)
        trimChallenges()
        save()
        evaluateAchievements(announce: !quiet, now: now)
        return c
    }

    func trimChallenges() {
        if dailyChallenges.count > 4000 { dailyChallenges.removeFirst(dailyChallenges.count - 4000) }
    }

    private func weekStanding(now: Date, hours: Double) -> Quest.Standing {
        let start = QuestSpan.week.range(at: now).start
        var c = standing(now: start, hours: hours, span: 5)
        let last = AppCalendar.current.date(byAdding: .day, value: -7, to: start)!
        c.before = Int(earnedMinutes(QuestSpan.week.range(at: last)))
        return c
    }

    /// Said once, the hours stand until the week is over.
    @discardableResult
    func fixWeek(hours: Double, now: Date = Date()) -> DailyChallenge {
        let old = challenge(.week, now: now)
        if let old, old.hours > 0 { return old }
        let h = min(100, max(5, hours.rounded())), kept = old?.quests ?? []
        let quests = Quest.pickWeek(weekStanding(now: now, hours: h), have: kept, count: 5) + kept
        return putChallenge(DailyChallenge(day: QuestSpan.week.key(at: now), lessonIDs: [], hours: h, createdAt: now, quests: quests), now: now)
    }

    private func nextQuest(_ c: DailyChallenge, now: Date) -> Quest? {
        guard c.hours > 0 else { return nil }
        return Quest.pickWeek(weekStanding(now: now, hours: c.hours), have: c.quests ?? [], count: 1).first
    }

    func canAskMore(now: Date = Date()) -> Bool {
        challenge(.week, now: now).flatMap { nextQuest($0, now: now) } != nil
    }

    @discardableResult
    func oneMore(now: Date = Date()) -> DailyChallenge? {
        guard var c = challenge(.week, now: now) else { return nil }
        guard let q = nextQuest(c, now: now) else { return c }
        c.createdAt = now
        c.quests = (c.quests ?? []) + [q]
        return putChallenge(c, now: now)
    }

    // MARK: Himself, a year ago

    struct YearAgo {
        let span: QuestSpan
        let from: Date
        let then: Int
        let now: Int
        let taken: Bool
        let won: Bool
        let over: Date
    }

    func yearAgo(now: Date = Date()) -> [YearAgo] {
        let cal = AppCalendar.current
        // Calendar takes February 29 back to the 28th. A week goes back exactly 52 weeks.
        let back = cal.date(byAdding: .year, value: -1, to: cal.startOfDay(for: now))!
        return QuestSpan.allCases.map { span in
            let today = span.range(at: now)
            let then = span.range(at: span == .week ? cal.date(byAdding: .day, value: -364, to: today.start)! : back)
            let c = challenge(span, now: now)
            let q = c?.quests?.first { $0.kind == .beatSelf }
            let won = c.map { record in q.map { isDone($0, in: record, now: now) } ?? false } ?? false
            return YearAgo(span: span, from: then.start, then: Int(earnedMinutes(then)), now: Int(earnedMinutes(today)),
                           taken: q != nil, won: won, over: today.end)
        }
    }

    @discardableResult
    func takeOn(_ span: QuestSpan, now: Date = Date()) -> DailyChallenge? {
        guard let x = yearAgo(now: now).first(where: { $0.span == span }), !x.taken, x.then >= 10 else { return nil }
        var c: DailyChallenge
        if let old = challenge(span, now: now) { c = old }
        else if span == .day { c = makeDailyChallenge(hours: leastHours(at: now), defaultHours: AppSettings.shared.defaultLessonHours, now: now) }
        else { c = DailyChallenge(day: span.key(at: now), lessonIDs: [], hours: 0, createdAt: now) }
        c.createdAt = max(now, c.createdAt.addingTimeInterval(1))
        c.quests = (c.quests ?? []) + [Quest(.beatSelf, x.then + 1)]
        return putChallenge(c, now: now)
    }

    func spansWon(now: Date, unlock: (String, String) -> Void) {
        for c in dailyChallenges where c.span != .day {
            guard let r = c.range, now >= r.start, now < r.end else { continue }
            for q in c.quests ?? [] where progress(q, in: c, now: now) >= Double(q.target) {
                unlock(q.recordKey(in: c), c.firstDay)
            }
        }
    }
}
