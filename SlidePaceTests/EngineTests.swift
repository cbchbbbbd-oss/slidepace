import XCTest
@testable import SlidePace

final class FakeTime: TimeSource {
    var current = Date(timeIntervalSince1970: 1_800_000_000)
    func now() -> Date { current }
    func advance(_ s: Double) { current = current.addingTimeInterval(s) }
}

@MainActor
final class EngineTests: XCTestCase {
    func makeEngine(seconds: Int = 300, repeatEvery: Double = 0) -> (SessionEngine, FakeTime) {
        let t = FakeTime()
        let e = SessionEngine(subject: Subject(name: "Pathology", colorIndex: 2, secondsPerSlide: seconds), fileName: "L3.pdf", time: t)
        e.repeatInterval = repeatEvery
        return (e, t)
    }

    func testCountdownStartsAtTargetAndCountsDown() {
        let (e, t) = makeEngine()
        XCTAssertEqual(e.displayTime, "5:00")
        XCTAssertEqual(e.slideNumber, 1)
        t.advance(0.3); XCTAssertEqual(e.displayTime, "5:00")
        t.advance(1.0); XCTAssertEqual(e.displayTime, "4:59")
        t.advance(238.7); XCTAssertEqual(e.displayTime, "1:00")
        XCTAssertFalse(e.isOver)
        XCTAssertEqual(e.progress, 0.8, accuracy: 0.001)
    }

    func testAlertFiresExactlyOnceWhenSlideTimeIsUp() {
        let (e, t) = makeEngine()
        var sounds = 0
        e.onAlert = { sounds += 1 }
        t.advance(299.9); e.tick()
        XCTAssertEqual(sounds, 0)
        t.advance(0.2); e.tick()
        XCTAssertEqual(sounds, 1)
        XCTAssertTrue(e.isOver)
        for _ in 0..<50 { t.advance(2); e.tick() }
        XCTAssertEqual(sounds, 1, "no repeat when reminders are set to once")
        XCTAssertEqual(e.displayTime, "+1:40")
        XCTAssertEqual(e.alertCount, 1)
    }

    func testRepeatReminderWhileOver() {
        let (e, t) = makeEngine(seconds: 60, repeatEvery: 30)
        var sounds = 0
        e.onAlert = { sounds += 1 }
        t.advance(60); e.tick(); XCTAssertEqual(sounds, 1)
        t.advance(29); e.tick(); XCTAssertEqual(sounds, 1)
        t.advance(1.5); e.tick(); XCTAssertEqual(sounds, 2)
        t.advance(30); e.tick(); XCTAssertEqual(sounds, 3)
    }

    func testTapRecordsSlideAndRestartsTimer() {
        let (e, t) = makeEngine()
        t.advance(200)
        XCTAssertTrue(e.nextSlide())
        XCTAssertEqual(e.completedLaps, [200])
        XCTAssertEqual(e.slideNumber, 2)
        XCTAssertEqual(e.currentLapElapsed, 0, accuracy: 0.0001)
        XCTAssertEqual(e.displayTime, "5:00")
        t.advance(320); e.tick()
        XCTAssertTrue(e.isOver)
        XCTAssertTrue(e.nextSlide())
        XCTAssertEqual(e.completedLaps, [200, 320])
        XCTAssertEqual(e.averageLap ?? 0, 260, accuracy: 0.001)
    }

    func testAccidentalDoubleTapIsIgnored() {
        let (e, t) = makeEngine()
        t.advance(10); XCTAssertTrue(e.nextSlide())
        t.advance(0.4); XCTAssertFalse(e.nextSlide())
        XCTAssertEqual(e.lapMarks.count, 1)
    }

    func testPauseStopsTheClockAndTapResumes() {
        let (e, t) = makeEngine()
        t.advance(10); e.pause()
        XCTAssertTrue(e.isPaused)
        t.advance(100)
        XCTAssertEqual(e.activeSeconds, 10, accuracy: 0.001)
        XCTAssertFalse(e.nextSlide(), "a tap while paused resumes, it does not count a slide")
        XCTAssertFalse(e.isPaused)
        XCTAssertEqual(e.lapMarks.count, 0)
        t.advance(5)
        XCTAssertEqual(e.activeSeconds, 15, accuracy: 0.001)
        e.togglePause(); XCTAssertTrue(e.isPaused)
        e.togglePause(); XCTAssertFalse(e.isPaused)
    }

    func testPausedSessionNeverAlerts() {
        let (e, t) = makeEngine(seconds: 60)
        var sounds = 0
        e.onAlert = { sounds += 1 }
        t.advance(30); e.pause()
        t.advance(600); e.tick()
        XCTAssertEqual(sounds, 0)
        XCTAssertFalse(e.isOver)
    }

    func testUndoRestoresPreviousSlideWithoutBeepingAgain() {
        let (e, t) = makeEngine(seconds: 60)
        var sounds = 0
        e.onAlert = { sounds += 1 }
        t.advance(70); e.tick(); XCTAssertEqual(sounds, 1)
        XCTAssertTrue(e.nextSlide())
        t.advance(2)
        e.undo()
        XCTAssertEqual(e.lapMarks.count, 0)
        XCTAssertEqual(e.currentLapElapsed, 72, accuracy: 0.001)
        e.tick()
        XCTAssertEqual(sounds, 1)
        e.undo() // nothing to undo: no crash, no change
        XCTAssertEqual(e.slideNumber, 1)
    }

    func testUndoToASlideThatRanOverWithoutBeepingBeepsOnce() {
        let (e, t) = makeEngine(seconds: 60)
        var sounds = 0
        e.onAlert = { sounds += 1 }
        t.advance(20); e.tick()
        XCTAssertTrue(e.nextSlide())          // went on before the limit: slide 1 never beeped
        t.advance(50)
        e.undo()                               // slide 1 is now at 70 s, past its minute
        XCTAssertTrue(e.isOver)
        e.tick(); XCTAssertEqual(sounds, 1)
        e.tick(); XCTAssertEqual(sounds, 1)    // only once
        XCTAssertTrue(e.nextSlide())
        t.advance(2)
        e.undo()                               // back again: it already beeped
        e.tick(); XCTAssertEqual(sounds, 1)
    }

    func testTargetIsClampedToQuarterMinutes() {
        let (e, _) = makeEngine()
        e.setTarget(5); XCTAssertEqual(e.target, 15)
        e.setTarget(100_000); XCTAssertEqual(e.target, 3600)
        e.setTarget(100); XCTAssertEqual(e.target, 90)
    }

    func testLoweringTargetBelowElapsedDoesNotBeepButShowsOvertime() {
        let (e, t) = makeEngine()
        var sounds = 0
        e.onAlert = { sounds += 1 }
        t.advance(40)
        e.setTarget(15)
        e.tick()
        XCTAssertTrue(e.isOver)
        XCTAssertEqual(sounds, 0)
        XCTAssertEqual(e.displayTime, "+0:25")
    }

    func testFinishKeepsLastSlideOnlyIfItWasReallyStudied() {
        let (e, t) = makeEngine()
        t.advance(100); e.nextSlide()
        t.advance(30)
        let s = e.finish()
        XCTAssertEqual(s.laps, [100, 30])
        XCTAssertEqual(s.activeSeconds, 130, accuracy: 0.001)
        XCTAssertEqual(s.fileName, "L3.pdf")
        XCTAssertTrue(e.isFinished)
        XCTAssertFalse(e.nextSlide(), "no input after the session ended")

        let (e2, t2) = makeEngine()
        t2.advance(100); e2.nextSlide()
        t2.advance(3)
        XCTAssertEqual(e2.finish().laps, [100])
    }

    func testSnapshotTurnsIntoRecoveredSession() {
        let (e, t) = makeEngine()
        t.advance(100); e.nextSlide()
        t.advance(50)
        let snap = e.snapshot()
        let s = snap.asSession()
        XCTAssertEqual(s.laps, [100, 50])
        XCTAssertTrue(s.recovered)
        XCTAssertEqual(s.activeSeconds, 150, accuracy: 0.001)
    }

    func testFormatting() {
        XCTAssertEqual(Fmt.clock(0.0), "0:00")
        XCTAssertEqual(Fmt.clock(65.9), "1:05")
        XCTAssertEqual(Fmt.clock(3725.0), "1:02:05")
        XCTAssertEqual(Fmt.countdown(299.2), "5:00")
        XCTAssertEqual(Fmt.countdown(-3), "0:00")
        XCTAssertEqual(Fmt.duration(59), "0m")
        XCTAssertEqual(Fmt.duration(45 * 60), "45m")
        XCTAssertEqual(Fmt.duration(2 * 3600), "2h")
        XCTAssertEqual(Fmt.duration(2 * 3600 + 15 * 60 + 30), "2h 15m")
    }
}

@MainActor
final class StopwatchTests: XCTestCase {
    func testStopwatchCountsUpAndNeverAlerts() {
        let t = FakeTime()
        let e = SessionEngine(subject: Subject(name: "Physiology", colorIndex: 5, secondsPerSlide: 60), fileName: "Renal",
                              mode: .stopwatch, pagesPlanned: 30, estimate: 3600, time: t)
        var sounds = 0
        e.onAlert = { sounds += 1 }
        XCTAssertEqual(e.displayTime, "0:00")
        t.advance(65); e.tick()
        XCTAssertEqual(e.displayTime, "1:05")
        t.advance(3600 * 2); e.tick()
        XCTAssertEqual(e.displayTime, "2:01:05")
        XCTAssertFalse(e.isOver)
        XCTAssertEqual(sounds, 0)
        XCTAssertFalse(e.nextSlide(), "no slides in stopwatch mode")
        XCTAssertEqual(e.progress, 1, accuracy: 0.0001)
        let s = e.finish()
        XCTAssertEqual(s.mode, .stopwatch)
        XCTAssertEqual(s.laps, [])
        XCTAssertEqual(s.pagesPlanned, 30)
        XCTAssertEqual(s.activeSeconds, 7265, accuracy: 0.01)
    }

    func testExpectedFinishFollowsPace() {
        let t = FakeTime()
        let e = SessionEngine(subject: Subject(name: "P", colorIndex: 0, secondsPerSlide: 60), fileName: "",
                              mode: .stopwatch, pagesPlanned: 10, estimate: 1000, time: t)
        t.advance(400)
        XCTAssertEqual(e.expectedFinish!.timeIntervalSince(t.current), 600, accuracy: 0.01)
        e.pause()
        XCTAssertNil(e.expectedFinish)
    }
}
