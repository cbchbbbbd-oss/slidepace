import Foundation

/// What a lesson really cost: the study time and pages recorded for it.
struct LessonCost: Equatable {
    var seconds: Double
    var pages: Int?
    var sessions: Int
    var perPage: Double? { pages.flatMap { $0 > 0 && seconds > 0 ? seconds / Double($0) : nil } }
}

/// How long going through finished lessons again should take.
struct RevisionPlan: Equatable {
    struct Row: Identifiable, Equatable {
        var id: UUID
        var name: String
        var lessons: Int
        var measured: Int
        /// What it cost the first time.
        var first: Double
        var again: Double
        /// Only the time that was really recorded.
        var spent: Double
    }
    var rows: [Row] = []
    var lessons = 0
    var pages = 0
    var first = 0.0
    var again = 0.0
    var spent = 0.0
    /// Lessons with no recorded time, counted at your average.
    var guessed = 0
    /// Your own revision speed (0.4 = 40% of the first time), once three lessons have been revised.
    var learned: Double?
}

/// Choices made on the preview before a timetable goes in.
struct ScheduleImportResult: Equatable {
    var added = 0, moved = 0, unchanged = 0, subjects = 0
    var committee = ""
}

/// Which days and piles are open on the home screen, remembered for the day. A new day opens by itself and closes the ones before it.
struct LectureFolds: Equatable {
    private(set) var today: String
    var days: Set<String>
    var pile: Bool
    /// One subject at a time, so the list stays short.
    var subject: UUID?

    init(_ saved: String, today: String) {
        let p = saved.components(separatedBy: "|")
        self.today = today
        pile = p.count == 4 && p[2] == "1"
        if p.count == 4, p[0] == today {
            days = Set(p[1].split(separator: ",").map(String.init))
            subject = UUID(uuidString: p[3])
        } else {
            days = [today]
            subject = nil
        }
    }

    var saved: String { [today, days.sorted().joined(separator: ","), pile ? "1" : "0", subject?.uuidString ?? ""].joined(separator: "|") }

    mutating func toggle(day: String) { if days.remove(day) == nil { days.insert(day) } }
    mutating func toggle(subject s: UUID) { subject = subject == s ? nil : s }
}

extension Store {

    // MARK: The day's lectures

    /// Lectures of this day in the current committee.
    func lectures(on day: String) -> [PlannedLesson] {
        lessons.filter { $0.committeeID == currentCommitteeID && currentCommitteeID != nil && $0.scheduled && !$0.dropped && $0.day == day }
            .sorted { ($0.start ?? "") < ($1.start ?? "") }
    }

    /// Lectures of earlier days you haven't studied yet: they pile up until you do them or take them off.
    func piledUp(before day: String) -> [PlannedLesson] {
        lessons.filter { $0.committeeID == currentCommitteeID && currentCommitteeID != nil && $0.scheduled && $0.counts && !$0.isDone && ($0.day ?? "9") < day }
            .sorted { ($0.day ?? "", $0.start ?? "") > ($1.day ?? "", $1.start ?? "") }
    }

    /// The committee's days that have come so far, oldest first. A day joins when it starts, never before.
    func lectureDays(through day: String) -> [String] {
        Set(lessons.filter { $0.committeeID == currentCommitteeID && currentCommitteeID != nil && $0.scheduled && !$0.dropped }.compactMap(\.day)).filter { $0 <= day }.sorted()
    }

    struct SubjectPile: Identifiable, Equatable {
        var id: UUID
        /// In the order they were taught.
        var lessons: [PlannedLesson]
    }

    /// What piled up, subject by subject, the biggest pile first.
    func piles(before day: String) -> [SubjectPile] {
        Dictionary(grouping: piledUp(before: day), by: \.subjectID)
            .map { SubjectPile(id: $0.key, lessons: $0.value.reversed()) }
            .sorted { a, b in
                a.lessons.count != b.lessons.count ? a.lessons.count > b.lessons.count : (subject(a.id)?.name ?? "") < (subject(b.id)?.name ?? "")
            }
    }

    /// How many lectures wait on each day after today, as on the laptop (`coming` in store.js).
    func comingLectures(after now: Date, subjectID: UUID? = nil) -> [Date: Int] {
        let today = AppCalendar.current.startOfDay(for: now)
        var out: [Date: Int] = [:]
        for p in lessons where p.counts && !p.isDone && (subjectID == nil || p.subjectID == subjectID) {
            guard let stamp = p.day, let d = AppSettings.date(from: stamp) else { continue }
            let day = AppCalendar.current.startOfDay(for: d)
            if day > today { out[day, default: 0] += 1 }
        }
        return out
    }

    /// Postponed with no new date yet.
    var undated: [PlannedLesson] {
        lessons.filter { $0.committeeID == currentCommitteeID && currentCommitteeID != nil && $0.scheduled && $0.counts && !$0.isDone && $0.day == nil }
    }

    /// The next day after this one that has lectures.
    func nextLectureDay(after day: String) -> String? {
        lessons.filter { $0.committeeID == currentCommitteeID && $0.scheduled && $0.counts && ($0.day ?? "") > day }.compactMap(\.day).min()
    }

    var hasSchedule: Bool { lessons.contains { $0.committeeID == currentCommitteeID && $0.scheduled && !$0.dropped } }

    func cost(of p: PlannedLesson) -> LessonCost {
        let s = sessions.filter { matches($0, p) }
        let shares = s.compactMap { $0.share(of: p.name) }, pages = s.reduce(0) { $0 + ($1.parts == nil ? $1.pagesDone ?? 0 : $1.share(of: p.name)?.pages ?? 0) }
        return LessonCost(seconds: shares.reduce(0) { $0 + $1.seconds }, pages: p.pages ?? (pages > 0 ? pages : nil), sessions: s.count)
    }

    func matches(_ s: StudySession, _ p: PlannedLesson) -> Bool {
        s.subjectID == p.subjectID && s.fileNames.contains { $0.caseInsensitiveCompare(p.name) == .orderedSame } && (s.committeeID == nil || s.committeeID == p.committeeID)
    }

    /// "I studied this": marks it done, keeps the pages, and records time you studied away from the timer.
    func finishLesson(_ id: UUID, pages: Int?, extraSeconds: Double = 0, at now: Date = Date()) {
        guard var p = lesson(id) else { return }
        if let pages, pages > 0 { p.pages = pages }
        let before = studiedSeconds(for: p)
        if extraSeconds >= 60, let subject = subject(p.subjectID) {
            var s = StudySession(subjectID: p.subjectID, subjectName: subject.name, fileName: p.name, startedAt: now.addingTimeInterval(-extraSeconds), endedAt: now,
                                 activeSeconds: extraSeconds, laps: [], targetSeconds: subject.secondsPerSlide, mode: .stopwatch, pagesPlanned: p.pages,
                                 pagesDone: before < 60 ? p.pages : nil, source: .manual)
            s.committeeID = p.committeeID
            addSession(s)
        }
        if p.isDone { p.revisedAt.append(now) } else { p.doneAt = now }
        updateLesson(p)
    }

    // MARK: Putting a timetable in

    /// Who teaches what, from the lectures already here (helps read the next file).
    var knownLecturers: [String: String] {
        var out: [String: String] = [:]
        for p in lessons { if let t = p.lecturer, let s = subject(p.subjectID) { out[t] = s.name } }
        return out
    }

    /// The subject this name means: "Medical Pathology" goes to your "Patho" if you have it.
    func subject(matching name: String) -> Subject? {
        let key = MedSubject.key(for: name)
        return activeSubjects.first { MedSubject.key(for: $0.name) == key } ?? subjects.first { MedSubject.key(for: $0.name) == key }
    }

    /// Adds the timetable's lectures. Putting in a newer version of the same file moves what changed and never doubles a lesson.
    @discardableResult
    func importSchedule(_ d: ScheduleDraft, into committeeID: UUID?, at now: Date = Date()) -> ScheduleImportResult {
        var r = ScheduleImportResult()
        var examDate = d.examDay.flatMap { AppSettings.date(from: $0) }
        if let e = examDate, let hm = d.examStart { examDate = AppCalendar.current.date(byAdding: .minute, value: ScheduleDates.minutes(hm), to: AppCalendar.current.startOfDay(for: e)) }
        let c: Committee
        if let id = committeeID, var old = committee(id) {
            if let examDate { old.examDate = examDate; updateCommittee(old) }
            setCurrentCommittee(id)
            c = old
        } else { c = addCommittee(name: d.name, examDate: examDate) }
        r.committee = c.name
        var lines: [LedgerLine] = [], order = 0.0
        for l in d.lectures where l.include {
            let title = l.title.trimmed
            guard !title.isEmpty else { continue }
            let name = l.subject.isEmpty ? Lang.t("Other lectures") : l.subject
            let s: Subject
            if let have = subject(matching: name) { s = have; if have.archived { setArchived(false, for: have.id) } } else { s = addSubject(name: name, colorIndex: Palette.free(subjects), secondsPerSlide: 300); r.subjects += 1 }
            if let i = lessons.firstIndex(where: { $0.committeeID == c.id && $0.subjectID == s.id && $0.name.caseInsensitiveCompare(title) == .orderedSame }) {
                var p = lessons[i]
                let old = p
                p.day = l.day ?? p.day; p.start = l.start ?? p.start; p.end = l.end ?? p.end; p.lecturer = l.lecturer ?? p.lecturer
                p.online = l.online; p.cancelled = l.cancelled; p.pages = p.pages ?? l.pages; p.scheduled = true; p.dropped = false
                if p != old { lessons[i] = p; lines.append(LedgerLine(lesson: p)); r.moved += 1 } else { r.unchanged += 1 }
            } else {
                order += 1
                var p = PlannedLesson(subjectID: s.id, committeeID: c.id, name: title, pages: l.pages, createdAt: now.addingTimeInterval(order))
                p.day = l.day; p.start = l.start; p.end = l.end; p.lecturer = l.lecturer; p.online = l.online; p.cancelled = l.cancelled; p.scheduled = true
                lessons.append(p)
                lines.append(LedgerLine(lesson: p))
                r.added += 1
            }
        }
        appendLines(lines)
        save()
        return r
    }

    // MARK: Changes from the group

    var scheduledItems: [ScheduledItem] {
        lessons.filter { $0.committeeID == currentCommitteeID && $0.scheduled && $0.counts }.map {
            ScheduledItem(id: $0.id, title: $0.name, subject: subject($0.subjectID)?.name ?? "", lecturer: $0.lecturer, day: $0.day, start: $0.start, end: $0.end, done: $0.isDone)
        }
    }

    /// Applies the accepted changes and returns the lessons as they were, for Undo.
    @discardableResult
    func apply(_ changes: [ScheduleChange]) -> ScheduleUndo {
        var undo = ScheduleUndo()
        func edit(_ id: UUID, _ change: (inout PlannedLesson) -> Void) {
            guard var p = lesson(id) else { return }
            if !undo.lessons.contains(where: { $0.id == id }) { undo.lessons.append(p) }
            change(&p)
            updateLesson(p)
        }
        for c in changes {
            switch c.kind {
            case .cancel: for id in c.items { edit(id) { $0.cancelled = true } }
            case .online(let on): for id in c.items { edit(id) { $0.online = on } }
            case .move(let day, let start, let end): for id in c.items { edit(id) { $0.day = day; if let start { $0.start = start; $0.end = end } } }
            case .add(let day, let start, let end, let subjectName, let title, let lecturer):
                guard let committeeID = currentCommitteeID else { continue }
                let name = subjectName.isEmpty ? Lang.t("Other lectures") : subjectName
                let s = subject(matching: name) ?? addSubject(name: name, colorIndex: Palette.free(subjects), secondsPerSlide: 300)
                var unique = title, n = 2
                while lessons.contains(where: { $0.committeeID == committeeID && $0.subjectID == s.id && $0.counts && $0.name.caseInsensitiveCompare(unique) == .orderedSame }) { unique = "\(title) \(n)"; n += 1 }
                guard let made = addLesson(subjectID: s.id, committeeID: committeeID, name: unique) else { continue }
                var p = made
                p.day = day; p.start = start; p.end = end; p.lecturer = lecturer; p.scheduled = true
                updateLesson(p)
                undo.added.append(p.id)
            case .exam(let day, let start):
                guard var c = currentCommittee, let d = AppSettings.date(from: day) else { continue }
                undo.committee = undo.committee ?? c
                let old = c.examDate.map { AppCalendar.current.dateComponents([.hour, .minute], from: $0) }
                let minutes = start.map(ScheduleDates.minutes) ?? ((old?.hour ?? 0) * 60 + (old?.minute ?? 0))
                c.examDate = AppCalendar.current.date(byAdding: .minute, value: minutes, to: AppCalendar.current.startOfDay(for: d))
                updateCommittee(c)
            }
        }
        return undo
    }

    func revert(_ u: ScheduleUndo) {
        for p in u.lessons { updateLesson(p) }
        for id in u.added { dropLesson(id) }
        if let c = u.committee { updateCommittee(c) }
    }

    // MARK: Going through it all again

    /// Study time before a lesson was finished, and after.
    private func split(_ p: PlannedLesson) -> (first: Double, again: Double) {
        guard let done = p.doneAt else { return (studiedSeconds(for: p), 0) }
        var a = 0.0, b = 0.0
        for s in sessions where matches(s, p) { if s.startedAt <= done { a += s.activeSeconds } else { b += s.activeSeconds } }
        return (a, b)
    }

    /// Your own speed the second time (0.4 = 40% of the first), once three lessons have been revised.
    func learnedRevision() -> Double? {
        let ratios = lessons.filter { $0.counts && !$0.revisedAt.isEmpty }.compactMap { p -> Double? in
            let s = split(p)
            guard s.first > 300, s.again > 60 else { return nil }
            return s.again / Double(p.revisedAt.count) / s.first
        }.sorted()
        return ratios.count >= 3 ? min(1.5, max(0.05, Store.percentile(ratios, 0.5))) : nil
    }

    /// Going over it again takes less: what you set, what your own revisions show, or half.
    var revisionSpeed: Double {
        let set = AppSettings.shared.revisionSpeed
        return set > 0 ? set : learnedRevision() ?? 0.5
    }

    func revisionPlan(committeeID: UUID?, speed: Double?, defaultHours: Double) -> RevisionPlan {
        var plan = RevisionPlan()
        let mine = lessons.filter { $0.committeeID == committeeID && committeeID != nil && $0.counts }
        plan.learned = learnedRevision()
        let k = speed ?? plan.learned ?? 0.5
        for s in subjects {
            let l = mine.filter { $0.subjectID == s.id }
            guard !l.isEmpty else { continue }
            var row = RevisionPlan.Row(id: s.id, name: s.name, lessons: l.count, measured: 0, first: 0, again: 0, spent: 0)
            for p in l {
                let c = split(p).first
                row.spent += c
                let first: Double
                if c >= 300 { first = c; row.measured += 1 } else { first = estimate(for: p, defaultHours: defaultHours).total; plan.guessed += 1 }
                row.first += first
                row.again += first * k
                plan.pages += p.pages ?? 0
            }
            plan.rows.append(row)
            plan.lessons += l.count; plan.first += row.first; plan.again += row.again; plan.spent += row.spent
        }
        plan.rows.sort { $0.again > $1.again }
        return plan
    }

    /// Starts a round: every lesson gets a fresh tick to earn.
    func startRevision(committeeID: UUID, at now: Date = Date()) {
        guard var c = committee(committeeID) else { return }
        c.revisionStartedAt = now
        updateCommittee(c)
    }

    func stopRevision(committeeID: UUID) {
        guard var c = committee(committeeID) else { return }
        c.revisionStartedAt = nil
        updateCommittee(c)
    }

    func isRevised(_ p: PlannedLesson) -> Bool {
        guard let since = committee(p.committeeID)?.revisionStartedAt, let last = p.revisedAt.last else { return false }
        return last >= since
    }

    func setRevised(_ id: UUID, _ on: Bool, at now: Date = Date()) {
        guard var p = lesson(id) else { return }
        if on { p.revisedAt.append(now) } else if isRevised(p) { p.revisedAt.removeLast() }
        updateLesson(p)
    }
}

struct ScheduleUndo: Equatable {
    var lessons: [PlannedLesson] = []
    var added: [UUID] = []
    var committee: Committee?
    var isEmpty: Bool { lessons.isEmpty && added.isEmpty && committee == nil }
}
