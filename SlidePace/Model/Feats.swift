import Foundation

/// The second season of achievements. They count from the day they arrived (25 December 2026),
/// so a history brought in from Forest cannot finish them: every one is still to be won.
struct Feat: Identifiable {
    enum Unit { case hours, days, times, slides, lectures, subjects }
    let info: AchievementInfo
    let target: Double
    let value: Double
    let unit: Unit
    /// Belongs to one of your subjects.
    var subject = false
    var id: String { info.key }
    var share: Double { target > 0 ? min(1, value / target) : 0 }

    static let season = AppCalendar.current.date(from: DateComponents(year: 2026, month: 12, day: 25)) ?? .distantPast

    /// What the kingdom grows into, by hours of the season.
    static let kingdom: [(hours: Double, key: String, title: String, image: String)] = [
        (25, "home-25", "The Cottage", "cottage"), (75, "home-75", "The Windmill", "windmill"), (150, "home-150", "The Watchtower", "tower"),
        (300, "home-300", "The Castle", "castle"), (600, "home-600", "The Palace", "palace"),
    ]

    var progress: String {
        let a = min(value, target)
        switch unit {
        case .hours: return Lang.f("%@ of %@", Fmt.duration(a * 3600), Fmt.duration(target * 3600))
        default: return Lang.f("%@ of %@", Fmt.num(Int(a)), Fmt.num(Int(target)))
        }
    }
}

/// Everything the season's achievements need, counted once.
struct SeasonTally {
    var hours = 0.0
    var bestDay = 0.0
    var streak = 0
    var goalRun = 0
    var bells = 0
    var longestBell = 0.0
    var bestSlides = 0
    var slides = 0
    var lectures = 0
    var sameDay = 0
    var clear = 0
    var subjectsInADay = 0
    var dawns = 0
    var midnights = 0
    var comebacks = 0
    var eves = 0
    var dryDay = 0.0
    var morning = 0.0
    var bySubject: [UUID: Double] = [:]
}

extension Store {
    @MainActor func tally(since start: Date = Feat.season, now: Date = Date()) -> SeasonTally {
        let cal = AppCalendar.current
        var t = SeasonTally()
        let mine = sessions.filter { $0.countsForAwards && $0.startedAt >= start }
        guard !mine.isEmpty || lessons.contains(where: { ($0.doneAt ?? .distantPast) >= start }) else { return t }
        t.hours = mine.reduce(0) { $0 + $1.activeSeconds } / 3600
        let hours = hourSeconds(matching: { $0.countsForAwards && $0.startedAt >= start })
        var days: [Date: Double] = [:], mornings: [Date: Double] = [:]
        for (h, s) in hours {
            let d = cal.startOfDay(for: h)
            days[d, default: 0] += s
            if (4..<12).contains(cal.component(.hour, from: h)) { mornings[d, default: 0] += s }
        }
        t.bestDay = (days.values.max() ?? 0) / 3600
        t.morning = (mornings.values.max() ?? 0) / 3600
        t.streak = longestStreak(days: days)
        t.goalRun = longestStreak(days: days, minimum: AppSettings.shared.dailyGoalSeconds)
        let bells = mine.filter(\.finishedCountdown)
        t.bells = Set(bells.map { $0.sitting?.id ?? $0.id }).count
        t.longestBell = Double(bells.compactMap(\.finishedLength).max() ?? 0) / 3600
        t.slides = mine.reduce(0) { $0 + $1.slides }
        t.bestSlides = Dictionary(grouping: mine) { cal.startOfDay(for: $0.startedAt) }.values.map { $0.reduce(0) { $0 + $1.slides } }.max() ?? 0
        for s in mine where s.subjectID != Subject.generalID { t.bySubject[s.subjectID, default: 0] += s.activeSeconds / 3600 }
        var perDay: [Date: [UUID: Double]] = [:]
        for s in mine where s.subjectID != Subject.generalID { perDay[cal.startOfDay(for: s.startedAt), default: [:]][s.subjectID, default: 0] += s.activeSeconds }
        t.subjectsInADay = perDay.values.map { $0.values.filter { $0 >= 20 * 60 }.count }.max() ?? 0

        // dawn and midnight are felt, so they need a session of this app: Forest's clock can be another country's
        let own = mine.filter { $0.source != .forest && $0.activeSeconds >= 600 }
        t.dawns = Set(own.filter { (4..<6).contains(cal.component(.hour, from: $0.startedAt)) }.map { cal.startOfDay(for: $0.startedAt) }).count
        t.midnights = Set(own.filter { s in cal.component(.hour, from: s.startedAt) < 4 || (!cal.isDate(s.startedAt, inSameDayAs: s.endedAt) && cal.component(.hour, from: s.endedAt) < 6) }
            .map { cal.startOfDay(for: $0.endedAt) }).count

        // back after three empty days, with an hour on the first day
        let before = sessions.filter { $0.startedAt < start }.map { cal.startOfDay(for: $0.endedAt) }.max()
        var last = before
        for d in days.filter({ $0.value >= 15 * 60 }).keys.sorted() {
            if let l = last, (cal.dateComponents([.day], from: l, to: d).day ?? 0) > 3, (days[d] ?? 0) >= 3600 { t.comebacks += 1 }
            last = d
        }
        for c in committees { if let exam = c.examDate, let eve = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: exam)), eve >= start, (days[eve] ?? 0) >= 5 * 3600 { t.eves += 1 } }
        let cups = coffeeByDay()
        t.dryDay = (days.filter { (cups[$0.key] ?? 0) == 0 }.values.max() ?? 0) / 3600

        let done = lessons.filter { $0.counts && ($0.doneAt ?? .distantPast) >= start }
        t.lectures = done.count
        t.sameDay = done.filter { p in p.day != nil && p.day == p.doneAt.map(AppSettings.dayStamp) }.count
        let today = AppSettings.dayStamp(now)
        for c in committees {
            let past = lessons.filter { $0.committeeID == c.id && $0.counts && ($0.day.map { $0 < today } ?? false) }
            // only a pile you worked down in this season counts
            if past.count >= 10, past.allSatisfy(\.isDone), past.contains(where: { ($0.doneAt ?? .distantPast) >= start }) { t.clear += 1 }
        }
        return t
    }

    /// The season's achievements with where you stand in each.
    @MainActor func feats(now: Date = Date()) -> [Feat] {
        let t = tally(now: now)
        func f(_ key: String, _ title: String, _ detail: String, _ image: String, _ target: Double, _ value: Double, _ unit: Feat.Unit) -> Feat {
            Feat(info: AchievementInfo(key: key, title: title, detail: detail, symbol: "star.fill", image: image), target: target, value: value, unit: unit)
        }
        var out = Feat.kingdom.map { k in f(k.key, k.title, Lang.f("Study %@ in this season", Fmt.duration(k.hours * 3600)), k.image, k.hours, t.hours, .hours) }
        out += [
            f("day-8", "Eight in a Day", "8 hours of study in one day", "volcano", 8, t.bestDay, .hours),
            f("day-12", "Twelve Hours", "12 hours of study in one day", "dragon", 12, t.bestDay, .hours),
            f("goal-week", "Perfect Week", "Reach the daily goal 7 days in a row", "diamond", 7, Double(t.goalRun), .days),
            f("goal-month", "Perfect Month", "Reach the daily goal 30 days in a row", "chest", 30, Double(t.goalRun), .days),
            f("run-14", "Lightning", "Study 14 days in a row", "lightning", 14, Double(t.streak), .days),
            f("run-60", "Across the Ocean", "Study 60 days in a row", "ship", 60, Double(t.streak), .days),
            f("bell-180", "Till the Candle Ends", "Finish a countdown of 3 hours", "candle", 3, t.longestBell, .hours),
            f("bell-100", "The Lighthouse", "Reach the bell 100 times", "lighthouse", 100, Double(t.bells), .times),
            f("slides-100", "Lift-off", "100 slides in one day", "rocket", 100, Double(t.bestSlides), .slides),
            f("slides-3000", "The Tall Pile", "3000 slides", "books", 3000, Double(t.slides), .slides),
            f("lectures-25", "The Lamp Stays On", "Finish 25 lectures", "lamp", 25, Double(t.lectures), .lectures),
            f("lectures-100", "Doctor's Bag", "Finish 100 lectures", "bag", 100, Double(t.lectures), .lectures),
            f("same-day", "While It's Warm", "Finish 10 lectures on the day they were given", "calendar", 10, Double(t.sameDay), .lectures),
            f("pile-0", "Nothing Piled Up", "Every past lecture of a committee is done", "peak", 1, Double(t.clear), .times),
            f("five-subjects", "Round the World", "5 subjects in one day, 20 minutes or more of each", "compass", 5, Double(t.subjectsInADay), .subjects),
            f("dawn-7", "Before the Rooster", "Start before 6 in the morning on 7 days", "rooster", 7, Double(t.dawns), .days),
            f("midnight-10", "Night Watch", "Study past midnight on 10 nights", "lantern", 10, Double(t.midnights), .days),
            f("comeback", "Comeback", "Return after 3 days off with a full hour", "gloves", 1, Double(t.comebacks), .times),
            f("eve", "The Last Stand", "5 hours on the day before an exam", "helmet", 1, Double(t.eves), .times),
            f("dry-6", "Water Only", "6 hours in a day without a coffee", "bottle", 6, t.dryDay, .hours),
            f("noon-4", "Falcon Eye", "4 hours before noon", "falcon", 4, t.morning, .hours),
        ]
        for s in activeSubjects where s.id != Subject.generalID {
            for (n, level) in [(15.0, "15"), (50.0, "50")] {
                out.append(Feat(info: AchievementInfo(key: "subject-\(level)-\(s.id.uuidString)", title: Lang.line([s.name, Fmt.duration(n * 3600)]),
                                                      detail: Lang.f(n < 50 ? "Study %@ for 15 hours" : "Study %@ for 50 hours", s.name), symbol: "star.fill", image: Art.subject(s)),
                                target: n, value: t.bySubject[s.id] ?? 0, unit: .hours, subject: true))
            }
        }
        return out
    }
}
