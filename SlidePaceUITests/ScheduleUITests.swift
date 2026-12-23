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
        XCTAssertEqual(wait("startFileField").value as? String, "Laxatives")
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
    func testEveryWorldIsAlive() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-seedDemo", "-liveWorld"])
        tap("worldsButton")
        wait("worldToggle")
        for id in ["light", "dark", "sakura", "pixel", "midnight-blue", "midnight-green", "midnight-violet", "ember", "gold", "tokyo-night", "dracula", "nord", "rose-pine", "catppuccin", "gruvbox", "solarized", "paper"] {
            let card = app.buttons["world-\(id)"].firstMatch
            for _ in 0..<10 where !card.isHittable { app.scrollViews.firstMatch.swipeLeft() }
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
}
