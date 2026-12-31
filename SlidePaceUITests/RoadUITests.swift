import XCTest

/// The study page as a road and as a sky, the sheet "Where to?", and a long journey with its camp. The laptop has the same tests (windows/test/all.mjs).
final class RoadUITests: SlidePaceUITestCase {
    private func gone(_ id: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == NO OR hittable == NO"), object: el(id))], timeout: timeout)
        XCTAssertEqual(r, .completed, "\(id) is still there", file: file, line: line)
    }
    private func back(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == YES AND hittable == YES"), object: el(id))], timeout: 6)
        XCTAssertEqual(r, .completed, "\(id) has not come back", file: file, line: line)
    }
    private func wake() { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap() }

    /// Only the picture and the time; a touch brings the rest back and counts no slide.
    func testOnlyThePictureAndTheTime() {
        launch(extra: ["-seedDemo", "-studyLook", "road", "-roadPick", "fjord"])
        tap("subject-Pathology")
        wait("startButton")
        app.segmentedControls["modePicker"].firstMatch.buttons.element(boundBy: 0).tap()
        tap("startButton")
        wait("hudTime", timeout: 10)
        XCTAssertFalse(el("timerLabel").exists, "the round clock is not there")
        XCTAssertEqual(label("scene"), "Up from the fjord")
        gone("nextButton")
        shot("road-calm")
        wake()
        back("nextButton")
        waitLabel("lapsCount", equals: "0")
        shot("road-awake")
        tap("nextButton")
        waitLabel("lapsCount", equals: "1")
        tap("pauseButton")
        sleep(4)
        back("pauseButton")
        shot("road-paused")
        tap("namesButton")
        XCTAssertEqual(el("namesButton").label, "Show the names of places")
        tap("namesButton")
        tap("pauseButton")
        gone("nextButton")
    }

    func testAnotherRoadTheSkyAndTheDial() {
        launch(extra: ["-studyLook", "road", "-roadPick", "fjord"])
        tap("dayStart")
        wait("hudTime", timeout: 10)
        wake()
        tap("roadButton")
        wait("roadSheet")
        shot("road-sheet")
        tap("road-abyss")
        tap("roadDone")
        waitLabel("scene", equals: "Down to the deep", timeout: 10)
        wake()
        tap("roadButton")
        app.segmentedControls["studyLook"].firstMatch.buttons["Night sky"].tap()
        tap("sky-orion")
        shot("road-atlas")
        tap("roadDone")
        waitLabel("scene", equals: "Orion", timeout: 10)
        gone("roadButton")
        shot("road-orion")
        wake()
        tap("roadButton")
        app.segmentedControls["studyLook"].firstMatch.buttons["The dial"].tap()
        tap("roadDone")
        wait("timerLabel", timeout: 10)
        XCTAssertFalse(el("hudTime").exists)
    }

    /// A day of three stages: the camp after the first, and on to the second.
    func testALongJourney() {
        launch(extra: ["-studyLook", "road", "-countdownSeconds", "20", "-restSeconds", "60"])
        tap("settingsButton")
        tap("openRoads")
        wait("roadSheet")
        tap("long-summit")
        wait("journeyPanel")
        shot("long-start")
        app.segmentedControls["longHours"].firstMatch.buttons["10 h"].tap()
        app.segmentedControls["longHours"].firstMatch.buttons["5 h"].tap()
        tap("journeyStart")
        wait("hudTime", timeout: 15)
        XCTAssertEqual(label("scene"), "To the Highest Peak")
        waitLabel("resting", equals: "yes", timeout: 40)
        waitLabel("roadEnd", contains: "Stage 2 of 6 is behind you", timeout: 10)
        shot("long-camp")
        tap("restSkip")
        waitLabel("roundNow", equals: "2")
        waitLabel("roundsSaved", equals: "1")
        shot("long-second")
        // on to the end: three more rounds, two more camps, and the page of the arrival over the last one
        for n in ["2", "3"] {
            waitLabel("resting", equals: "yes", timeout: 40)
            waitLabel("roundsSaved", equals: n)
            tap("restSkip")
        }
        wait("arrival", timeout: 60)
        XCTAssertTrue(el("tripSum").exists)
        shot("arrival")
        tap("tripClose")
        gone("arrival")
        shot("arrival-picture")
        tap("tripOpen")
        wait("arrival")
    }

    func testInArabic() {
        launch(extra: ["-studyLook", "sky", "-roadPick", "orion", "-countdownSeconds", "15"], language: "ar")
        tap("dayStart")
        wait("hudTime", timeout: 10)
        gone("pauseButton")
        shot("road-orion-ar")
        wait("roadEnd", timeout: 40)
        shot("road-arrived-ar")
        back("savedDone")
    }
}
