import XCTest
@testable import SlidePace

/// The numbers of the Statistics page, from fixed sessions: the same rules as `windows/src/ui/stats.jsx`.
final class StatsTests: XCTestCase {
    let a = UUID(), b = UUID()
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }()

    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func session(_ subject: UUID, _ start: Date, minutes: Double, slides: Int = 0, committee: UUID? = nil) -> StudySession {
        var s = StudySession(subjectID: subject, subjectName: subject == a ? "Physiology" : "Pathology", fileName: "Renal.pdf", startedAt: start,
                             endedAt: start.addingTimeInterval(minutes * 60), activeSeconds: minutes * 60, laps: Array(repeating: 60, count: slides),
                             targetSeconds: 300, mode: slides > 0 ? .slides : .stopwatch)
        s.committeeID = committee
        return s
    }

    /// Wednesday 30 December 2026 at noon; the week began on Monday the 28th.
    lazy var now = at(2026, 12, 30, 12)
    lazy var sessions: [StudySession] = [
        session(a, at(2026, 12, 28, 9), minutes: 120, slides: 10),
        session(b, at(2026, 12, 28, 20), minutes: 30, slides: 2),
        session(a, at(2026, 12, 30, 8), minutes: 60, slides: 5),
        session(b, at(2026, 12, 22, 10), minutes: 60),          // the week before, Tuesday morning: before this hour of the week
        session(b, at(2026, 12, 25, 10), minutes: 90),          // the week before, Friday: after it
        session(a, at(2025, 12, 30, 9), minutes: 45),           // a year ago (52 weeks back), Tuesday
        session(a, at(2027, 1, 4, 0), minutes: 10),             // the next week begins: not in this one
    ]

    func days(_ l: [StudySession]) -> [Date: Double] { StatsMath.days(of: l, calendar: cal) }

    func testTheLeavesTurnByDayWeekAndMonth() {
        XCTAssertEqual(StatsMath.leaf(.day, now: now, k: 0, calendar: cal), DateInterval(start: at(2026, 12, 30), end: at(2026, 12, 31)))
        XCTAssertEqual(StatsMath.leaf(.day, now: now, k: -2, calendar: cal)?.start, at(2026, 12, 28))
        XCTAssertEqual(StatsMath.leaf(.week, now: now, k: 0, calendar: cal), DateInterval(start: at(2026, 12, 28), end: at(2027, 1, 4)))
        XCTAssertEqual(StatsMath.leaf(.week, now: now, k: -1, calendar: cal)?.start, at(2026, 12, 21))
        XCTAssertEqual(StatsMath.leaf(.month, now: now, k: 0, calendar: cal), DateInterval(start: at(2026, 12, 1), end: at(2027, 1, 1)))
        XCTAssertEqual(StatsMath.leaf(.month, now: now, k: -12, calendar: cal)?.start, at(2025, 12, 1))
        XCTAssertEqual(StatsMath.leaf(.month, now: now, k: 1, calendar: cal)?.start, at(2027, 1, 1))
        XCTAssertNil(StatsMath.leaf(.committee, now: now, k: 0, calendar: cal))
        XCTAssertNil(StatsMath.leaf(.all, now: now, k: 0, calendar: cal))
    }

    func testTheWeekHasItsOwnNumbers() {
        let r = StatsMath.leaf(.week, now: now, k: 0, calendar: cal)
        let l = StatsMath.sessions(sessions, kind: .week, range: r, committee: nil)
        XCTAssertEqual(l.count, 3, "a session at the very start of the next week is not in this one")
        let f = StatsMath.figures(l, days: days(sessions), range: r)
        XCTAssertEqual(f.seconds, 210 * 60)
        XCTAssertEqual(f.slides, 17)
        XCTAssertEqual(f.sessions, 3)
        XCTAssertEqual(f.studyDays, 2, "Monday and Wednesday")
        XCTAssertEqual(f.perStudyDay, 105 * 60)
        XCTAssertEqual(f.best, at(2026, 12, 28))
        XCTAssertEqual(f.bestSeconds, 150 * 60)
        XCTAssertEqual(f.longest, 120 * 60)
    }

    func testTheDayHasItsSessionsAndTheLongestOne() {
        let r = StatsMath.leaf(.day, now: now, k: -2, calendar: cal)
        let f = StatsMath.figures(StatsMath.sessions(sessions, kind: .day, range: r, committee: nil), days: days(sessions), range: r)
        XCTAssertEqual(f.sessions, 2)
        XCTAssertEqual(f.longest, 120 * 60)
        XCTAssertEqual(f.seconds, 150 * 60)
        let empty = StatsMath.figures([], days: days(sessions), range: StatsMath.leaf(.day, now: now, k: -1, calendar: cal))
        XCTAssertEqual(empty, StatsFigures(), "a day without study has nothing, not even a best day")
    }

    func testTheWeekIsHeldAgainstTheSameHoursOfTheOneBefore() {
        let r = StatsMath.leaf(.week, now: now, k: 0, calendar: cal)
        let time = StatsMath.figures(StatsMath.sessions(sessions, kind: .week, range: r, committee: nil), days: [:], range: r).seconds
        let x = StatsMath.against(sessions, kind: .week, now: now, k: 0, seconds: time, calendar: cal)
        // the week before up to Wednesday noon holds only Tuesday's hour; the year before holds the 45 minutes
        XCTAssertEqual(x, [StatsAgainst(kind: .before, difference: 150 * 60), StatsAgainst(kind: .yearAgo, difference: 165 * 60)])
        // a past leaf is held against the whole one before it
        let last = StatsMath.against(sessions, kind: .week, now: now, k: -1, seconds: 150 * 60, calendar: cal)
        XCTAssertEqual(last, [], "nothing two weeks back, nothing a year before that week")
        XCTAssertEqual(StatsMath.against(sessions, kind: .committee, now: now, k: 0, seconds: 1, calendar: cal), [])
    }

    func testWhatTheComparisonSaysInBothLanguages() {
        let more = StatsAgainst(kind: .before, difference: 2 * 3600), same = StatsAgainst(kind: .yearAgo, difference: 30)
        let was = Lang.code
        defer { Lang.code = was }
        Lang.code = "en"
        XCTAssertEqual(same.text(.week), "As much as a year ago")
        XCTAssertTrue(more.text(.week).hasSuffix("more than the week before"), more.text(.week))
        XCTAssertTrue(StatsAgainst(kind: .before, difference: -3600).text(.day).hasSuffix("less than the day before"))
        Lang.code = "ar"
        XCTAssertEqual(same.text(.month), "مثل نفسك قبل سنة")
        XCTAssertTrue(more.text(.week).hasPrefix("أكثر من الأسبوع اللي قبله"), more.text(.week))
    }

    func testCommitteesStandInTheirOrderInTime() {
        let c1 = Committee(name: "301", examDate: at(2026, 10, 20)), c2 = Committee(name: "303", examDate: nil), c3 = Committee(name: "302", examDate: at(2026, 12, 18))
        let l = [session(a, at(2026, 12, 1, 9), minutes: 50, slides: 4, committee: c3.id), session(b, at(2026, 12, 1, 15), minutes: 70, committee: c3.id),
                 session(a, at(2026, 12, 2, 9), minutes: 40, committee: c3.id), session(a, at(2026, 12, 29, 9), minutes: 30, committee: c2.id),
                 session(b, at(2026, 12, 29, 11), minutes: 20)]
        let order = StatsMath.inOrder([c2, c3, c1], sessions: l)
        XCTAssertEqual(order.map(\.name), ["301", "302", "303"], "by the exam; one without an exam by its first session")
        XCTAssertEqual(StatsMath.committeeAt(order, current: c3.id, k: 0), 1)
        XCTAssertEqual(StatsMath.committeeAt(order, current: c3.id, k: -5), 0)
        XCTAssertEqual(StatsMath.committeeAt(order, current: c3.id, k: 5), 2)
        XCTAssertEqual(StatsMath.committeeAt(order, current: nil, k: 0), 0)
        XCTAssertNil(StatsMath.committeeAt([], current: nil, k: 0))
        let mine = StatsMath.sessions(l, kind: .committee, range: nil, committee: c3.id)
        XCTAssertEqual(mine.count, 3)
        XCTAssertTrue(StatsMath.sessions(l, kind: .committee, range: nil, committee: nil).isEmpty, "no committee, nothing in it")
        let f = StatsMath.figures(mine, days: days(mine), range: nil)
        XCTAssertEqual(f.seconds, 160 * 60)
        XCTAssertEqual(f.studyDays, 2)
        XCTAssertEqual(f.perStudyDay, 80 * 60)
        XCTAssertEqual(f.best, at(2026, 12, 1))
        XCTAssertEqual(f.slides, 4)
    }

    func testTheSubjectsTheMostStudiedFirstAndTheDaysTheNewestFirst() {
        let r = StatsMath.leaf(.week, now: now, k: 0, calendar: cal)
        let l = StatsMath.sessions(sessions, kind: .week, range: r, committee: nil)
        let t = StatsMath.totals(l, name: { $0.subjectName }, colorIndex: { $0 == self.a ? 1 : 2 })
        XCTAssertEqual(t.map(\.name), ["Physiology", "Pathology"])
        XCTAssertEqual(t.first?.seconds, 180 * 60)
        XCTAssertEqual(t.first?.slides, 15)
        XCTAssertEqual(t.first?.sessions, 2)
        let d = StatsMath.byDay(l, calendar: cal)
        XCTAssertEqual(d.map(\.day), [at(2026, 12, 30), at(2026, 12, 28)])
        XCTAssertEqual(d.last?.sessions.map(\.subjectName), ["Pathology", "Physiology"], "the latest of a day first")
    }

    func testOnlyTheSubjectWhenOneIsChosen() {
        let r = StatsMath.leaf(.week, now: now, k: 0, calendar: cal)
        let l = StatsMath.sessions(sessions, kind: .week, range: r, committee: nil, subject: b)
        XCTAssertEqual(l.map { $0.activeSeconds }, [1800.0])
        let x = StatsMath.against(sessions, kind: .week, now: now, k: 0, seconds: 30 * 60, calendar: cal, subject: b)
        XCTAssertEqual(x, [StatsAgainst(kind: .before, difference: -30 * 60)])
    }
}
