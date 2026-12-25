import XCTest

/// The timetable and the worlds, button by button.
final class ScheduleUITests: SlidePaceUITestCase {
    private let server = "http://127.0.0.1:8765"

    func testInsertingTheWordFile() {
        launch(extra: ["-scheduleFile", "\(server)/fixtures/MED-304-Gastrointestinal_System_Diseases_Programme.docx"])
        tap("importSchedule")
        waitLabel("importCount", contains: "49", timeout: 30)
        XCTAssertEqual(el("importName").value as? String, "MED 304")
        wait("importExam")
        shot("import-preview")
        tap("importConfirm")
        waitLabel("importResult", contains: "49", timeout: 10)
        shot("import-done")
        tap("importDone")
        waitLabel("currentCommittee", equals: "MED 304")
        wait("subject-Pathology")
        wait("examCountdown")
    }

    func testDaysLecturesMessagesAndRevision() {
        launch(extra: ["-scheduleFile", "\(server)/schedule/today.json"])
        tap("importSchedule")
        waitLabel("importCount", contains: "6", timeout: 20)
        tap("importConfirm")
        wait("importResult")
        tap("importDone")

        // three today, two piled up from yesterday, and nothing of tomorrow
        waitLabel("dayLecturesCount", contains: "3 of 3", timeout: 10)
        waitLabel("piledUp", contains: "2")
        let days = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'lectureDay-'"))
        XCTAssertEqual(days.count, 2, "yesterday and today; tomorrow comes tomorrow")
        wait("lectureCheck-Hepatitis")
        XCTAssertFalse(el("lectureCheck-Cirrhosis").exists)
        XCTAssertFalse(el("lectureCheck-Cell Injury").exists, "yesterday is folded")
        shot("day-lectures")

        // today folds and unfolds; so does yesterday
        XCTAssertEqual(days.element(boundBy: 0).value as? String, "Open")
        days.element(boundBy: 0).tap()
        waitGone("lectureCheck-Hepatitis")
        days.element(boundBy: 0).tap()
        wait("lectureCheck-Hepatitis")
        days.element(boundBy: 1).tap()
        wait("lectureCheck-Cell Injury")
        shot("day-lectures-two-open")
        days.element(boundBy: 1).tap()
        waitGone("lectureCheck-Cell Injury")
        // oldest first puts yesterday on top
        let newest = days.element(boundBy: 0).identifier
        tap("lectureOrder")
        sleep(1)
        XCTAssertEqual(days.element(boundBy: 1).identifier, newest)
        tap("lectureOrder")

        // the pile: subjects first, one open at a time, its lectures numbered
        tap("piledUp")
        wait("pile-Pathology"); wait("pile-Pharmacology")
        shot("pile-subjects")
        tap("pile-Pathology")
        wait("lectureCheck-Cell Injury")
        XCTAssertTrue(app.staticTexts["1. Cell Injury"].exists)
        shot("pile-open")
        tap("pile-Pharmacology")
        wait("lectureCheck-Autonomic Drugs")
        waitGone("lectureCheck-Cell Injury")
        tap("pile-Pharmacology")
        waitGone("lectureCheck-Autonomic Drugs")

        // studied without the timer: 20 pages in 30 minutes
        tap("lectureCheck-Hepatitis")
        type(into: "finishPages", "20")
        let minutes = wait("finishMinutes")
        for _ in 0..<12 where !label("finishTotal").contains("30") { minutes.buttons.element(boundBy: 1).tap() }
        waitLabel("finishTotal", contains: "30")
        shot("finish-lesson")
        tap("finishSave")
        waitLabel("lectureCost-Hepatitis", contains: "30", timeout: 8)
        waitLabel("lectureCost-Hepatitis", contains: "20 pages")
        waitLabel("dayLecturesCount", contains: "2 of 3")

        // start one from the list
        tap("lectureStart-Laxatives")
        waitLabel("part-0-name", equals: "Laxatives")
        tap("startCancel")

        // the group says something changed
        tap("scheduleMessage")
        type(into: "messageText", "Radiology today is cancelled")
        tap("messageRead")
        wait("messageItem-Liver Imaging")
        shot("message-understood")
        tap("messageApply")
        wait("messageApplied")
        tap("messageUndo")
        waitGone("messageApplied")
        tap("messageRead")
        tap("messageApply")
        wait("messageApplied")
        tap("messageClose")
        waitLabel("dayLecturesCount", contains: "1 of 2", timeout: 8)

        // cross off one of the pile
        tap("pile-Pathology")
        tap("lectureMenu-Cell Injury")
        tapButton(id: "noSuchButton", title: "Cross it off")
        waitLabel("piledUp", contains: ": 1")
        waitGone("pile-Pathology")
        tap("piledUp")
        waitGone("pile-Pharmacology")
        // what it would cost to do it all again
        tap("homeRevision")
        wait("revisionFirst")
        wait("revisionRow-Pathology")
        let again = label("revisionAgain")
        app.segmentedControls["revisionSpeed"].firstMatch.buttons.element(boundBy: 3).tap()
        sleep(1)
        XCTAssertNotEqual(label("revisionAgain"), again)
        tap("revisionStart")
        waitLabel("revisionProgress", contains: "0/")
        tap("reviseCheck-Hepatitis")
        waitLabel("revisionProgress", contains: "1/")
        shot("revision")
        tap("revisionStop")
        wait("revisionStart")
        goBack()

        // the whole feature can be turned off
        tap("settingsButton")
        _ = toggleSwitch("settingsSchedule")
        goBack()
        wait("dailyChallenge")
        XCTAssertFalse(el("dayLectures").exists)
    }

    func testPastedTextAndEditingALecture() {
        launch()
        tap("importSchedule")
        wait("importPickFile"); wait("importPickPhoto")
        tap("importPaste")
        tap("importCopyPrompt")
        type(into: "importText", "nothing useful here")
        tap("importReadText")
        wait("importError", timeout: 10)
        tap("importCancel")
        tap("planButton")
        tap("planImport")
        wait("importPickFile")
        tap("importCancel")
        goBack()
        wait("dayLectures")
    }

    /// Every world draws, and really moves.
    func testWorldsAreAllAlive() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launchWithAWorld([]) { tap("worldsButton") }
        wait("worldToggle")
        let cinema = ["edge", "orbit", "earthrise", "saturn", "voyage", "falls", "gate", "arena", "dune", "expedition", "valley", "fisher", "rays", "harbour"]
        for id in cinema + ["light", "dark", "sakura", "pixel", "midnight-blue", "midnight-green", "midnight-violet", "ember", "gold", "tokyo-night", "dracula", "nord", "rose-pine", "catppuccin", "gruvbox", "solarized", "paper"] {
            if id == "edge" { app.segmentedControls.buttons["Cinema"].tap() }
            if id == "light" { app.segmentedControls.buttons["Moods"].tap() }
            let card = app.buttons["world-\(id)"].firstMatch
            // it is asked where it stands, not whether it can be touched: a card half off the screen has no answer to that
            let screen = app.windows.firstMatch.frame
            for _ in 0..<12 where !(card.exists && card.frame.minX > screen.minX + 8 && card.frame.maxX < screen.maxX - 8) { app.scrollViews.firstMatch.swipeLeft() }
            card.tap()
            waitLabel("worldState", equals: "\(id) moving", timeout: 25)
            let a = Double(label("worldClock")) ?? 0
            sleep(2)
            XCTAssertNotEqual(Double(label("worldClock")) ?? 0, a, "\(id) stands still")
            shot("world-\(id)")
        }
        // off and on again
        _ = toggleSwitch("worldToggle")
        waitLabel("worldState", contains: "still", timeout: 10)
        _ = toggleSwitch("worldToggle")
        waitLabel("worldState", contains: "moving", timeout: 10)
        XCUIDevice.shared.orientation = .portrait
    }

    /// Starts the app until the picture is drawn. The simulator's shader compiler is a process of its own, and on the test machines it sometimes
    /// does not answer an app that has just started; the next start then finds it awake.
    private func launchWithAWorld(_ extra: [String], then go: () -> Void) {
        for round in 1...5 {
            launch(extra: ["-seedDemo", "-liveWorld"] + extra)
            go()
            let moving = NSPredicate(format: "label CONTAINS 'moving' OR label CONTAINS 'resting'")
            if XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: moving, object: el("worldState"))], timeout: 40) == .completed { return }
            print("the shader compiler did not answer, start \(round)")
            app.terminate()
        }
        XCTFail("no world came to life in five starts")
    }

    /// Without a touch the movement glides to a halt (and costs nothing); a finger wakes it.
    func testTheWorldRestsAndWakes() {
        launchWithAWorld(["-worldRest", "12"]) { tap("worldsButton") }
        waitLabel("worldState", contains: "resting", timeout: 25)
        sleep(8)
        let a = Double(label("worldClock")) ?? 0
        sleep(3)
        XCTAssertEqual(Double(label("worldClock")) ?? 0, a, accuracy: 0.001, "it stands still while it rests")
        app.staticTexts["worldName"].tap()
        waitLabel("worldState", contains: "moving", timeout: 5)
        sleep(2)
        XCTAssertGreaterThan(Double(label("worldClock")) ?? 0, a)
    }

    /// While you study the iPad sleeps between seconds: one short wake-up each, a darker background after a while, and nothing at all in a pause.
    func testStudyingIsLightOnTheBattery() {
        launchWithAWorld(["-worldRest", "12", "-countdownSeconds", "900"]) { tap("dayStart"); wait("timerLabel", timeout: 15) }
        waitLabel("worldDim", equals: "yes", timeout: 60)
        shot("session-resting")
        func measure(_ seconds: UInt32) -> (ticks: Int, cpu: Double) {
            let t = Int(label("ticks")) ?? 0, c = Double(label("cpuTime")) ?? 0
            sleep(seconds)
            return ((Int(label("ticks")) ?? 0) - t, (Double(label("cpuTime")) ?? 0) - c)
        }
        let study = measure(30)
        XCTAssertGreaterThanOrEqual(study.ticks, 25)
        XCTAssertLessThanOrEqual(study.ticks, 60, "it wakes up once a second")
        let note = XCTAttachment(string: "30 s of study at rest: \(study.ticks) wake-ups, \(String(format: "%.2f", study.cpu)) s of processor time (\(Int(study.cpu / 30 * 100))%)")
        note.name = "battery"; note.lifetime = .keepAlways; add(note)
        // a finger brings the light back
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.6)).tap()
        waitLabel("worldDim", equals: "no", timeout: 5)
        shot("session-awake")
        tap("pauseButton")
        waitLabel("dialStatus", contains: "paused")
        XCTAssertEqual(measure(6).ticks, 0, "a pause is really a pause")
        tap("pauseButton")
        waitLabel("dialStatus", contains: "remaining")
        XCTAssertGreaterThan(measure(4).ticks, 2)
    }

    /// A picture from the photo library becomes the background, is adjusted, survives a restart and can be deleted.
    func testMyOwnBackground() {
        launch(extra: ["-seedDemo"])
        tap("worldsButton")
        app.segmentedControls.buttons["My backgrounds"].tap()
        tap("addWorld")
        app.buttons["addFromPhotos"].firstMatch.tap()
        let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 30), "the photo library opens")
        shot("my-world-picker")
        photo.tap()
        XCTAssertTrue(app.textFields["myWorldName"].waitForExistence(timeout: 60), "the background is there, ready to adjust")
        XCTAssertEqual(label("worldName"), "Background 1")
        tap("myWorldAir")
        app.buttons["Snow"].firstMatch.tap()
        app.segmentedControls.buttons["Deep"].tap()
        tap("myWorldLight")
        app.buttons["Mist"].firstMatch.tap()
        app.segmentedControls.buttons["Dark words"].tap()
        shot("my-world-editor")
        tap("worldEdit")
        shot("my-world")
        goBack()
        shot("my-world-home")
        app.terminate()
        launch(reset: false, extra: [])
        tap("worldsButton")
        XCTAssertEqual(label("worldName"), "Background 1", "still there after a restart")
        tap("worldEdit")
        tap("myWorldDelete")
        app.buttons["myWorldDeleteConfirm"].firstMatch.tap()
        app.segmentedControls.buttons["My backgrounds"].tap()
        wait("addWorld")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'world-my-'")).firstMatch.exists)
    }
}
