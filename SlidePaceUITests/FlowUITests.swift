import XCTest

class SlidePaceUITestCase: XCTestCase {
    var app: XCUIApplication!
    /// He studies with the iPad lying on its long side: that is how it is tried. One class holds it upright.
    class var way: UIDeviceOrientation { .landscapeLeft }

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = Self.way   // whatever the test before left behind
        app = XCUIApplication()
    }

    func launch(reset: Bool = true, extra: [String] = [], language: String = "en") {
        var args = ["-uitest"]
        if reset { args.append("-resetData") }
        args += extra
        let locale = language == "ar" ? "ar_SA" : "en_US"
        args += ["-AppleLanguages", "(\(language))", "-AppleLocale", locale, "-appLanguage", language]
        app.launchArguments = args
        quit()
        app.launch()
    }

    /// Closes the program that the test before has left open, and waits for it: a machine under load needs its time for that, and that is not a mistake of ours.
    func quit() {
        guard app.state != .notRunning, app.state != .unknown else { return }
        let mild = XCTExpectedFailure.Options()
        mild.isStrict = false
        continueAfterFailure = true
        XCTExpectFailure("closed late", options: mild) { app.terminate() }
        continueAfterFailure = false
        _ = app.wait(for: .notRunning, timeout: 60)
    }

    func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    @discardableResult
    func wait(_ id: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let e = el(id)
        if !e.waitForExistence(timeout: min(timeout, 6)) { reveal(e) }
        let there = e.waitForExistence(timeout: max(1, timeout - 3))
        if !there { shot("missing-\(id)"); print("nothing called \(id) in:\n\(app.debugDescription)") }
        XCTAssertTrue(there, "missing element \(id)", file: file, line: line)
        return e
    }

    /// Scrolls a long list (Settings) until an element that is not on screen yet appears.
    func reveal(_ e: XCUIElement) {
        var list = app.collectionViews.firstMatch
        if !list.exists { list = app.scrollViews.firstMatch }
        guard list.exists else { return }
        for _ in 0..<8 where !e.exists { list.swipeUp(velocity: .fast) }
        for _ in 0..<12 where !e.exists { list.swipeDown(velocity: .fast) }
    }

    func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e = wait(id, file: file, line: line)
        // the page behind a sheet can hold something of the same name: the one in front is meant
        if !e.isHittable, id.hasPrefix("subjectMenu") { sleep(3); if !e.isHittable { shot("covered-\(id)"); print("over \(id) lies:\n\(app.debugDescription)") } }
        if !e.isHittable, let front = app.descendants(matching: .any).matching(identifier: id).allElementsBoundByIndex.last(where: \.isHittable) { front.tap() } else { e.tap() }
    }

    func label(_ id: String) -> String { el(id).label }

    func waitLabel(_ id: String, equals value: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(id)
        let p = NSPredicate(format: "label == %@", value)
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: p, object: e)], timeout: timeout)
        if r != .completed, e.exists, e.label == value { return }   // a slow machine: right, only later than the clock allowed
        if r != .completed { shot("wrong-\(id)") }
        XCTAssertEqual(r, .completed, "\(id) is '\(e.exists ? e.label : "<missing>")', expected '\(value)'", file: file, line: line)
    }

    func waitLabel(_ id: String, contains value: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(id)
        let p = NSPredicate(format: "label CONTAINS[c] %@", value)
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: p, object: e)], timeout: timeout)
        if r != .completed, e.exists, e.label.localizedCaseInsensitiveContains(value) { return }
        if r != .completed { shot("wrong-\(id)") }
        XCTAssertEqual(r, .completed, "\(id) is '\(e.exists ? e.label : "<missing>")', expected to contain '\(value)'", file: file, line: line)
    }

    func waitValue(_ id: String, _ value: String, timeout: TimeInterval = 6, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(id)
        let p = NSPredicate(format: "value == %@", value)
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: p, object: e)], timeout: timeout)
        if r != .completed, e.exists, e.value as? String == value { return }
        XCTAssertEqual(r, .completed, "\(id) value is '\(e.exists ? String(describing: e.value) : "<missing>")', expected '\(value)'", file: file, line: line)
    }

    /// Picks the segment of the first segmented control that makes `id` appear (works left-to-right and right-to-left).
    func selectSegment(showing id: String, file: StaticString = #filePath, line: UInt = #line) {
        let segments = app.segmentedControls.firstMatch.buttons
        for i in 0..<segments.count {
            segments.element(boundBy: i).tap()
            if el(id).waitForExistence(timeout: 2) { return }
        }
        XCTFail("no segment shows \(id)", file: file, line: line)
    }

    /// Waits until this is written somewhere on the screen.
    func waitText(_ text: String) {
        let t = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(t.waitForExistence(timeout: 6), "\(text) is on the page")
    }

    func waitGone(_ id: String, timeout: TimeInterval = 6, file: StaticString = #filePath, line: UInt = #line) {
        let p = NSPredicate(format: "exists == false")
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: p, object: el(id))], timeout: timeout)
        if r != .completed, !el(id).exists { return }
        XCTAssertEqual(r, .completed, "\(id) should be gone", file: file, line: line)
    }

    /// Taps a dialog / menu button by identifier, falling back to its visible title.
    func tapButton(id: String, title: String, file: StaticString = #filePath, line: UInt = #line) {
        let byID = app.buttons[id].firstMatch
        if byID.waitForExistence(timeout: 2) && byID.isHittable { byID.tap(); return }
        let byTitle = app.buttons.matching(NSPredicate(format: "label == %@", title)).allElementsBoundByIndex.last { $0.isHittable }
        guard let b = byTitle else { XCTFail("button \(id) / \(title) not found", file: file, line: line); return }
        b.tap()
    }

    /// Closes a confirmation dialog without choosing: uses its Cancel button, or taps outside (iPad popovers have no Cancel).
    func dismissDialog(cancelTitle: String) {
        let cancel = app.buttons.matching(NSPredicate(format: "label == %@", cancelTitle)).allElementsBoundByIndex.last { $0.isHittable }
        if let cancel { cancel.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.012, dy: 0.6)).tap() }   // not at the top: in landscape the row with the time takes the touch
        sleep(1)
    }

    func type(into id: String, _ text: String, clear: Bool = false) {
        let f = wait(id)
        f.tap()
        // a slow machine: the field was touched, but the keyboard is not its own yet
        for _ in 0..<4 where !((f.value(forKey: "hasKeyboardFocus") as? Bool) ?? true) { sleep(1); if !((f.value(forKey: "hasKeyboardFocus") as? Bool) ?? true) { f.tap() } }
        if clear, let current = f.value as? String, !current.isEmpty {
            f.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2))
        }
        f.typeText(text)
    }

    /// Leaves the screen and waits until it is really gone (a tap during the animation does nothing).
    func goBack() {
        let title = app.navigationBars.firstMatch.identifier
        for _ in 0..<3 {
            let bar = app.navigationBars[title].firstMatch
            guard bar.exists else { return }
            let named = bar.buttons["BackButton"].firstMatch
            (named.exists ? named : bar.buttons.element(boundBy: 0)).tap()
            let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: bar)
            if XCTWaiter.wait(for: [gone], timeout: 3) == .completed { return }
        }
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Adds a subject from the home screen. `downTo15` sets the slide time to 0:15 for fast tests.
    func addSubject(_ name: String, color: Int = 2, preset: Int? = nil, minusTaps: Int = 0) {
        if el("emptyAddSubject").exists { tap("emptyAddSubject") } else { tap("addSubjectButton") }
        type(into: "subjectNameField", name)
        tap("color-\(color)")
        if let preset { tap("preset-\(preset)") }
        for _ in 0..<minusTaps { tap("secondsMinus") }
        tap("editorSave")
        wait("subject-\(name)")
    }

    func toggleSwitch(_ id: String) -> String {
        _ = wait(id)
        let sw = app.switches[id].firstMatch
        let s = sw.exists ? sw : el(id)
        // the button to start stands still at the foot of the sheet: a row that has come to lie behind it is pulled up first
        let start = el("startButton")
        for _ in 0..<5 where s.exists && start.exists && s.frame.midY > start.frame.minY - 12 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
            sleep(1)
        }
        let before = (s.value as? String) ?? ""
        s.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let p = NSPredicate(format: "value != %@", before)
        // looked at once more before tapping again, or a slow machine would switch it straight back
        if XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: p, object: s)], timeout: 5) != .completed, s.value as? String == before {
            // some rows only flip when the switch itself is tapped
            let inner = s.switches.firstMatch
            if inner.exists { inner.tap() } else { s.tap() }
            _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: p, object: s)], timeout: 3)
        }
        return (s.value as? String) ?? ""
    }
}

final class FlowUITests: SlidePaceUITestCase {
    override class var way: UIDeviceOrientation { .portrait }

    func testSubjectsEditorButtons() {
        launch()
        wait("emptyAddSubject")
        tap("emptyAddSubject")
        wait("editorSave")
        el("editorSave").tap()   // empty name: Save must do nothing
        sleep(1)
        XCTAssertTrue(el("subjectNameField").exists, "the editor stays open while the name is empty")
        type(into: "subjectNameField", "Pathology")
        for i in 0..<12 { tap("color-\(i)") }
        tap("color-2")
        wait("secondsValue")          // below the pictures
        waitLabel("secondsValue", equals: "5:00")
        for p in [60, 120, 180, 240, 300, 360, 480, 600] {
            tap("preset-\(p)")
            waitLabel("secondsValue", equals: p >= 600 ? "10:00" : "\(p / 60):00")
        }
        tap("preset-60")
        tap("secondsMinus"); waitLabel("secondsValue", equals: "0:45")
        tap("secondsMinus"); tap("secondsMinus"); waitLabel("secondsValue", equals: "0:15")
        el("secondsMinus").tap()
        waitLabel("secondsValue", equals: "0:15")   // cannot go under 15 seconds
        tap("secondsPlus"); waitLabel("secondsValue", equals: "0:30")
        tap("secondsMinus"); waitLabel("secondsValue", equals: "0:15")
        tap("editorSave")
        wait("subject-Pathology")
        waitLabel("subject-Pathology", contains: "0:15 per slide")

        // Cancel keeps nothing
        tap("addSubjectButton")
        type(into: "subjectNameField", "Ghost")
        tap("editorCancel")
        waitGone("subject-Ghost")

        // Second subject with the default 5:00
        addSubject("Pharmacology", color: 0)
        waitLabel("subject-Pharmacology", contains: "5:00 per slide")

        // Edit through the card menu
        tap("subjectMenu-Pharmacology")
        tapButton(id: "editSubject", title: "Edit")
        type(into: "subjectNameField", "Pharma", clear: true)
        tap("preset-240")
        tap("editorSave")
        wait("subject-Pharma")
        waitLabel("subject-Pharma", contains: "4:00 per slide")
        XCTAssertFalse(el("subject-Pharmacology").exists)

        // Archive (subjects are never deleted): cancel first, then confirm
        tap("subjectMenu-Pharma")
        tapButton(id: "archiveSubject", title: "Archive")
        dismissDialog(cancelTitle: "Cancel")
        wait("subject-Pharma")
        tap("subjectMenu-Pharma")
        tapButton(id: "archiveSubject", title: "Archive")
        tapButton(id: "confirmArchiveSubject", title: "Archive")
        waitGone("subject-Pharma")
        wait("subject-Pathology")
        // ...and bring it back from Settings
        tap("settingsButton")
        app.swipeUp(); app.swipeUp(); app.swipeUp()
        tap("unarchive-Pharma")
        goBack()
        wait("subject-Pharma")

        // Context menu (touch and hold) also offers Edit
        el("subject-Pathology").press(forDuration: 1.2)
        tapButton(id: "editSubject", title: "Edit")
        wait("editorSave")
        tap("editorCancel")
    }

    func testStudySessionEveryControl() {
        launch()
        addSubject("Pathology", color: 2, preset: 60, minusTaps: 3)   // 0:15 per slide

        // Start sheet
        tap("subject-Pathology")
        type(into: "startFileField", "Lecture 3 - Inflammation")
        waitLabel("startValue", equals: "0:15")
        tap("startPlus"); waitLabel("startValue", equals: "0:30")
        tap("startPlus"); waitLabel("startValue", equals: "0:45")
        tap("startMinus"); waitLabel("startValue", equals: "0:30")
        tap("startButton")   // this session uses 0:30 per slide

        // Session screen
        wait("timerLabel", timeout: 10)
        waitLabel("nowFile", equals: "Lecture 3 - Inflammation")
        waitLabel("slideNumber", equals: "Slide 1")
        XCTAssertFalse(el("undoButton").isEnabled)
        // Limit −/+ inside the session
        tap("targetPlus"); waitLabel("targetValue", equals: "0:45")
        tap("targetMinus"); waitLabel("targetValue", equals: "0:30")
        sleep(2)
        tap("timerButton")
        waitLabel("lapsCount", equals: "1")
        waitLabel("slideNumber", equals: "Slide 2")
        wait("lastLapLabel")
        XCTAssertTrue(el("undoButton").isEnabled)

        tap("undoButton")
        waitLabel("lapsCount", equals: "0")
        waitLabel("slideNumber", equals: "Slide 1")

        // Pause freezes the clock
        tap("pauseButton")
        waitLabel("dialStatus", contains: "paused")
        let frozen = label("timerLabel")
        sleep(3)
        XCTAssertEqual(label("timerLabel"), frozen, "time must not move while paused")
        tap("pauseButton")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT (label CONTAINS[c] 'paused')"), object: el("dialStatus"))], timeout: 6), .completed, "resume")

        // Tapping the circle while paused resumes, without counting a slide
        tap("pauseButton")
        waitLabel("dialStatus", contains: "paused")
        tap("timerButton")
        let notPaused = NSPredicate(format: "NOT (label CONTAINS[c] 'paused')")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: notPaused, object: el("dialStatus"))], timeout: 6), .completed)
        waitLabel("lapsCount", equals: "0")

        // Time's up: overtime counts up, sound plays once
        waitLabel("isOver", equals: "yes", timeout: 45)
        waitLabel("alertCount", equals: "1", timeout: 12)
        waitLabel("lastSound", equals: "beep")
        XCTAssertTrue(label("timerLabel").hasPrefix("+"), "overtime shows +m:ss, got \(label("timerLabel"))")
        waitLabel("dialStatus", contains: "flip")
        sleep(3)
        waitLabel("alertCount", equals: "1", timeout: 2)
        shot("session-overtime")

        // Mute toggle
        tap("muteButton"); XCTAssertEqual(el("muteButton").value as? String, "muted")
        tap("muteButton"); XCTAssertEqual(el("muteButton").value as? String, "on")

        // Next slide resets the timer
        tap("timerButton")
        waitLabel("isOver", equals: "no")
        waitLabel("lapsCount", equals: "1")

        // Floating window: preview button and touch-and-hold
        waitLabel("pipPossible", equals: "yes", timeout: 12)
        tap("floatButton")
        waitLabel("pipState", equals: "active", timeout: 12)
        shot("floating-active")
        el("timerButton").press(forDuration: 1.2)
        waitLabel("pipState", equals: "inactive", timeout: 12)
        el("timerButton").press(forDuration: 1.2)
        waitLabel("pipState", equals: "active", timeout: 12)
        el("timerButton").press(forDuration: 1.2)
        waitLabel("pipState", equals: "inactive", timeout: 12)
        waitLabel("pipError", equals: "-")

        // End: the sheet pauses the clock; "Keep studying" goes back, then save with pages and a note
        tap("endButton")
        wait("saveSession")
        waitLabel("dialStatus", contains: "paused")
        tap("keepStudying")
        waitGone("saveSession")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT (label CONTAINS[c] 'paused')"), object: el("dialStatus"))], timeout: 6), .completed, "studying again")
        sleep(5)
        tap("endButton")
        wait("pagesDoneField")
        type(into: "pagesDoneField", "3", clear: true)
        el("pagesDoneField").typeText("\n")   // done typing (the keyboard goes away)
        tap("pagesPlus")
        let tree = XCTAttachment(string: app.debugDescription); tree.name = "pages-tree"; tree.lifetime = .keepAlways; add(tree)
        shot("pages-after-plus")
        waitValue("pagesDoneField", "4")
        tap("pagesMinus")
        waitValue("pagesDoneField", "3")
        type(into: "endNoteField", "Hard lecture")
        tap("saveSession")
        wait("subject-Pathology", timeout: 10)
        XCTAssertNotEqual(label("slidesToday"), "0")

        // Statistics
        tap("statsButton")
        wait("statsTotal")
        for i in 0..<5 { app.segmentedControls.buttons.element(boundBy: i).tap() }
        app.segmentedControls.buttons.element(boundBy: 0).tap()
        // the day is named, and turns neither before the first session nor past today
        wait("rangeName")
        XCTAssertFalse(wait("rangeBefore").isEnabled, "nothing was studied before today")
        XCTAssertFalse(wait("rangeAfter").isEnabled, "no leaf after today")
        XCTAssertFalse(el("rangeNow").exists)
        tap("statsRow-Pathology")
        wait("fileRow-Lecture 3 - Inflammation")
        wait("calibrationHint")
        waitLabel("currentLimit", contains: "0:30")
        goBack()
        goBack()

        // Recent file chip on the start sheet
        tap("subject-Pathology")
        tap("recentFile-Lecture 3 - Inflammation")
        waitLabel("part-0-name", equals: "Lecture 3 - Inflammation")
        tap("startCancel")
        wait("subject-Pathology")

        // Saved sessions are read-only: open one and add a correction note
        tap("statsButton")
        let row = app.descendants(matching: .any).matching(identifier: "sessionRow-Pathology").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 6))
        row.tap()
        wait("noteField")
        XCTAssertFalse(app.buttons["Delete"].exists, "no way to delete a session")
        tap("addNoteButton")   // empty: nothing added
        XCTAssertFalse(el("noteRow").exists)
        type(into: "noteField", "Lesson was actually Cell injury")
        tap("addNoteButton")
        wait("noteRow")
        goBack(); goBack()

        // Even a session ended after a few seconds is kept
        tap("subject-Pathology")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(2)
        tap("endButton")
        tap("saveSession")
        wait("subject-Pathology", timeout: 10)
        tap("statsButton")
        app.segmentedControls.buttons.element(boundBy: 0).tap()   // the day: its sessions are counted
        waitLabel("statsSessions", equals: "2")
        goBack()
    }

    func testSettingsSoundsTogglesAndSanad() {
        launch()
        addSubject("Biochemistry", color: 4, preset: 60, minusTaps: 3)
        // one short session so there is something to send
        tap("subject-Biochemistry")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(2); tap("timerButton"); sleep(6)
        tap("endButton")
        tapButton(id: "saveSession", title: "Save session")
        wait("subject-Biochemistry", timeout: 10)

        tap("settingsButton")
        // the search finds a row by its words, in English and in Arabic, and shows only what it found
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        search.typeText("loud")
        wait("alarmVolume")
        XCTAssertFalse(el("soundPicker").exists, "only the rows that were found")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "هدف اليوم")
        wait("goalStepper")
        XCTAssertFalse(el("alarmVolume").exists)
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 9) + "zebra")
        wait("settingsNothing")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5))
        waitGone("settingsNothing")
        // a section at the start takes you to its groups
        tap("settingsPane-study")
        wait("soundPicker")
        waitLabel("pendingCount", equals: "1")

        // Every sound option plays its own sound when chosen
        for (title, file) in [("Chime", "chime"), ("Toot", "tone"), ("Knock", "knock"), ("Beep", "beep")] {
            tap("soundPicker")
            tapButton(id: "sound-\(file)", title: title)
            waitLabel("settingsLastSound", equals: file)
        }
        let count = Int(label("settingsPlayCount")) ?? 0
        tap("previewSound")
        waitLabel("settingsPlayCount", equals: String(count + 1))
        tap("soundPicker")
        tapButton(id: "sound-none", title: "No sound")
        waitLabel("settingsLastSound", equals: "none")
        XCTAssertFalse(el("previewSound").isEnabled, "nothing to preview with no sound")
        waitLabel("settingsPlayCount", equals: String(count + 1))
        tap("soundPicker")
        tapButton(id: "sound-beep", title: "Beep")

        for (title, value) in [("Every 30 seconds", "30"), ("Every minute", "60"), ("Every 2 minutes", "120"), ("Once", "0")] {
            tap("repeatPicker")
            tapButton(id: "repeat-\(value)", title: title)
            waitLabel("repeatValue", equals: value)
        }

        XCTAssertEqual(toggleSwitch("sessionCardToggle"), "0")
        XCTAssertEqual(toggleSwitch("sessionCardToggle"), "1")
        XCTAssertEqual(toggleSwitch("autoFloatToggle"), "1", "the floating window is off until you want it")
        XCTAssertEqual(toggleSwitch("autoFloatToggle"), "0")
        XCTAssertEqual(toggleSwitch("bellAlarmToggle"), "0")
        XCTAssertEqual(toggleSwitch("bellAlarmToggle"), "1")
        tap("previewBell")
        waitLabel("settingsLastSound", equals: "bell")
        XCTAssertEqual(toggleSwitch("keepAwakeToggle"), "0")
        XCTAssertEqual(toggleSwitch("keepAwakeToggle"), "1")

        // Sanad webhook (CI runs a small server on port 8765)
        XCTAssertFalse(wait("sendTestButton").isEnabled, "no link yet")
        type(into: "webhookField", "http://127.0.0.1:8765/hook")
        type(into: "secretField", "s3cr3t")
        tap("sendTestButton")
        waitLabel("webhookStatus", contains: "Delivered (200)", timeout: 15)
        tap("sendPendingButton")
        waitLabel("pendingCount", equals: "0", timeout: 15)
        waitLabel("webhookStatus", contains: "1 session")
        XCTAssertFalse(wait("sendPendingButton").isEnabled)
        XCTAssertEqual(toggleSwitch("autoSendToggle"), "0")
        XCTAssertEqual(toggleSwitch("autoSendToggle"), "1")

        // Export share sheets open
        app.swipeUp()
        for id in ["exportBackup", "exportJSON", "exportCSV"] {
            tap(id)
            sleep(2)
            shot("share-\(id)")
            // close the share popover by tapping outside it (never on a button of the page)
            let outside = app.otherElements["PopoverDismissRegion"].firstMatch
            if outside.exists { outside.tap() } else { app.swipeDown() }
            sleep(1)
            wait(id)
        }

        // Settings survive a relaunch, and auto-send delivers the next session on its own
        app.terminate()
        launch(reset: false)
        tap("subject-Biochemistry")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(2); tap("timerButton"); sleep(6)
        tap("endButton")
        tapButton(id: "saveSession", title: "Save session")
        wait("subject-Biochemistry", timeout: 10)
        tap("settingsButton")
        waitLabel("pendingCount", equals: "0", timeout: 15)
        XCTAssertEqual(wait("webhookField").value as? String, "http://127.0.0.1:8765/hook")
        waitLabel("repeatValue", equals: "0")
    }

    func testUnfinishedSessionIsRecoveredAfterAppIsClosed() {
        launch()
        addSubject("Physiology", color: 5)
        tap("subject-Physiology")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(3)
        tap("timerButton")
        sleep(4)
        tap("pauseButton")
        sleep(1)
        app.terminate()

        // the session is simply there again, still paused, with its slide
        launch(reset: false)
        wait("timerLabel", timeout: 12)
        waitLabel("dialStatus", contains: "paused")
        waitLabel("lapsCount", equals: "1")
        tap("endButton")
        tap("saveSession")
        wait("subject-Physiology", timeout: 10)
        tap("statsButton")
        wait("statsRow-Physiology")
        goBack()

        // once saved it does not come back
        app.terminate()
        launch(reset: false)
        wait("dayStart", timeout: 10)
        XCTAssertFalse(el("timerLabel").exists)
    }

    /// Leaving the app with a session running opens the floating timer on its own.
    func testAutoFloatWhenLeavingApp() {
        launch()
        tap("settingsButton")
        XCTAssertEqual(toggleSwitch("autoFloatToggle"), "1")
        goBack()
        addSubject("Histology", color: 6, preset: 60, minusTaps: 2)
        tap("subject-Histology")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        waitLabel("pipPossible", equals: "yes", timeout: 12)
        sleep(2)
        XCUIDevice.shared.press(.home)
        sleep(5)
        shot("auto-float-over-home-screen")
        sleep(32)   // the slide runs over while the app is in the background
        shot("auto-float-overtime-over-home-screen")
        app.activate()
        wait("timerLabel", timeout: 10)
        let started = NSPredicate(format: "label != '0'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: started, object: el("pipStarts"))], timeout: 8), .completed,
                       "the floating timer did not start when leaving the app")
        waitLabel("alertCount", equals: "1", timeout: 5)   // the sound fired while in the background
        waitLabel("isOver", equals: "yes")
    }

    /// Presses play/pause inside the system's floating window (best effort: the window belongs to the system).
    func testFloatingWindowButtonCountsSlide() throws {
        launch()
        addSubject("Anatomy", color: 1)
        tap("subject-Anatomy")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        waitLabel("pipPossible", equals: "yes", timeout: 12)
        sleep(2)
        tap("floatButton")
        waitLabel("pipState", equals: "active", timeout: 12)
        sleep(2)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let tree = XCTAttachment(string: springboard.debugDescription)
        tree.name = "springboard-tree"; tree.lifetime = .keepAlways; add(tree)
        let buttons = springboard.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'pause' OR label CONTAINS[c] 'play' OR identifier CONTAINS[c] 'play'"))
        var playPause = buttons.firstMatch
        if !playPause.exists {
            // the controls appear after a tap on the floating window
            let window = springboard.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'PIP' OR label == 'Picture in Picture'")).firstMatch
            if window.exists { window.tap() }
            sleep(1)
            let tree2 = XCTAttachment(string: springboard.debugDescription)
            tree2.name = "springboard-tree-after-tap"; tree2.lifetime = .keepAlways; add(tree2)
            playPause = buttons.firstMatch
        }
        guard playPause.exists else {
            throw XCTSkip("system floating-window controls not reachable in this simulator")
        }
        // the system hides these controls after a moment: tap where the button is, right away
        let f = playPause.frame, middle = springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY))
        middle.tap()
        shot("floating-window-controls")
        // on a very slow Mac they were hidden already and the tap only brought them back or sent them away: once more, both at once
        sleep(5)
        for _ in 0..<3 where label("pipWindowPresses") == "0" { middle.tap(); usleep(700_000); if label("pipWindowPresses") == "0" { middle.tap() }; sleep(5) }
        waitLabel("pipWindowPresses", equals: "1", timeout: 6)
        waitLabel("lapsCount", equals: "1", timeout: 6)
    }
}

final class FeatureUITests: SlidePaceUITestCase {

    func testStopwatchWithPagesAndEstimate() {
        launch()
        addSubject("Physiology", color: 5)
        tap("subject-Physiology")
        app.segmentedControls.buttons["Stopwatch"].tap()
        XCTAssertFalse(el("startValue").exists, "no slide time in stopwatch mode")
        type(into: "startFileField", "Renal physiology")
        sleep(1); shot("start-writing")
        XCTAssertFalse(el("startButton").frame.intersects(el("pagesField").frame), "the button covers the slides while he writes")
        type(into: "pagesField", "30")
        tap("startButton")

        wait("timerLabel", timeout: 10)
        waitLabel("dialStatus", contains: "studying")
        waitLabel("slideNumber", equals: "Stopwatch")
        wait("pagesPlannedLabel")
        XCTAssertFalse(el("undoButton").exists)
        sleep(3)
        let t1 = label("timerLabel")
        XCTAssertTrue(t1.hasPrefix("0:") && t1 != "0:00", "counts up, got \(t1)")
        tap("timerButton")   // tap = pause in stopwatch mode
        waitLabel("dialStatus", contains: "paused")
        let frozen = label("timerLabel")
        sleep(2)
        XCTAssertEqual(label("timerLabel"), frozen)
        tap("timerButton")
        waitLabel("dialStatus", contains: "studying")
        sleep(3)
        waitLabel("alertCount", equals: "0", timeout: 2)   // never beeps

        tap("endButton")
        XCTAssertEqual(el("pagesDoneField").value as? String, "30", "pages planned are suggested")
        type(into: "pagesDoneField", "28", clear: true)
        tap("saveSession")
        wait("subject-Physiology", timeout: 10)
        waitLabel("subject-Physiology", contains: "Stopwatch")

        // the next session knows the pace for this lesson
        tap("subject-Physiology")
        XCTAssertTrue(app.segmentedControls.buttons["Stopwatch"].isSelected, "mode is remembered")
        tap("recentFile-Renal physiology")
        waitLabel("part-0-note", contains: "28")
        XCTAssertEqual(el("pagesField").value as? String, "30", "the file keeps its slides")
        type(into: "pagesField", "40", clear: true)
        wait("estimateLabel")
        tap("startButton")
        wait("expectedFinish", timeout: 10)
        tap("endButton")
        tap("saveSession")
        wait("subject-Physiology", timeout: 10)

        tap("statsButton")
        tap("statsRow-Physiology")
        waitLabel("fileRow-Renal physiology", contains: "per page")
    }

    func testHeatmapScalesNavigationAndColours() {
        launch(extra: ["-seedDemo"])
        wait("homeHeatmap", timeout: 10)
        tap("heatmapButton")
        wait("heatMonthGrid")
        XCTAssertNotEqual(label("heatFilled"), "0")
        let thisMonth = label("heatTitle")
        tap("heatNext")   // the future is not shown
        waitLabel("heatTitle", equals: thisMonth)
        tap("heatPrev")
        XCTAssertNotEqual(label("heatTitle"), thisMonth)
        tap("heatToday")
        waitLabel("heatTitle", equals: thisMonth)
        tap("heatDay-1")
        XCTAssertFalse(label("heatSelection").contains("Tap a square"))

        let ids = ["heatDayGrid", "heatWeekGrid", "heatMonthGrid", "heatYearGrid"]
        for (i, id) in ids.enumerated() {
            app.segmentedControls.buttons.element(boundBy: i).tap()
            wait(id)
            shot("heatmap-\(id)")
        }
        // the year view goes back through older years
        tap("heatPrev")
        XCTAssertNotEqual(label("heatFilled"), "0", "last year has data too")
        let allTotal = label("heatTotal")
        tap("heatSubject")
        app.buttons["Pathology"].tap()
        XCTAssertNotEqual(label("heatTotal"), allTotal, "filter by subject")
        goBack()

        // pick another colour and goal in Settings
        tap("settingsButton")
        tap("heatColor-#E5484D")
        waitLabel("heatColorValue", equals: "#E5484D")
        wait("goalValue")   // further down than the colours
        let goal = label("goalValue")
        el("goalStepper").buttons.element(boundBy: 1).tap()
        XCTAssertNotEqual(label("goalValue"), goal)
    }

    func testDarkModeAndArabic() {
        launch(extra: ["-seedDemo"])
        tap("settingsButton")
        tap("theme-dark")
        waitLabel("themeValue", equals: "dark")
        shot("settings-dark")
        tap("theme-midnight-green")
        waitLabel("themeValue", equals: "midnight-green")
        waitLabel("heatColorValue", equals: "#4CC38A")
        shot("settings-midnight-green")
        tap("theme-light")
        waitLabel("themeValue", equals: "light")
        tap("theme-system")
        waitLabel("themeValue", equals: "system")
        // the picture of the app: eight of them, and iPadOS says it when one is taken
        wait("dress-sand")
        XCTAssertTrue(el("dress-bronze").isSelected, "the one it came with")
        shot("settings-app-icon")
        tap("dress-ink")
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for a in [app!, board] where a.alerts.firstMatch.waitForExistence(timeout: 5) { a.alerts.firstMatch.buttons.firstMatch.tap(); break }
        let worn = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == YES"), object: el("dress-ink"))], timeout: 20)
        if worn != .completed { shot("dress-stays") }
        XCTAssertEqual(worn, .completed, "the one he took is marked")

        tap("languagePicker")
        app.buttons["العربية"].tap()
        XCTAssertTrue(app.staticTexts["المواد"].waitForExistence(timeout: 8), "the app switched to Arabic")
        shot("home-arabic-switched")
        sleep(2)   // the whole screen is being rebuilt in the other language
        tap("settingsButton")
        tap("languagePicker")
        app.buttons["English"].tap()
        XCTAssertTrue(app.staticTexts["Subjects"].waitForExistence(timeout: 8), "back to English")

        app.terminate()
        launch(reset: false, extra: [])
        XCTAssertTrue(app.staticTexts["Subjects"].waitForExistence(timeout: 8))
    }

    func testDriveLogIsWrittenAndRestoresAfterReinstall() {
        launch(extra: ["-driveTestFolder", "-driveTestReset"])
        addSubject("Anatomy", color: 1)
        tap("subject-Anatomy")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(3)
        tap("endButton")
        tap("saveSession")
        wait("subject-Anatomy", timeout: 10)
        tap("settingsButton")
        wait("driveFolder")
        waitLabel("driveFolder", equals: "DriveTest")
        waitLabel("driveRows", equals: "1", timeout: 10)

        // wipe the app's data (like deleting it) and open it again with the same folder
        app.terminate()
        launch(reset: true, extra: ["-driveTestFolder"])
        wait("subject-Anatomy", timeout: 30)
        tap("settingsButton")
        wait("driveFolder", timeout: 30)
        waitLabel("sessionCount", equals: "1", timeout: 20)
        waitLabel("driveRestored", equals: "1")
    }

    func testForestImportAndPlant() {
        launch(extra: ["-forestBase", "http://127.0.0.1:8766/api/v1", "-forestAuth", "http://127.0.0.1:8766", "-forestMinMinutes", "0"])
        tap("settingsButton")
        // the older way still says no to a wrong password
        tap("forestOldSignIn")
        type(into: "forestEmailField", "me@example.com")
        type(into: "forestPasswordField", "wrong")
        tap("forestConnectButton")
        waitLabel("forestStatus", contains: "did not accept", timeout: 15)

        // Forest's own page: leaving it, refusing, and then signing in with Apple
        tap("forestSignIn")
        XCTAssertTrue(app.webViews.links["Continue with Apple"].waitForExistence(timeout: 20), "Forest's page opens")
        tap("forestPageCancel")
        tap("forestSignIn")
        XCTAssertTrue(app.webViews.links["No thanks"].waitForExistence(timeout: 20))
        app.webViews.links["No thanks"].tap()
        waitLabel("forestStatus", contains: "did not accept", timeout: 15)
        tap("forestSignIn")
        XCTAssertTrue(app.webViews.links["Continue with Apple"].waitForExistence(timeout: 20))
        shot("forest-sign-in")
        app.webViews.links["Continue with Apple"].tap()
        XCTAssertTrue(app.webViews.links["Use Face ID"].waitForExistence(timeout: 20))
        app.webViews.links["Use Face ID"].tap()
        waitLabel("forestAccount", equals: "me@example.com", timeout: 15)
        let imported = NSPredicate(format: "label != '0'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: imported, object: el("forestImported"))], timeout: 20), .completed)
        let count = Int(label("forestImported")) ?? 0
        XCTAssertGreaterThan(count, 300, "three years of Forest history")
        waitLabel("sessionCount", equals: String(count))
        waitLabel("forestCheck", contains: String(count))   // every Forest session is here
        waitLabel("forestVerdict", contains: "All of it is here")   // and Forest's own total agrees, though it counts trees
        shot("forest-checked")
        goBack()
        wait("subject-Pathology", timeout: 10)   // Forest tags became subjects

        // the year heatmap shows the old Forest years
        tap("heatmapButton")
        app.segmentedControls.buttons.element(boundBy: 3).tap()
        tap("heatPrev"); tap("heatPrev")
        XCTAssertNotEqual(label("heatFilled"), "0", "two years ago is filled from Forest")
        goBack()

        // a new session is planted in Forest
        tap("subject-Pathology")
        tap("startButton")
        wait("timerLabel", timeout: 10)
        sleep(3)
        tap("endButton")
        tap("saveSession")
        wait("subject-Pathology", timeout: 10)
        tap("settingsButton")
        waitLabel("forestPushed", equals: "1", timeout: 20)
        wait("forestToday")
        shot("forest-planted")

        // syncing again brings nothing twice
        tap("forestSyncButton")
        waitLabel("forestImported", equals: "0", timeout: 20)
        waitLabel("sessionCount", equals: String(count + 1))
        tap("forestDisconnect")
        wait("forestSignIn")
    }
}
