import Foundation

extension GoalEvent {
    /// Also used to join the snapshot and journal on launch, without writing either back.
    static func fresh(_ events: [GoalEvent], after existing: [GoalEvent] = []) -> [GoalEvent] {
        var have = Set(existing.map(\.id))
        return events.filter { !have.contains($0.id) && $0.valid && have.insert($0.id).inserted }
    }
}

extension Store {
    /// Like the kingdom, these are records. They travel in both backups, outside Twin's editable fields.
    @discardableResult
    func adopt(goals events: [GoalEvent]) -> Int {
        let fresh = GoalEvent.fresh(events, after: goalEvents)
        guard !fresh.isEmpty else { return 0 }
        goalEvents.append(contentsOf: fresh)
        appendLines(fresh.map { LedgerLine(goalEvent: $0) })
        return fresh.count
    }

    @discardableResult
    func addGoalEvents(_ events: [GoalEvent]) -> Int {
        let n = adopt(goals: events)
        if n > 0 { save() }
        return n
    }

    func sayGoal(_ lines: GoalFields...) { writeGoals(lines) }

    func writeGoals(_ lines: [GoalFields]) {
        guard !lines.isEmpty else { return }
        let last = GoalEvent.ordered(goalEvents).last?.ms ?? 0
        addGoalEvents(GoalEvent.write(lines, last: last))
    }

    func goalFacts(_ settings: AppSettings) -> GoalFacts {
        var facts = GoalFacts(studyHours: Double(settings.dailyGoalHours), lecture: settings.defaultLessonHours, weekStart: settings.weekStart)
        facts.subjects = activeSubjects.map { GoalFacts.Subject(id: $0.id.uuidString, name: $0.name) }
        facts.exams = committees.compactMap { c in
            guard let date = c.examDate, let d = GoalDay.number(ScheduleDates.stamp(date)) else { return nil }
            return GoalFacts.Exam(id: c.id.uuidString, name: c.name, day: d)
        }
        var totals: [Int: [String: GoalFacts.Study]] = [:]
        let hours = hourBuckets()
        for h in hours.keys.sorted() {
            guard let d = GoalDay.number(ScheduleDates.stamp(h)), let subjects = hours[h] else { continue }
            for (id, seconds) in subjects {
                let key = id.uuidString
                totals[d, default: [:]][key, default: GoalFacts.Study(day: d, subject: key)].hours += seconds / 3600
            }
        }
        for p in lessons where !p.dropped {
            guard let date = p.doneAt, let d = GoalDay.number(ScheduleDates.stamp(date)) else { continue }
            let key = p.subjectID.uuidString
            totals[d, default: [:]][key, default: GoalFacts.Study(day: d, subject: key)].lectures += 1
        }
        for day in totals.keys.sorted() {
            if let subjects = totals[day] { facts.study += subjects.values.sorted { $0.subject < $1.subject } }
        }
        return facts
    }
}
