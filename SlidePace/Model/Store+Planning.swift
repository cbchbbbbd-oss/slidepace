import Foundation

/// Where a lesson estimate comes from.
enum EstimateBasis: String {
    case pages      // planned pages × your seconds per page
    case lessons    // your average time per finished lesson in this subject
    case standard   // the default hours per lesson from Settings
}

struct LessonEstimate: Equatable {
    let total: Double
    let studied: Double
    let basis: EstimateBasis
    var remaining: Double { max(0, total - studied) }
    /// Studied about as long as the estimate, but not marked done yet.
    var almostDone: Bool { remaining < 5 * 60 }

    /// "about 2h 10m left", or "almost done, tick it when finished".
    var leftText: String { almostDone ? Lang.t("almost done, tick it when finished") : Lang.f("about %@ left", Fmt.duration(remaining)) }
}

/// The code-only forecast for one subject in one committee.
struct Forecast: Equatable {
    let studied: Double
    let lessonsLeft: Int
    let lessonsDone: Int
    let remaining: Double
    /// Average study seconds per day in this subject over the last two weeks.
    let dailyPace: Double
    let finishDate: Date?
    let daysToExam: Int?
    /// Seconds a day needed to finish by the exam.
    let neededPerDay: Double?
    var onTrack: Bool? {
        guard let neededPerDay else { return nil }
        return dailyPace >= neededPerDay * 0.95
    }
}

extension Store {

    // MARK: Committees (shared by every subject)

    var currentCommittee: Committee? { currentCommitteeID.flatMap { id in committees.first { $0.id == id } } }

    func committee(_ id: UUID?) -> Committee? { id.flatMap { id in committees.first { $0.id == id } } }

    @discardableResult
    func addCommittee(name: String, examDate: Date? = nil, makeCurrent: Bool = true) -> Committee {
        let c = Committee(name: name.trimmed.isEmpty ? Lang.f("Committee %d", committees.count + 1) : name.trimmed, examDate: examDate)
        committees.append(c)
        if makeCurrent || currentCommitteeID == nil { currentCommitteeID = c.id }
        appendLines([LedgerLine(committee: c)])
        save()
        return c
    }

    /// Re-creates a committee with its original id (restoring from the Drive log).
    func adoptCommittee(id: UUID, name: String) {
        guard committee(id) == nil else { return }
        let c = Committee(id: id, name: name.isEmpty ? Lang.f("Committee %d", committees.count + 1) : name)
        committees.append(c)
        if currentCommitteeID == nil { currentCommitteeID = id }
        appendLines([LedgerLine(committee: c)])
        save()
    }

    var committeeNames: [UUID: String] { Dictionary(uniqueKeysWithValues: committees.map { ($0.id, $0.name) }) }

    func updateCommittee(_ c: Committee) {
        guard let i = committees.firstIndex(where: { $0.id == c.id }) else { return }
        var n = c
        n.name = n.name.trimmed.isEmpty ? committees[i].name : n.name.trimmed
        committees[i] = n
        appendLines([LedgerLine(committee: n)])
        save()
    }

    /// New sessions count toward this committee from now on. Old sessions keep theirs.
    func setCurrentCommittee(_ id: UUID?) {
        guard id == nil || committees.contains(where: { $0.id == id }) else { return }
        currentCommitteeID = id
        save()
    }

    // MARK: Planned lessons / PDFs

    func plannedLessons(subjectID: UUID, committeeID: UUID?) -> [PlannedLesson] {
        guard let committeeID else { return [] }
        // timetable order first, then the order they were added
        return lessons.filter { $0.subjectID == subjectID && $0.committeeID == committeeID && $0.counts }
            .enumerated().sorted { ($0.element.day ?? "", $0.element.start ?? "", $0.offset) < ($1.element.day ?? "", $1.element.start ?? "", $1.offset) }.map(\.element)
    }

    func lesson(_ id: UUID) -> PlannedLesson? { lessons.first { $0.id == id } }

    @discardableResult
    func addLesson(subjectID: UUID, committeeID: UUID, name: String, pages: Int? = nil) -> PlannedLesson? {
        let clean = name.trimmed
        guard !clean.isEmpty else { return nil }
        if let existing = plannedLessons(subjectID: subjectID, committeeID: committeeID)
            .first(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) { return existing }
        let p = PlannedLesson(subjectID: subjectID, committeeID: committeeID, name: clean, pages: pages.flatMap { $0 > 0 ? $0 : nil })
        lessons.append(p)
        appendLines([LedgerLine(lesson: p)])
        save()
        return p
    }

    func updateLesson(_ p: PlannedLesson) {
        guard let i = lessons.firstIndex(where: { $0.id == p.id }) else { return }
        var n = p
        n.name = n.name.trimmed.isEmpty ? lessons[i].name : n.name.trimmed
        let wasDone = lessons[i].isDone
        lessons[i] = n
        appendLines([LedgerLine(lesson: n)])
        save()
        if !wasDone && n.isDone { evaluateAchievements(announce: !quiet, lessonJustDone: true) }
    }

    func setLessonDone(_ id: UUID, done: Bool, at date: Date = Date()) {
        guard var p = lesson(id), p.isDone != done else { return }
        p.doneAt = done ? date : nil
        updateLesson(p)
    }

    // MARK: Changed on the laptop (only the fields that were changed there; everything else stays as it is here)

    func adopt(_ l: PlannedLesson, fields: Set<String>) {
        guard let old = lesson(l.id) else { return }
        var p = old
        if fields.contains("doneAt") { p.doneAt = l.doneAt }
        if fields.contains("revisedAt") { p.revisedAt = l.revisedAt }
        if fields.contains("pages") { p.pages = l.pages }
        if fields.contains("name") { p.name = l.name }
        if fields.contains("dropped") { p.dropped = l.dropped }
        if fields.contains("cancelled") { p.cancelled = l.cancelled }
        if fields.contains("online") { p.online = l.online }
        if fields.contains("day") { p.day = l.day }
        if fields.contains("start") { p.start = l.start }
        if fields.contains("end") { p.end = l.end }
        if p != old { updateLesson(p) }
    }

    func adopt(_ k: Committee, fields: Set<String>) {
        guard let old = committee(k.id) else { return }
        var c = old
        if fields.contains("name") { c.name = k.name }
        if fields.contains("examDate") { c.examDate = k.examDate }
        if fields.contains("revisionStartedAt") { c.revisionStartedAt = k.revisionStartedAt }
        if c != old { updateCommittee(c) }
    }

    func adopt(_ n: Subject, fields: Set<String>) {
        guard let old = subject(n.id) else { return }
        var s = old
        if fields.contains("name") { s.name = n.name }
        if fields.contains("colorIndex") { s.colorIndex = n.colorIndex }
        if fields.contains("secondsPerSlide") { s.secondsPerSlide = n.secondsPerSlide }
        if fields.contains("preferredMode") { s.preferredMode = n.preferredMode }
        if fields.contains("icon") { s.icon = n.icon }
        if fields.contains("archived") { s.archived = n.archived }
        if s != old { updateSubject(s) }
    }

    func dropLesson(_ id: UUID) {
        guard var p = lesson(id) else { return }
        p.dropped = true
        updateLesson(p)
    }

    /// Marks the lesson with this name done in the current committee (adds it to the plan if needed).
    func completeLesson(named name: String, subjectID: UUID, pages: Int? = nil, at date: Date = Date()) {
        guard let committeeID = currentCommitteeID, !name.trimmed.isEmpty else { return }
        guard let p = addLesson(subjectID: subjectID, committeeID: committeeID, name: name, pages: knownPages(name, subjectID: subjectID) ?? pages) else { return }
        setLessonDone(p.id, done: true, at: date)
    }

    /// Study seconds already spent on a lesson (sessions with its name, in its committee or untagged).
    func studiedSeconds(for p: PlannedLesson) -> Double {
        sessions.reduce(0) { sum, s in
            guard s.subjectID == p.subjectID, s.committeeID == nil || s.committeeID == p.committeeID else { return sum }
            return sum + (s.share(of: p.name)?.seconds ?? 0)
        }
    }

    /// Average time a finished lesson took in this subject (needs two finished lessons with study time).
    func averageLessonSeconds(subjectID: UUID) -> Double? {
        let done = lessons.filter { $0.subjectID == subjectID && $0.isDone && !$0.dropped }
            .map { studiedSeconds(for: $0) }.filter { $0 > 10 * 60 }
        guard done.count >= 2 else { return nil }
        return done.reduce(0, +) / Double(done.count)
    }

    func estimate(for p: PlannedLesson, defaultHours: Double) -> LessonEstimate {
        let studied = studiedSeconds(for: p)
        if let pages = p.pages, let rate = secondsPerPage(subjectID: p.subjectID, file: p.name) {
            return LessonEstimate(total: rate * Double(pages), studied: studied, basis: .pages)
        }
        if let avg = averageLessonSeconds(subjectID: p.subjectID) {
            return LessonEstimate(total: avg, studied: studied, basis: .lessons)
        }
        return LessonEstimate(total: max(0.25, defaultHours) * 3600, studied: studied, basis: .standard)
    }

    // MARK: Committee totals

    func seconds(subjectID: UUID?, committeeID: UUID?) -> Double {
        sessions.filter { (subjectID == nil || $0.subjectID == subjectID) && $0.committeeID == committeeID }
            .reduce(0) { $0 + $1.activeSeconds }
    }

    /// A subject's hours split by committee (nil = studied before committees were set).
    func committeeBreakdown(subjectID: UUID?) -> [(committee: Committee?, seconds: Double)] {
        var map: [UUID?: Double] = [:]
        for s in sessions where subjectID == nil || s.subjectID == subjectID { map[s.committeeID, default: 0] += s.activeSeconds }
        return map.map { (committee: committee($0.key), seconds: $0.value) }
            .filter { $0.seconds > 0 }
            .sorted { ($0.committee?.createdAt ?? .distantPast) > ($1.committee?.createdAt ?? .distantPast) }
    }

    // MARK: Forecast (code, no AI)

    func dailyPace(subjectID: UUID?, days: Int = 14, now: Date = Date()) -> Double {
        let cal = AppCalendar.current
        let start = cal.date(byAdding: .day, value: -(days - 1), to: cal.startOfDay(for: now))!
        let secs = sessions.filter { $0.startedAt >= start && (subjectID == nil || $0.subjectID == subjectID) }
            .reduce(0) { $0 + $1.activeSeconds }
        return secs / Double(days)
    }

    func forecast(subjectID: UUID, committeeID: UUID?, defaultHours: Double, now: Date = Date()) -> Forecast {
        let plan = plannedLessons(subjectID: subjectID, committeeID: committeeID)
        let left = plan.filter { !$0.isDone }
        let remaining = left.reduce(0) { $0 + estimate(for: $1, defaultHours: defaultHours).remaining }
        let pace = dailyPace(subjectID: subjectID, now: now)
        var finish: Date?
        if remaining <= 0 { finish = left.isEmpty && !plan.isEmpty ? now : nil }
        else if pace > 60 { finish = now.addingTimeInterval(ceil(remaining / pace) * 86400) }
        let days = committee(committeeID)?.daysToExam(from: now)
        var needed: Double?
        if let days, remaining > 0 { needed = remaining / Double(max(1, days)) }
        return Forecast(studied: seconds(subjectID: subjectID, committeeID: committeeID), lessonsLeft: left.count,
                        lessonsDone: plan.count - left.count, remaining: remaining, dailyPace: pace,
                        finishDate: finish, daysToExam: days, neededPerDay: needed)
    }

    /// Hours of the day you usually study, most first.
    func bestHours(top: Int = 3) -> [(hour: Int, seconds: Double)] {
        var byHour = [Double](repeating: 0, count: 24)
        let cal = AppCalendar.current
        for (hour, subjects) in hourBuckets() { byHour[cal.component(.hour, from: hour)] += subjects.values.reduce(0, +) }
        let ranked = byHour.enumerated().map { (hour: $0.offset, seconds: $0.element) }.filter { $0.seconds > 0 }.sorted { $0.seconds > $1.seconds }
        return Array(ranked.prefix(top))
    }

    // MARK: Daily and weekly challenges

    func todaysChallenge(now: Date = Date()) -> DailyChallenge? {
        dailyChallenges.first { $0.day == AppSettings.dayStamp(now) }
    }

    /// Picks unfinished lessons of the current committee that fit in `hours` (at least one).
    @discardableResult
    func makeDailyChallenge(hours: Double, defaultHours: Double, now: Date = Date()) -> DailyChallenge {
        let day = AppSettings.dayStamp(now)
        var budget = max(0.5, hours) * 3600
        var picked: [UUID] = []
        let candidates = lessons.filter { $0.committeeID == currentCommitteeID && currentCommitteeID != nil && !$0.isDone && $0.counts && ($0.day ?? day) <= day }
            .map { ($0, estimate(for: $0, defaultHours: defaultHours)) }
        // lessons you already started come first, then the plan order
        let ordered = candidates.filter { $0.1.studied > 0 } + candidates.filter { $0.1.studied <= 0 }
        for (lesson, est) in ordered {
            let need = est.remaining
            let cost = max(need, 15 * 60)
            if picked.isEmpty || cost <= budget {
                picked.append(lesson.id)
                budget -= cost
            }
            if budget <= 0 || picked.count >= 4 { break }
        }
        let cal = AppCalendar.current
        let quests = Quest.pick(day: cal.ordinality(of: .day, in: .era, for: now) ?? 0, hour: cal.component(.hour, from: now), hours: hours, lessons: picked.count,
                                subjects: activeSubjects.count, usesSlides: activeSubjects.contains { $0.preferredMode == .slides }, old: todaysChallenge(now: now)?.quests)
        let c = DailyChallenge(day: day, lessonIDs: picked, hours: hours, createdAt: now, quests: quests)
        dailyChallenges.removeAll { $0.day == day }
        dailyChallenges.append(c)
        if dailyChallenges.count > 400 { dailyChallenges.removeFirst(dailyChallenges.count - 400) }
        save()
        return c
    }

    func isComplete(_ c: DailyChallenge, now: Date = Date()) -> Bool {
        if c.lessonIDs.isEmpty {
            return todayAwardSeconds(now: now) >= c.hours * 3600
        }
        return c.lessonIDs.allSatisfy { lesson($0)?.isDone ?? true }
    }

    // MARK: Time that earns awards (everything except countdowns stopped before the bell)

    var awardSessions: [StudySession] { sessions.filter(\.countsForAwards) }

    func awardDaySeconds() -> [Date: Double] {
        sessions.contains(where: \.stoppedEarly) ? daySeconds(matching: \.countsForAwards) : daySeconds()
    }

    func todayAwardSeconds(now: Date = Date()) -> Double {
        let day = AppCalendar.current.dateInterval(of: .day, for: now)!
        let lost = hourSeconds(matching: { $0.stoppedEarly && $0.endedAt >= day.start && $0.startedAt < day.end })
            .reduce(0.0) { $1.key >= day.start && $1.key < day.end ? $0 + $1.value : $0 }
        return max(0, todaySeconds(now: now) - lost)
    }

    func weekAwardSeconds(now: Date = Date()) -> Double {
        sessions(in: AppCalendar.current.dateInterval(of: .weekOfYear, for: now)).filter(\.countsForAwards).reduce(0) { $0 + $1.activeSeconds }
    }

    // MARK: The day's challenges

    /// Where you stand, in the unit of the challenge's target.
    func progress(_ q: Quest, in c: DailyChallenge, now: Date = Date()) -> Double {
        let cal = AppCalendar.current, day = cal.dateInterval(of: .day, for: now)!
        switch q.kind {
        case .lessons:
            let list = c.lessonIDs.compactMap { lesson($0) }.filter(\.counts)
            return list.allSatisfy(\.isDone) ? Double(q.target) : Double(list.filter(\.isDone).count)
        case .hours: return todayAwardSeconds(now: now) / 60
        case .countdown:
            return sessions.contains { day.contains($0.endedAt) && ($0.finishedLength ?? 0) >= q.target * 60 } ? Double(q.target) : 0
        case .bells: return Double(Set(sessions.filter { $0.finishedCountdown && day.contains($0.endedAt) }.map { $0.sitting?.id ?? $0.id }).count)
        case .subjects:
            var by: [UUID: Double] = [:]
            for s in sessions where s.countsForAwards && s.subjectID != Subject.generalID && day.contains(s.startedAt) { by[s.subjectID, default: 0] += s.activeSeconds }
            return Double(by.values.filter { $0 >= 20 * 60 }.count)
        case .early:
            let morning = hourSeconds(matching: { $0.countsForAwards && $0.endedAt >= day.start && $0.startedAt < day.end })
            return morning.reduce(0.0) { day.contains($1.key) && (5..<12).contains(cal.component(.hour, from: $1.key)) ? $0 + $1.value : $0 } / 60
        case .slides: return Double(sessions(in: day).filter(\.countsForAwards).reduce(0) { $0 + $1.slides })
        }
    }

    func isDone(_ q: Quest, in c: DailyChallenge, now: Date = Date()) -> Bool {
        hasAchievement(q.recordKey, detail: c.day) || progress(q, in: c, now: now) >= Double(q.target)
    }

    /// The last seven days: how much of each day's challenges was done, and whether the day was conquered.
    func questWeek(now: Date = Date()) -> [(day: Date, share: Double, conquered: Bool)] {
        let cal = AppCalendar.current, today = cal.startOfDay(for: now)
        return (0..<7).reversed().map { back in
            let d = cal.date(byAdding: .day, value: -back, to: today)!, stamp = AppSettings.dayStamp(d)
            guard let c = dailyChallenges.first(where: { $0.day == stamp }), let q = c.quests, !q.isEmpty else { return (d, 0, false) }
            let done = back == 0 ? q.filter { isDone($0, in: c, now: now) }.count : q.filter { hasAchievement($0.recordKey, detail: stamp) }.count
            return (d, Double(done) / Double(q.count), hasAchievement("quest-day", detail: stamp))
        }
    }

    func weekSeconds(now: Date = Date()) -> Double { seconds(in: AppCalendar.current.dateInterval(of: .weekOfYear, for: now)) }

    // MARK: Coffee (append only: a mis-tap is corrected with a −1 entry)

    func addCoffee(at date: Date = Date()) { appendCoffee(CoffeeEntry(date: date, delta: 1)) }

    /// A cup logged on a widget: recorded once, however often it is collected.
    func addCoffee(id: UUID, at date: Date) {
        guard !coffee.contains(where: { $0.id == id }) else { return }
        appendCoffee(CoffeeEntry(id: id, date: date, delta: 1))
    }

    func undoCoffee(at date: Date = Date()) {
        guard coffeeCount(on: date) > 0 else { return }
        appendCoffee(CoffeeEntry(date: date, delta: -1))
    }

    private func appendCoffee(_ e: CoffeeEntry) {
        coffee.append(e)
        appendLines([LedgerLine(coffee: e)])
        save()
        if e.delta > 0 { evaluateAchievements(announce: !quiet) }
    }

    func coffeeCount(on date: Date = Date()) -> Int {
        let cal = AppCalendar.current
        return max(0, coffee.filter { cal.isDate($0.date, inSameDayAs: date) }.reduce(0) { $0 + $1.delta })
    }

    func coffeeByDay(calendar: Calendar = AppCalendar.current) -> [Date: Int] {
        var out: [Date: Int] = [:]
        for e in coffee { out[calendar.startOfDay(for: e.date), default: 0] += e.delta }
        return out.filter { $0.value > 0 }
    }

    func coffeeByHour(calendar: Calendar = AppCalendar.current) -> [Date: Int] {
        var out: [Date: Int] = [:]
        for e in coffee { if let h = calendar.dateInterval(of: .hour, for: e.date)?.start { out[h, default: 0] += e.delta } }
        return out.filter { $0.value > 0 }
    }

    var coffeeTotal: Int { coffeeByDay().values.reduce(0, +) }

    // MARK: Achievements

    static let repeatable: Set<String> = ["daily-challenge", "weekly-challenge", "lesson-done", "committee-done", "quest-day"]

    func hasAchievement(_ key: String, detail: String? = nil) -> Bool {
        achievements.contains { $0.key == key && (detail == nil || $0.detail == detail) }
    }

    func timesUnlocked(_ key: String) -> Int { achievements.filter { $0.key == key }.count }

    private func unlock(_ key: String, detail: String = "", announce: Bool, into list: inout [UnlockedAchievement]) {
        if Store.repeatable.contains(key) || key.hasPrefix(Quest.prefix) ? hasAchievement(key, detail: detail) : hasAchievement(key) { return }
        let a = UnlockedAchievement(key: key, date: Date(), detail: detail)
        achievements.append(a)
        list.append(a)
        if announce { celebrations.append(a) }
    }

    /// Checks every rule and records anything newly earned.
    /// A countdown stopped before the bell counts as time everywhere else in the app, but never here.
    func evaluateAchievements(announce: Bool, lessonJustDone: Bool = false, now: Date = Date()) {
        var new: [UnlockedAchievement] = []
        let cal = AppCalendar.current
        let earned = awardSessions
        let total = earned.reduce(0) { $0 + $1.activeSeconds }
        let mine = earned.filter { $0.source != .forest }
        if !earned.isEmpty { unlock("first-session", announce: announce, into: &new) }
        let days = awardDaySeconds()
        let best = days.values.max() ?? 0
        if best >= 3600 { unlock("hour-day", announce: announce, into: &new) }
        if best >= AppSettings.shared.dailyGoalSeconds { unlock("goal-day", announce: announce, into: &new) }
        let st = longestStreak(days: days)
        for (n, key) in [(3, "streak-3"), (7, "streak-7"), (30, "streak-30"), (100, "streak-100")] where st >= n {
            unlock(key, announce: announce, into: &new)
        }
        for (h, key) in [(10.0, "total-10"), (100.0, "total-100"), (500.0, "total-500"), (1000.0, "total-1000")] where total >= h * 3600 {
            unlock(key, announce: announce, into: &new)
        }
        if mine.contains(where: { s in
            var run = 0
            for l in s.laps { run = l <= Double(s.targetSeconds) ? run + 1 : 0; if run >= 10 { return true } }
            return false
        }) { unlock("on-pace", announce: announce, into: &new) }
        if mine.contains(where: { cal.component(.hour, from: $0.startedAt) < 7 && cal.component(.hour, from: $0.startedAt) >= 4 && $0.activeSeconds >= 600 }) {
            unlock("early-bird", announce: announce, into: &new)
        }
        if mine.contains(where: { s in
            let late = cal.component(.hour, from: s.startedAt) < 3
            let pastMidnight = !cal.isDate(s.startedAt, inSameDayAs: s.endedAt) && cal.component(.hour, from: s.endedAt) < 5
            return s.activeSeconds >= 600 && (late || pastMidnight)
        }) {
            unlock("night-owl", announce: announce, into: &new)
        }
        let bells = earned.filter(\.finishedCountdown)
        if !bells.isEmpty { unlock("bell-1", announce: announce, into: &new) }
        if bells.contains(where: { ($0.finishedLength ?? 0) >= 90 * 60 }) { unlock("bell-90", announce: announce, into: &new) }
        if bells.count >= 25 { unlock("bell-25", announce: announce, into: &new) }
        if earned.contains(where: { $0.activeSeconds >= 3 * 3600 }) { unlock("marathon", announce: announce, into: &new) }
        if coffeeTotal > 0 { unlock("coffee-first", announce: announce, into: &new) }
        if (coffeeByDay().values.max() ?? 0) >= 4 { unlock("coffee-4", announce: announce, into: &new) }
        for p in lessons where p.isDone && !p.dropped {
            unlock("lesson-done", detail: p.id.uuidString, announce: announce && lessonJustDone, into: &new)
        }
        for c in committees {
            let plan = lessons.filter { $0.committeeID == c.id && $0.counts }
            if plan.count >= 3 && plan.allSatisfy(\.isDone) { unlock("committee-done", detail: c.id.uuidString, announce: announce, into: &new) }
        }
        // a challenge counts only on its own day
        if let ch = todaysChallenge(now: now), isComplete(ch, now: now) {
            unlock("daily-challenge", detail: ch.day, announce: announce, into: &new)
        }
        if let ch = todaysChallenge(now: now), let quests = ch.quests, !quests.isEmpty {
            for q in quests where progress(q, in: ch, now: now) >= Double(q.target) {
                // these two are already celebrated by the award above
                let told = q.kind == .lessons || (q.kind == .hours && ch.lessonIDs.isEmpty)
                unlock(q.recordKey, detail: ch.day, announce: announce && !told, into: &new)
            }
            if quests.allSatisfy({ hasAchievement($0.recordKey, detail: ch.day) }) { unlock("quest-day", detail: ch.day, announce: announce, into: &new) }
            if timesUnlocked("quest-day") >= 7 { unlock("quest-7", announce: announce, into: &new) }
        }
        let goal = Double(AppSettings.shared.weeklyGoalHours) * 3600
        if goal > 0, weekAwardSeconds(now: now) >= goal, let week = cal.dateInterval(of: .weekOfYear, for: now) {
            unlock("weekly-challenge", detail: AppSettings.dayStamp(week.start), announce: announce, into: &new)
        }
        for f in feats(now: now) where f.value >= f.target { unlock(f.info.key, announce: announce, into: &new) }
        for key in reachedContentGoals(ContentStore.shared) { unlock(key, announce: announce, into: &new) }
        guard !new.isEmpty else { return }
        appendLines(new.map { LedgerLine(achievement: $0) })
        save()
    }

    func longestStreak(days: [Date: Double], minimum: Double = 15 * 60) -> Int {
        let cal = AppCalendar.current
        let good = Set(days.filter { $0.value >= minimum }.keys)
        var best = 0
        for d in good where !good.contains(cal.date(byAdding: .day, value: -1, to: d)!) {
            var n = 1, cur = d
            while let next = cal.date(byAdding: .day, value: 1, to: cur), good.contains(next) { n += 1; cur = next }
            best = max(best, n)
        }
        return best
    }

    // MARK: Prompt for ChatGPT / Sanad

    func planningPrompt(defaultHours: Double, availableToday: Double, now: Date = Date()) -> String {
        var t = "I'm a medical student. Here is my real study data from my SlidePace app. "
        t += "Estimate when I will finish each subject at my current pace, whether I'll be ready for the exam, and give me a realistic plan for today and this week.\n\n"
        if let c = currentCommittee {
            t += "Current committee: \(c.name)"
            if let d = c.daysToExam(from: now) { t += " — exam in \(d) days" }
            t += "\n"
        }
        t += "Hours I can study today: \(String(format: "%.1f", availableToday))\n"
        t += "Average per day (last 14 days): \(Store.hrs(dailyPace(subjectID: nil, now: now)))\n"
        t += "This week so far: \(Store.hrs(weekSeconds(now: now))) (goal \(AppSettings.shared.weeklyGoalHours)h)\n"
        t += "Current streak: \(streak(rule: AppSettings.shared.streakRule, now: now)) days\n"
        let hours = bestHours().map { String(format: "%02d:00", $0.hour) }.joined(separator: ", ")
        if !hours.isEmpty { t += "I usually study best at: \(hours)\n" }
        t += "\n"
        for s in activeSubjects {
            let f = forecast(subjectID: s.id, committeeID: currentCommitteeID, defaultHours: defaultHours, now: now)
            t += "## \(s.name)\n"
            t += "Studied this committee: \(Store.hrs(f.studied)); all time: \(Store.hrs(seconds(in: nil, subjectID: s.id)))\n"
            if let r = secondsPerPage(subjectID: s.id) { t += "My pace: \(String(format: "%.1f", r / 60)) min per page\n" }
            t += "Last 14 days: \(Store.hrs(f.dailyPace)) per day\n"
            for p in plannedLessons(subjectID: s.id, committeeID: currentCommitteeID) {
                let e = estimate(for: p, defaultHours: defaultHours)
                t += "- \(p.name)\(p.pages.map { " (\($0) pages)" } ?? ""): "
                t += p.isDone ? "DONE" : "studied \(Store.hrs(e.studied)), about \(Store.hrs(e.remaining)) left"
                t += "\n"
            }
            t += "\n"
        }
        return t
    }

    nonisolated static func hrs(_ seconds: Double) -> String { String(format: "%.1fh", seconds / 3600) }
    nonisolated static func short(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v)
    }
}
