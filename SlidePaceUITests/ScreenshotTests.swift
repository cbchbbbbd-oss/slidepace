import XCTest

/// Walks every screen with demo data and saves screenshots (English, Arabic, and dark mode).
final class ScreenshotTests: SlidePaceUITestCase {
    func testCaptureScreens() {
        let env = ProcessInfo.processInfo.environment
        let lang = env["SHOT_LANG"] ?? "en"
        let theme = env["SHOT_THEME"] ?? "light"
        let p = "\(lang)-\(theme)"
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(reset: true, extra: ["-seedDemo", "-appearance", theme], language: lang)
        wait("subject-Pathology", timeout: 10)
        sleep(1)
        shot("\(p)-01-home")

        tap("heatmapButton")
        wait("heatMonthGrid")
        tap("heatDay-1")
        sleep(1)
        shot("\(p)-02-heat-month")
        selectSegment(showing: "heatYearGrid"); sleep(1)
        shot("\(p)-03-heat-year")
        selectSegment(showing: "heatWeekGrid"); sleep(1)
        shot("\(p)-04-heat-week")
        selectSegment(showing: "heatDayGrid"); sleep(1)
        shot("\(p)-05-heat-day")
        goBack()

        tap("statsButton")
        wait("statsTotal")
        sleep(1)
        shot("\(p)-06-stats")
        tap("statsRow-Pathology")
        wait("subjectTotal")
        sleep(1)
        shot("\(p)-07-subject")
        goBack(); goBack()

        tap("settingsButton")
        wait("themePicker")
        sleep(1)
        shot("\(p)-08-settings")
        app.collectionViews.firstMatch.swipeUp(velocity: .fast)
        app.collectionViews.firstMatch.swipeUp(velocity: .fast)
        sleep(1)
        shot("\(p)-09-settings-sync")
        goBack()

        // committees, plan, forecast, achievements
        tap("planButton")
        wait("newCommittee")
        sleep(1)
        shot("\(p)-18-plan")
        tap("openInsights")
        wait("forecast-Pathology")
        sleep(1)
        shot("\(p)-19-forecast")
        goBack(); goBack()
        tap("achievementsButton")
        wait("achievementCount")
        sleep(1)
        shot("\(p)-20-achievements")
        goBack()
        // finishing a planned lesson pops the banner
        tap("challengeCheck-Cell injury.pdf")
        if el("achievementBanner").waitForExistence(timeout: 5) { shot("\(p)-21-banner") }
        tap("coffeePlus")
        sleep(1)
        shot("\(p)-22-home-challenges")
        tap("heatmapButton")
        wait("heatMonthGrid")
        app.segmentedControls.buttons.matching(NSPredicate(format: "label IN %@", ["Coffee", "القهوة"])).firstMatch.tap()
        sleep(1)
        shot("\(p)-23-coffee-heatmap")
        goBack()
        if p == "en-light" {
            for t in ["dark", "sakura", "pixel", "midnight-blue", "ember", "gold", "tokyo-night", "dracula", "nord", "gruvbox", "paper"] {
                tap("settingsButton")
                tap("theme-\(t)")
                goBack()
                wait("todayTotal")
                sleep(1)
                shot("\(p)-30-theme-\(t)")
                if ["sakura", "dark", "tokyo-night"].contains(t) {
                    tap("subject-Pathology"); tap("startButton")
                    wait("timerLabel", timeout: 10); sleep(2)
                    shot("\(p)-31-session-\(t)")
                    tap("endButton"); tap("saveSession"); wait("todayTotal")
                }
            }
            tap("settingsButton"); tap("theme-light"); goBack()
        }

        tap("subject-Pathology")
        wait("startButton")
        sleep(1)
        shot("\(p)-10-start")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(2); tap("timerButton")
        sleep(2); tap("timerButton")
        sleep(3)
        shot("\(p)-11-session")
        for _ in 0..<19 { tap("targetMinus") }
        waitLabel("isOver", equals: "yes", timeout: 25)
        sleep(2)
        shot("\(p)-12-overtime")
        tap("endButton")
        wait("saveSession")
        sleep(1)
        shot("\(p)-13-end")
        tap("saveSession")

        tap("subject-Physiology")
        wait("startButton")
        type(into: "pagesField", "30")
        sleep(1)
        shot("\(p)-14-start-stopwatch")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(4)
        shot("\(p)-15-stopwatch")
        el("timerButton").press(forDuration: 1.2)
        waitLabel("pipState", equals: "active", timeout: 12)
        sleep(2)
        shot("\(p)-16-floating")
        el("timerButton").press(forDuration: 1.2)
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("\(p)-17-stopwatch-portrait")
        tap("endButton"); tap("saveSession")

        // the timetable, once more in this language
        app.terminate()
        launch(extra: ["-scheduleFile", "http://127.0.0.1:8765/schedule/today.json", "-appearance", theme], language: lang)
        tap("importSchedule")
        waitLabel("importCount", contains: "6", timeout: 20)
        shot("\(p)-40-import")
        tap("importConfirm"); tap("importDone")
        wait("lectureCheck-Hepatitis")
        sleep(1)
        shot("\(p)-41-lectures")
        tap("scheduleMessage")
        type(into: "messageText", "محاضرة الراديولوجي اليوم تأجلت لبكرة الساعة 10:30")
        tap("messageRead")
        wait("messageItem-Liver Imaging")
        shot("\(p)-42-message")
        tap("messageApply")
        wait("messageApplied")
        tap("messageClose")
        tap("homeRevision")
        wait("revisionFirst")
        shot("\(p)-43-revision")
    }
}
