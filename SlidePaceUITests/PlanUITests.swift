import XCTest

/// Committees, the plan, challenges, coffee, achievements and the forecast — every new button.
final class PlanUITests: SlidePaceUITestCase {

    func testCommitteePlanChallengeAndFinishingALesson() {
        launch()
        addSubject("Physiology", color: 5)
        wait("committeeBar")
        tap("committeeBar")
        tap("newCommittee")
        type(into: "committeeName", "Committee 304\n")
        sleep(1)
        let exam = app.switches["committeeHasExam"].firstMatch
        XCTAssertTrue(exam.waitForExistence(timeout: 5))
        exam.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        if (exam.value as? String) != "1" { exam.switches.firstMatch.tap() }
        waitValue("committeeHasExam", "1")
        tap("committeeSave")
        wait("selectCommittee-Committee 304")

        tap("addLesson-Physiology")
        type(into: "lessonName", "Renal.pdf")
        type(into: "lessonPages", "20")
        tap("lessonSave")
        wait("lessonCheck-Renal.pdf")
        tap("addLesson-Physiology")
        type(into: "lessonName", "Cardio.pdf")
        tap("lessonSave")
        wait("lessonCheck-Cardio.pdf")

        // a second committee, then switch back
        tap("newCommittee")
        type(into: "committeeName", "Committee 305")
        tap("committeeSave")
        tap("selectCommittee-Committee 304")
        tap("editCommittee-Committee 304")
        wait("committeeName")
        tap("committeeCancel")
        goBack()

        waitLabel("currentCommittee", equals: "Committee 304")
        wait("examCountdown")
        wait("dailyChallenge")
        let before = label("hoursToday")
        tap("hoursPlus")
        XCTAssertNotEqual(label("hoursToday"), before)
        tap("hoursMinus")
        waitLabel("hoursToday", equals: before)

        // start the planned PDF straight from the challenge
        tap("challengeStart-Renal.pdf")
        waitLabel("part-0-name", equals: "Renal.pdf")
        XCTAssertEqual(wait("pagesField").value as? String, "20")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(2)
        tap("endButton")
        _ = toggleSwitch("finishedLessonToggle")
        tap("saveSession")
        XCTAssertTrue(el("achievementBanner").waitForExistence(timeout: 8), "an achievement banner shows")
        wait("subject-Physiology")

        tap("committeeBar")
        wait("lessonCheck-Renal.pdf")
        tap("lessonCheck-Cardio.pdf")   // mark done by hand
        goBack()
        wait("challengeDone", timeout: 8)
    }

    func testCoffeeCounterAndCoffeeHeatmap() {
        launch()
        tap("coffeePlus")
        waitLabel("coffeeToday", equals: "1")
        XCTAssertTrue(el("achievementBanner").waitForExistence(timeout: 6), "first coffee is celebrated")
        tap("coffeePlus")
        tap("coffeePlus")
        waitLabel("coffeeToday", equals: "3")
        tap("coffeeMinus")
        waitLabel("coffeeToday", equals: "2")

        tap("heatmapButton")
        wait("heatMonthGrid")
        let coffee = app.segmentedControls.buttons.matching(NSPredicate(format: "label IN %@", ["Coffee", "القهوة"])).firstMatch
        XCTAssertTrue(coffee.waitForExistence(timeout: 4))
        coffee.tap()
        waitLabel("coffeeTotal", contains: "2")
        let day = Calendar(identifier: .gregorian).component(.day, from: Date())
        tap("heatDay-\(day)")
        waitLabel("heatSelection", contains: "2")
        shot("coffee-heatmap")
    }

    func testWeeklyChallengeAndAchievementsScreen() {
        launch(extra: ["-seedDemo"])
        wait("weeklyChallenge", timeout: 10)
        let before = label("weekProgress")
        let stepper = wait("weeklyGoal")
        stepper.buttons.element(boundBy: 1).tap()
        XCTAssertNotEqual(label("weekProgress"), before)

        tap("achievementsButton")
        waitLabel("achievementCount", contains: "unlocked")
        wait("kingdom")
        wait("achievement-home-25")
        shot("achievements")
        // one of them, large
        tap("achievement-day-8")
        wait("achievementClose")
        sleep(1)
        shot("achievement-large")
        tap("achievementClose")
        waitGone("achievementClose")
        wait("achievement-first-session")
        sleep(1)
        shot("achievements-season-one")
        goBack()
        tap("homeAchievements")
        wait("achievementCount")
        goBack()
    }

    /// The ruler of the length lies in the middle of the screen: a finger that goes up on it pulls the page and leaves the length alone.
    func testThePageScrollsUnderTheRuler() {
        launch(extra: ["-seedDemo"])
        let ruler = wait("lengthRuler"), was = label("lengthValue"), y = ruler.frame.midY
        ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: -6)))
        sleep(2)
        shot("ruler-scrolled")
        XCTAssertLessThan(ruler.frame.midY, y - 150, "the page has moved")
        XCTAssertEqual(label("lengthValue"), was, "and the length has not")
    }

    func testForecastCopyAndCalendar() {
        launch(extra: ["-seedDemo"])
        tap("homeInsights")
        wait("forecast-Pathology", timeout: 10)
        wait("avgDaily")
        tap("copyPrompt")
        waitLabel("insightStatus", contains: "ChatGPT")
        tap("addToCalendar")
        waitLabel("insightStatus", contains: "calendar")
        shot("forecast")
        goBack()
        tap("planButton")
        wait("lessonCheck-Inflammation – Lecture 3.pdf")
        tap("openInsights")
        wait("forecast-Physiology")
    }

    func testHeatmapCommitteeFilterAndDayDetail() {
        launch(extra: ["-seedDemo"])
        tap("heatmapButton")
        wait("heatMonthGrid")
        let day = Calendar(identifier: .gregorian).component(.day, from: Date())
        tap("heatDay-\(day)")
        wait("dayDetail")
        tap("heatCommittee")
        sleep(1)
        tapButton(id: "noSuchButton", title: "Committee 303")
        selectSegment(showing: "heatYearGrid")
        XCTAssertNotEqual(label("heatFilled"), "0")
        tap("heatCommittee")
        sleep(1)
        tapButton(id: "noSuchButton", title: "All committees")
    }

    func testThemesChangeTheWholeApp() {
        launch(extra: ["-seedDemo"])
        tap("settingsButton")
        for id in ["midnight-blue", "dracula", "pixel", "solarized", "system"] {
            tap("theme-\(id)")
            waitLabel("themeValue", equals: id)
        }
        tap("theme-pixel")
        goBack()
        wait("motivationCard")
        let line = label("motivationText")
        tap("motivationNext")
        sleep(1)
        XCTAssertNotEqual(label("motivationText"), line)
        shot("home-pixel")
    }

    func testNewAchievementsArriveWithoutANewApp() {
        launch(extra: ["-seedDemo"])
        tap("settingsButton")
        type(into: "contentURLField", "http://127.0.0.1:8765/content/content.json")
        tap("checkContent")
        waitLabel("contentStatus", contains: "Content up to date", timeout: 15)
        wait("contentCount")
        waitLabel("contentCount", contains: "3")
        goBack()
        wait("special-ci-week", timeout: 10)
        shot("special-challenges")
        tap("achievementsButton")
        wait("achievement-pack:ci-first-hour")
        shot("achievements-with-pack")
    }

    func testGoogleDriveRelayBackupAndRestore() {
        launch(extra: ["-seedDemo"])
        wait("backupWarning")
        tap("settingsButton")
        wait("relayURLField")
        wait("relaySendNow")          // further down
        XCTAssertFalse(el("relaySendNow").isEnabled, "nothing to send to before the link is set")
        // a wrong token is refused by the relay
        type(into: "relayURLField", "http://127.0.0.1:8765/relay")
        type(into: "relayTokenField", "wrong")
        tap("relaySaveTest")
        waitLabel("relayError", contains: "unauthorized", timeout: 15)
        type(into: "relayTokenField", "relay-test-token")
        tap("relaySaveTest")
        waitLabel("relayStatus", contains: "Google Drive", timeout: 15)
        wait("relayLastSaved")          // "Never", or already the first save it makes by itself
        tap("relaySendNow")
        let saved = NSPredicate(format: "NOT (label CONTAINS[c] 'Never')")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: saved, object: el("relayLastSaved"))], timeout: 20), .completed)
        shot("relay-saved")

        // the laptop: a square for its camera, and away again
        tap("relayLaptop")
        wait("laptopSquare")
        XCTAssertTrue(app.images["The square for your laptop"].firstMatch.waitForExistence(timeout: 10))
        shot("relay-laptop")
        tap("laptopDone")
        waitGone("laptopSquare")

        // delete the app's data: a fresh start with the same link brings everything back
        launch(extra: [])
        tap("settingsButton")
        type(into: "relayURLField", "http://127.0.0.1:8765/relay", clear: true)
        type(into: "relayTokenField", "relay-test-token")
        tap("relaySaveTest")
        // on a slow machine everything is back by itself before anybody has pressed "Restore"
        let there = NSPredicate(format: "label CONTAINS 'Google Drive' OR label CONTAINS 'sessions'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: there, object: el("relayStatus"))], timeout: 30), .completed)
        tap("relayRestore")
        waitLabel("relayStatus", contains: "sessions", timeout: 30)
        XCTAssertFalse(label("relayStatus").contains(": 0 sessions"), "sessions came back: \(label("relayStatus"))")
        shot("relay-restored")
        goBack()
        wait("subject-Pathology", timeout: 10)
        XCTAssertFalse(el("backupWarning").exists, "with the relay set there is no warning")
    }
}
