import XCTest
@testable import SlidePace

/// The same days as windows/test/quests.mjs, in the iPad's local time.
@MainActor
final class QuestTests: XCTestCase {
    private var dir: URL!
    private var store: Store!
    private var subject: Subject!
    private var other: Subject!
    private var now: Date { at("2026-12-31", 14) }

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("quests-\(UUID().uuidString)")
        store = Store(directory: dir)
        AppCalendar.weekStart = 2
        subject = store.addSubject(name: "Pathology", colorIndex: 0, secondsPerSlide: 300)
        other = store.addSubject(name: "Pharmacology", colorIndex: 1, secondsPerSlide: 300)
        store.addCommittee(name: "C1")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    private func at(_ day: String, _ hour: Int = 0) -> Date {
        AppSettings.date(from: day)!.addingTimeInterval(Double(hour) * 3600)
    }

    private func sit(_ day: String, _ hour: Int, _ minutes: Double, in s: Subject? = nil) -> StudySession {
        let start = at(day, hour), who = s ?? subject!
        return StudySession(subjectID: who.id, subjectName: who.name, fileName: "", startedAt: start, endedAt: start.addingTimeInterval(minutes * 60),
                            activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch)
    }

    func testLeastWithAndWithoutLectures() {
        let s = AppSettings(defaults: UserDefaults(suiteName: "quests-\(UUID().uuidString)")!)
        var a = PlannedLesson(subjectID: subject.id, committeeID: store.currentCommitteeID!, name: "a")
        a.day = "2026-12-31"; a.scheduled = true
        var b = PlannedLesson(subjectID: subject.id, committeeID: store.currentCommitteeID!, name: "b")
        b.day = "2027-01-02"; b.scheduled = true; b.cancelled = true
        store.lessons = [a, b]
        XCTAssertEqual(store.leastHours(at: now, settings: s), 3)
        XCTAssertEqual(store.leastHours(at: at("2027-01-01"), settings: s), 6)
        XCTAssertEqual(store.leastHours(at: at("2027-01-02"), settings: s), 6)
        s.classDayHours = 4; s.dailyGoalHours = 7
        XCTAssertEqual(store.leastHours(at: now, settings: s), 4)
        store.lessons[0].dropped = true
        XCTAssertEqual(store.leastHours(at: now, settings: s), 7)
    }

    func testEveryDayIsDifferentAndPossible() {
        let record = DailyChallenge(day: "2026-12-31", lessonIDs: [], hours: 6)
        var seen = Set<[Quest]>(), kinds = Set<Quest.Kind>()
        var lately: [[Quest.Kind]] = [[], []]
        for day in 739900..<(739900 + 365) {
            let c = Quest.Standing(day: day, hour: 8, hours: 6, subjects: 5, pages: 32, left: other.id, asked: true, book: true, pile: 9, given: 2, lessons: 2, before: 240)
            let rest = Set(lately.joined()), list = Quest.pick(c, lately: rest), extra = list.dropFirst(2).map(\.kind)
            XCTAssertEqual(list.count, 5)
            XCTAssertEqual(list.prefix(2).map(\.kind), [.lessons, .hours])
            XCTAssertEqual(Set(extra).count, 3)
            XCTAssertTrue(rest.isDisjoint(with: extra))
            kinds.formUnion(extra); seen.insert(list); lately = [lately[1], extra]
            for q in list {
                XCTAssertGreaterThan(q.target, 0)
                XCTAssertFalse(q.title(in: store, challenge: record).isEmpty)
                XCTAssertFalse(q.image.isEmpty)
                if [.stretch, .evening, .subject, .half].contains(q.kind) { XCTAssertLessThanOrEqual(q.target, 216) }
            }
        }
        XCTAssertGreaterThan(seen.count, 340)
        XCTAssertEqual(kinds.count, 16)
        let late = Quest.pick(.init(day: 5, hour: 21, hours: 1, subjects: 0))
        XCTAssertFalse(late.contains { [.early, .evening, .both, .half, .subject, .lessons].contains($0.kind) })
        XCTAssertEqual((0..<4).map { Quest.luck(739981, $0) }, [2629995801, 2408711285, 2109985962, 1414626772])
    }

    func testChangingHoursKeepsTheDraw() throws {
        store.addSession(sit("2026-12-30", 9, 200))
        let a = try XCTUnwrap(store.makeDailyChallenge(hours: 6, defaultHours: 2, now: now).quests)
        let b = try XCTUnwrap(store.makeDailyChallenge(hours: 4, defaultHours: 2, now: now.addingTimeInterval(1)).quests)
        XCTAssertEqual(a.dropFirst(), b.dropFirst())
        XCTAssertEqual(b.first, Quest(.hours, 240))
        XCTAssertEqual(store.latelyAsked(now: at("2027-01-02")), Set(b.map(\.kind)))
        XCTAssertTrue(store.latelyAsked(now: at("2027-01-03")).isEmpty)
    }

    func testWeekStandsAndCanAskForMore() throws {
        store.addSessions([sit("2026-12-22", 9, 400), sit("2026-12-29", 9, 130, in: other)])
        let c = store.fixWeek(hours: 35, now: now)
        XCTAssertEqual(c.day, "week:2026-12-28")
        XCTAssertEqual(c.hours, 35)
        XCTAssertEqual(c.quests?.count, 5)
        XCTAssertEqual(store.fixWeek(hours: 20, now: now), c)
        let s = AppSettings(defaults: UserDefaults(suiteName: "weeks-\(UUID().uuidString)")!)
        s.weeklyGoalHours = 10
        XCTAssertEqual(store.weekGoal(now: now, settings: s), 35)
        var n = 5
        while store.canAskMore(now: now), n < 15 {
            n += 1
            XCTAssertEqual(store.oneMore(now: now)?.quests?.count, n)
        }
        XCTAssertFalse(store.canAskMore(now: now))
        XCTAssertGreaterThanOrEqual(n, 9)
        let list = try XCTUnwrap(store.challenge(.week, now: now)?.quests)
        XCTAssertEqual(Set(list.map(\.kind)).count, n)
        for q in list {
            XCTAssertFalse(q.title(in: store, challenge: c).isEmpty)
            XCTAssertFalse(q.detail.isEmpty)
            XCTAssertNotNil(AchievementInfo.info(q.recordKey(in: c)))
        }
        XCTAssertEqual(store.weekGoal(now: at("2027-01-05"), settings: s), 10)
        XCTAssertNil(store.todaysChallenge(now: now))
        XCTAssertNil(store.realmDays(now: now).first { $0.d == c.firstDay }?.q)
    }

    func testMeAgainstMe() throws {
        store.addSessions([sit("2025-12-31", 9, 120), sit("2025-12-30", 9, 60), sit("2025-12-05", 9, 300), sit("2026-12-31", 8, 90)])
        let l = store.yearAgo(now: now)
        XCTAssertEqual(l.map(\.then), [120, 180, 480])
        XCTAssertEqual(l[0].now, 90)
        XCTAssertEqual(AppSettings.dayStamp(l[1].from), "2025-12-29")
        XCTAssertFalse(l.contains { $0.taken || $0.won })
        store.takeOn(.day, now: now)
        XCTAssertTrue(store.yearAgo(now: now)[0].taken)
        XCTAssertEqual(store.todaysChallenge(now: now)?.quests?.last, Quest(.beatSelf, 121))
        XCTAssertNil(store.takeOn(.day, now: now))
        store.takeOn(.week, now: now)
        XCTAssertFalse(store.canAskMore(now: now))
        store.takeOn(.month, now: now)
        XCTAssertEqual(store.challenge(.month, now: now)?.day, "month:2026-12-01")
        XCTAssertEqual(store.challenge(.month, now: now)?.quests, [Quest(.beatSelf, 481)])
        XCTAssertEqual(store.fixWeek(hours: 30, now: now).quests?.filter { $0.kind == .beatSelf }.count, 1)
        store.addSession(sit("2026-12-31", 10, 100))
        store.evaluateAchievements(announce: false, now: now)
        XCTAssertTrue(store.hasAchievement("quest:self", detail: "2026-12-31"))
        XCTAssertTrue(store.hasAchievement("quest:week-self", detail: "2026-12-28"))
        XCTAssertFalse(store.hasAchievement("quest:month-self"))
        let z = try XCTUnwrap(store.realmDays(now: now).first { $0.d == "2026-12-31" }?.z)
        XCTAssertEqual(z[1], 1)
        XCTAssertEqual(z[2], 0)
        store.addSession(sit("2026-12-31", 12, 300))
        store.evaluateAchievements(announce: false, now: now)
        XCTAssertTrue(store.hasAchievement("quest:month-self", detail: "2026-12-01"))
        XCTAssertEqual(store.timesUnlocked("quest:week-self"), 1)
        XCTAssertEqual(store.realmDays(now: now).last?.z?[2], 1)
        XCTAssertEqual(store.yearAgo(now: now).map(\.won), [true, true, true])
    }

    func testLeapDayLooksBackAtThe28th() {
        store.addSession(sit("2027-02-28", 9, 50))
        XCTAssertEqual(store.yearAgo(now: at("2028-02-29", 12))[0].then, 50)
    }

    func testNothingTakenNothingSaidToTheKingdom() throws {
        store.addSessions([sit("2026-12-31", 8, 90), sit("2025-12-31", 9, 9)])
        XCTAssertNil(store.takeOn(.day, now: now))
        let day = try XCTUnwrap(store.realmDays(now: now).first)
        XCTAssertNil(day.z)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(day)) as? [String: Any])
        XCTAssertNil(json["z"])
        store.achievements.append(UnlockedAchievement(key: "quest:week-bells", date: now, detail: "2026-12-28"))
        XCTAssertEqual(store.realmDays(now: now).first?.z, [1, 0, 0])
    }

    func testOldRecordsStayAndNewFieldsTravel() throws {
        let d = at("2023-01-01")
        store.dailyChallenges = (0..<1200).map { i in
            let date = AppCalendar.current.date(byAdding: .day, value: i, to: d)!
            return DailyChallenge(day: AppSettings.dayStamp(date), lessonIDs: [], hours: 1, createdAt: date, quests: [])
        }
        store.makeDailyChallenge(hours: 3, defaultHours: 2, now: now)
        XCTAssertEqual(store.dailyChallenges.count, 1201)
        let old = try Store.makeDecoder().decode(Quest.self, from: Data(#"{"kind":"unknown","target":60}"#.utf8))
        XCTAssertEqual(old, Quest(.hours, 60))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Store.makeEncoder().encode(old)) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["kind", "target"])
        let q = [Quest(.subject, 30, of: subject.id), Quest(.days, 5, each: 60), Quest(.half, 60, at: 15)]
        XCTAssertEqual(try Store.makeDecoder().decode([Quest].self, from: Store.makeEncoder().encode(q)), q)
    }
}
