import Foundation

/// One thing he did in his kingdom. Written once, never changed and never deleted: the kingdom is worked out anew from all of them, so the iPad and the laptop always have the same one.
struct RealmEvent: Codable, Identifiable, Hashable {
    var id: String
    /// What he did, as the kingdom itself wrote it down (JSON).
    var v: String

    /// What comes from outside is looked at before it is kept.
    var isSound: Bool { !id.isEmpty && id.utf16.count < 60 && v.utf16.count < 60_000 }
}

/// What the kingdom gets to know of his study: one line for every day since the first of December 2026.
/// The laptop works it out the same way (`windows/src/model/realm.js`); both are tried out with the same story.
struct RealmDay: Codable, Equatable {
    /// "2026-12-01"
    var d: String
    /// Seconds of study, and the same by the hours of the clock.
    var s = 0
    var h = [Int](repeating: 0, count: 24)
    /// How long he went without stopping, the longest first.
    var r: [Int] = []
    /// Timers to the bell, files finished, weekly tasks, achievements, committees, books finished.
    var b = 0, p = 0, w = 0, a = 0, c = 0, f = 0
    /// Seconds with a book.
    var k = 0
    /// The tasks of the day: done, and all of them.
    var q: [Int]? = nil
    /// Weekly tasks, weeks won against last year, months won against last year.
    var z: [Int]? = nil
    /// There are lectures on that day.
    var u: Int? = nil
    /// "exam"
    var x: String? = nil
}

/// A session as both devices know it: whole seconds, as they are written down.
struct RealmStretch {
    var hours: [(Date, Double)] = []
    var spans: [DateInterval] = []

    init(_ s: StudySession, calendar: Calendar) {
        var s = s
        s.startedAt = Self.whole(s.startedAt)
        s.endedAt = Self.whole(s.endedAt)
        s.pauses = s.pauses?.map { p in var p = p; p.start = Self.whole(p.start); return p }
        s.spread(by: .hour, calendar: calendar) { hours.append(($0, $1)) }
        guard s.source != .manual, !s.withered else { return }
        spans = s.source == .forest ? [DateInterval(start: s.startedAt, duration: max(0, s.activeSeconds))] : s.spans
    }
    static func whole(_ d: Date) -> Date { Date(timeIntervalSince1970: d.timeIntervalSince1970.rounded(.down)) }
}

extension Store {
    // MARK: His kingdom

    /// Something he did there. The journal has it at once; the big file follows when he pauses.
    @discardableResult
    func addDeed(_ e: RealmEvent) -> Bool {
        guard e.isSound, realmIDs.insert(e.id).inserted else { return false }
        realm.append(e)
        appendLines([LedgerLine(realm: e)])
        saveLater?.cancel()
        saveLater = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.saveLater = nil
            self?.save()
        }
        return true
    }
    /// He leaves the kingdom, or the app: nothing waits any longer.
    func saveDeeds() {
        guard saveLater != nil else { return }
        saveLater?.cancel()
        saveLater = nil
        save()
    }
    /// What he did on the other device, or in a copy that is brought back. It is added, never changed.
    func adopt(deeds l: [RealmEvent]) -> Int {
        let fresh = l.filter { $0.isSound && realmIDs.insert($0.id).inserted }
        guard !fresh.isEmpty else { return 0 }
        realm += fresh
        appendLines(fresh.map { LedgerLine(realm: $0) })
        newDeeds?(fresh)
        return fresh.count
    }
    /// All of it as one JSON list, as the kingdom reads it.
    var deedsJSON: String { "[" + realm.map(\.v).joined(separator: ",") + "]" }

    /// Achievements that are paid by another name (a lecture, a day's task) or come again and again.
    private static let paidOtherwise: Set<String> = ["daily-challenge", "weekly-challenge", "lesson-done", "committee-done", "quest-day"]

    func realmDays(now: Date = Date(), calendar cal: Calendar = AppCalendar.current) -> [RealmDay] {
        struct Sum { var day: RealmDay; var s = 0.0, k = 0.0; var h = [Double](repeating: 0, count: 24); var files = Set<String>() }
        guard let first = cal.date(from: DateComponents(year: 2026, month: 12, day: 1)) else { return [] }
        let today = cal.startOfDay(for: now), stamp = AppSettings.dayStamp(now)
        var by: [Date: Sum] = [:]
        /// Changes the day this moment belongs to. Days before December and days to come are not told.
        func on(_ t: Date, _ change: (inout Sum) -> Void) {
            let d = cal.startOfDay(for: t)
            guard d >= first, d <= today else { return }
            change(&by[d, default: Sum(day: RealmDay(d: AppSettings.dayStamp(d)))])
        }
        on(today) { _ in }

        let mine = sessions.filter { $0.endedAt >= first }
        var runs: [DateInterval] = [], bells: [UUID: Date] = [:]
        for s in mine {
            let x = realmStretches[s.id] ?? RealmStretch(s, calendar: cal)
            realmStretches[s.id] = x
            for (t, v) in x.hours { on(t) { $0.s += v; $0.h[cal.component(.hour, from: t)] += v } }
            runs += x.spans
            if s.finishedCountdown { let id = s.sitting?.id ?? s.id; bells[id] = max(bells[id] ?? .distantPast, s.endedAt) }
        }
        // without stopping: what follows on without a gap is one stretch, whatever subject or file it was
        runs.sort { $0.start < $1.start }
        var run: DateInterval?
        func close() { if let r = run, r.duration >= 2700 { on(r.start) { $0.day.r.append(Int(r.duration.rounded())) } } }
        for r in runs {
            if let o = run, r.start.timeIntervalSince(o.end) <= 5 { run = DateInterval(start: o.start, end: max(o.end, r.end)) } else { close(); run = r }
        }
        close()
        for t in bells.values { on(t) { $0.day.b += 1 } }

        func file(_ t: Date, _ subject: UUID, _ name: String) { if !name.isEmpty { on(t) { $0.files.insert(subject.uuidString + name.lowercased()) } } }
        for p in lessons where p.counts { if let t = p.doneAt { file(t, p.subjectID, p.name) } }
        for s in mine { for p in s.parts ?? [] where p.finished { file(s.endedAt, s.subjectID, p.name) } }

        for a in achievements { on(a.date) { o in
            if a.key.hasPrefix("quest:week-") || a.key.hasPrefix("quest:month-") {
                var z = o.day.z ?? [0, 0, 0]
                z[a.key == "quest:week-self" ? 1 : a.key == "quest:month-self" ? 2 : 0] += 1
                o.day.z = z
            }
            switch a.key {
            case "weekly-challenge": o.day.w += 1
            case "committee-done": o.day.c += 1
            default: if !Self.paidOtherwise.contains(a.key), !a.key.hasPrefix(Quest.prefix) { o.day.a = min(5, o.day.a + 1) }
            }
        } }
        for c in dailyChallenges where c.span == .day {
            guard let d = AppSettings.date(from: c.day) else { continue }
            if let l = c.quests, !l.isEmpty {
                let done = l.filter { c.day == stamp ? isDone($0, in: c, now: now) : hasAchievement($0.recordKey, detail: c.day) }.count
                on(d) { $0.day.q = [done, l.count] }
            } else {
                let done = hasAchievement("daily-challenge", detail: c.day)
                on(d) { $0.day.q = [done ? 1 : 0, 1] }
            }
        }

        for r in readings {
            let a = RealmStretch.whole(r.startedAt), e = max(RealmStretch.whole(r.endedAt), a.addingTimeInterval(1))
            var d = max(cal.startOfDay(for: a), first)
            while d < e, let next = cal.date(byAdding: .day, value: 1, to: d) {
                let from = max(a, d), to = min(e, next)
                if to > from { on(d) { $0.k += r.seconds * to.timeIntervalSince(from) / e.timeIntervalSince(a) } }
                d = next
            }
        }
        for b in books where b.onShelf { if let t = b.done { on(t) { $0.day.f += 1 } } }
        for p in lessons where p.scheduled && p.counts { if let d = p.day.flatMap(AppSettings.date(from:)) { on(d) { $0.day.u = 1 } } }
        for c in committees { if let t = c.examDate { on(t) { $0.day.x = "exam" } } }

        // what the adding up of small parts leaves behind the point must not decide
        func whole(_ v: Double) -> Int { Int((((v * 1000).rounded()) / 1000).rounded()) }
        return by.sorted { $0.key < $1.key }.map { _, o in
            var d = o.day
            d.s = whole(o.s)
            d.h = o.h.map(whole)
            d.k = whole(o.k)
            d.p = o.files.count
            d.r.sort(by: >)
            return d
        }
    }
    func realmDaysJSON(now: Date = Date()) -> String {
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        return (try? e.encode(realmDays(now: now))).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
    }
}
