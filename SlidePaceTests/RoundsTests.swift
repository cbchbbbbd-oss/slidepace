import XCTest
import SwiftUI
@testable import SlidePace

/// Study and rest by turns, several files in one session, ways of studying, and the clock that knows your pace.
@MainActor
final class RoundsTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var subject: Subject!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ro-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "ro-\(UUID().uuidString)")!)
        subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func rounds(_ plan: Pomodoro, parts: [StudyPart] = [], sound: SoundPlayer? = nil, time: FakeTime) -> SessionController {
        SessionController(subject: subject, mode: .countdown, parts: parts, pomodoro: plan, store: store, settings: settings, sound: sound ?? SoundPlayer(), time: time, startTimer: false)
    }
    let ninety = Pomodoro(focus: 5400, rest: 1200, rounds: 3)

    // MARK: Pomodoro

    func testEveryFewRoundsALongerBreak() {
        var plan = Pomodoro(focus: 1500, rest: 300, rounds: 5)
        XCTAssertEqual(plan.whole, 8700 as Double)
        plan.longRest = 1800; plan.every = 2
        XCTAssertEqual((1...5).map { plan.rest(after: $0) }, [300, 1800, 300, 1800, 300] as [Double])
        XCTAssertEqual(plan.whole, 11700 as Double)
        let t = FakeTime(), start = t.now(), l = plan.bells(round: 1, studyEnds: start.addingTimeInterval(1500))
        XCTAssertEqual(l.map { $0.date.timeIntervalSince(start) }, [1500, 1800, 3300, 5100, 6600, 6900, 8400, 10200, 11700] as [Double])
        let c = rounds(plan, time: t)
        t.advance(1500); c.tick(); XCTAssertEqual(c.restLeft, 300, accuracy: 0.01)
        t.advance(300); c.tick(); t.advance(1500); c.tick(); XCTAssertEqual(c.restLeft, 1800, accuracy: 0.01)
        // what an older version wrote down has no longer break
        let old = try? JSONDecoder().decode(Pomodoro.self, from: Data(#"{"focus":1500,"rest":300,"rounds":3,"goesOn":true}"#.utf8))
        XCTAssertEqual(old, Pomodoro(focus: 1500, rest: 300, rounds: 3))
        settings.longRestEvery = 0; XCTAssertNil(settings.plan(minutes: 25).every)
        settings.longRestEvery = 3; settings.longRestMinutes = 45; XCTAssertEqual(settings.plan(minutes: 25).rest(after: 3), 2700)
    }

    func testTheBreakIsCountedNowhere() {
        let t = FakeTime(), sound = SoundPlayer(), start = t.now()
        let c = rounds(ninety, sound: sound, time: t)
        XCTAssertEqual(c.stage.place, "Round 1 of 3")
        t.advance(5400); c.tick()
        XCTAssertNotNil(c.rest); XCTAssertEqual(sound.playCount, 1, "the bell for the break")
        XCTAssertEqual(c.restLeft, 1200, accuracy: 0.01)
        XCTAssertEqual(store.sessions.count, 0, "the round is kept open, so you can still say how far you got")
        t.advance(600); c.tick()
        XCTAssertEqual(c.restLeft, 600, accuracy: 0.01)
        XCTAssertEqual(c.engine.activeSeconds, 5400, "nothing grows while you rest")
        XCTAssertEqual(c.today, 5400, accuracy: 0.01)
        t.advance(600); c.tick()
        XCTAssertEqual(sound.playCount, 2, "the bell that calls you back")
        XCTAssertNil(c.rest); XCTAssertEqual(c.round, 2)
        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.sessions[0].activeSeconds, 5400)
        XCTAssertEqual(store.sessions[0].endedAt, start.addingTimeInterval(5400))
        XCTAssertTrue(store.sessions[0].finishedCountdown)
        XCTAssertEqual(c.engine.startedAt, start.addingTimeInterval(6600), "the second round begins after the break, not before it")
        t.advance(900)
        XCTAssertEqual(c.today, 6300, accuracy: 0.01)
        t.advance(4500); c.tick(); t.advance(1200); c.tick(); t.advance(5400); c.tick()
        XCTAssertNil(c.rest, "no break after the last round")
        XCTAssertTrue(c.engine.isComplete)
        c.end(syncAfter: false)
        XCTAssertEqual(store.sessions.map(\.activeSeconds), [5400, 5400, 5400])
        // no minute of a break lies inside a session: this is what goes to Forest
        for s in store.sessions { XCTAssertEqual(s.endedAt.timeIntervalSince(s.startedAt), 5400, accuracy: 0.01) }
        XCTAssertEqual(Set(store.sessions.map { Int($0.startedAt.timeIntervalSince(start)) }), [0, 6600, 13200])
        XCTAssertNil(Store(directory: dir, exportURL: nil).resumable)
    }

    func testRoundsGoOnWhileTheIPadSleeps() throws {
        let t = FakeTime(), sound = SoundPlayer(), start = t.now()
        let c = rounds(ninety, sound: sound, time: t)
        t.advance(6600 + 5400 + 300)          // round 1, break, round 2, and five minutes of the second break
        c.tick()
        XCTAssertEqual(c.round, 2); XCTAssertNotNil(c.rest)
        XCTAssertEqual(c.restLeft, 900, accuracy: 0.01)
        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(sound.playCount, 0, "those bells have already rung outside the app")
        // closed in the middle of the break, opened again in the third round
        let snap = try XCTUnwrap(Store(directory: dir, exportURL: nil).resumable)
        XCTAssertEqual(snap.round, 2); XCTAssertNotNil(snap.rest); XCTAssertEqual(snap.pomodoro, ninety)
        t.advance(1000)
        let again = Store(directory: dir, exportURL: nil)
        let d = SessionController(resuming: snap, store: again, settings: settings, sound: sound, time: t, startTimer: false)
        XCTAssertEqual(d.round, 3); XCTAssertNil(d.rest)
        XCTAssertEqual(d.engine.startedAt, start.addingTimeInterval(13200))
        XCTAssertEqual(d.engine.activeSeconds, 100, accuracy: 0.01)
        XCTAssertEqual(again.sessions.count, 2)
        d.end(syncAfter: false)
        c.discard()
    }

    func testABreakCanWaitForYouBeLongerOrEndSooner() {
        let t = FakeTime(), sound = SoundPlayer()
        var plan = ninety
        plan.goesOn = false
        let c = rounds(plan, sound: sound, time: t)
        t.advance(5400); c.tick()
        c.extendRest(minutes: 5)
        XCTAssertEqual(c.restLeft, 1500, accuracy: 0.01)
        t.advance(1500); c.tick()
        XCTAssertEqual(c.rest?.over, true); XCTAssertEqual(c.round, 1); XCTAssertEqual(sound.playCount, 2)
        t.advance(3000); c.tick()
        XCTAssertEqual(c.round, 1, "it waits as long as you like")
        XCTAssertTrue(c.bells.isEmpty)
        c.endRest()
        XCTAssertEqual(c.round, 2); XCTAssertEqual(c.engine.activeSeconds, 0, accuracy: 0.01)
        XCTAssertFalse(c.byItself)
        t.advance(5400); c.tick(); t.advance(60)
        c.togglePause()                          // the button on the card goes on
        XCTAssertEqual(c.round, 3); XCTAssertNil(c.rest)
        t.advance(600)
        c.holdForEnding()
        let s = c.end(syncAfter: false)
        XCTAssertEqual(s.activeSeconds, 600, accuracy: 0.01); XCTAssertTrue(s.stoppedEarly)
        XCTAssertEqual(store.sessions.count, 3)
    }

    /// Forgotten overnight: it does not write down a night of study.
    func testRoundsDoNotGoOnForEver() {
        let t = FakeTime()
        let c = rounds(Pomodoro(focus: 5400, rest: 1200, rounds: 0), time: t)
        t.advance(20 * 3600); c.tick()
        XCTAssertEqual(c.rest?.over, true, "after eight hours without you it waits")
        XCTAssertLessThanOrEqual(store.sessions.reduce(0) { $0 + $1.activeSeconds } + c.engine.activeSeconds, 9 * 3600)
        XCTAssertTrue(c.byItself); XCTAssertTrue(c.canDiscard, "and what began without you can be left out")
        let saved = store.sessions.count
        c.discard()
        XCTAssertEqual(store.sessions.count, saved)
    }

    func testTheBellsAheadAreKnownInAdvance() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let bells = ninety.bells(round: 1, studyEnds: now.addingTimeInterval(5400))
        XCTAssertEqual(bells.map(\.kind), [.rest, .study, .rest, .study, .end])
        XCTAssertEqual(bells.map { Int($0.date.timeIntervalSince(now)) }, [5400, 6600, 12000, 13200, 18600])
        XCTAssertEqual(bells.map(\.round), [1, 2, 2, 3, 3])
        XCTAssertEqual(ninety.whole, 18600)
        XCTAssertEqual(Pomodoro(focus: 1500, rest: 300, rounds: 0).bells(round: 1, studyEnds: now).count, Pomodoro.mostBells)
        XCTAssertEqual(ninety.bells(round: 1, studyEnds: now, alone: now).map(\.kind), [.rest, .ready])
        for b in bells {
            let w = SessionController.words(for: b, plan: ninety, length: 5400)
            XCTAssertFalse(w.title.isEmpty); XCTAssertFalse(w.body.isEmpty)
        }
        XCTAssertEqual(Set(SessionController.reminderIDs).count, Pomodoro.mostBells)
    }

    func testPausingARoundMovesItsBell() {
        let t = FakeTime()
        let c = rounds(ninety, time: t)
        t.advance(1000); c.togglePause()
        XCTAssertTrue(c.bells.isEmpty)
        t.advance(500); c.togglePause()
        XCTAssertEqual(c.bells.first?.date, t.now().addingTimeInterval(4400))
        t.advance(4400); c.tick()
        XCTAssertNotNil(c.rest)
        c.end(syncAfter: false)
        XCTAssertEqual(store.sessions[0].activeSeconds, 5400, accuracy: 0.01)
    }

    // MARK: Several files

    func testSeveralFilesShareTheTimeByTheirSlides() throws {
        let t = FakeTime()
        let committee = store.addCommittee(name: "Committee 304")
        let files = [StudyPart(name: "Neoplasia", pages: 40), StudyPart(name: "Inflammation", pages: 30), StudyPart(name: "Repair")]
        let c = SessionController(subject: subject, mode: .stopwatch, parts: files, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        XCTAssertEqual(c.engine.fileName, "Neoplasia", "the first one is on"); XCTAssertEqual(c.engine.pagesPlanned, 70)
        t.advance(6000)
        let said = [StudyPart(name: "Neoplasia", pages: 40, done: 40, finished: true), StudyPart(name: "Inflammation", pages: 30, done: 10), StudyPart(name: "Repair")]
        c.end(note: "x", parts: said, ways: [StudyWay(.reading), StudyWay(name: "Group work", symbol: "person.2")], syncAfter: false)
        let s = try XCTUnwrap(store.sessions.first)
        XCTAssertEqual(s.parts, said); XCTAssertEqual(s.pagesDone, 50); XCTAssertEqual(s.method, "reading,Group work")
        // 40, 10, and the one you said nothing about counts like the others on average (25)
        XCTAssertEqual(s.shares.map { Int($0.seconds.rounded()) }, [3200, 800, 2000])
        XCTAssertEqual(s.shares.map(\.pages), [40, 10, nil])
        // each file on its own page, in the plan, and in the list of recent files
        let list = Dictionary(uniqueKeysWithValues: store.files(for: subject.id).map { ($0.name, $0) })
        XCTAssertEqual(list["Neoplasia"]?.seconds ?? 0, 3200, accuracy: 1); XCTAssertEqual(list["Neoplasia"]?.secondsPerPage ?? 0, 80, accuracy: 0.1)
        XCTAssertEqual(store.recentFiles(for: subject.id), ["Neoplasia", "Inflammation", "Repair"])
        XCTAssertEqual(store.pagesDone(of: "inflammation", subjectID: subject.id), 10)
        XCTAssertEqual(store.lessons.filter(\.isDone).map(\.name), ["Neoplasia"], "a finished file is ticked off")
        XCTAssertEqual(store.studiedSeconds(for: store.lessons[0]), 3200, accuracy: 1)
        // the log, a restore from it, and what goes to Sanad
        let rows = StudyLog.restore(from: StudyLog.csv(sessions: store.sessions, notes: [])).sessions
        XCTAssertEqual(rows.first?.parts, said); XCTAssertEqual(rows.first?.method, "reading,Group work")
        let out = SanadSession(s); XCTAssertEqual(out.files?.map(\.name), files.map(\.name)); XCTAssertEqual(out.files?[1].slides_done, 10); XCTAssertEqual(out.files?[0].active_minutes, 53.3)
        let back = Store(directory: dir, exportURL: nil)
        XCTAssertEqual(back.sessions.first?.parts, said)
    }

    func testEverythingAboutTheFilesCanBeSkipped() {
        let t = FakeTime()
        let files = [StudyPart(name: "A"), StudyPart(name: "B")]
        let c = SessionController(subject: subject, mode: .stopwatch, parts: files, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(1000)
        let s = c.end(syncAfter: false)
        XCTAssertNil(s.pagesDone); XCTAssertNil(s.pagesPlanned)
        XCTAssertEqual(s.shares.map(\.seconds), [500, 500]); XCTAssertEqual(s.shares.compactMap(\.pages), [])
        // finished, without a number of slides
        let d = SessionController(subject: subject, mode: .stopwatch, parts: files, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(1000)
        d.end(parts: [StudyPart(name: "A", finished: true), StudyPart(name: "B")], syncAfter: false)
        XCTAssertNil(store.sessions[0].pagesDone); XCTAssertEqual(store.sessions[0].parts?.first?.finished, true)
    }

    func testAFinishedFileStaysBehindInTheNextRound() {
        let t = FakeTime()
        let c = rounds(ninety, parts: [StudyPart(name: "A", pages: 20), StudyPart(name: "B", pages: 30)], time: t)
        t.advance(5400); c.tick()
        c.parts[0].finished = true; c.parts[0].done = 20; c.parts[1].done = 5
        c.coming = [StudyPart(name: "C", pages: 12)]
        t.advance(1200); c.tick()
        XCTAssertEqual(store.sessions[0].parts?.map(\.done), [20, 5])
        XCTAssertEqual(c.parts.map(\.name), ["B", "C"]); XCTAssertEqual(c.parts.map(\.done), [nil, nil])
        XCTAssertEqual(c.engine.fileName, "B")
        c.discard()
    }

    // MARK: Ways of studying

    func testYourOwnWaysOfStudying() throws {
        settings.ownWays = [StudyWay(name: "Group work", symbol: "person.2")]
        XCTAssertEqual(StudyWay.text([StudyWay(.questions), settings.ownWays[0]]), "questions,Group work")
        XCTAssertEqual(StudyWay.read("questions,Group work").map(\.title), ["Questions", "Group work"])
        XCTAssertEqual(StudyWay.read("questions").first?.symbol, StudyMethod.questions.symbol)
        XCTAssertEqual(StudyWay.read(nil), []); XCTAssertNil(StudyWay.text([]))
        XCTAssertEqual(StudyWay.clean("  Cards, and more "), "Cards  and more")
        // they come back after reinstalling
        let fresh = AppSettings(defaults: UserDefaults(suiteName: "ro2-\(UUID().uuidString)")!)
        fresh.apply(backup: settings.backupValues())
        XCTAssertEqual(fresh.ownWays, settings.ownWays)
        settings.pomodoroOn = true; settings.restMinutes = 15; settings.rounds = 0; settings.roundsGoOn = false; settings.sheetKind = .pace; settings.paceGoesPast = false
        fresh.apply(backup: settings.backupValues())
        XCTAssertTrue(fresh.pomodoroOn); XCTAssertEqual(fresh.restMinutes, 15); XCTAssertEqual(fresh.rounds, 0); XCTAssertFalse(fresh.roundsGoOn)
        XCTAssertEqual(fresh.sheetKind, .pace); XCTAssertFalse(fresh.paceGoesPast)
        XCTAssertEqual(StudyWay.symbols.filter { UIImage(systemName: $0) == nil }, [])
    }

    /// A file written by an older version knows nothing of all this.
    func testOldSessionsAndSnapshotsStillOpen() throws {
        let old = #"{"id":"5C1DE9AC-0000-4000-8000-0000000000AA","subjectID":"5C1DE9AC-0000-4000-8000-0000000000AB","subjectName":"P","fileName":"L3","startedAt":"2026-12-01T08:00:00Z","endedAt":"2026-12-01T09:00:00Z","activeSeconds":3600,"laps":[],"targetSeconds":3600,"mode":"countdown","method":"reading"}"#
        let s = try Store.makeDecoder().decode(StudySession.self, from: Data(old.utf8))
        XCTAssertNil(s.parts); XCTAssertNil(s.expectedSeconds); XCTAssertEqual(s.shares, [StudyShare(name: "L3", seconds: 3600, pages: nil)])
        let live = #"{"subjectID":"5C1DE9AC-0000-4000-8000-0000000000AB","subjectName":"P","fileName":"L3","startedAt":"2026-12-01T08:00:00Z","targetSeconds":3600,"activeSeconds":60,"lapMarks":[],"savedAt":"2026-12-01T08:01:00Z","mode":"countdown","paused":false}"#
        let l = try Store.makeDecoder().decode(LiveSnapshot.self, from: Data(live.utf8))
        XCTAssertNil(l.pomodoro); XCTAssertNil(l.goesPast)
        let e = SessionEngine(resuming: l, subject: subject, time: FakeTime())
        XCTAssertFalse(e.goesPast)
    }

    // MARK: Your own pace

    /// Sessions of an hour: so many slides in each, `days` ago.
    func study(_ slides: Int, minutes: Double = 60, daysAgo: Double, file: String = "", way: String? = nil, subject s: Subject? = nil) {
        let who = s ?? subject!, end = Date().addingTimeInterval(-daysAgo * 86400)
        var x = StudySession(subjectID: who.id, subjectName: who.name, fileName: file, startedAt: end.addingTimeInterval(-minutes * 60), endedAt: end, activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch)
        x.pagesDone = slides; x.method = way
        store.addSession(x)
    }

    func testItLearnsHowLongASlideTakesYou() throws {
        // nothing known: the limit you set for a slide is all there is
        var f = try XCTUnwrap(store.paceModel.forecast(subject: subject.id, parts: [StudyPart(name: "X", pages: 40)], fallback: 300))
        XCTAssertEqual(f.level, .rough); XCTAssertEqual(f.seen, 0)
        XCTAssertEqual(f.seconds / 60, 200, accuracy: 25)
        XCTAssertLessThan(f.low, f.seconds); XCTAssertGreaterThan(f.high, f.seconds)
        // 12 hours at 6 slides an hour
        for i in 0..<12 { study(6, daysAgo: Double(i) + 1) }
        f = try XCTUnwrap(store.paceModel.forecast(subject: subject.id, parts: [StudyPart(name: "X", pages: 40)], fallback: 300))
        XCTAssertEqual(f.level, .good); XCTAssertEqual(f.learned, 12 * 3600, accuracy: 1); XCTAssertEqual(f.seen, 72)
        XCTAssertEqual(f.perSlide, 600, accuracy: 60, "ten minutes a slide")
        let wide = f.high / f.low
        for i in 0..<12 { study(6, daysAgo: Double(i) + 1.5) }
        f = try XCTUnwrap(store.paceModel.forecast(subject: subject.id, parts: [StudyPart(name: "X", pages: 40)], fallback: 300))
        XCTAssertEqual(f.level, .sharp); XCTAssertLessThan(f.high / f.low, wide, "the more it knows, the narrower the range")
        XCTAssertNil(store.paceModel.forecast(subject: subject.id, parts: [StudyPart(name: "X")], fallback: 300), "without a number of slides there is nothing to foresee")
        // a new subject starts from how you study the others
        let other = store.addSubject(name: "Surgery", colorIndex: 1, secondsPerSlide: 120)
        let g = try XCTUnwrap(store.paceModel.forecast(subject: other.id, parts: [], loose: 10, fallback: 120))
        XCTAssertGreaterThan(g.perSlide, 400); XCTAssertEqual(g.level, .rough)
    }

    func testItFollowsYouAndForgivesOneOddEvening() throws {
        for i in 0..<10 { study(12, daysAgo: 100 + Double(i)) }     // long ago: 5 minutes a slide
        for i in 0..<8 { study(6, daysAgo: Double(i) + 1) }         // lately: 10 minutes
        let now = store.paceModel.pace(subject: subject.id, fallback: 300)
        XCTAssertGreaterThan(exp(now.log), 400, "what you did lately counts more: above the 365 by slides alone")
        study(1, minutes: 55, daysAgo: 0.5)                          // one slide in 55 minutes
        let after = store.paceModel.pace(subject: subject.id, fallback: 300)
        XCTAssertLessThan(exp(after.log) / exp(now.log), 1.12)
        study(500, minutes: 5, daysAgo: 0.4)                         // a slip of the finger
        XCTAssertEqual(store.paceModel.pace(subject: subject.id, fallback: 300).log, after.log, accuracy: 0.0001)
        // questions take you longer than reading, and one file is harder than the rest
        for i in 0..<6 { study(3, daysAgo: Double(i) + 1.2, way: "questions"); study(12, daysAgo: Double(i) + 1.3, way: "reading") }
        let m = store.paceModel
        XCTAssertGreaterThan(m.pace(subject: subject.id, ways: ["questions"], fallback: 300).log, m.pace(subject: subject.id, ways: ["reading"], fallback: 300).log + 0.4)
        study(4, daysAgo: 0.3, file: "Hard one"); study(4, daysAgo: 0.2, file: "Hard one")
        let n = store.paceModel
        XCTAssertGreaterThan(n.pace(subject: subject.id, file: "hard one", fallback: 300).log, n.pace(subject: subject.id, file: "New", fallback: 300).log)
        XCTAssertGreaterThanOrEqual(n.history(subject: subject.id).count, 8)
    }

    func pace(_ pages: Int, seconds: Double, goesPast: Bool = true, sound: SoundPlayer? = nil, time: FakeTime) -> SessionController {
        let f = PaceModel.Forecast(seconds: seconds, low: seconds * 0.8, high: seconds * 1.3, slides: pages, learned: 0, seen: 0)
        return SessionController(subject: subject, mode: .countdown, countdown: Int(seconds), parts: [StudyPart(name: "Neoplasia", pages: pages)], forecast: f, goesPast: goesPast,
                                 store: store, settings: settings, sound: sound ?? SoundPlayer(), time: time, startTimer: false)
    }

    func testTheClockGoesOnAfterTheBell() throws {
        let t = FakeTime(), sound = SoundPlayer()
        let c = pace(40, seconds: 3600, sound: sound, time: t)
        XCTAssertEqual(c.stage.place, "My pace"); XCTAssertEqual(c.bells.map(\.kind), [.past])
        t.advance(3600); c.tick()
        XCTAssertEqual(sound.playCount, 1); XCTAssertTrue(c.engine.isPast); XCTAssertFalse(c.engine.isComplete)
        t.advance(754); c.tick(); c.tick()
        XCTAssertEqual(sound.playCount, 1, "it rings once")
        XCTAssertEqual(c.engine.displayTime, "+12:34"); XCTAssertEqual(c.engine.activeSeconds, 4354, accuracy: 0.01)
        XCTAssertTrue(c.bells.isEmpty); XCTAssertNil(c.engine.ringsAt); XCTAssertFalse(c.engine.canExtend)
        // closed and opened again, it is still beyond the bell
        c.togglePause(); c.togglePause()
        let snap = try XCTUnwrap(Store(directory: dir, exportURL: nil).resumable)
        t.advance(60)
        let e = SessionEngine(resuming: snap, subject: subject, time: t)
        XCTAssertTrue(e.isPast); XCTAssertEqual(e.activeSeconds, 4414, accuracy: 0.01); XCTAssertEqual(e.expected, 3600)
        let s = c.end(pagesDone: 40, syncAfter: false)
        XCTAssertEqual(s.activeSeconds, 4414, accuracy: 0.01, "all of it counts, here and in Forest")
        XCTAssertTrue(s.finishedCountdown); XCTAssertEqual(s.expectedSeconds, 3600); XCTAssertEqual(s.pagesDone, 40)
        XCTAssertEqual(StudyLog.restore(from: StudyLog.csv(sessions: store.sessions, notes: [])).sessions.first?.expectedSeconds, 3600)
        XCTAssertEqual(SanadSession(s).expected_minutes, 60)
    }

    func testTheTimeAfterTheBellCanBeLeftOut() {
        let t = FakeTime(), start = t.now()
        let c = pace(40, seconds: 3600, time: t)
        t.advance(3 * 3600); c.tick(); c.holdForEnding()
        t.advance(30)
        let s = c.end(leaveOutPast: true, syncAfter: false)
        XCTAssertEqual(s.activeSeconds, 3600, accuracy: 0.01); XCTAssertEqual(s.endedAt, start.addingTimeInterval(3600)); XCTAssertTrue(s.finishedCountdown)
        // with the switch off it is a plain countdown
        let d = pace(40, seconds: 600, goesPast: false, time: t)
        t.advance(700); d.tick()
        XCTAssertTrue(d.engine.isComplete); XCTAssertEqual(d.engine.activeSeconds, 600)
        d.end(syncAfter: false)
    }

    func testTheEndMovesWithTheSlidesYouCount() {
        let t = FakeTime(), sound = SoundPlayer()
        let c = pace(40, seconds: 4800, sound: sound, time: t)               // two minutes a slide
        t.advance(600)
        c.count(to: 10)                                                       // one minute a slide today
        XCTAssertLessThan(c.engine.target, 4800); XCTAssertGreaterThan(c.engine.target, 600 + 30 * 60)
        let after10 = c.engine.target
        t.advance(600); c.count(to: 20)
        XCTAssertLessThan(c.engine.target, after10 + 60)
        XCTAssertEqual(c.parts[0].done, 20); XCTAssertFalse(c.parts[0].finished)
        c.count(to: 0)
        XCTAssertEqual(c.engine.target, 4800, accuracy: 1, "back to what was expected"); XCTAssertNil(c.parts[0].done)
        c.count(to: 39); t.advance(30)
        XCTAssertFalse(c.engine.isComplete)
        c.count(to: 40)
        XCTAssertTrue(c.engine.isComplete, "the last slide is the end"); XCTAssertTrue(c.parts[0].finished); XCTAssertEqual(sound.playCount, 1)
        XCTAssertEqual(c.engine.activeSeconds, 1230, accuracy: 0.01)
        c.count(to: 39)                                                       // not yet, after all
        XCTAssertFalse(c.engine.isComplete); XCTAssertFalse(c.engine.isPaused)
        t.advance(30); c.count(to: 40)
        let s = c.end(syncAfter: false)
        XCTAssertTrue(s.finishedCountdown, "done sooner than expected is done"); XCTAssertEqual(s.activeSeconds, 1260, accuracy: 0.01)
        // stopped before the end without being done: the time counts, the awards don't
        let d = pace(40, seconds: 4800, time: t)
        t.advance(600)
        XCTAssertTrue(d.end(pagesDone: 12, syncAfter: false).stoppedEarly)
        // ticked off in the last step instead of counted
        let e = pace(40, seconds: 4800, time: t)
        t.advance(900)
        XCTAssertTrue(e.end(parts: [StudyPart(name: "Neoplasia", pages: 40, done: 40, finished: true)], syncAfter: false).finishedCountdown)
    }

    func testWhatIsLeftIsBlendedFromBeforeAndToday() {
        XCTAssertEqual(PaceModel.left(expected: 120, done: 0, of: 10, after: 500), 1200, accuracy: 0.01)
        XCTAssertEqual(PaceModel.left(expected: 120, done: 10, of: 10, after: 500), 0)
        let early = PaceModel.left(expected: 120, done: 1, of: 41, after: 60) / 40, late = PaceModel.left(expected: 120, done: 40, of: 80, after: 2400) / 40
        XCTAssertGreaterThan(early, 105, "one quick slide proves little"); XCTAssertLessThan(late, 72, "forty do")
        XCTAssertNil(store.forecastMiss())
        for i in 0..<4 {
            var s = StudySession(subjectID: subject.id, subjectName: "P", fileName: "", startedAt: Date().addingTimeInterval(Double(-i) * 9000), endedAt: Date(), activeSeconds: 3960, laps: [], targetSeconds: 3600, mode: .countdown)
            s.expectedSeconds = 3600
            store.addSession(s)
        }
        XCTAssertEqual(store.forecastMiss(subjectID: subject.id)?.share ?? 0, 0.1, accuracy: 0.001)
    }

    // MARK: Pictures of the subjects

    func testEverySubjectHasItsPicture() {
        for (name, wanted) in [("Anatomy", ["skull"]), ("Histology", ["microscope"]), ("Pathology", ["slide", "magnifier"]), ("Radiology", ["xray"]), ("Internal Medicine", ["stethoscope"]), ("Pharmacology", ["pills"]),
                               ("Infectious Diseases", ["virus", "bacteria"]), ("Microbiology", ["bacteria"]), ("Oncology", ["ribbon", "target"]), ("Genetics", ["dna"]), ("Surgery", ["scalpel"]), ("Pediatrics", ["teddy"]),
                               ("Physiology", ["heart"]), ("Biochemistry", ["flask"]), ("Embryology", ["embryo", "microscope"]), ("Forensic Medicine", ["magnifier"]), ("ENT", ["ear", "headphones"]), ("General Dentistry", ["medal"]),
                               ("Emergency Medicine", ["ambulance", "bag"]), ("تشريح", ["skull"]), ("Chess", ["medal"])] {
            let got = Art.subject(name)
            XCTAssertTrue(wanted.contains(got), "\(name) has \(got)"); XCTAssertEqual(got, wanted.first(where: Art.has))
        }
        var s = subject!
        XCTAssertEqual(Art.subject(s), Art.subject("Pathology"))
        s.icon = "lungs"; store.updateSubject(s)
        XCTAssertEqual(Art.subject(store.subject(s.id)!), "lungs")
        XCTAssertEqual(Store(directory: dir, exportURL: nil).subject(s.id)?.icon, "lungs", "it is kept")
        XCTAssertGreaterThan(Art.forSubjects.filter(Art.has).count, 20)
    }

    // MARK: Outside the app

    func testTheCardKnowsBreaksAndExtraTime() throws {
        let t = FakeTime()
        let c = rounds(ninety, parts: [StudyPart(name: "Neoplasia")], time: t)
        t.advance(600)
        var s = SessionCardCenter.state(c.stage, today: 100, now: t.now(), settings: settings)
        XCTAssertEqual(s.mode, "countdown"); XCTAssertEqual(s.place, "Round 1 of 3"); XCTAssertEqual(s.nextPlace, "Round 2 of 3"); XCTAssertEqual(s.next, 1200)
        t.advance(4800); c.tick(); t.advance(200)
        s = SessionCardCenter.state(c.stage, today: 100, now: t.now(), settings: settings)
        XCTAssertEqual(s.mode, "rest"); XCTAssertFalse(s.paused); XCTAssertEqual(s.place, "Round 2 of 3"); XCTAssertEqual(s.next, 5400)
        XCTAssertEqual(s.partEnd.timeIntervalSince(s.partStart), 1200, accuracy: 0.01); XCTAssertEqual(s.studied, 5400)
        XCTAssertTrue(SessionCardCenter.quietText(c.stage, today: 0, now: t.now()).contains("Back at"))
        let f = FrameState(c.stage, settings: settings)
        XCTAssertTrue(f.isRest); XCTAssertEqual(f.timeText, "16:40"); XCTAssertEqual(f.progress, 0.17, accuracy: 0.001); XCTAssertEqual(f.icon, "coffee")
        c.discard()
        let size = try JSONEncoder().encode(s).count + JSONEncoder().encode(SessionCardCenter.words).count
        XCTAssertLessThan(size, 3500, "the system takes at most 4 KB")
        let p = pace(40, seconds: 600, time: t)
        t.advance(700); p.tick()
        let x = SessionCardCenter.state(p.stage, today: 0, now: t.now(), settings: settings)
        XCTAssertTrue(x.past); XCTAssertEqual(x.partLeft, -100, accuracy: 0.01)
        XCTAssertEqual(FrameState(p.stage, settings: settings).timeText, "+1:40")
        p.discard()
    }

    /// Pictures of the floating window in every state, over a world.
    func testTheFloatingWindowInEveryState() throws {
        let t = FakeTime(); t.current = Date()
        settings.themeID = "sakura"
        func shot(_ c: SessionController, _ name: String) throws {
            let i = FrameRenderer.image(FrameState(c.stage, settings: settings))
            XCTAssertEqual(i.size, FrameRenderer.size)
            let a = XCTAttachment(image: i); a.name = "floating-\(name)"; a.lifetime = .keepAlways; add(a)
        }
        for language in ["en", "ar"] {
            Lang.code = language
            defer { Lang.code = "en" }
            let c = rounds(ninety, time: t)
            t.advance(1980); try shot(c, "round-\(language)")
            t.advance(3420); c.tick(); t.advance(300); try shot(c, "rest-\(language)")
            c.end(syncAfter: false)
            settings.themeID = "dune"
            let p = pace(40, seconds: 5400, time: t)
            t.advance(1000); try shot(p, "pace-\(language)")
            t.advance(5000); p.tick(); try shot(p, "past-\(language)")
            p.end(syncAfter: false)
        }
    }

    /// The new sheets and panels, drawn at the size they have on his iPad.
    func testTheNewSheetsAreDrawn() throws {
        let committee = store.addCommittee(name: "Committee 304")
        for n in ["Neoplasia", "Acute inflammation and repair", "Cell injury", "Hemodynamic disorders", "Genetic disorders"] { store.addLesson(subjectID: subject.id, committeeID: committee.id, name: n, pages: 32) }
        for i in 0..<14 { study(5 + i % 4, daysAgo: Double(i) + 1) }
        let model = store.paceModel, parts = [StudyPart(name: "Neoplasia", pages: 40), StudyPart(name: "Acute inflammation and repair", pages: 32, done: 12)]
        let forecast = model.forecast(subject: subject.id, parts: parts, fallback: 300)
        let views: [(String, AnyView)] = [
            ("parts", AnyView(PartsPicker(subject: subject, parts: .constant(parts), typed: .constant(""), loose: .constant(nil)))),
            ("pomodoro", AnyView(PomodoroSetup(settings: settings, focus: 90, tint: subject.color))),
            ("pace", AnyView(PaceCard(subject: subject, model: model, forecast: forecast, nudge: .constant(0), settings: settings, split: { _ in }))),
            ("pace-new", AnyView(PaceCard(subject: store.addSubject(name: "Surgery", colorIndex: 4, secondsPerSlide: 300), model: model, forecast: nil, nudge: .constant(0), settings: settings, split: { _ in }))),
            ("part-rows", AnyView(VStack { PartRow(part: .constant(parts[0]), index: 0, tint: subject.color); Divider(); PartRow(part: .constant(parts[1]), index: 1, tint: subject.color); Divider(); PartRow(part: .constant(StudyPart(name: "Cell injury", finished: true)), index: 2, tint: subject.color) })),
            ("ways", AnyView(WayPicker(chosen: .constant([StudyWay(.reading), StudyWay(.questions)]), tint: subject.color))),
        ]
        for (name, view) in views {
            for theme in ["dark", "paper"] {
                let t = Theme.all.first { $0.id == theme }!
                let r = ImageRenderer(content: view.environmentObject(store!).environmentObject(settings!).environment(\.theme, t).frame(width: 640).padding(24).background(t.bg).environment(\.colorScheme, t.isDark ? .dark : .light))
                r.scale = 2
                let img = try XCTUnwrap(r.uiImage)
                XCTAssertEqual(img.size.width, 688, accuracy: 1, "\(name) fits")
                let a = XCTAttachment(image: img); a.name = "new-\(name)-\(theme)"; a.lifetime = .keepAlways; add(a)
            }
        }
    }
}
