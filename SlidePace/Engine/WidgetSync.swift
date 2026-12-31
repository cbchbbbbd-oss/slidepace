import SwiftUI
import WidgetKit

/// Keeps the Home Screen widgets up to date and records what was tapped on them.
@MainActor
enum WidgetSync {
    /// Records widget taps (coffee, lessons). Safe to run again: each tap is recorded once.
    @discardableResult
    static func collect(store: Store, dir: URL? = WidgetBridge.container) -> Int {
        let events = WidgetBridge.readEvents(in: dir)
        guard !events.isEmpty else { return 0 }
        apply(events, store: store)
        WidgetBridge.remove(Set(events.map(\.id)), in: dir)
        return events.count
    }

    static func apply(_ events: [WidgetBridge.Event], store: Store) {
        for e in events.sorted(by: { $0.date < $1.date }) {
            switch e.kind {
            case "coffee": store.addCoffee(id: e.id, at: e.date)
            case "uncoffee": store.undoCoffee(id: e.id, at: e.date)
            case "lesson":
                if let s = e.lessonID, let id = UUID(uuidString: s) {
                    let done = e.done ?? !(store.lesson(id)?.isDone ?? false)
                    store.setLessonDone(id, done: done, at: e.date)
                }
            default: break
            }
        }
    }

    /// slidepace://coffee and slidepace://lesson/<id> (used by the widgets when there is no App Group).
    @discardableResult
    static func handle(_ url: URL, store: Store) -> Bool {
        guard url.scheme == WidgetBridge.scheme else { return false }
        switch url.host {
        case "coffee":
            store.addCoffee()
            NoticeDesk.shared.say(Notice(mark: .sign("cup.and.saucer.fill", .brown), title: Lang.t("Coffee logged")))
        case "lesson":
            guard let s = url.pathComponents.dropFirst().first, let id = UUID(uuidString: s), let p = store.lesson(id) else { return false }
            store.setLessonDone(id, done: !p.isDone)
            NoticeDesk.shared.say(Notice(mark: p.isDone ? .sign("arrow.uturn.backward", .orange) : .sign("checkmark", .green), title: p.isDone ? Lang.f("Marked not done: %@", p.name) : Lang.f("Done: %@", p.name)))
        default:
            return false
        }
        publish(store: store, settings: .shared)
        return true
    }

    static func snapshot(store: Store, settings: AppSettings, now: Date = Date()) -> WidgetBridge.Snapshot {
        let cal = AppCalendar.current
        var s = WidgetBridge.Snapshot()
        s.updatedAt = now
        s.todaySeconds = store.todaySeconds(now: now)
        s.goalSeconds = store.leastHours(at: now, settings: settings) * 3600
        s.weekSeconds = store.weekSeconds(now: now)
        s.weeklyGoalSeconds = store.weekGoal(now: now, settings: settings) * 3600
        s.streak = store.streak(rule: settings.streakRule, now: now)
        s.coffeeToday = store.coffeeCount(on: now)
        s.coffeeDay = WidgetBridge.dayStamp(now)
        s.heatHex = settings.heatColorHex
        s.accentHex = settings.theme.accent.hexString
        s.pixel = Art.pixel(settings.artStyle, theme: settings.theme)
        // the last 18 weeks, oldest first
        let days = store.daySeconds(calendar: cal)
        let weekStart = cal.dateInterval(of: .weekOfYear, for: now)!.start
        let first = cal.date(byAdding: .weekOfYear, value: -17, to: weekStart)!
        s.heat = (0..<(18 * 7)).map { i in
            let d = cal.date(byAdding: .day, value: i, to: first)!
            return d > now ? -1 : Heat.level(days[d] ?? 0, full: settings.dailyGoalSeconds)
        }
        let challenge = store.todaysChallenge(now: now)
        let shown = lectures(store: store, settings: settings, now: now)
        s.lessons = shown.map { p in
            let subj = store.subject(p.subjectID)
            return .init(id: p.id.uuidString, name: p.name, subject: subj?.name ?? "", colorHex: subj?.color.hexString ?? "#888888", done: p.isDone)
        }
        s.subjects = store.todayShares(now: now).map {
            .init(id: $0.id.uuidString, name: $0.name, colorHex: Palette.color($0.colorIndex).hexString, seconds: $0.seconds)
        }
        s.arabic = Lang.isArabic
        s.quests = challenge.map { c in
            store.questRows(c).map { r in
                WidgetBridge.Quest(id: r.q.id, title: r.q.title(in: store, challenge: c), standing: r.done ? "" : r.q.standing(r.value),
                                   share: min(1, max(0, r.value / Double(max(1, r.q.target)))), done: r.done, image: r.q.image)
            }
        }
        s.calls = settings.prayerOn ? PrayerBook.shared.coming(now, count: 12).map { .init(name: $0.name, at: whole($0.at)) } : nil
        if let j = Roads.long(settings.longPick) ?? Roads.longs.first, !j.stages.isEmpty {
            let i = store.longAt(j.id).stage % j.stages.count
            s.journey = .init(name: j.name, stage: i + 1, of: j.stages.count, picture: j.stages[i].id.replacingOccurrences(of: ".", with: ""))
        }
        s.running = SessionController.current.flatMap { running($0.stage, now: now) }
        s.examAt = store.currentCommittee?.examDate.map(whole)
        let plan = store.lessons.filter { $0.committeeID == store.currentCommitteeID && store.currentCommitteeID != nil && $0.counts }
        s.lecturesAll = plan.count
        s.lecturesDone = plan.filter(\.isDone).count
        let cups = store.coffeeByDay(calendar: cal), today = cal.startOfDay(for: now)
        s.cups = (-6...0).map { cal.date(byAdding: .day, value: $0, to: today).flatMap { cups[$0] } ?? 0 }
        s.lastCup = store.coffee.filter { $0.delta > 0 && $0.date <= now }.map(\.date).max().map(whole)
        s.committee = store.currentCommittee?.name
        s.examInDays = store.currentCommittee?.daysToExam(from: now)
        s.achievementsToday = store.achievements.filter { cal.isDate($0.date, inSameDayAs: now) && !$0.key.hasPrefix(Quest.prefix) }
            .compactMap { AchievementInfo.info($0.key)?.title }
        return s
    }

    /// The day's lectures (and what piled up) when there is a timetable, otherwise those of today's challenge.
    static func lectures(store: Store, settings: AppSettings, now: Date = Date()) -> [PlannedLesson] {
        let stamp = AppSettings.dayStamp(now)
        let due = settings.scheduleOn ? store.lectures(on: stamp).filter(\.counts) + store.piledUp(before: stamp) : []
        return due.isEmpty ? (store.todaysChallenge(now: now)?.lessonIDs ?? []).compactMap { store.lesson($0) }.filter(\.counts) : Array(due.prefix(8))
    }

    /// The file keeps whole seconds, so nothing finer is handed over: otherwise every look would find a change.
    private static func whole(_ d: Date) -> Date { Date(timeIntervalSince1970: d.timeIntervalSince1970.rounded(.down)) }

    /// The session that is on, as a widget needs it. nil when it is over.
    static func running(_ stage: SessionStage, now: Date = Date()) -> WidgetBridge.Running? {
        let s = SessionCardCenter.state(stage, today: 0, now: now)
        guard !s.finished || s.mode == "rest" else { return nil }
        var r = WidgetBridge.Running(title: s.lesson.isEmpty ? s.subject : s.lesson, place: s.place, colorHex: s.colorHex, mode: s.mode)
        let up = s.mode == "stopwatch" || s.past
        r.paused = s.paused || s.finished
        // a slide that takes longer than its time is no end
        r.goesPast = s.goesPast || s.mode == "slides"
        r.next = s.next
        if r.paused {
            r.start = Date(timeIntervalSince1970: 0)
            r.stands = s.finished ? 0 : (up ? s.studied : max(0, s.partLeft)).rounded()
        } else {
            r.start = whole(up ? s.studyStart : s.partStart)
            r.end = up ? nil : whole(s.partEnd)
        }
        return r
    }

    private static var later: Task<Void, Never>?
    /// The session began, stopped or ended: the widgets hear of it a moment later, once for many changes.
    static func soon() {
        guard !LaunchOptions.isUnitTest, later == nil else { return }
        later = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            later = nil
            publish(store: .shared, settings: .shared)
        }
    }

    static func publish(store: Store, settings: AppSettings, dir: URL? = WidgetBridge.container) {
        guard let dir else { return }
        // what was touched on a widget meanwhile must not be written over
        collect(store: store, dir: dir)
        let new = snapshot(store: store, settings: settings)
        if let old = WidgetBridge.readSnapshot(in: dir), equalIgnoringTime(old, new) { return }
        WidgetBridge.write(new, in: dir)
        if !LaunchOptions.isUnitTest { WidgetCenter.shared.reloadAllTimelines() }
    }

    private static func equalIgnoringTime(_ a: WidgetBridge.Snapshot, _ b: WidgetBridge.Snapshot) -> Bool {
        var a = a, b = b
        a.updatedAt = .distantPast; b.updatedAt = .distantPast
        // seconds change every moment while studying; a minute's difference is not worth a reload
        a.todaySeconds = (a.todaySeconds / 60).rounded(); b.todaySeconds = (b.todaySeconds / 60).rounded()
        a.weekSeconds = (a.weekSeconds / 60).rounded(); b.weekSeconds = (b.weekSeconds / 60).rounded()
        // the same clock, looked at twice
        if let x = a.running, let y = b.running, (x.end == nil) == (y.end == nil), abs(x.start.timeIntervalSince(y.start)) <= 2, abs((x.end ?? x.start).timeIntervalSince(y.end ?? y.start)) <= 2 {
            a.running?.start = y.start; a.running?.end = y.end
        }
        return a == b
    }
}
