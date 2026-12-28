import XCTest

/// What he asked for in 5.4: files that are finished stand crossed out, a heatmap he chooses, a streak with his own rule, a home page that folds, and studying until the adhan.
final class StudyUITests: SlidePaceUITestCase {
    private func segment(_ id: String, _ name: String) { app.segmentedControls[id].firstMatch.buttons[name].tap() }
    /// The bottom edges of both sides of the home page.
    private func sides() -> (CGFloat, CGFloat) {
        let left = ["heatCard", "weeklyChallenge", "coffeeCard"].map { el($0).frame }.filter { $0.minX < app.frame.width * 0.4 }.map(\.maxY).max() ?? 0
        let right = ["subjectsPanel", "weeklyChallenge", "coffeeCard"].map { el($0).frame }.filter { $0.minX > app.frame.width * 0.4 }.map(\.maxY).max() ?? 0
        return (left, right)
    }

    func testFinishedFilesStandCrossedOutAndAFileKeepsItsSlides() {
        launch(extra: ["-seedDemo"])
        tap("subject-Pathology")
        wait("plannedFile-Cell injury.pdf")
        // finished in the plan: at the end, and crossed out
        waitLabel("partsDone", contains: "Finished")
        wait("finishedFile-Inflammation – Lecture 3.pdf")
        shot("54-files")
        tap("finishedFile-Inflammation – Lecture 3.pdf")
        waitLabel("part-0-note", contains: "Finished on")
        tap("part-0-remove")
        // the slides of a file are said once
        tap("plannedFile-Neoplasia I.pdf")
        type(into: "pagesField", "23", clear: true)
        sleep(2)
        tap("startCancel")
        tap("subject-Pathology")
        tap("plannedFile-Neoplasia I.pdf")
        XCTAssertEqual(wait("pagesField").value as? String, "23", "said once, kept for good")
        tap("startCancel")
        // and after the app was closed
        launch(reset: false)
        tap("subject-Pathology")
        tap("plannedFile-Neoplasia I.pdf")
        XCTAssertEqual(wait("pagesField").value as? String, "23")
    }

    func testTheHeatmapHeChoosesOnTheHomePage() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-seedDemo"])
        wait("heatCard", timeout: 10); reveal(el("heatSpan"))
        for (name, there) in [("Week", "cell-"), ("Month", "cell-"), ("3 months", "cell-"), ("Day", ""), ("Year", "heatWeeks")] {
            segment("heatSpan", name)
            sleep(1)
            if there == "heatWeeks" { wait("heatWeeks") }
            else if !there.isEmpty { XCTAssertGreaterThan(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", there)).count, 5, name) }
            shot("54-heat-\(name)")
        }
        segment("heatSpan", "Month")
        let all = label("heatCardTitle")
        tap("heatOnly"); tapButton(id: "heatOnly-Pathology", title: "Pathology")
        waitLabel("heatCardTitle", contains: "Pathology")
        XCTAssertNotEqual(label("heatCardTitle"), all)
        tap("heatOnly"); tapButton(id: "heatOnly-all", title: "All subjects")
        segment("heatTint", "Subject colours")
        // a day he touches says what was in it
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cell-'")).element(boundBy: 2).tap()
        wait("dayLine")
        shot("54-heat-subjects")
        // the choices go into the heatmap, and the home page is quiet
        tap("heatPlace"); waitGone("heatSpan")
        wait("heatTune")
        tap("homeHeatmap"); wait("heatHome")
        shot("54-heat-inside")
        tap("heatPlace"); waitGone("heatHome")
        goBack()
        wait("heatSpan")
    }

    func testTheStreakHasHisOwnRule() {
        launch(extra: ["-seedDemo", "-busyToday"])
        wait("openStreak", timeout: 10)
        tap("openStreak"); wait("streakNow")
        waitLabel("streakToday", contains: "counts")
        shot("54-streak")
        tap("streak-180")
        let three = label("streakNow")
        segment("streakKind", "Slides")
        tap("streakSlides-80")
        waitLabel("streakToday", contains: "more, and today counts")
        shot("54-streak-slides")
        segment("streakKind", "Time")
        tap("streak-15")
        XCTAssertNotEqual(label("streakNow"), three, "another rule, another streak")
        tap("streak-90"); tap("streakDone")
        // it stays that way
        launch(reset: false)
        wait("openStreak", timeout: 10); tap("openStreak")
        waitLabel("streakMinutes", contains: "1h 30m")
    }

    func testSubjectsFoldAndBothSidesEndTogether() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-seedDemo"])
        wait("subject-Physiology", timeout: 10)
        sleep(1)
        var (l, r) = sides()
        XCTAssertLessThan(abs(l - r), 130, "open: \(l) and \(r)")
        shot("54-home-open")
        tap("foldSubjects"); waitGone("subject-Physiology"); waitGone("subject-Pathology")
        sleep(1)
        (l, r) = sides()
        XCTAssertLessThan(abs(l - r), 330, "folded: \(l) and \(r)")
        shot("54-home-folded")
        app.swipeUp(); sleep(1); shot("54-home-folded-down")
        launch(reset: false)
        wait("foldSubjects", timeout: 10); waitGone("subject-Pathology")
        tap("foldSubjects"); wait("subject-Pathology")
    }

    func testStudyingUntilTheAdhan() {
        launch(extra: ["-seedDemo", "-countdownSeconds", "12"])
        tap("dayMode-prayer")
        waitLabel("prayerNote", contains: "Stops at")
        shot("54-adhan")
        for id in ["fajr", "dhuhr", "asr", "maghrib", "isha"] { XCTAssertTrue(el("call-\(id)").exists, id) }
        tap("dayStart")
        waitLabel("ringsAt", contains: "Until")
        shot("54-adhan-session")
        tap("pauseButton")   // the adhan does not wait
        wait("countdownDone", timeout: 25)
        shot("54-adhan-done")
        tap("endButton"); tap("saveSession")
        wait("dayMode-prayer", timeout: 10)
        XCTAssertTrue(el("dayMode-prayer").isSelected, "and it is there again the next time")
        // the same in the sheet of a subject
        tap("subject-Pharmacology"); wait("modePicker")
        app.segmentedControls["modePicker"].firstMatch.buttons["Until adhan"].tap()
        wait("prayerPanel")
        shot("54-adhan-sheet")
    }

    func testAllOfItInArabic() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-seedDemo", "-appearance", "dark"], language: "ar")
        wait("heatCard", timeout: 10); sleep(1); shot("54-ar-home")
        tap("dayMode-prayer"); sleep(1); shot("54-ar-adhan")
        tap("openStreak"); wait("streakNow"); shot("54-ar-streak"); tap("streakDone")
        reveal(el("heatSpan")); app.swipeUp(); sleep(1); shot("54-ar-home-down")
    }
}
