import SwiftUI
import XCTest
@testable import SlidePace

/// Replay the laptop's answers, including the days with nothing to do.
@MainActor
final class GoalsTests: XCTestCase {
    private struct Story: Decodable {
        struct Line: Decodable { let line: String; let fields: GoalFields }
        struct Morning: Decodable {
            let zone, date, noon: String
            let events: [GoalEvent]
            let facts: GoalFacts
            let expected: Answer
        }
        let laptop: Backup
        let cases: [Morning]
        let lines: [Line]
    }

    private struct Answer: Decodable {
        struct Standing: Decodable, Equatable {
            let id, state: String
            let whole, left: Double?
            let done, today, wants, tap: Double
            let doneOn, until: Int?
            let minutesEach: Double
            let byDay: [Int: Double]
            let usual, weekOf: Double?
            let weekDone: Double
        }
        struct Row: Decodable, Equatable {
            let id: String
            let amounts: [Int: Double]
            let share, now, minutes: Double
            let ends: Int?
            let short, lack: Double
            let fits, late: Bool
            let perDay: Double
            let spare: Int?
            let ways: GoalPlan.Ways?
        }
        struct Day: Decodable, Equatable {
            let day: Int
            let free, study, open, used, left: Double
            let items: [GoalPlan.Item]
        }
        struct Week: Decodable, Equatable {
            let id: String
            let done: Double
            let of: Double?
            let over: Bool
        }
        let on, later, done, dropped: [Standing]
        let daily: [String]
        let rows: [Row]
        let days: [Day]
        let week: [Week]
        let first, short, wait: String?
        let free: [Double]
        let keep: Bool
        let offs: [Int]
    }

    private func story() throws -> Story {
        let b = Bundle(for: Self.self)
        let url = try XCTUnwrap(b.url(forResource: "goals", withExtension: "json") ?? b.url(forResource: "goals", withExtension: "json", subdirectory: "Fixtures"))
        return try Store.makeDecoder().decode(Story.self, from: Data(contentsOf: url))
    }

    func testEveryDayAndWeekLikeTheLaptop() throws {
        let file = try story()
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        XCTAssertGreaterThanOrEqual(Set(file.cases.map(\.zone)).count, 4)
        for (i, c) in file.cases.enumerated() {
            let why = "\(i)  \(c.date)  \(c.zone)", expected = c.expected
            var calendar = ScheduleDates.calendar
            calendar.timeZone = try XCTUnwrap(TimeZone(identifier: c.zone))
            let local = calendar.dateComponents([.year, .month, .day], from: try XCTUnwrap(iso.date(from: c.noon)))
            let day = try XCTUnwrap(GoalDay.number(c.date))
            XCTAssertEqual(GoalDay.stamp(day), c.date)
            XCTAssertEqual(ScheduleDates.stamp(try XCTUnwrap(ScheduleDates.calendar.date(from: local)), utc: true), c.date, why)
            let events = Array((c.events + c.events).reversed())
            let goals = Goals(events, today: day, facts: c.facts)
            func group(_ list: [Goal]) -> [Answer.Standing] {
                list.map { g in
                    Answer.Standing(id: g.id, state: g.state, whole: g.whole, left: g.left, done: g.done, today: g.today, wants: g.wants,
                                    tap: g.tap, doneOn: g.doneOn, until: g.until, minutesEach: g.minutesEach,
                                    byDay: g.byDay, usual: g.usual, weekOf: g.weekOf, weekDone: g.weekDone)
                }
            }
            XCTAssertEqual(group(goals.on), expected.on, why)
            XCTAssertEqual(group(goals.later), expected.later, why)
            XCTAssertEqual(group(goals.done), expected.done, why)
            XCTAssertEqual(group(goals.dropped), expected.dropped, why)
            XCTAssertEqual(goals.daily.map(\.id), expected.daily, why)
            XCTAssertEqual(goals.first?.id, expected.first, why)
            let load = goals.load
            XCTAssertEqual(load?.id, expected.short, why)
            XCTAssertEqual(load?.wait?.id, expected.wait, why)
            XCTAssertEqual(goals.time.week, expected.free, why)
            XCTAssertEqual(goals.time.keep, expected.keep, why)
            XCTAssertEqual(goals.time.offs.sorted(), expected.offs, why)
            XCTAssertEqual(goals.plan.order, expected.rows.map(\.id), why)
            for row in expected.rows {
                let p = try XCTUnwrap(goals.plan.by[row.id], why)
                XCTAssertEqual(Answer.Row(id: row.id, amounts: p.amounts, share: p.share, now: p.now, minutes: p.minutes, ends: p.ends,
                                          short: p.short, lack: p.lack, fits: p.fits, late: p.late, perDay: p.perDay, spare: p.spare, ways: p.ways), row, why)
            }
            XCTAssertEqual(goals.plan.days.count, expected.days.count, why)
            for (x, y) in zip(goals.plan.days, expected.days) {
                XCTAssertEqual(Answer.Day(day: x.id, free: x.free, study: x.study, open: x.open, used: x.used, left: x.left, items: x.items), y, why)
            }
            let week = goals.weekGoals(events, facts: c.facts)
            XCTAssertEqual(week.map { Answer.Week(id: $0.id, done: $0.done, of: $0.of, over: $0.over) }, expected.week, why)
        }
    }

    func testOneLineInBothLanguages() throws {
        let file = try story(), c = try XCTUnwrap(file.cases.first)
        let day = try XCTUnwrap(GoalDay.number(c.date))
        for x in file.lines { XCTAssertEqual(GoalWords.readLine(x.line, today: day, facts: c.facts), x.fields, x.line) }
        let old = Lang.code
        defer { Lang.code = old }
        Lang.code = "ar"
        XCTAssertEqual(Lang.direction, .rightToLeft)
        XCTAssertEqual(GoalText.notToday, "مو اليوم")
        XCTAssertTrue(GoalText.amount(.lectures, 0.1).contains("0.1"))
        XCTAssertEqual(GoalText.amount(.weekly, 2), "مرتين")
        Lang.code = "en"
        XCTAssertEqual(Lang.direction, .leftToRight)
        XCTAssertEqual(GoalText.notToday, "Not today")
        XCTAssertEqual(GoalText.amount(.done, 1), "1 step")
    }

    func testCircleAmountUndoAndNotTodayWithoutChallenges() throws {
        let c = try XCTUnwrap(story().cases.first), day = try XCTUnwrap(GoalDay.number(c.date))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = Store(directory: dir)
        store.addGoalEvents(c.events)
        func now() -> Goals { Goals(store.goalEvents, today: day, facts: c.facts) }
        XCTAssertTrue(store.dailyChallenges.isEmpty)
        let first = try XCTUnwrap(now().daily.first)
        XCTAssertEqual(first.wants, 14)
        store.sayGoal(first.event("did", ["day": .date(day), "amount": .number(6)]))
        let part = try XCTUnwrap(now().daily.first)
        XCTAssertEqual(part.wants, 8)
        store.sayGoal(try XCTUnwrap(part.turn(day)))
        let finished = try XCTUnwrap(now().daily.first)
        XCTAssertEqual(finished.today, 14)
        XCTAssertEqual(finished.wants, 0)
        store.sayGoal(try XCTUnwrap(finished.turn(day)))
        XCTAssertEqual(now().daily.first?.wants, 8)
        let week = now().weekGoals(store.goalEvents, facts: c.facts)
        store.sayGoal(first.skip(day))
        XCTAssertTrue(now().daily.isEmpty)
        XCTAssertEqual(now().weekGoals(store.goalEvents, facts: c.facts).first?.of, week.first?.of)
        let tomorrow = Goals(store.goalEvents, today: day + 1, facts: c.facts)
        XCTAssertEqual(tomorrow.plan.by[first.id]?.amounts.values.reduce(0, +), 134)
        XCTAssertGreaterThan(tomorrow.daily.first?.wants ?? 0, 14)
    }

    func testFieldsAndStepsOnlyWriteWhatChanged() throws {
        let day = try XCTUnwrap(GoalDay.number("2026-12-30"))
        var goal = Goal(id: "one")
        goal.name = "Poster"
        goal.minutes = 30
        goal.end = day
        goal.steps = [Goal.Step(id: "a", name: "Draw"), Goal.Step(id: "b", name: "Print")]
        var events = GoalEvent.write(goal.changes(from: nil, today: day), last: 0)
        func current() throws -> Goal { try XCTUnwrap(Goals(events, today: day, facts: GoalFacts()).daily.first) }
        let old = try current()
        XCTAssertTrue(old.changes(from: old, today: day).isEmpty)
        var edit = old
        edit.end = nil
        XCTAssertEqual(edit.changes(from: old, today: day), [old.event("change", ["due": .null])])
        for n in [1.0, 2.0, 1.0] {
            let g = try current(), last = try XCTUnwrap(GoalEvent.ordered(events).last?.ms)
            events += GoalEvent.write([try XCTUnwrap(g.turn(day))], last: last)
            XCTAssertEqual(try current().done, n)
        }
    }

    func testFreeWeekExceptionAndDayOff() {
        var t = GoalTime()
        let d = 20817
        t.week[GoalDay.weekday(d) - 1] = 4
        t.keep = true
        t.offs.formUnion((d + 1)...(d + 3))
        var copy = GoalTime()
        for f in t.changes(from: copy, day: nil) { copy.take(GoalEvent(f)) }
        XCTAssertTrue(copy.keep)
        XCTAssertEqual(copy.free(d), 240)
        t.days[d] = 1.5
        for f in t.changes(from: copy, day: d) { copy.take(GoalEvent(f)) }
        XCTAssertEqual(copy.free(d), 90)
        t.days[d] = nil
        t.offs.remove(d + 2)
        for f in t.changes(from: copy, day: d) { copy.take(GoalEvent(f)) }
        XCTAssertEqual(copy.free(d), 240)
        XCTAssertEqual(copy.offs, [d + 1, d + 3])
        copy.days[d] = 2
        t.week[GoalDay.weekday(d) - 1] = 5
        for f in t.changes(from: copy, day: d) { copy.take(GoalEvent(f)) }
        XCTAssertNil(copy.days[d])
        XCTAssertEqual(copy.free(d), 300)
        XCTAssertEqual(copy.free(d + 7), 300)
        XCTAssertTrue(t.changes(from: copy, day: d).isEmpty)
    }

    func testLaptopBackupJournalAndOlderCopiesOnlyAdd() throws {
        var laptop = try story().laptop
        let events = try XCTUnwrap(laptop.goalEvents)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = Store(directory: dir)
        let size = store.journalSize
        let brought = store.merge(laptop)
        XCTAssertEqual(brought.goals, events.count)
        XCTAssertEqual(brought.total, events.count)
        XCTAssertEqual(store.journal(since: size)?.goalEvents, events)
        let after = store.journalSize
        XCTAssertEqual(store.merge(laptop).goals, 0)
        laptop.goalEvents = nil
        let old = try Store.decodeBackup(Store.makeEncoder().encode(laptop))
        XCTAssertEqual(store.merge(old).goals, 0)
        XCTAssertEqual(store.addGoalEvents(events + [GoalEvent([:])]), 0)
        XCTAssertEqual(store.journalSize, after)
        XCTAssertEqual(store.goalEvents, events)
        let backup = try Store.decodeBackup(store.backupData(settings: [:]))
        XCTAssertEqual(backup.goalEvents, events)
        XCTAssertEqual(Store(directory: dir).goalEvents, events)
        try FileManager.default.removeItem(at: dir.appendingPathComponent("data.json"))
        XCTAssertEqual(Store(directory: dir).goalEvents, events)
        store.save()
        try FileManager.default.removeItem(at: dir.appendingPathComponent("ledger.jsonl"))
        XCTAssertEqual(Store(directory: dir).goalEvents, events)
    }

    func testEventClockAndNewerFieldsSurviveAFile() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let ms: Int64 = 1_800_000_000_000
        let lines: [GoalFields] = [
            ["kind": .text("time"), "keep": .flag(true)],
            ["kind": .text("time"), "keep": .flag(false)],
            ["kind": .text("future"), "extra": .object(["values": .list([.null, .number(2), .flag(false)])])]
        ]
        let events = GoalEvent.write(lines, last: ms + 100, now: now)
        XCTAssertEqual(GoalEvent.ordered(events).map(\.ms), [ms + 101, ms + 102])
        XCTAssertEqual(GoalEvent.ordered(GoalEvent.write(lines, last: ms + 86400000, now: now)).first?.ms, ms)
        let copy = try Store.makeDecoder().decode([GoalEvent].self, from: Store.makeEncoder().encode(events))
        XCTAssertEqual(GoalEvent.fresh(copy + events), events)
        var broken = events[0]
        broken.fields["hours"] = .number(.infinity)
        XCTAssertTrue(GoalEvent.fresh([broken]).isEmpty)
    }

    func testIndependentChangesCrossInTheJournal() throws {
        let c = try XCTUnwrap(story().cases.first), day = try XCTUnwrap(GoalDay.number(c.date))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let a = Store(directory: dir.appendingPathComponent("a")), b = Store(directory: dir.appendingPathComponent("b"))
        XCTAssertEqual(a.addGoalEvents(c.events + c.events), c.events.count)
        let original = try Store.decodeBackup(a.backupData(settings: [:]))
        XCTAssertEqual(b.merge(original).goals, c.events.count)
        let sizeA = a.journalSize, sizeB = b.journalSize
        let goal = try XCTUnwrap(Goals(c.events, today: day, facts: c.facts).on.first)
        a.sayGoal(goal.event("did", ["day": .date(day), "amount": .number(6)]))
        b.sayGoal(goal.event("change", ["most": .number(30)]))
        let fromA = try XCTUnwrap(a.journal(since: sizeA)), fromB = try XCTUnwrap(b.journal(since: sizeB))
        XCTAssertEqual(a.merge(fromB).goals, 1)
        XCTAssertEqual(b.merge(fromA).goals, 1)
        XCTAssertEqual(a.merge(fromB).goals + b.merge(fromA).goals, 0)
        XCTAssertEqual(GoalEvent.ordered(a.goalEvents).map(\.event), GoalEvent.ordered(b.goalEvents).map(\.event))
        for store in [a, b] {
            let g = try XCTUnwrap(Goals(store.goalEvents, today: day, facts: c.facts).daily.first)
            XCTAssertEqual(g.today, 6)
            XCTAssertEqual(g.most, 30)
            XCTAssertEqual(g.wants, 4)
        }
    }

    func testLessonsAndHoursCountOnceInStudyTime() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = Store(directory: dir)
        let date = try XCTUnwrap(AppSettings.date(from: "2026-12-30")).addingTimeInterval(12 * 3600)
        let day = try XCTUnwrap(GoalDay.number("2026-12-30"))
        let subject = store.addSubject(name: "Pathology", colorIndex: 1, secondsPerSlide: 60)
        let exam = Committee(name: "Exam", examDate: date)
        store.committees = [exam]
        var removed = PlannedLesson(subjectID: subject.id, committeeID: exam.id, name: "Old", doneAt: date)
        removed.dropped = true
        store.lessons = [removed, PlannedLesson(subjectID: subject.id, committeeID: exam.id, name: "New", doneAt: date)]
        store.addSession(StudySession(subjectID: subject.id, subjectName: subject.name, fileName: "Notes", startedAt: date,
                                      endedAt: date.addingTimeInterval(5400), activeSeconds: 5400, laps: [], targetSeconds: 60))
        var facts = store.goalFacts(AppSettings.shared)
        facts.studyHours = 4
        XCTAssertEqual(facts.exams.first?.day, day)
        XCTAssertEqual(facts.study, [GoalFacts.Study(day: day, subject: subject.id.uuidString, hours: 1.5, lectures: 1)])
        let fields: [GoalFields] = ["hours", "lectures"].map { unit in
            ["kind": .text("goal"), "goal": .text(unit), "name": .text(unit), "unit": .text(unit), "day": .date(day),
             "target": .number(5), "due": .date(day + 3), "auto": .flag(true), "subject": .text(subject.id.uuidString)]
        }
        let goals = Goals(GoalEvent.write(fields, last: 0), today: day, facts: facts)
        XCTAssertEqual(goals.on.map(\.today), [1.5, 1])
        XCTAssertTrue(goals.on.allSatisfy { $0.turn(day) == nil })
        XCTAssertTrue(goals.plan.days.allSatisfy { $0.used == 0 })
    }
}
