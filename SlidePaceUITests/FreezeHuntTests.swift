import XCTest

/// Looks for the freeze seen when the minute changed while a sheet or a menu lay over the home screen.
final class FreezeHuntTests: SlidePaceUITestCase {
    private var hangs = 0

    private func say(_ s: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"
        print("HUNT \(f.string(from: Date())) \(s)")
    }

    /// Sleeps until `lead` seconds before the next full minute.
    private func untilMinute(minus lead: TimeInterval) {
        var left = 60 - Date().timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60) - lead
        if left < 0 { left += 60 }
        Thread.sleep(forTimeInterval: left)
    }

    private func start(_ extra: [String]) {
        launch(extra: extra)
        tap("emptyAddSubject")
        type(into: "subjectNameField", "Pathology")
        tap("editorSave")
        wait("subject-Pathology")
    }

    /// True when the app still answers.
    private func alive(_ i: Int, _ what: String) -> Bool {
        let ok = el("dayStart").waitForExistence(timeout: 25)
        say("round \(i) \(what): \(ok ? "ok" : "FROZEN")")
        if !ok { hangs += 1 }
        return ok
    }

    private func rounds(seconds: TimeInterval, aligned: Bool, extra: [String]) {
        continueAfterFailure = true
        start(extra)
        let end = Date().addingTimeInterval(seconds)
        var i = 0
        while Date() < end {
            i += 1
            let what = ["editor", "archive", "editor", "menu", "archive", "length"][i % 6]
            say("round \(i) \(what) begins")
            switch what {
            case "editor":
                tap("subjectMenu-Pathology"); tapButton(id: "editSubject", title: "Edit")
                tap("secondsPlus")
                if aligned { untilMinute(minus: Double.random(in: 0...3)) }
                tap("editorSave")
            case "archive":
                if aligned { untilMinute(minus: Double.random(in: 1...5)) }
                tap("subjectMenu-Pathology")
                tapButton(id: "archiveSubject", title: "Archive")
                dismissDialog(cancelTitle: "Cancel")
            case "menu":
                if aligned { untilMinute(minus: Double.random(in: 1...4)) }
                tap("daySubject")
                tapButton(id: "daySubject-Pathology", title: "Pathology")
            default:
                if aligned { untilMinute(minus: Double.random(in: 0...2)) }
                tap("length-45"); tap("lengthPlus"); tap("length-60")
            }
            if !alive(i, what) {
                app.terminate()
                launch(reset: false, extra: extra)
                _ = el("dayStart").waitForExistence(timeout: 30)
            }
        }
        say("rounds \(i), frozen \(hangs)")
        XCTAssertEqual(hangs, 0, "the app froze \(hangs) times in \(i) rounds")
    }

    func testRealMinutes() { rounds(seconds: 1900, aligned: true, extra: []) }
    func testFastTicks() { rounds(seconds: 1700, aligned: false, extra: ["-tick", "2"]) }
}
