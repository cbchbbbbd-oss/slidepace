import XCTest
@testable import SlidePace

/// Files that are finished, slides that are said once, his own rule for the streak, studying until the adhan, and who plants in Forest.
/// (That the laptop counts the same is a matter for LaptopTests.)
@MainActor
final class StudyRulesTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var subject: Subject!
    let cal = AppCalendar.current

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("rules-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "rules-\(UUID().uuidString)")!)
        subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    @discardableResult
    func study(_ file: String, minutes: Double = 40, pages: Int? = nil, done: Int? = nil, finished: Bool? = nil, ended: Date? = nil) -> StudySession {
        let end = ended ?? cal.startOfDay(for: Date()).addingTimeInterval(12 * 3600)
        var s = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: file, startedAt: end.addingTimeInterval(-minutes * 60), endedAt: end, activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch)
        s.pagesPlanned = pages
        s.pagesDone = done
        if let finished { s.parts = [StudyPart(name: file, pages: pages, done: done, finished: finished)] }
        store.addSession(s)
        return s
    }

    // MARK: Files

    func testTheSlidesOfAFileAreSaidOnce() throws {
        store.setPages("Shock", subjectID: subject.id, 23)
        XCTAssertEqual(store.knownPages("shock", subjectID: subject.id), 23)
        // the app is closed and opened again
        let again = Store(directory: dir, exportURL: nil)
        XCTAssertEqual(again.knownPages("Shock", subjectID: subject.id), 23, "kept for good")
        // ten of them done: thirteen are left, and the file still has 23
        study("Shock", pages: 23, done: 10, finished: false)
        XCTAssertEqual(store.partFor("Shock", subjectID: subject.id).pages, 13)
        XCTAssertEqual(store.knownPages("Shock", subjectID: subject.id), 23)
        // a lecture of the plan keeps the number itself
        let c = store.addCommittee(name: "Committee 304", examDate: nil)
        store.setCurrentCommittee(c.id)
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Edema"))
        store.setPages("edema", subjectID: subject.id, 41)
        XCTAssertEqual(store.lesson(p.id)?.pages, 41)
        XCTAssertNil(store.filePages[subject.id.uuidString]?["edema"])
    }

    func testFinishedFilesAreCrossedOutAndStandLast() throws {
        let c = store.addCommittee(name: "Committee 304", examDate: nil)
        store.setCurrentCommittee(c.id)
        for n in ["Cell injury", "Neoplasia", "Shock"] { store.addLesson(subjectID: subject.id, committeeID: c.id, name: n, pages: 20) }
        store.completeLesson(named: "Cell injury", subjectID: subject.id)
        study("My own summary", pages: 12, done: 12, finished: true)
        study("Something open", pages: 30, done: 5, finished: false)
        let l = store.filesFor(subject.id)
        XCTAssertEqual(l.filter { !$0.done }.map(\.name), ["Neoplasia", "Shock", "Something open"])
        XCTAssertEqual(Set(l.filter(\.done).map(\.name)), ["Cell injury", "My own summary"])
        XCTAssertEqual(l.prefix(3).filter(\.done).count, 0, "what is done stands last")
        // finished on the laptop: it comes over as an ordinary word about the lecture
        store.adopt({ var p = store.lessons.first { $0.name == "Shock" }!; p.doneAt = Date(); return p }(), fields: ["doneAt"])
        XCTAssertTrue(store.fileMark("Shock", subjectID: subject.id).done)
    }

    func testAFinishedFileSaysHowManySlidesItHad() {
        let c = SessionController(subject: subject, mode: .stopwatch, parts: [StudyPart(name: "New lecture")], store: store, settings: settings, time: FakeTime(), startTimer: false)
        var part = c.parts[0]
        part.done = 23
        part.finished = true
        c.end(pagesDone: nil, note: "", parts: [part])
        XCTAssertEqual(store.knownPages("New lecture", subjectID: subject.id), 23)
        XCTAssertTrue(store.fileMark("New lecture", subjectID: subject.id).done)
    }

    func testAFileOfTheIPadIsRead() throws {
        let pdf = dir.appendingPathComponent("Heart failure II.pdf"), r = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 100))
        try r.writePDF(to: pdf) { c in for _ in 0..<7 { c.beginPage() } }
        let f = try XCTUnwrap(StudyFile.read(pdf))
        XCTAssertEqual(f.name, "Heart failure II")
        XCTAssertEqual(f.pages, 7)
    }

    // MARK: Slides of a day, and the streak

    func testSlidesOfTodayAreWhatHeSaidOrWhatTheTimerCounted() {
        study("A", done: 14)
        var s = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: "B", startedAt: cal.startOfDay(for: Date()).addingTimeInterval(3600), endedAt: cal.startOfDay(for: Date()).addingTimeInterval(7200), activeSeconds: 3000, laps: [100, 200, 300], targetSeconds: 300, mode: .slides)
        store.addSession(s)
        XCTAssertEqual(store.slides(on: Date()), 17)
        s = study("C", done: 5, ended: cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: Date()))!.addingTimeInterval(12 * 3600))
        XCTAssertEqual(store.slides(on: Date()), 17, "yesterday is another day")
        XCTAssertEqual(store.slides(on: s.endedAt), 5)
    }

    func testHisRuleSaysWhichDayCounts() {
        let noon = cal.startOfDay(for: Date()).addingTimeInterval(12 * 3600)
        for (back, minutes, slides) in [(0, 50.0, 25), (1, 95.0, 5), (2, 100.0, 30), (3, 20.0, 40), (5, 300.0, 50)] { study("F\(back)", minutes: minutes, done: slides, ended: cal.date(byAdding: .day, value: -back, to: noon)!) }
        func streak(_ k: StreakRule.Kind, _ m: Double, _ n: Int) -> Int { store.streak(rule: StreakRule(kind: k, seconds: m * 60, slides: n), now: noon) }
        XCTAssertEqual(streak(.time, 15, 20), 4)
        XCTAssertEqual(streak(.time, 90, 20), 2, "today is not there yet, so yesterday still holds it")
        XCTAssertEqual(streak(.slides, 90, 20), 1)
        XCTAssertEqual(streak(.both, 90, 20), 0)
        XCTAssertEqual(streak(.either, 90, 20), 4)
        // day 4 is empty: as a day off it no longer breaks the row, and it does not count either
        let empty = cal.date(byAdding: .day, value: -4, to: noon)!, off = StreakRule(kind: .time, seconds: 900, slides: 20, rest: [cal.component(.weekday, from: empty) - 1])
        XCTAssertEqual(store.streak(rule: off, now: noon), 5)
        XCTAssertEqual(store.longestRun(rule: off), 5)
        XCTAssertEqual(store.longestRun(rule: StreakRule(kind: .time, seconds: 900, slides: 20)), 4)
        XCTAssertEqual(StreakRule.restDays("6,5,5,x,9,1"), [5, 6])
        let t = store.streakToday(rule: StreakRule(kind: .both, seconds: 90 * 60, slides: 30), now: noon)
        XCTAssertFalse(t.done)
        XCTAssertEqual(t.needsSeconds, 40 * 60, accuracy: 1)
        XCTAssertEqual(t.needsSlides, 5)
        // nothing changes for him before he says so
        XCTAssertEqual(settings.streakRule, StreakRule())
    }

    func testAWordAboutARecordChangesTheSlidesOfItsDay() {
        let s = study("A", done: 14)
        func say(_ n: Int) {
            var w = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: "A", startedAt: s.endedAt, endedAt: s.endedAt, activeSeconds: 0, laps: [], targetSeconds: 0, mode: .stopwatch, pagesDone: n)
            w.about = s.id
            store.addSession(w)
        }
        say(-4); XCTAssertEqual(store.slides(on: s.endedAt), 10, "taken back")
        say(6); XCTAssertEqual(store.slides(on: s.endedAt), 16)
        XCTAssertEqual(store.secondsPerPage(subjectID: subject.id) ?? 0, 150, accuracy: 0.01, "40 minutes for 16 slides"); XCTAssertEqual(store.files(for: subject.id).map(\.pages), [16])
    }

    // MARK: The pace of a lecturer

    func testSlidesOfOneLecturerCountTogetherInEveryCommittee() throws {
        let old = store.addCommittee(name: "Committee 303"), new = store.addCommittee(name: "Committee 304")
        for (c, name, who) in [(old, "Shock", "Dr Kaya"), (old, "Edema", "Dr Demir"), (new, "Necrosis", "dr kaya"), (new, "Fever", "Dr Demir"), (new, "Nobody's", "")] {
            var p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: name))
            p.lecturer = who
            store.updateLesson(p)
        }
        XCTAssertEqual(store.teacherOf("necrosis", subjectID: subject.id), "dr kaya"); XCTAssertEqual(store.teacherOf("Nobody's", subjectID: subject.id), ""); XCTAssertEqual(store.teacherOf("Shock", subjectID: UUID()), "")
        study("Shock", minutes: 200, done: 20); study("Edema", minutes: 40, done: 20)          // ten minutes a slide, and two
        let m = store.paceModel
        func log(_ file: String) -> Double { m.pace(subject: subject.id, file: file, fallback: 300).log }
        XCTAssertGreaterThan(log("Necrosis"), log("Nobody's") + 0.3, "the slow one of last committee"); XCTAssertLessThan(log("Fever"), log("Nobody's") - 0.3)
        XCTAssertEqual(log("Never seen"), log("Nobody's"), accuracy: 0.000001)
    }

    func testWhatHeDidLongAgoNeverCountsLessThanAQuarter() {
        let now = Date()
        func slide(_ daysAgo: Double) -> Double {
            exp(PaceModel(seen: [PaceModel.Seen(subject: subject.id, file: "", ways: [], date: now.addingTimeInterval(-daysAgo * 86400), pages: 20, seconds: 12000)], now: now).pace(subject: subject.id, fallback: 60).log)
        }
        XCTAssertGreaterThan(slide(1), slide(45)); XCTAssertGreaterThan(slide(45), slide(400))
        XCTAssertEqual(slide(3000), slide(5000), accuracy: 0.01, "a quarter stays for good"); XCTAssertGreaterThan(slide(5000), 280, "and still says more than the limit of a minute")
    }

    // MARK: Until the adhan

    func testTheAdhanThatComesWhileTheLastStepIsOpenIsWrittenDownOnce() {
        let t = FakeTime(), aim = PrayerAim(call: PrayerCall(kind: .asr, day: "2026-12-28", at: t.now().addingTimeInterval(3600)), early: 0)
        func sit() -> SessionController { SessionController(subject: subject, mode: .countdown, countdown: 3600, aim: aim, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false) }
        let c = sit()
        t.advance(600); c.holdForEnding()
        t.advance(4000); c.tick()
        XCTAssertTrue(c.engine.isComplete); XCTAssertEqual(store.sessions.count, 0, "he is just saying how it went")
        c.end(note: "x", syncAfter: false)
        XCTAssertEqual(store.sessions.map(\.note), ["x"])
        // he closes the last step again: then it is written down as at any bell
        t.current = aim.until.addingTimeInterval(-1800)
        let d = sit()
        t.advance(600); d.holdForEnding(); t.advance(4000); d.tick(); d.goOn(resume: true)
        XCTAssertNotNil(d.banked); XCTAssertEqual(store.sessions.count, 2); d.leave()
        XCTAssertEqual(store.sessions.count, 2)
    }

    func testTheOfficesPageIsRead() {
        func row(_ d: String, _ l: String) -> String { "<tr><td>\(d)</td>\(l.split(separator: " ").map { "<td class=\"x\">\($0)</td>" }.joined())</tr>" }
        func m(_ s: String) -> [Int] { s.split(separator: " ").map { x in let p = x.split(separator: ":").compactMap { Int($0) }; return p[0] * 60 + p[1] } }
        let now = Date(timeIntervalSince1970: 1_798_441_200)   // 28 December 2026, 9:00 there
        let body = [row("1<!-- --> Aralık <span>Salı</span>", "05:08 06:31 11:42 14:22 16:44 18:01"), row("4 Aralık Cuma", "05:11 06:34 12:30 14:22 16:43 18:01"),
                    row("28 Aralık Pazartesi <b>Bugün</b>", "05:25 06:49 11:55 14:30 16:51 18:10"), row("29 Aralık", "05:25 09:49 11:55 14:31 16:52 18:10")].joined()
        let page = "<html><script>var t=\"3 Aralık 01:01 02:02 03:03 04:04 05:05 06:06\"</script><h1>Aralık 2026</h1><p>İmsak 05:25 Güneş 06:49</p><table>\(body)</table>"
        let r = PrayerTimes.read(page, now: now)
        XCTAssertEqual(r.keys.sorted(), ["2026-12-01", "2026-12-04", "2026-12-28"], "a line the sun does not agree with is not believed")
        XCTAssertEqual(r["2026-12-04"], m("05:11 06:34 12:30 14:22 16:43 18:01"))
        XCTAssertEqual(PrayerTimes.read("<table>\(row("28.12.2026", "05:25 06:49 11:55 14:30 16:51 18:10"))</table>", now: now).keys.sorted(), ["2026-12-28"])
        XCTAssertTrue(PrayerTimes.read("<p>Bakım çalışması</p>", now: now).isEmpty)
        // the hours he hears: Fajr an hour before sunrise, Asr as it stands in the table
        let calls = PrayerTimes.calls(on: "2026-12-28", table: r)
        XCTAssertEqual(calls.map { Int($0.at.timeIntervalSince(now) / 60) }, [5 * 60 + 49, 11 * 60 + 55, 14 * 60 + 30, 16 * 60 + 51, 18 * 60 + 10].map { $0 - 540 })
        XCTAssertEqual(PrayerTimes.coming(now, table: r).first?.kind, .dhuhr)
    }

    func testTheTableIsReadAnewEveryDayAndAskedForAgainWhenNobodyAnswers() async {
        let d = UserDefaults(suiteName: "prayer-day")!; d.removePersistentDomain(forName: "prayer-day")
        let book = PrayerBook(defaults: d), now = Date(timeIntervalSince1970: 1_798_441_200)   // 28 December 2026, 9:00 there
        var asked = 0, page: String? = nil
        book.load = { asked += 1; return page }
        func row(_ d: String) -> String { "<tr><td>\(d)</td>" + "05:25 06:49 11:55 14:30 16:51 18:10".split(separator: " ").map { "<td>\($0)</td>" }.joined() + "</tr>" }
        await book.lookUp(now: now); await book.lookUp(now: now.addingTimeInterval(300))
        XCTAssertEqual(asked, 1, "not every minute"); XCTAssertTrue(book.table.isEmpty)
        page = "<table>" + row("28.12.2026") + row("29.12.2026") + "</table>"
        await book.lookUp(now: now.addingTimeInterval(601)); XCTAssertEqual(asked, 2); XCTAssertEqual(book.table.count, 2)
        await book.lookUp(now: now.addingTimeInterval(9 * 3600)); XCTAssertEqual(asked, 2, "once a day is enough")
        let midnight = PrayerTimes.midnight(after: now)
        XCTAssertEqual(midnight.timeIntervalSince(now), 15 * 3600, accuracy: 1)
        await book.lookUp(now: midnight.addingTimeInterval(1)); XCTAssertEqual(asked, 3, "a new day has begun there")
        XCTAssertTrue(book.calls(at: now.addingTimeInterval((11 * 60 + 57 - 540) * 60))); XCTAssertFalse(book.calls(at: now.addingTimeInterval((12 * 60 + 30 - 540) * 60)))
    }

    func testNoTuneAtTheHourOfPrayer() {
        let t = FakeTime(), aim = PrayerAim(call: PrayerCall(kind: .asr, day: "2026-12-28", at: t.now().addingTimeInterval(3600)), early: 0), player = SoundPlayer()
        let c = SessionController(subject: subject, mode: .countdown, countdown: 3600, aim: aim, store: store, settings: settings, sound: player, time: t, startTimer: false)
        XCTAssertFalse(c.atCall(t.now()))
        t.advance(3601); c.tick()
        XCTAssertTrue(c.engine.isComplete); XCTAssertEqual(player.lastTune, .call); XCTAssertTrue(c.atCall(t.now()))
        XCTAssertNotNil(Bundle.main.url(forResource: AlarmTune.call.resource, withExtension: "wav")); XCTAssertFalse(AlarmTune.allCases.contains(.call))
        c.leave()
    }

    func testStudyingStopsWithTheAdhanAlsoAfterAPause() throws {
        let t = FakeTime(), call = PrayerCall(kind: .asr, day: "2026-12-28", at: t.now().addingTimeInterval(3600))
        let e = SessionEngine(subject: subject, fileName: "", mode: .countdown, countdown: 3600, time: t)
        e.wait(for: PrayerAim(call: call, early: 5))
        XCTAssertTrue(e.isWaiting)
        XCTAssertEqual(e.remaining, 55 * 60, accuracy: 1)
        var rings = 0
        e.onAlert = { rings += 1 }
        t.advance(20 * 60); e.pause()
        t.advance(10 * 60)
        XCTAssertEqual(e.remaining, 25 * 60, accuracy: 1, "the adhan does not wait for a pause")
        XCTAssertFalse(e.canExtend)
        // the app is closed and opened again
        let data = try JSONEncoder().encode(e.snapshot()), back = SessionEngine(resuming: try JSONDecoder().decode(LiveSnapshot.self, from: data), subject: subject, time: t)
        XCTAssertEqual(back.aim, e.aim)
        e.resume()
        t.advance(25 * 60 + 1); e.tick()
        XCTAssertTrue(e.isComplete)
        XCTAssertEqual(rings, 1)
        let s = e.finish()
        XCTAssertEqual(s.activeSeconds, 45 * 60, accuracy: 2)
        XCTAssertEqual(s.mode, .countdown)
        XCTAssertTrue(s.finishedCountdown, "he stayed until the adhan: it counts for the awards")
    }

    func testAPauseThatLastsUntilTheAdhanEndsTheSessionToo() {
        let t = FakeTime(), e = SessionEngine(subject: subject, fileName: "", mode: .countdown, countdown: 3600, time: t)
        e.wait(for: PrayerAim(call: PrayerCall(kind: .maghrib, day: "2026-12-28", at: t.now().addingTimeInterval(1800)), early: 0))
        t.advance(600); e.pause(); t.advance(1300); e.tick()
        XCTAssertTrue(e.isComplete)
        XCTAssertEqual(e.finish().activeSeconds, 600, accuracy: 1)
    }

    // MARK: The home page

    func testBothSidesOfTheHomePageEndTogether() {
        // left side, right side: lectures and subjects open or folded
        for (l, r) in [(900.0, 700.0), (560, 900), (560, 400), (1200, 420), (700, 700), (980, 1300)] as [(CGFloat, CGFloat)] {
            let p = EvenColumns.plan(left: l, right: r, week: 190, coffee: 100, weekMain: 170, coffeeMain: 100, gap: 20, most: EvenColumns.room)
            let a: CGFloat, b: CGFloat
            switch p.place {
            case .bothSide: a = p.left; b = r + 20 + p.week + 20 + p.coffee; XCTAssertLessThanOrEqual(p.left - l, EvenColumns.ease)
            case .bothMain: a = l + 20 + max(p.week, p.coffee); b = p.right; XCTAssertLessThanOrEqual(p.right - r, EvenColumns.easeSide)
            case .weekMain: a = l + 20 + p.week; b = r + 20 + p.coffee
            case .coffeeMain: a = l + 20 + p.coffee; b = r + 20 + p.week
            }
            XCTAssertEqual(p.height, max(a, b), accuracy: 0.5)
            XCTAssertLessThan(abs(a - b), 1, "\(l) and \(r): \(p.place)")
        }
    }

    // MARK: What was chosen on the other device, and Forest

    func testANewSettingNobodyTouchedDoesNotWinOverTheLaptop() throws {
        let d = UserDefaults(suiteName: "rules-\(UUID().uuidString)")!, s = AppSettings(defaults: d), relay = RelaySync(defaults: d, keychainPrefix: "test-\(UUID().uuidString)-")
        // an older version has heard the words, and could do nothing with them
        _ = relay.twin.absorb(["settings": ["classDayHours": TwinWord(1_798_000_000_000, .text("4")), "streakMinutes": TwinWord(1_798_000_000_000, .text("90")), "heatSpan": TwinWord(1_798_000_000_000, .text("month"))], "pages:" + subject.id.uuidString: ["shock": TwinWord(1_798_000_000_000, .number(23))]], Twin.Side(state: { ["settings": [:]] }, apply: { _, _ in [] }))
        _ = relay.words(store: store, settings: s)
        XCTAssertEqual(s.classDayHours, 4)
        XCTAssertEqual(s.streakMinutes, 90)
        XCTAssertEqual(s.heatSpan, .month)
        XCTAssertEqual(store.knownPages("Shock", subjectID: subject.id), 23)
        // and what he has not chosen anywhere is nobody's word
        XCTAssertEqual(relay.twin.known["settings"]?["heatTint"]?.at, 0)
    }

    func testTheLaptopPlantsItsOwn() {
        let now = Date(), a = study("On the laptop", minutes: 30, ended: now.addingTimeInterval(-600)), b = study("On the laptop too", minutes: 30, ended: now.addingTimeInterval(-7200)), c = study("Here", minutes: 30, ended: now.addingTimeInterval(-60))
        var file = Backup(subjects: [], sessions: [a, b], notes: [], committees: [], lessons: [], coffee: [], achievements: [], dailyChallenges: [], settings: [:])
        file.forest = ForestWord(on: true, planted: [:])
        store.hearForest(file)
        let sync = ForestSync(defaults: UserDefaults(suiteName: "rules-\(UUID().uuidString)")!)
        XCTAssertEqual(Set(sync.waiting(store: store, since: .distantPast).map(\.id)), [b.id, c.id], "the laptop has an hour for its own")
        file.forest = ForestWord(on: true, planted: [a.id.uuidString: [71], b.id.uuidString: [72]])
        store.hearForest(file)
        XCTAssertEqual(sync.waiting(store: store, since: .distantPast).map(\.id), [c.id], "planted there is planted")
        store.markForestPushed(c.id, plants: [73])
        XCTAssertEqual(store.forestWord().planted[c.id.uuidString], [73], "and the laptop hears what was planted here")
    }
}
