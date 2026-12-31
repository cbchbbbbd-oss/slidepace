import XCTest
import SwiftUI
@testable import SlidePace

/// Several files and subjects on one clock, the stops in between, and what they were for.
@MainActor
final class SittingTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var path: Subject!, pharma: Subject!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("si-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "si-\(UUID().uuidString)")!)
        path = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        pharma = store.addSubject(name: "Pharmacology", colorIndex: 3, secondsPerSlide: 120)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func start(_ parts: [StudyPart] = [], mode: StudyMode = .countdown, minutes: Int? = 180, time: FakeTime) -> SessionController {
        SessionController(subject: path, mode: mode, countdown: minutes.map { $0 * 60 }, parts: parts, store: store, settings: settings, sound: SoundPlayer(), time: time, startTimer: false)
    }

    /// What was jotted down waits as a short list. The records are only read.
    func testThoughtsWaitToBeTickedOff() {
        let now = Date(timeIntervalSince1970: 1_800_000_000), id = UUID(uuidString: "ABCDEF01-0000-4000-8000-000000000001")!
        func sitting(_ id: UUID, days: Double, _ note: String) -> StudySession {
            StudySession(id: id, subjectID: path.id, subjectName: "Pathology", fileName: "", startedAt: now.addingTimeInterval(-days * 86400 - 3600), endedAt: now.addingTimeInterval(-days * 86400),
                         activeSeconds: 3600, laps: [], targetSeconds: 0, mode: .stopwatch, note: note)
        }
        let all = Thought.all([sitting(id, days: 1, "my note\n11:20 Ask about the biopsy\n11:41 Call home"), sitting(UUID(), days: 20, "10:00 too old"), sitting(UUID(), days: 2, "nothing")], now: now)
        XCTAssertEqual(all.map(\.id), ["abcdef01.1", "abcdef01.2"], "the same names as on the laptop")
        XCTAssertEqual(all.map(\.text), ["Ask about the biopsy", "Call home"])
        let done = Thought.ticked(all, done: "12345678.4", "abcdef01.1", on: true)
        XCTAssertEqual(done, "abcdef01.1", "what is no longer there is forgotten")
        XCTAssertEqual(Thought.waiting(all, done: done).map(\.text), ["Call home"])
        XCTAssertEqual(Thought.ticked(all, done: done, "abcdef01.1", on: false), "")
    }

    /// The line he wrote before the start is shown, survives a closed app, and never gets into a record.
    func testTheLineBeforeTheStart() throws {
        let t = FakeTime(), c = start(time: t)
        c.intent = "Finish the heart"
        XCTAssertEqual(Store(directory: dir, exportURL: nil).resumable?.intent, "Finish the heart")
        t.advance(600); c.tick()
        let again = SessionController(resuming: try XCTUnwrap(Store(directory: dir, exportURL: nil).resumable), store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        XCTAssertEqual(again.intent, "Finish the heart")
        again.end(syncAfter: false)
        XCTAssertFalse(store.sessions.contains { $0.note.contains("Finish") })
    }

    /// The committees of the year on one line, with the same numbers as on the laptop.
    func testTheYearOnOneLine() {
        let cal = Calendar.current, now = cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 10))!, day = { (n: Int) in cal.date(byAdding: .day, value: n, to: now)! }
        let l = [("B", 12), ("A", -30), ("D", 96), ("C", 54), ("Far", 900)].map { Committee(name: $0.0, examDate: day($0.1)) }
        var p = PlannedLesson(subjectID: path.id, committeeID: l[0].id, name: "x"); p.day = ScheduleDates.stamp(day(-12))
        let y = YearPart.line(l, lessons: [p], current: l[0].id, now: now)
        XCTAssertEqual(y.map(\.name), ["A", "B", "C", "D"])
        XCTAssertEqual(y.map(\.days), [-30, 12, 54, 96])
        XCTAssertEqual(y.map(\.now), [false, true, false, false])
        XCTAssertEqual(y[1].share, 0.5, accuracy: 0.001, "twelve of twenty-four days")
        XCTAssertEqual(y[0].share, 1); XCTAssertEqual(y[3].share, 0)
        XCTAssertEqual(YearPart.widths(y).reduce(0, +), 1, accuracy: 0.0001)
        XCTAssertTrue(YearPart.line([l[0]], lessons: [], current: nil, now: now).isEmpty)
    }

    func testAFractionTakesTheFormOfTheRest() {
        XCTAssertEqual(Lang.agree("2.5 {a|b|c|d}"), "2.5 d"); XCTAssertEqual(Lang.agree("3 {a|b|c|d}"), "3 c"); XCTAssertEqual(Lang.agree("1 {day|days}"), "1 day"); XCTAssertEqual(Lang.agree("1.1 {day|days}"), "1.1 days")
    }

    // MARK: Going over to something else

    /// 3 hours chosen, pathology done after 2:41, pharmacology for the rest: the clock never stops, each subject gets its own time, Forest sees 3 hours.
    func testAnotherSubjectOnTheSameClock() throws {
        let t = FakeTime(), began = t.now()
        store.addCommittee(name: "304")             // lectures are ticked off in the plan of a committee
        let c = start([StudyPart(name: "Neoplasia", pages: 60)], time: t)
        t.advance(2 * 3600 + 41 * 60)
        XCTAssertEqual(c.current?.name, "Neoplasia"); XCTAssertEqual(c.secondsHere, 9660, accuracy: 0.01)
        XCTAssertTrue(c.finishFile(), "nothing else waits, so it asks what comes next")
        XCTAssertEqual(c.parts[0].finished, true); XCTAssertEqual(c.parts[0].done, 60)
        c.turn(to: StudyPart(name: "Beta blockers", pages: 30), of: pharma)
        XCTAssertFalse(c.engine.isPaused); XCTAssertEqual(c.engine.subject.id, pharma.id); XCTAssertEqual(c.engine.fileName, "Beta blockers")
        XCTAssertEqual(c.engine.remaining, 19 * 60, accuracy: 0.01, "the bell stays where it was")
        XCTAssertEqual(c.stage.subject, "Pharmacology", "the card and the floating window follow")
        t.advance(19 * 60); c.tick()
        XCTAssertTrue(c.engine.isComplete)
        let saved = store.sessions
        XCTAssertEqual(saved.count, 2, "at the bell both are written down")
        XCTAssertEqual(c.asked.map(\.name), ["Neoplasia", "Beta blockers"]); XCTAssertEqual(c.subjects, 2)
        c.say(done: 9, finished: false)
        c.end(note: "Good evening", syncAfter: false)

        XCTAssertEqual(store.sessions.filter { $0.about == nil }, saved, "and stay as they are")
        let a = try XCTUnwrap(store.sessions.first { $0.subjectID == path.id }), b = try XCTUnwrap(saved.first { $0.subjectID == pharma.id })
        XCTAssertEqual(a.activeSeconds, 9660, accuracy: 0.01); XCTAssertEqual(b.activeSeconds, 1140, accuracy: 0.01)
        XCTAssertEqual(a.fileName, "Neoplasia"); XCTAssertEqual(a.pagesDone, 60); XCTAssertNil(b.pagesDone); XCTAssertEqual(b.pagesPlanned, 30)
        // what he said after the bell stands beside it
        XCTAssertEqual(store.sessions.count, 3)
        let word = try XCTUnwrap(store.sessions.first { $0.about != nil })
        XCTAssertEqual(word.about, b.id); XCTAssertEqual(word.pagesDone, 9); XCTAssertEqual(word.activeSeconds, 0); XCTAssertEqual(store.pagesDone(of: "Beta blockers", subjectID: pharma.id), 9)
        XCTAssertEqual(a.startedAt, began); XCTAssertEqual(a.endedAt, began.addingTimeInterval(9660)); XCTAssertEqual(b.startedAt, a.endedAt)
        XCTAssertEqual(a.note, ""); XCTAssertEqual(b.note, ""); XCTAssertEqual(store.notes(for: b.id).map(\.text), ["Good evening"])
        XCTAssertEqual(store.lessons.filter(\.isDone).map(\.name), ["Neoplasia"])
        // awards: one countdown of three hours, not two short ones
        XCTAssertEqual(a.sitting, b.sitting); XCTAssertEqual(a.finishedLength, 3 * 3600); XCTAssertTrue(b.finishedCountdown)
        XCTAssertEqual(a.sittingSeconds, 10800, accuracy: 0.01)
        // Forest: one stay of three hours
        let jobs = ForestSync.together(saved)
        XCTAssertEqual(jobs.count, 1); XCTAssertEqual(jobs[0].reduce(0) { $0 + $1.activeSeconds }, 10800, accuracy: 0.01)
        // the pace of each subject learns from its own part
        XCTAssertEqual(store.paceModel.learned(subject: pharma.id), 1140, accuracy: 0.01)
        XCTAssertEqual(store.secondsPerPage(subjectID: path.id) ?? 0, 161, accuracy: 0.1)
    }

    // MARK: What he says after the bell

    func testWhatIsSaidAfterTheBellStandsBesideTheRecord() throws {
        let t = FakeTime()
        store.addCommittee(name: "304")
        let c = start([StudyPart(name: "A", pages: 20), StudyPart(name: "B")], minutes: 60, time: t)
        t.advance(600); c.tally(to: 5)
        t.advance(3000); c.tick()
        let first = try XCTUnwrap(store.sessions.first)
        XCTAssertEqual(first.parts?.map(\.done), [5, nil])
        c.remarks.parts[0].done = 12
        c.remarks.parts[1].done = 30; c.remarks.parts[1].finished = true
        c.remarks.note = "Ask about B"
        c.leave()
        XCTAssertEqual(store.sessions.count, 2); XCTAssertEqual(store.sessions.last, first, "the first is neither changed nor deleted")
        let word = store.sessions[0]
        XCTAssertEqual(word.about, first.id); XCTAssertEqual(word.activeSeconds, 0); XCTAssertEqual(word.mode, .stopwatch); XCTAssertEqual(word.startedAt, first.endedAt); XCTAssertEqual(word.endedAt, first.endedAt)
        XCTAssertEqual(word.parts?.map(\.name), ["A", "B"]); XCTAssertEqual(word.parts?.map(\.done), [7, 30], "only what came on top"); XCTAssertEqual(word.pagesDone, 37); XCTAssertEqual(word.committeeID, first.committeeID)
        XCTAssertEqual(store.notes(for: first.id).map(\.text), ["Ask about B"])
        XCTAssertEqual(store.lessons.filter(\.isDone).map(\.name), ["B"]); XCTAssertEqual(store.knownPages("B", subjectID: path.id), 30)
        XCTAssertEqual(store.pagesDone(of: "A", subjectID: path.id), 12); XCTAssertEqual(store.seconds(in: nil), 3600, accuracy: 0.01)
        // for the pace the two are one
        let whole = StudySession.withWords(store.sessions)
        XCTAssertEqual(whole.map(\.id), [first.id]); XCTAssertEqual(whole[0].parts?.map(\.done), [12, 30]); XCTAssertEqual(whole[0].pagesDone, 42); XCTAssertEqual(whole[0].activeSeconds, 3600)
        XCTAssertEqual(store.files(for: path.id).map(\.sessions), [1, 1])
        XCTAssertEqual(Store(directory: dir, exportURL: nil).sessions.map(\.about), [first.id, nil], "it is kept")
        // counted once wherever sittings are counted, and the log brings both back as they were
        XCTAssertEqual(store.sittings.count, 1); XCTAssertEqual(store.sessions(in: nil).count, 1); XCTAssertEqual(store.sittings[0].pagesDone, 42)
        XCTAssertFalse(store.pendingSync.contains { $0.about != nil })
        let log = StudyLog.restore(from: StudyLog.csv(sessions: store.sessions, notes: store.notes)).sessions
        XCTAssertEqual(Set(log.map(\.id)), Set(store.sessions.map(\.id))); XCTAssertEqual(log.first { $0.id == word.id }?.about, first.id); XCTAssertNil(log.first { $0.id == first.id }?.about)
        XCTAssertEqual(StudySession.withWords(log).first?.pagesDone, 42)
    }

    func testAWordCanTakeSlidesBackAndIsWrittenBeforeTheAppGoesAway() {
        let t = FakeTime(), c = start([StudyPart(name: "C", pages: 40)], minutes: 25, time: t)
        c.tally(to: 10)
        t.advance(1500); c.tick()
        c.remarks.parts[0].done = 8
        c.scenePhaseChanged(.background)
        XCTAssertEqual(store.sessions.map(\.pagesDone), [-2, 10]); XCTAssertEqual(store.pagesDone(of: "C", subjectID: path.id), 8)
        c.leave()
        XCTAssertEqual(store.sessions.count, 2, "it is said once")
        // a thought after the bell goes to the record too
        t.advance(60)
        let d = start(minutes: 25, time: t)
        t.advance(1500); d.tick(); d.park("Buy pens"); d.leave()
        XCTAssertTrue(store.notes(for: store.sessions[0].id).first?.text.hasSuffix("Buy pens") ?? false)
    }

    func testAFileFinishedAfterTheBellIsFinished() {
        let t = FakeTime(), c = start([StudyPart(name: "Only")], minutes: 25, time: t)       // it stands in no plan
        t.advance(1500); c.tick()
        XCTAssertFalse(store.fileMark("Only", subjectID: path.id).done)
        c.remarks.parts[0].finished = true
        c.leave()
        XCTAssertEqual(store.sessions.count, 2); XCTAssertNil(store.sessions[0].pagesDone)
        XCTAssertTrue(store.fileMark("Only", subjectID: path.id).done)
    }

    // MARK: Slides on every clock

    func testSlidesAreCountedOnEveryClock() throws {
        let t = FakeTime()
        // without a file, and the app is closed in between
        let a = start(mode: .stopwatch, minutes: nil, time: t)
        XCTAssertTrue(a.canTally); XCTAssertEqual(a.counted, 0)
        t.advance(600); a.tally(to: 4); a.tally(to: a.counted + 1)
        let back = Store(directory: dir, exportURL: nil), snap = try XCTUnwrap(back.resumable)
        XCTAssertEqual(snap.loose, 5)
        XCTAssertEqual(SessionController(resuming: snap, store: back, settings: settings, sound: SoundPlayer(), time: t, startTimer: false).counted, 5)
        a.tally(to: -3); XCTAssertEqual(a.counted, 0); a.tally(to: 6)
        XCTAssertEqual(a.end(syncAfter: false).pagesDone, 6)
        // one file: never more than it has, and the last slide finishes it; the bell stays where it is
        let b = start([StudyPart(name: "A", pages: 10)], minutes: 60, time: t)
        b.tally(to: 99); XCTAssertEqual(b.counted, 10); XCTAssertTrue(b.parts[0].finished); XCTAssertEqual(b.justFinished?.name, "A")
        b.tally(to: 9); XCTAssertFalse(b.parts[0].finished); XCTAssertEqual(b.engine.target, 3600)
        t.advance(3600); b.tick(); XCTAssertEqual(store.sessions.first?.pagesDone, 9); b.leave()
        // several files: the one that is on, and the time without a file for itself
        let d = start([StudyPart(name: "X", pages: 10), StudyPart(name: "Y")], mode: .stopwatch, minutes: nil, time: t)
        t.advance(600); d.tally(to: 3); d.turn(to: d.parts[1]); XCTAssertEqual(d.counted, 0)
        t.advance(600); d.tally(to: 8); d.turn(to: nil)
        t.advance(600); d.tally(to: 2)
        let s = d.end(syncAfter: false)
        XCTAssertEqual(s.parts?.map(\.name), ["X", "Y", ""]); XCTAssertEqual(s.parts?.map(\.done), [3, 8, 2]); XCTAssertEqual(s.pagesDone, 13)
        // finished without a known number: what was counted is all of it
        let e = start([StudyPart(name: "Z")], minutes: 60, time: t)
        t.advance(600); e.tally(to: 12); XCTAssertTrue(e.finishFile()); XCTAssertEqual(e.parts[0].done, 12); e.end(syncAfter: false)
        XCTAssertEqual(store.knownPages("Z", subjectID: path.id), 12)
        // by his own pace the end still moves with them, and the slide timer counts by itself
        let f = PaceModel.Forecast(seconds: 1200, low: 1000, high: 1500, slides: 10, learned: 0, seen: 0)
        let g = SessionController(subject: path, mode: .countdown, countdown: 1200, parts: [StudyPart(name: "Q", pages: 10)], forecast: f, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(100); g.tally(to: 5); XCTAssertEqual(g.count, 5); XCTAssertLessThan(g.engine.target, 1100); g.end(syncAfter: false)
        let h = start(mode: .slides, minutes: nil, time: t)
        h.tally(to: 5); XCTAssertFalse(h.canTally); XCTAssertEqual(h.counted, 0); h.discard()
    }

    func testFilesThatWaitFollowByThemselves() {
        let t = FakeTime()
        let c = start([StudyPart(name: "A", pages: 20), StudyPart(name: "B", pages: 30), StudyPart(name: "C")], time: t)
        XCTAssertEqual(c.queue.map(\.name), ["B", "C"])
        t.advance(1200)
        XCTAssertFalse(c.finishFile(), "B waits, so it goes on with it")
        XCTAssertEqual(c.current?.name, "B"); XCTAssertEqual(c.justFinished?.name, "A"); XCTAssertEqual(c.queue.map(\.name), ["C"])
        t.advance(600)
        c.turn(to: c.parts[2])                       // C first, after all
        XCTAssertEqual(c.queue, [], "B was already on")
        t.advance(300)
        c.turn(to: c.parts[1]); t.advance(900)       // back to B
        XCTAssertEqual(c.seconds(on: c.parts[1]), 1500, accuracy: 0.01)
        let s = c.end(syncAfter: false)
        XCTAssertEqual(store.sessions.count, 1, "one subject is one session")
        XCTAssertEqual(s.parts?.map(\.name), ["A", "B", "C"]); XCTAssertEqual(s.parts?.map { Int(($0.seconds ?? 0).rounded()) }, [1200, 1500, 300])
        XCTAssertEqual(s.shares.map { Int($0.seconds.rounded()) }, [1200, 1500, 300], "measured, not guessed from the slides")
        XCTAssertNil(s.sitting)
        XCTAssertEqual(store.files(for: path.id).first { $0.name == "B" }?.seconds ?? 0, 1500, accuracy: 0.01)
    }

    func testAWrongTapLeavesNoTrace() {
        let t = FakeTime()
        let c = start([StudyPart(name: "A")], time: t)
        t.advance(600)
        c.turn(to: StudyPart(name: "Oops"), of: pharma)
        t.advance(0.5)
        c.turn(to: c.parts[0], of: path)
        XCTAssertEqual(c.legs.count, 1); XCTAssertEqual(c.parts.map(\.name), ["A"])
        t.advance(600)
        c.turn(to: StudyPart(name: "Three seconds"), of: pharma); t.advance(3); c.turn(to: c.parts[0], of: path)
        t.advance(597)
        c.end(syncAfter: false)
        XCTAssertEqual(store.sessions.map(\.subjectName), ["Pathology"]); XCTAssertEqual(store.sessions[0].activeSeconds, 1800, accuracy: 3.1)
    }

    func testGoingBackAndForthMakesOneRecordForEachStretch() {
        let t = FakeTime()
        let c = start([StudyPart(name: "A", pages: 10)], mode: .stopwatch, minutes: nil, time: t)
        t.advance(600); c.turn(to: StudyPart(name: "P", pages: 5), of: pharma)
        t.advance(300); c.turn(to: c.parts[0], of: path); c.say(done: 10, finished: true)
        t.advance(400); c.turn(to: nil, of: path); t.advance(200)
        XCTAssertEqual(c.alone, 200, accuracy: 0.01)
        c.end(syncAfter: false)
        XCTAssertEqual(store.sessions.map(\.subjectName).reversed(), ["Pathology", "Pharmacology", "Pathology"])
        XCTAssertEqual(store.seconds(in: nil, subjectID: path.id), 1200, accuracy: 0.01)
        // the slides are written where the file was finished, and only once
        XCTAssertEqual(store.pagesDone(of: "A", subjectID: path.id), 10)
        XCTAssertEqual(Set(store.sessions.compactMap(\.sitting?.id)).count, 1); XCTAssertEqual(Set(store.sessions.map(\.id)).count, 3)
    }

    func testByYourPaceTheNextFileBeginsAndTheEndMoves() {
        let t = FakeTime()
        let files = [StudyPart(name: "A", pages: 10), StudyPart(name: "B", pages: 10)]
        let f = PaceModel(seen: []).forecast(subject: path.id, parts: files, fallback: 60)!
        let c = SessionController(subject: path, mode: .countdown, countdown: Int(f.seconds), parts: files, forecast: f, goesPast: true, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(500); c.count(to: 10)
        XCTAssertEqual(c.current?.name, "B"); XCTAssertEqual(c.count, 0); XCTAssertFalse(c.engine.isComplete)
        XCTAssertGreaterThan(c.engine.remaining, 300)
        t.advance(400); c.count(to: 10)
        XCTAssertTrue(c.engine.isComplete, "the last slide of the last file")
        // one more: the clock goes on
        c.turn(to: StudyPart(name: "C", pages: 6), of: pharma)
        XCTAssertFalse(c.engine.isComplete); XCTAssertGreaterThan(c.engine.remaining, 60)
        t.advance(200)
        c.end(syncAfter: false)
        XCTAssertEqual(store.sessions.count, 2)
    }

    func testARoundGoesOnWithTheFileThatWasOn() {
        let t = FakeTime()
        let c = SessionController(subject: path, mode: .countdown, parts: [StudyPart(name: "A", pages: 20)], pomodoro: Pomodoro(focus: 1500, rest: 300, rounds: 3), store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(900); c.turn(to: StudyPart(name: "P"), of: pharma); t.advance(600); c.tick()
        XCTAssertNotNil(c.rest)
        t.advance(300); c.tick()
        XCTAssertEqual(store.sessions.count, 2); XCTAssertEqual(c.engine.subject.id, pharma.id); XCTAssertEqual(c.current?.name, "P"); XCTAssertEqual(c.legs.count, 1)
        c.discard()
    }

    // MARK: Stops

    func testEveryStopIsCounted() throws {
        let t = FakeTime()
        let c = start(time: t)
        t.advance(1200); c.togglePause(); t.advance(6); c.togglePause()
        XCTAssertEqual(c.engine.pauses, [], "a slip of the finger is no stop")
        t.advance(600); c.togglePause()
        let at = t.now()
        XCTAssertEqual(c.engine.pausedAt, at)
        c.stopFor("prayer"); t.advance(720)
        XCTAssertEqual(c.engine.standing, 720, accuracy: 0.01)
        c.togglePause()
        XCTAssertEqual(c.engine.pauses, [StudyPause(start: at, seconds: 720, after: 1800, reason: "prayer")])
        XCTAssertNil(c.question, "it already knows")
        t.advance(300); c.togglePause(); t.advance(400); c.togglePause()
        XCTAssertEqual(c.question?.seconds ?? 0, 400, accuracy: 0.01)
        c.answer(PauseReason.builtIn[0])
        XCTAssertEqual(c.engine.pauses.last?.reason, "messages"); XCTAssertNil(c.question)
        t.advance(100); c.togglePause(); t.advance(30); c.togglePause()
        XCTAssertNil(c.question, "30 seconds are not worth a question")
        settings.askAfterMinutes = 0
        c.togglePause(); t.advance(4000); c.togglePause()
        XCTAssertNil(c.question)
        let s = c.end(syncAfter: false)
        XCTAssertEqual(s.activeSeconds, 2200, accuracy: 0.01); XCTAssertEqual(s.pauses?.count, 4); XCTAssertEqual(s.pausedSeconds, 720 + 400 + 30 + 4000, accuracy: 0.01)
        // stopped and never came back: the session ends there, and that is no stop
        let d = start(time: t)
        t.advance(500); d.togglePause()
        let left = t.now()
        t.advance(9000); d.holdForEnding()
        XCTAssertEqual(d.end(syncAfter: false).endedAt, left)
        XCTAssertEqual(store.sessions[0].pauses, [])
    }

    func testTheHoursOfTheDayLeaveTheStopsOut() {
        let cal = AppCalendar.current, day = cal.startOfDay(for: Date().addingTimeInterval(-3 * 86400)), t = FakeTime()
        t.current = day.addingTimeInterval(9 * 3600 + 1800)
        let c = start(mode: .stopwatch, minutes: nil, time: t)
        t.advance(1800); c.togglePause(); t.advance(3600); c.togglePause(); t.advance(1800)      // 9:30–10:00, gone until 11:00, 11:00–11:30
        c.end(syncAfter: false)
        let h = store.hourSeconds()
        XCTAssertEqual(h[day.addingTimeInterval(9 * 3600)] ?? 0, 1800, accuracy: 0.5); XCTAssertNil(h[day.addingTimeInterval(10 * 3600)]); XCTAssertEqual(h[day.addingTimeInterval(11 * 3600)] ?? 0, 1800, accuracy: 0.5)
        XCTAssertEqual(store.sessions[0].spans.count, 2)
    }

    func testStopsAreSharedOutBetweenTheSubjectsAndSurviveEverything() throws {
        let t = FakeTime()
        let c = start([StudyPart(name: "A")], time: t)
        t.advance(600); c.togglePause(); t.advance(60); c.togglePause(); c.answer(nil)
        t.advance(600); c.turn(to: StudyPart(name: "P"), of: pharma)
        t.advance(300); c.togglePause(); c.stopFor("coffee"); t.advance(120)
        // the app is closed in the middle of the stop, and opened again
        let back = Store(directory: dir, exportURL: nil), snap = try XCTUnwrap(back.resumable)
        XCTAssertEqual(snap.legs?.count, 2); XCTAssertEqual(snap.pauses?.count, 1); XCTAssertEqual(snap.pausedFor, "coffee")
        let d = SessionController(resuming: snap, store: back, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        XCTAssertEqual(d.current?.name, "P"); XCTAssertEqual(d.engine.subject.id, pharma.id)
        t.advance(60); d.togglePause(); t.advance(100)
        d.end(syncAfter: false)
        let a = try XCTUnwrap(back.sessions.first { $0.subjectID == path.id }), b = try XCTUnwrap(back.sessions.first { $0.subjectID == pharma.id })
        XCTAssertEqual(a.pauses?.map(\.after), [600]); XCTAssertEqual(b.pauses?.map(\.after), [300]); XCTAssertEqual(b.pauses?.first?.reason, "coffee"); XCTAssertEqual(b.pauses?.first?.seconds ?? 0, 180, accuracy: 0.01)
        // the log and a restore from it, and what goes to Sanad
        let rows = StudyLog.restore(from: StudyLog.csv(sessions: back.sessions, notes: [])).sessions
        XCTAssertEqual(Set(rows.compactMap(\.sitting?.id)), Set(back.sessions.compactMap(\.sitting?.id))); XCTAssertEqual(rows.first { $0.id == b.id }?.pauses?.first?.reason, "coffee")
        let out = SanadSession(b); XCTAssertEqual(out.pauses?.first?.minutes, 3); XCTAssertEqual(out.pauses?.first?.reason, "coffee"); XCTAssertNotNil(out.sitting_id)
    }

    func testReasonsAreOfferedByWhatYouUsuallyDo() {
        let now = Date()
        func stop(_ minutes: Double, _ reason: String, daysAgo: Double) {
            let start = now.addingTimeInterval(-daysAgo * 86400)
            var s = StudySession(subjectID: path.id, subjectName: "Pathology", fileName: "", startedAt: start.addingTimeInterval(-3600), endedAt: start.addingTimeInterval(minutes * 60 + 60), activeSeconds: 3660, laps: [], targetSeconds: 300, mode: .stopwatch)
            s.pauses = [StudyPause(start: start, seconds: minutes * 60, after: 3600, reason: reason)]
            store.addSession(s)
        }
        XCTAssertEqual(PauseReason.likely(for: 180, at: now, sessions: [], limit: 1).first?.name, "messages")
        XCTAssertEqual(PauseReason.likely(for: 1700, at: now, sessions: [], limit: 1).first?.name, "food")
        for d in 1...4 { stop(12, "talk", daysAgo: Double(d)) }
        XCTAssertEqual(PauseReason.likely(for: 720, at: now, sessions: store.sessions, limit: 1).first?.name, "talk")
        XCTAssertEqual(PauseReason.likely(for: 180, at: now, sessions: store.sessions, limit: 5).count, 5)
        XCTAssertEqual(PauseReason.builtIn[2].usual(in: store.sessions) ?? 0, 720, accuracy: 0.01); XCTAssertNil(PauseReason.builtIn[0].usual(in: store.sessions))
        // your own
        let own = PauseReason(name: "My brother", symbol: "person.2", lost: true)
        settings.ownReasons = [own]
        let fresh = AppSettings(defaults: UserDefaults(suiteName: "si2-\(UUID().uuidString)")!)
        settings.askAfterMinutes = 5; settings.callBackMinutes = 0; settings.ownerName = "Sara"; settings.reviewOn = false; settings.weekStart = 7; settings.readBooks = ["2026-12/2"]
        fresh.apply(backup: settings.backupValues())
        XCTAssertEqual(fresh.ownReasons, [own]); XCTAssertEqual(fresh.askAfterMinutes, 5); XCTAssertEqual(fresh.callBackMinutes, 0); XCTAssertEqual(fresh.ownerName, "Sara"); XCTAssertFalse(fresh.reviewOn)
        XCTAssertEqual(fresh.weekStart, 7); XCTAssertEqual(fresh.readBooks, ["2026-12/2"])
        XCTAssertEqual((PauseReason.builtIn.map(\.symbol) + PauseReason.symbols).filter { UIImage(systemName: $0) == nil }, [])
        AppCalendar.weekStart = 2
    }

    func testItCallsYouBack() {
        let now = Date()
        let l = CallBack.calls(paused: now, reason: nil, limit: 10, usual: nil, subject: "Pathology", studied: 3000, toBell: 2400, now: now)
        XCTAssertEqual(l.map { Int($0.date.timeIntervalSince(now)) }, [600, 1800]); XCTAssertTrue(l[0].title.contains("10m")); XCTAssertTrue(l[0].body.contains("40m"))
        // food takes you half an hour, so it waits a little longer than that
        let food = CallBack.calls(paused: now, reason: PauseReason.builtIn[3], limit: 10, usual: 1800, subject: "Pathology", studied: 3000, toBell: nil, now: now)
        XCTAssertEqual(food.first.map { Int($0.date.timeIntervalSince(now)) }, 2160)
        XCTAssertEqual(CallBack.calls(paused: now, reason: nil, limit: 0, usual: nil, subject: "x", studied: 0, toBell: nil, now: now), [])
        XCTAssertEqual(CallBack.calls(paused: now.addingTimeInterval(-700), reason: nil, limit: 10, usual: nil, subject: "x", studied: 0, toBell: nil, now: now).count, 1, "the first moment has passed")
    }

    func testThoughtsLandWhereTheyCame() {
        let t = FakeTime()
        let c = start([StudyPart(name: "A")], time: t)
        t.advance(100); c.park("Ask about grading"); t.advance(500); c.park("  "); c.turn(to: StudyPart(name: "P"), of: pharma); t.advance(200); c.park("Buy pens"); c.park("x")
        XCTAssertEqual(c.jots.count, 3); c.drop(c.jots[2]); t.advance(300)
        c.end(note: "End", syncAfter: false)
        XCTAssertTrue(store.sessions.first { $0.subjectID == path.id }?.note.hasSuffix("Ask about grading") ?? false)
        XCTAssertTrue(store.sessions.first { $0.subjectID == pharma.id }?.note.hasPrefix("End") ?? false); XCTAssertTrue(store.sessions.first { $0.subjectID == pharma.id }?.note.contains("Buy pens") ?? false)
    }

    func testWhereTheTimeGoes() throws {
        let cal = AppCalendar.current, day = cal.startOfDay(for: Date().addingTimeInterval(-86400))
        func session(_ hour: Double, _ stops: [(after: Double, minutes: Double, reason: String?)], of s: Subject) {
            var start = day.addingTimeInterval(hour * 3600), before = 0.0, l: [StudyPause] = []
            let begin = start
            for p in stops { start = start.addingTimeInterval((p.after - before) * 60); l.append(StudyPause(start: start, seconds: p.minutes * 60, after: p.after * 60, reason: p.reason)); start = start.addingTimeInterval(p.minutes * 60); before = p.after }
            var x = StudySession(subjectID: s.id, subjectName: s.name, fileName: "L", startedAt: begin, endedAt: start.addingTimeInterval(600), activeSeconds: before * 60 + 600, laps: [], targetSeconds: 300, mode: .stopwatch)
            x.pauses = l
            store.addSession(x)
        }
        session(9, [(30, 5, "messages"), (62, 20, "prayer"), (90, 4, nil)], of: path)
        session(16, [(25, 12, "messages"), (60, 15, "scrolling"), (95, 3, "bathroom")], of: pharma)
        let n = StopInsight(sessions: store.sessions)
        XCTAssertEqual(n.count, 6); XCTAssertEqual(n.stopped, 59 * 60, accuracy: 0.1); XCTAssertEqual(n.lost, 32 * 60, accuracy: 0.1); XCTAssertEqual(n.needed, 23 * 60, accuracy: 0.1); XCTAssertEqual(n.unsaid, 4 * 60, accuracy: 0.1)
        XCTAssertEqual(n.groups.first?.reason?.name, "prayer"); XCTAssertNil(n.groups.last?.reason, "what you didn't say comes last")
        XCTAssertEqual(n.longestRun, 35 * 60, accuracy: 0.1); XCTAssertEqual(n.usualRun ?? 0, 32 * 60, accuracy: 60); XCTAssertEqual(n.goodRound, 30)
        XCTAssertEqual(n.hours.reduce(0, +), n.stopped, accuracy: 0.1); XCTAssertEqual(n.worstHours?.from, 16)
        XCTAssertEqual(n.subjects.count, 2); XCTAssertEqual(n.longest?.pause.reason, "prayer")
    }

    /// The new lines under the clock, at the size they have on an iPad.
    func testTheNewPanelsAreDrawn() throws {
        let committee = store.addCommittee(name: "Committee 304")
        for (s, l) in [(path!, ["Neoplasia", "Shock", "Amyloidosis"]), (pharma!, ["Beta blockers", "Diuretics"])] { for (i, n) in l.enumerated() { store.addLesson(subjectID: s.id, committeeID: committee.id, name: n, pages: 24 + i * 14) } }
        let t = FakeTime(); t.current = Date()
        let c = start([StudyPart(name: "Neoplasia", pages: 40), StudyPart(name: "Shock", pages: 30), StudyPart(name: "Amyloidosis")], time: t)
        t.advance(2410); _ = c.finishFile(); t.advance(600)
        let stop = StudyPause(start: t.now().addingTimeInterval(-720), seconds: 720, after: 2410)
        let paused = start([StudyPart(name: "Beta blockers", pages: 24)], time: t)
        t.advance(900); paused.togglePause(); paused.stopFor("prayer")
        let done = start([StudyPart(name: "Neoplasia", pages: 40), StudyPart(name: "Shock")], minutes: 25, time: t), unnamed = SessionController(subject: store.generalSubject(), mode: .countdown, countdown: 1500, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        done.tally(to: 12)
        t.advance(1500); done.tick(); unnamed.tick()
        let views: [(String, AnyView, CGFloat)] = [
            ("now", AnyView(VStack(spacing: 16) { NowBar(controller: c, engine: c.engine, tint: path.color, compact: false, onFinish: {}, onChange: {}); FileRail(controller: c, tint: path.color); FinishLine(text: FinishLine.words(c.parts[0], seconds: 2410, usual: 70)) }), 720),
            ("paused", AnyView(PausePanel(controller: paused, engine: paused.engine, tint: pharma.color)), 720),
            ("question", AnyView(StopQuestion(controller: c, stop: stop, tint: path.color)), 720),
            ("counter", AnyView(VStack(spacing: 16) { NowBar(controller: c, engine: c.engine, tint: path.color, compact: false, counts: true, onFinish: {}, onChange: {}); SlideStepper(controller: c, engine: c.engine, tint: path.color) }), 780),
            ("saved", AnyView(VStack(spacing: 16) { SavedCard(controller: done, tint: path.color); GoOnRow(controller: done, tint: path.color) }), 720),
            ("unnamed", AnyView(SavedCard(controller: unnamed, tint: path.color)), 720),
        ]
        for (name, view, width) in views {
            for theme in ["gruvbox", "light"] {
                let th = Theme.all.first { $0.id == theme }!
                let r = ImageRenderer(content: view.environmentObject(store!).environmentObject(settings!).environment(\.theme, th).frame(width: width).padding(20).background(th.bg).environment(\.colorScheme, th.isDark ? .dark : .light))
                r.scale = 2
                let a = XCTAttachment(image: try XCTUnwrap(r.uiImage)); a.name = "now-\(name)-\(theme)"; a.lifetime = .keepAlways; add(a)
            }
        }
        paused.discard(); c.discard(); done.leave(); unnamed.leave()
    }
}
