import XCTest

/// Several files in one session, ways of studying, study and rest by turns, and the clock that knows your pace: every button.
final class RoundsUITests: SlidePaceUITestCase {

    override func setUp() {
        super.setUp()
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    private func mode(_ name: String) { app.segmentedControls["modePicker"].firstMatch.buttons[name].tap() }

    /// Chooses files, says how many slides each has, how it is studied, and at the end how far each one got.
    func testSeveralFilesAndSeveralWays() {
        launch(extra: ["-seedDemo", "-countdownSeconds", "600"])
        tap("subject-Pathology")
        wait("startButton")
        mode("Countdown")
        // two from the plan, one written by hand
        tap("plannedFile-Cell injury.pdf")
        waitLabel("part-0-name", equals: "Cell injury.pdf")
        tap("plannedFile-Neoplasia I.pdf")
        waitLabel("part-1-name", equals: "Neoplasia I.pdf")
        type(into: "startFileField", "Extra slides")
        tap("partAdd")
        waitLabel("part-2-name", equals: "Extra slides")
        type(into: "part-0-pages", "40", clear: true)
        type(into: "part-1-pages", "25", clear: true)
        wait("estimateLabel")
        shot("several-files")
        // off again, by its cross and by its chip
        press("part-2-remove", removes: "part-2-name")
        tap("plannedFile-Neoplasia I.pdf"); waitGone("part-1-name")
        tap("plannedFile-Neoplasia I.pdf"); waitLabel("part-1-name", equals: "Neoplasia I.pdf")
        // two ways at once, and one of your own
        tap("method-reading"); tap("method-questions")
        XCTAssertTrue(el("method-reading").isSelected); XCTAssertTrue(el("method-questions").isSelected)
        tap("methodAdd")
        type(into: "methodName", "Group work")
        tap("methodSymbol-person.2")
        shot("own-way")
        tap("methodSave")
        waitGone("methodName")
        XCTAssertTrue(wait("method-Group work").isSelected)
        tap("method-reading")
        XCTAssertFalse(el("method-reading").isSelected)
        tap("startButton")

        wait("timerLabel", timeout: 10)
        waitLabel("sessionMethod", contains: "Group work"); waitLabel("sessionMethod", contains: "Questions")
        wait("liveFile-0"); wait("liveFile-1")
        waitLabel("nowFile", equals: "Cell injury.pdf")
        XCTAssertTrue(el("liveFile-0").isSelected)
        sleep(3)
        // done with the first: the second begins, and the clock never stops
        tap("nowFinished")
        waitLabel("nowFile", equals: "Neoplasia I.pdf"); waitLabel("finishLine", contains: "Cell injury.pdf")
        XCTAssertTrue(el("liveFile-1").isSelected)
        shot("studying-two-files")
        sleep(3)

        tap("endButton")
        wait("part-0-finished")
        XCTAssertTrue(el("part-0-finished").isSelected, "what was ticked off while studying is remembered")
        XCTAssertTrue(el("part-1-skip").isSelected, "nothing said is a choice too")
        tap("part-1-some")
        type(into: "part-1-field", "10")
        tap("part-1-plus"); tap("part-1-plus"); tap("part-1-minus")
        XCTAssertTrue(el("part-1-some").isSelected)
        shot("end-two-files")
        tap("part-0-skip"); XCTAssertTrue(el("part-0-skip").isSelected)
        tap("part-0-finished")
        tap("endMethod-questions")
        tap("saveSession")
        wait("dayStart", timeout: 12)

        // each file has its own line
        tap("statsButton")
        tap("statsRow-Pathology")
        wait("paceChart")
        wait("fileRow-Cell injury.pdf")
        shot("subject-page")
        let row = app.descendants(matching: .any).matching(identifier: "sessionRow-Pathology").firstMatch
        reveal(row); row.tap()
        waitText("Neoplasia I.pdf")
        shot("session-two-files")
        goBack(); goBack(); goBack()
        // your own way is still there, and can go
        tap("subject-Pathology")
        wait("method-Group work")
        tap("methodAdd")
        tap("methodRemove-Group work")
        waitGone("method-Group work")
        tap("startCancel")
    }

    /// The whole Pomodoro from the home screen: bell, break, bell, the next round, the end.
    func testPomodoroFromTheHomeScreen() {
        launch(extra: ["-seedDemo", "-countdownSeconds", "45", "-restSeconds", "60"])
        let before = label("todayTotal")
        tap("dayMode-pomodoro")
        waitLabel("restValue", equals: "20m"); waitLabel("roundsValue", equals: "4")
        tap("restPlus"); waitLabel("restValue", equals: "25m"); tap("restMinus"); tap("restMinus"); waitLabel("restValue", equals: "15m")
        tap("roundsMinus"); tap("roundsMinus"); waitLabel("roundsValue", equals: "2")
        shot("home-pomodoro")
        tap("dayStart")
        wait("roundLabel", timeout: 10)
        waitLabel("roundLabel", equals: "Round 1 of 2")
        shot("round-1")
        waitLabel("resting", equals: "yes", timeout: 70)
        waitLabel("lastSound", equals: "bell"); waitLabel("playCount", equals: "1")
        wait("restLabel"); wait("restBackAt"); wait("restCard")
        shot("break")
        waitLabel("roundNow", equals: "2", timeout: 90)
        waitLabel("playCount", equals: "2"); waitLabel("roundsSaved", equals: "1"); waitLabel("resting", equals: "no")
        waitLabel("isComplete", equals: "yes", timeout: 80)
        waitLabel("resting", equals: "no")
        wait("savedCard"); wait("goOnRow")
        shot("rounds-done")
        tap("was-Pathology")
        wait("savedTitle"); wait("countdownDone")
        waitLabel("roundsSaved", equals: "2")
        tap("savedDone")
        wait("dayStart", timeout: 12)
        XCTAssertFalse(before.isEmpty)
        // and off again
        tap("dayMode-countdown")
        waitGone("restValue")
    }

    /// From a subject: the break waits, can be longer or skipped, files can be chosen in it, and every switch works.
    func testABreakThatWaits() {
        launch(extra: ["-seedDemo", "-countdownSeconds", "16", "-restSeconds", "60"])
        tap("subject-Pathology")
        wait("startButton")
        mode("Pomodoro")
        wait("wholePlan")
        tap("roundsPlus"); waitLabel("roundsValue", equals: "5")
        for _ in 0..<8 { tap("roundsPlus") }
        waitLabel("roundsValue", equals: "No end")
        waitLabel("wholePlan", contains: "until you stop")
        tap("roundsMinus"); waitLabel("roundsValue", equals: "12")
        XCTAssertEqual(toggleSwitch("roundsGoOn"), "0")
        shot("sheet-pomodoro")
        tap("plannedFile-Cell injury.pdf")
        type(into: "pagesField", "30", clear: true)
        tap("startButton")
        waitLabel("resting", equals: "yes", timeout: 40)
        tap("part-0-some")
        type(into: "part-0-field", "7")
        shot("break-writing")
        app.typeText("\n")   // the keyboard goes, the buttons come back
        tap("restLonger")
        waitLabel("resting", equals: "yes")
        shot("break-with-file")
        tap("restSkip")
        waitLabel("roundNow", equals: "2"); waitLabel("resting", equals: "no"); waitLabel("roundsSaved", equals: "1")
        // a break of a minute: with eight seconds a slow machine looked when it was over already
        waitLabel("resting", equals: "over", timeout: 130)
        waitLabel("restStatus", contains: "over")
        shot("break-over")
        sleep(3)
        waitLabel("roundNow", equals: "2")
        tap("restSkip")
        waitLabel("roundNow", equals: "3")
        tap("endButton")
        wait("endRounds")
        tap("keepStudying")
        waitLabel("dialStatus", contains: "remaining", timeout: 4)
        tap("endButton")
        tap("discardSession")
        wait("dayStart", timeout: 12)
        // the slides said in the break are in the record
        tap("statsButton")
        let row = app.descendants(matching: .any).matching(identifier: "sessionRow-Pathology").element(boundBy: 1)
        reveal(row); row.tap()
        waitText("7")
        shot("session-from-a-round")
        goBack(); goBack()
    }

    /// The time comes from the slides; it goes on after the bell, moves with the slides counted, and ends with the last one.
    func testMyPace() {
        launch(extra: ["-seedDemo"])
        tap("subject-Pathology")
        wait("startButton")
        mode("My pace")
        wait("paceAsks"); wait("paceChart")
        XCTAssertFalse(el("paceLearning").exists, "with a year of slides it knows you")
        XCTAssertFalse(el("startButton").isEnabled, "without a number of slides there is no time")
        type(into: "startFileField", "Hemodynamics\n")
        waitLabel("part-0-name", equals: "Hemodynamics")
        type(into: "pagesField", "4", clear: true)
        app.typeText("\n")   // the keyboard goes, what lies under it comes back
        wait("paceTime"); wait("paceRange"); wait("paceSource")
        XCTAssertTrue(el("startButton").isEnabled)
        let first = label("paceTime")
        tap("pacePlus")
        if label("paceTime") == first { sleep(2) }
        if label("paceTime") == first { shot("pace-stays"); tap("pacePlus"); sleep(1) }
        XCTAssertNotEqual(label("paceTime"), first)
        tap("paceMinus"); waitLabel("paceTime", equals: first)
        shot("my-pace")
        tap("startButton")
        wait("countLabel", timeout: 10)
        waitLabel("paceLine", contains: "Done around")
        tap("countPlus"); waitLabel("countLabel", contains: "1 / 4"); waitLabel("paceLine", contains: "today's pace")
        tap("countPlus"); tap("countMinus"); waitLabel("countLabel", contains: "1 / 4")
        shot("counting-slides")
        for _ in 0..<3 { tap("countPlus") }
        waitLabel("isComplete", equals: "yes"); waitLabel("lastSound", equals: "bell")
        wait("savedTitle")
        waitLabel("countdownDone", contains: "faster")
        XCTAssertTrue(wait("part-0-finished").isSelected)
        shot("done-early")
        tap("savedDone")
        wait("dayStart", timeout: 12)

        // the bell comes first: the clock goes on
        app.terminate()
        launch(reset: false, extra: ["-countdownSeconds", "5"])
        tap("subject-Pathology")
        wait("paceTime", timeout: 3 + 8, orAfter: { self.type(into: "startFileField", "Shock\n"); self.type(into: "pagesField", "30", clear: true); self.app.typeText("\n") })
        XCTAssertEqual(toggleSwitch("paceGoesPast"), "1")
        tap("startButton")
        waitLabel("dialStatus", contains: "extra", timeout: 25)
        waitLabel("playCount", equals: "1"); waitLabel("isComplete", equals: "no")
        sleep(3)
        XCTAssertTrue(label("timerLabel").hasPrefix("+"), label("timerLabel"))
        waitLabel("paceLine", contains: "expected")
        shot("extra-time")
        tap("endButton")
        wait("endExpected")
        XCTAssertEqual(toggleSwitch("countPast"), "0"); XCTAssertEqual(toggleSwitch("countPast"), "1")
        shot("end-extra-time")
        tap("saveSession")
        wait("dayStart", timeout: 12)

        // a subject it has never seen: it says that it is still learning
        addSubject("Genetics", color: 3)
        tap("subject-Genetics")
        wait("startButton")
        mode("My pace")
        type(into: "startFileField", "Mendel\n"); type(into: "pagesField", "10", clear: true)
        wait("paceTime"); wait("paceLearning")
        shot("pace-of-a-new-subject")
        tap("startCancel")
    }

    /// The picture of a subject can be chosen, and goes back to the automatic one.
    func testThePictureOfASubject() {
        launch(extra: ["-seedDemo"])
        shot("home-subject-pictures")
        tap("subjectMenu-Pathology"); tapButton(id: "editSubject", title: "Edit")
        tap("subjectPicture-heart")
        XCTAssertTrue(el("subjectPicture-heart").isSelected)
        shot("subject-pictures")
        tap("editorSave")
        wait("subject-Pathology")
        tap("subjectMenu-Pathology"); tapButton(id: "editSubject", title: "Edit")
        XCTAssertTrue(wait("subjectPicture-heart").isSelected, "it is remembered")
        tap("subjectPicture-auto")
        XCTAssertTrue(el("subjectPicture-auto").isSelected)
        tap("editorSave")
        wait("subject-Pathology")
    }

    /// Waits for something; if it is not there, does what brings it.
    private func wait(_ id: String, timeout: TimeInterval, orAfter bring: () -> Void) {
        wait("startButton")
        if !el(id).waitForExistence(timeout: 2) { bring() }
        wait(id, timeout: timeout)
    }

    /// Taps something that takes a row away, and says what is on the screen if the row stays.
    /// The iPad's number pad takes the first touch beside it for itself, to go away. So the cross may need a second one, there as in every app.
    private func press(_ id: String, removes row: String, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<3 where el(row).exists {
            tap(id)
            if el(row).waitForNonExistence(timeout: 4) { return }
        }
        shot("still-there-\(row)")
        XCTAssertFalse(el(row).exists, "\(row) should be gone", file: file, line: line)
    }
}
