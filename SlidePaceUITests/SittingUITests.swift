import XCTest

/// What is on, what comes next, the stops and what they were for: every button.
final class SittingUITests: SlidePaceUITestCase {

    override func setUp() {
        super.setUp()
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    private func start(_ extra: [String] = [], file: String? = "plannedFile-Cell injury.pdf") {
        launch(extra: ["-seedDemo", "-demoStops", "-countdownSeconds", "900"] + extra)
        tap("subject-Pathology")
        wait("startButton")
        app.segmentedControls["modePicker"].firstMatch.buttons["Countdown"].tap()
        if let file { tap(file) }
        tap("startButton")
        wait("timerLabel", timeout: 10)
    }
    private func first(_ prefix: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch }

    /// Done with a file before the bell: another one, another subject, none at all. The clock never stops.
    func testFinishAndChangeWhileTheClockRuns() {
        start()
        waitLabel("nowFile", equals: "Cell injury.pdf"); waitLabel("nowTime", contains: "on it")
        shot("now")
        sleep(3)
        tap("nowFinished")
        wait("nextReport"); waitLabel("nextClock", contains: "to the bell")
        type(into: "nextSlides", "12", clear: true)
        shot("next")
        let a = label("nextClock"); sleep(2)
        XCTAssertNotEqual(label("nextClock"), a, "the clock goes on behind the sheet")
        // iPadOS keeps the first touch beside its number pad for itself
        for _ in 0..<3 { tap("nextSubject-Microbiology"); if el("nextSubject-Microbiology").isSelected { break } }
        type(into: "nextField", "Gram stain")
        type(into: "nextPages", "14")
        shot("next-written")
        tap("nextGo")
        waitGone("nextReport")
        waitLabel("nowFile", equals: "Gram stain"); waitLabel("sessionSubject", equals: "Microbiology"); waitLabel("legsCounted", equals: "2")
        waitLabel("finishLine", contains: "Cell injury.pdf"); waitLabel("dialStatus", contains: "remaining")
        shot("another-subject")
        sleep(3)
        // from the list this time
        tap("nowChange"); wait("nextReport")
        let option = first("open-")
        if !option.isHittable { app.scrollViews.firstMatch.swipeUp() }
        option.tap()
        waitGone("nextReport"); waitLabel("legsCounted", equals: "3")
        sleep(2)
        tap("nowChange"); tap("nextNothing")
        waitLabel("nowFile", equals: "No file chosen"); waitLabel("legsCounted", equals: "4")
        // the files of this session are one tap away
        tap("liveFile-1"); waitLabel("nowFile", equals: "Gram stain")
        tap("nowChange"); tap("nextClose"); waitGone("nextClose")

        // a thought that would have pulled you away
        tap("parkButton")
        type(into: "parkField", "Ask about the exam")
        shot("park")
        tap("parkAdd"); waitGone("parkField")
        tap("parkButton"); waitText("Ask about the exam"); tap("parkClose"); waitGone("parkField")
        sleep(2)

        tap("nowChange"); tap("nextEnd")
        wait("endStudied", timeout: 10)
        XCTAssertTrue(wait("part-0-finished").isSelected)
        wait("part-0-time"); wait("part-1-time")
        shot("end-measured")
        wait("endJot")
        tap("saveSession")
        wait("dayStart", timeout: 12)
        tap("statsButton")
        wait("statsRow-Microbiology")
        let row = app.descendants(matching: .any).matching(identifier: "sessionRow-Pathology").firstMatch
        reveal(row); row.tap()
        waitText("Part of one sitting of")
        shot("session-of-a-sitting")
    }

    /// Pausing: said before leaving, asked when back, skipped, a reason of your own, and what comes of it all.
    func testEveryStopCounts() {
        start(["-askAfterSeconds", "11"])
        sleep(2)
        tap("pauseButton")
        wait("pausePanel"); wait("pausedFor"); waitLabel("pauseLine", contains: "called back")
        shot("paused")
        first("pause-").tap()
        XCTAssertNotEqual(label("stopReason"), "-")
        first("pause-").tap(); waitLabel("stopReason", equals: "-")
        // at some hours it stands among the likely ones, at others in the menu
        if el("pause-prayer").exists { tap("pause-prayer") } else { tap("pauseMore"); tapButton(id: "Prayer", title: "Prayer") }
        waitLabel("stopReason", equals: "prayer"); XCTAssertTrue(wait("pause-prayer").isSelected)
        shot("paused-prayer")
        sleep(11)
        tap("pauseButton")
        waitLabel("stopsCounted", equals: "1"); waitGone("pausePanel")
        XCTAssertFalse(el("stopCard").exists, "it knows already")
        // asked when you are back
        tap("pauseButton"); sleep(13); tap("pauseButton")
        wait("stopCard"); wait("stopQuestion")
        shot("question")
        if el("stop-food").exists { tap("stop-food") } else { tap("stopMore"); tapButton(id: "Eating", title: "Eating") }
        waitGone("stopCard"); waitLabel("stopReason", equals: "food"); waitLabel("stopsCounted", equals: "2")
        // or not
        tap("pauseButton"); sleep(13); tap("pauseButton")
        tap("stopSkip"); waitGone("stopCard"); waitLabel("stopReason", equals: "-")
        // your own
        tap("pauseButton"); tap("pauseMore"); tapButton(id: "pauseAdd", title: "Add your own reason")
        type(into: "reasonName", "My brother")
        tap("reasonSymbol-car")
        _ = toggleSwitch("reasonLost")
        shot("own-reason")
        tap("reasonSave"); waitGone("reasonName")
        waitLabel("stopReason", equals: "My brother")
        sleep(10)
        tap("endButton")
        wait("endStops"); shot("end-stops-closed")
        tap("endStops")
        tap("endStop-2"); tapButton(id: "Scrolling", title: "Scrolling")
        shot("end-stops")
        tap("saveSession")
        wait("dayStart", timeout: 12)

        tap("statsButton")
        tap("statsStops")
        wait("stopsTotal"); wait("stopsCount"); wait("stopsPerHour"); wait("stopsBalance")
        shot("stops-week")
        app.segmentedControls["stopsRange"].firstMatch.buttons["Today"].tap()
        wait("stopsReason-prayer"); wait("stopsReason-food"); wait("stopsReason-scrolling")
        shot("stops-today")
        app.segmentedControls["stopsRange"].firstMatch.buttons["Month"].tap()
        shot("stops-month")
        let tip = el("stopsTip-round")
        reveal(tip)
        if tip.exists { tip.tap(); shot("stops-tip") }
        app.segmentedControls["stopsRange"].firstMatch.buttons["All"].tap()
        wait("stopRow"); if el("stopsAll").exists { tap("stopsAll") }
        shot("stops-all")
        goBack(); goBack()

        tap("settingsButton")
        wait("askAfter"); wait("callBack")
        tap("askAfter"); tapButton(id: "Never", title: "Never")
        tap("callBack"); tapButton(id: "After 20m", title: "After 20m")
        shot("settings-stops")
        tap("reasonRemove-My brother"); waitGone("reasonRemove-My brother")
        tap("reasonNew"); wait("reasonName"); app.navigationBars.buttons["Cancel"].firstMatch.tap(); waitGone("reasonName")
    }
}
