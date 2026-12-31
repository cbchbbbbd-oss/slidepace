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
        // the day's lectures (and what piled up) when there is a timetable, otherwise today's challenge
        let stamp = AppSettings.dayStamp(now)
        let due = settings.scheduleOn ? store.lectures(on: stamp).filter(\.counts) + store.piledUp(before: stamp) : []
        let shown = due.isEmpty ? (challenge?.lessonIDs ?? []).compactMap { store.lesson($0) }.filter(\.counts) : Array(due.prefix(8))
        s.lessons = shown.map { p in
            let subj = store.subject(p.subjectID)
            return .init(id: p.id.uuidString, name: p.name, subject: subj?.name ?? "", colorHex: subj?.color.hexString ?? "#888888", done: p.isDone)
        }
        s.subjects = store.todayShares(now: now).map {
            .init(id: $0.id.uuidString, name: $0.name, colorHex: Palette.color($0.colorIndex).hexString, seconds: $0.seconds)
        }
        s.committee = store.currentCommittee?.name
        s.examInDays = store.currentCommittee?.daysToExam(from: now)
        s.achievementsToday = store.achievements.filter { cal.isDate($0.date, inSameDayAs: now) && !$0.key.hasPrefix(Quest.prefix) }
            .compactMap { AchievementInfo.info($0.key)?.title }
        return s
    }

    static func publish(store: Store, settings: AppSettings, dir: URL? = WidgetBridge.container) {
        guard let dir else { return }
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
        return a == b
    }
}
