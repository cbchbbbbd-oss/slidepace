import XCTest

/// What he asked for in 5.4: files that are finished stand crossed out, a heatmap he chooses, a streak with his own rule, a home page that folds, and studying until the adhan.
final class StudyUITests: SlidePaceUITestCase {
    private func segment(_ id: String, _ name: String) { app.segmentedControls[id].firstMatch.buttons[name].tap() }
    /// The bottom edges of both sides of the home page.
    private func sides() -> (CGFloat, CGFloat) {
        let left = ["heatCard", "yearAgo", "weeklyChallenge", "coffeeCard"].map { el($0).frame }.filter { $0.minX < app.frame.width * 0.4 }.map(\.maxY).max() ?? 0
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
        // it is behind him: taken up again only as revision
        tap("toRevision")
        tap("revise-Inflammation – Lecture 3.pdf")
        waitLabel("part-0-note", contains: "Revision")
        waitLabel("part-0-note", contains: "Finished on")
        shot("54-revision")
        tap("part-0-remove")
        tap("startSubject-Pathology")
        // the slides of a file are said once
        tap("plannedFile-Neoplasia I.pdf")
        type(into: "pagesField", "31", clear: true)
        sleep(2)
        tap("startCancel")
        tap("subject-Pathology")
        tap("plannedFile-Neoplasia I.pdf")
        XCTAssertEqual(wait("pagesField").value as? String, "31", "said once, kept for good")
        tap("startCancel")
        // and after the app was closed
        launch(reset: false)
        tap("subject-Pathology")
        tap("plannedFile-Neoplasia I.pdf")
        XCTAssertEqual(wait("pagesField").value as? String, "31")
    }

    func testTheHeatmapHeChoosesOnTheHomePage() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-seedDemo"])
        func openMap() {
            wait("heatCard", timeout: 10)
            XCTAssertFalse(el("heatSpan").exists)
            XCTAssertFalse(el("heatTune").exists)
            reveal(el("homeHeatmap"))
            tap("homeHeatmap")
            wait("heatHome")
            reveal(el("heatSpan"))
        }
        for name in ["Week", "Month", "3 months", "Day", "Year", "Month"] {
            openMap()
            segment("heatSpan", name)
            goBack()
            wait("heatCard")
            if name == "Year" { XCTAssertFalse(el("heatCardTitle").exists) }
            else { wait("heatCardTitle") }
            shot("54-heat-\(name)")
        }
        let all = label("heatCardTitle")
        openMap()
        tap("heatOnly"); tapButton(id: "heatOnly-Pathology", title: "Pathology")
        goBack()
        waitLabel("heatCardTitle", contains: "Pathology")
        XCTAssertNotEqual(label("heatCardTitle"), all)
        openMap()
        tap("heatOnly"); tapButton(id: "heatOnly-all", title: "All subjects")
        segment("heatTint", "Subject colours")
        shot("54-heat-inside")
        goBack()
        wait("heatCard")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cell-'")).element(boundBy: 2).tap()
        wait("dayLine")
        shot("54-heat-subjects")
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
        // late in the day the demo has more slides than that: then the rule asks for more
        for _ in 0..<40 where !label("streakToday").contains("more, and") { tap("streakSlidesPlus") }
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
        XCTAssertLessThan(abs(l - r), 4, "open: \(l) and \(r)")
        shot("54-home-open")
        tap("foldSubjects"); waitGone("subject-Physiology"); waitGone("subject-Pathology")
        sleep(1)
        (l, r) = sides()
        XCTAssertLessThan(abs(l - r), 4, "folded: \(l) and \(r)")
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
        wait("savedCard", timeout: 25)
        tap("was-Pharmacology")
        wait("savedTitle"); wait("countdownDone")
        shot("54-adhan-done")
        tap("savedDone")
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
        reveal(el("homeHeatmap")); app.swipeUp(); sleep(1); shot("54-ar-home-down")
    }
}
