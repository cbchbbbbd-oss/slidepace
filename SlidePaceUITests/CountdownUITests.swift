import XCTest

/// The countdown, starting without a subject, the daily challenges, and the card outside the app: every new button.
final class CountdownUITests: SlidePaceUITestCase {

    func testStartAtOnceAndReachTheBell() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-countdownSeconds", "20"])
        addSubject("Pathology")
        waitLabel("todayTotal", equals: "0m", timeout: 20)

        // choosing a length: usual ones, steps, the ruler
        waitLabel("lengthValue", equals: "1h")
        for (id, text) in [("25", "25m"), ("45", "45m"), ("90", "1h 30m"), ("120", "2h"), ("180", "3h"), ("60", "1h")] {
            tap("length-\(id)")
            waitLabel("lengthValue", equals: text)
        }
        tap("lengthPlus"); waitLabel("lengthValue", equals: "1h 5m")
        tap("lengthMinus"); tap("lengthMinus"); waitLabel("lengthValue", equals: "55m")
        let ruler = wait("lengthRuler")
        ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)).press(forDuration: 0.05, thenDragTo: ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)))
        sleep(1)
        XCTAssertNotEqual(label("lengthValue"), "55m", "pulling the ruler changes the length")
        tap("length-180")
        XCTAssertFalse(el("lengthPlus").isEnabled, "3 hours is the most")

        // one press, no subject
        tap("dayStart")
        wait("timerLabel", timeout: 10)
        waitLabel("sessionSubject", equals: "General study")
        wait("ringsAt")
        waitLabel("isComplete", equals: "yes", timeout: 40)
        waitLabel("lastSound", equals: "bell")
        waitLabel("playCount", equals: "1")
        waitLabel("dialStatus", contains: "complete")
        XCTAssertNotEqual(label("timerLabel"), "0:00", "what was reached, not a zero")
        wait("savedCard"); wait("goOnRow")
        shot("countdown-bell")

        // it can go on, and is saved to a subject chosen now
        tap("was-Pathology")
        wait("savedTitle"); wait("countdownDone")
        shot("countdown-save")
        tap("savedDone")
        // it stays for a few seconds only: looked for first, without searching the page for it
        XCTAssertTrue(el("achievementBanner").waitForExistence(timeout: 12), "an award is announced")
        wait("dayStart", timeout: 10)
        tap("statsButton")
        tap("statsRow-Pathology")
        let row = app.descendants(matching: .any).matching(identifier: "sessionRow-Pathology").firstMatch
        if row.waitForExistence(timeout: 4) { row.tap(); waitLabel("countdownResult", contains: "Reached"); goBack() }
        goBack(); goBack()
    }

    func testStoppingEarlyMistakesAndStopwatch() {
        launch(extra: ["-countdownSeconds", "600"])
        addSubject("Physiology", color: 5)
        tap("dayStart")
        wait("timerLabel", timeout: 10)
        // pause, longer
        tap("pauseButton"); waitLabel("dialStatus", contains: "paused")
        tap("timerButton"); waitLabel("dialStatus", contains: "remaining")
        waitLabel("slideNumber", contains: "10m")
        tap("addFive")
        waitLabel("slideNumber", contains: "15m")
        // started by mistake
        tap("endButton")
        wait("earlyWarning")
        tap("keepStudying")
        waitLabel("dialStatus", contains: "remaining")
        tap("endButton")
        tap("discardSession")
        wait("dayStart", timeout: 10)
        waitLabel("todayTotal", equals: "0m")

        // the stopwatch, with a subject and a method chosen here
        tap("dayMode-stopwatch")
        waitGone("lengthValue")
        tap("daySubject")
        tapButton(id: "daySubject-Physiology", title: "Physiology")
        tap("dayMethod")
        tapButton(id: "dayMethod-questions", title: "Questions")
        tapButton(id: "dayMethod-flashcards", title: "Flashcards")   // the menu stays open: several can be ticked
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
        waitLabel("dayMethod", contains: "Flashcards")
        tap("dayStart")
        wait("timerLabel", timeout: 10)
        waitLabel("sessionSubject", equals: "Physiology")
        wait("sessionMethod")
        waitLabel("dialStatus", contains: "studying")
        sleep(3)
        tap("endButton")
        XCTAssertFalse(el("earlyWarning").exists)
        tap("saveSession")
        wait("share-Physiology", timeout: 10)
        waitLabel("subject-Physiology", contains: "per slide")   // the subject keeps its own way
        tap("dayMode-countdown")
        wait("lengthValue")

        // a subject's own start sheet has the countdown too
        tap("subject-Physiology")
        app.segmentedControls.buttons["Countdown"].tap()
        wait("lengthValue")
        tap("method-flashcards")
        tap("startButton")
        wait("ringsAt", timeout: 10)
        tap("endButton")
        waitLabel("earlyWarning", contains: "no awards")
        tap("saveSession")
        wait("dayStart", timeout: 10)
        waitLabel("subject-Physiology", contains: "Countdown")
    }

    func testDailyChallenges() {
        launch(extra: ["-seedDemo", "-countdownSeconds", "6"])
        wait("dailyChallenge", timeout: 10)
        wait("quest-lessons"); wait("quest-hours"); wait("questWeek")
        // which others are asked changes from day to day; there are never fewer than three
        let count = label("questCount"), all = count.split(whereSeparator: { !$0.isNumber }).last.flatMap { Int($0) } ?? 0
        XCTAssertTrue((3...6).contains(all), count)
        // the lectures fold away and come back
        let check = "challengeCheck-Cell injury.pdf"
        wait(check)
        tap("questLessons"); waitGone(check)
        tap("questLessons"); wait(check)
        tap("hoursPlus"); tap("hoursMinus")
        shot("challenges")
        // a challenge starts itself
        tap(el("questStart-countdown").exists ? "questStart-countdown" : "dayStart")
        wait("ringsAt", timeout: 10)
        waitLabel("isComplete", equals: "yes", timeout: 20)
        tap("was-Pathology")
        wait("savedTitle"); wait("goOnRow")
        tap("more-30")
        waitLabel("isComplete", equals: "no")
        tap("endButton")
        wait("earlyWarning")
        tap("saveSession")
        wait("dayStart", timeout: 10)
        shot("home-after-bell")
    }

    /// The app is closed in the middle: the countdown is there again, and the bell still rings.
    func testCountdownSurvivesClosingTheApp() {
        launch(extra: ["-countdownSeconds", "100"])
        tap("dayStart")
        wait("timerLabel", timeout: 10)
        sleep(3)
        app.terminate()
        sleep(3)
        launch(reset: false, extra: ["-countdownSeconds", "100"])
        wait("timerLabel", timeout: 12)
        waitLabel("isComplete", equals: "no")
        waitLabel("isComplete", equals: "yes", timeout: 120)
        waitLabel("lastSound", equals: "bell")
        wait("savedCard"); tap("savedDone")
        wait("dayStart", timeout: 10)
        XCTAssertFalse(el("share-General study").exists && label("todayTotal") == "")
    }

    /// The minute changes while a sheet, a menu or a question lies over the home screen: it must go on answering, and tell the new time.
    func testTheMinuteChangesUnderSheetsAndMenus() {
        launch()
        addSubject("Pathology")
        for (i, what) in ["editor", "archive", "menu", "editor", "archive"].enumerated() {
            let before = label("homeRingsAt")
            switch what {
            case "editor":
                tap("subjectMenu-Pathology"); tapButton(id: "editSubject", title: "Edit")
                tap("secondsPlus")
                intoTheNextMinute(by: Double(i) * 0.4)
                tap("editorSave")
            case "menu":
                tap("daySubject")
                intoTheNextMinute(by: 0.2)
                tapButton(id: "daySubject-Pathology", title: "Pathology")
            default:
                tap("subjectMenu-Pathology")
                intoTheNextMinute(by: Double(i) * 0.3)
                tapButton(id: "archiveSubject", title: "Archive")
                leaveTheQuestion()
            }
            if !el("dayStart").waitForExistence(timeout: 25) { shot("frozen-after-\(what)"); XCTFail("frozen after \(what): \(app.debugDescription)") }
            XCTAssertNotEqual(label("homeRingsAt"), before, "the time stood still under \(what)")
        }
        tap("length-45"); waitLabel("lengthValue", contains: "45")
        // the question comes every time, and is gone every time
        for _ in 0..<8 {
            tap("subjectMenu-Pathology")
            tapButton(id: "archiveSubject", title: "Archive")
            leaveTheQuestion()
            wait("dayStart", timeout: 12)
        }
    }

    /// Before a subject is put away you are asked. Here nobody answers.
    private func leaveTheQuestion() {
        let q = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'leaves the home screen'")).firstMatch
        if !q.waitForExistence(timeout: 12) { shot("question-missing"); XCTFail("the question did not come: \(app.debugDescription)") }
        // touched while it is still coming up, it does not go: he would touch again
        for _ in 0..<4 { dismissDialog(cancelTitle: "Cancel"); if q.waitForNonExistence(timeout: 4) { break } }
        if !q.waitForNonExistence(timeout: 12) { shot("question-stays"); XCTFail("the question stays: \(app.debugDescription)") }
    }

    /// Sleeps until `s` seconds after the next full minute.
    private func intoTheNextMinute(by s: TimeInterval) {
        Thread.sleep(forTimeInterval: 60 - Date().timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60) + s)
    }

    /// Leaves the app, pulls Notification Center down and uses the card there.
    func testTheCardInNotificationCenter() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch()
        addSubject("Pathology", color: 2, preset: 60)
        tap("subject-Pathology")
        type(into: "startFileField", "Inflammation\n")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(3)
        let card = label("cardShown")
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("left-the-app")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001))
        let shown = springboard.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Next slide'")).firstMatch
        for _ in 0..<8 where !shown.exists {
            top.press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)))
            if shown.waitForExistence(timeout: 8) { break }
        }
        shot("card-slides")
        let tree = XCTAttachment(string: springboard.debugDescription); tree.name = "card-tree"; tree.lifetime = .keepAlways; add(tree)
        XCTAssertEqual(card, "yes")
        let next = springboard.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Next slide'")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 6), "the card has its button")
        // the first time, iPadOS asks under the card
        let allow = springboard.buttons.matching(NSPredicate(format: "label == 'Allow'")).firstMatch
        if allow.exists { allow.tap(); sleep(2) }
        next.tap()
        let second = springboard.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Slide 2'")).firstMatch
        let counted = second.waitForExistence(timeout: 25)
        shot("card-next-slide")
        let pause = springboard.buttons.matching(NSPredicate(format: "label ==[c] 'Pause'")).firstMatch
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        pause.tap()
        let still = springboard.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[c] 'Paused'")).firstMatch.waitForExistence(timeout: 25)
        shot("card-paused")
        let after = XCTAttachment(string: springboard.debugDescription); after.name = "card-tree-after"; after.lifetime = .keepAlways; add(after)
        app.activate()
        wait("timerLabel", timeout: 10)
        waitLabel("lapsCount", equals: "1")
        waitLabel("dialStatus", contains: "paused")
        XCTAssertTrue(counted, "the card itself moves on to slide 2")
        XCTAssertTrue(still, "the card says it is paused")
        tap("endButton"); tap("saveSession")
        wait("dayStart", timeout: 10)

        // a countdown, in Arabic
        app.terminate()
        launch(extra: ["-seedDemo"], language: "ar")
        tap("length-90")
        tap("dayStart")
        wait("ringsAt", timeout: 10)
        waitLabel("cardShown", equals: "yes", timeout: 8)
        sleep(2)
        XCUIDevice.shared.press(.home)
        sleep(2)
        top.press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)))
        sleep(3)
        shot("card-countdown-ar")
    }
}
