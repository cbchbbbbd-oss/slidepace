import XCTest

/// What reaches him outside the app, with the system's real notifications and alarms: the word that the time is up, and the card with its picture.
final class OutsideUITests: SlidePaceUITestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    /// Answers the system's questions about notifications and alarms. They are asked only once on a device.
    private func answer() {
        for i in 0..<2 {
            let a = springboard.alerts.firstMatch
            guard a.waitForExistence(timeout: i == 0 ? 12 : 8) else { break }
            shot("outside-question-\(i)")
            a.buttons.matching(NSPredicate(format: "label == 'Allow'")).firstMatch.tap()
            sleep(1)
        }
    }

    private func study(_ seconds: Int, alarms: Bool) {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-realNotices", "-countdownSeconds", "\(seconds)"] + (alarms ? [] : ["-noAlarms"]))
        addSubject("Internal Medicine", color: 3)
        tap("subject-Internal Medicine")
        app.segmentedControls["modePicker"].firstMatch.buttons["Countdown"].tap()
        type(into: "startFileField", "Gastritis\n")
        tap("startButton")
        answer()
        wait("timerLabel", timeout: 10)
        waitLabel("cardShown", equals: "yes", timeout: 10)
    }

    private func tree(_ name: String) { let t = XCTAttachment(string: springboard.debugDescription); t.name = name; t.lifetime = .keepAlways; add(t) }

    /// Another app is in front, the time runs out: something drops down, says what was reached, and a tap leads to what was saved.
    private func theTimeIsUp(alarms: Bool, name: String) {
        study(70, alarms: alarms)
        XCUIDevice.shared.press(.home)
        let word = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] '1m complete' AND label CONTAINS[c] 'Internal Medicine'")).firstMatch
        let alarm = springboard.descendants(matching: .any).matching(NSPredicate(format: "label == 'Open' OR label == 'Stop'")).firstMatch
        let end = Date().addingTimeInterval(105)
        let done = springboard.buttons["Done"].firstMatch
        var seen = false
        while Date() < end, !seen {
            guard word.exists || alarm.exists else { usleep(300_000); continue }
            seen = true
            shot("\(name)-dropped")
            // held for a moment it shows its buttons, and it goes up again after a few seconds: so at once
            if alarms, word.exists, word.isHittable { word.press(forDuration: 1.3); if !done.waitForExistence(timeout: 4) { shot("\(name)-held") } }
            else { sleep(1); shot("\(name)-dropped-2") }
        }
        tree("\(name)-tree")
        XCTAssertTrue(seen, "nothing dropped down")
        if done.exists {
            shot("\(name)-buttons")
            XCTAssertTrue(springboard.buttons["30 more minutes"].firstMatch.exists)
            XCTAssertTrue(springboard.buttons["Keep counting"].firstMatch.exists)
            done.tap()
            return closedOutside(name)
        }
        if alarms, alarm.exists {
            // the alarm is stopped; the word that the time is up is still there
            let stop = springboard.buttons.matching(NSPredicate(format: "label == 'Stop'")).firstMatch
            if stop.exists && stop.isHittable { stop.tap(); sleep(2); shot("\(name)-stopped") }
        }
        if !(word.exists && word.isHittable) {
            // it has gone up again: it waits in Notification Center
            let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001))
            for _ in 0..<3 where !(word.exists && word.isHittable) { top.press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8))); sleep(2) }
            shot("\(name)-center"); tree("\(name)-center-tree")
        }
        XCTAssertTrue(word.waitForExistence(timeout: 5), "the word that the time is up")
        if alarms {
            // the machines that run this are slow to draw the opened word: nothing else is asked of them meanwhile
            sleep(3)   // a word on its way from the edge of the screen into Notification Center is for a moment nowhere
            if !word.waitForExistence(timeout: 5) { springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001)).press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8))); _ = word.waitForExistence(timeout: 8) }
            word.press(forDuration: 1.2)
            if !done.waitForExistence(timeout: 45) { word.press(forDuration: 2); _ = done.waitForExistence(timeout: 45) }
            XCTAssertTrue(done.exists, "its buttons")
            tree("\(name)-buttons-tree")
            XCTExpectFailure("a picture may take too long", options: { let o = XCTExpectedFailure.Options(); o.isStrict = false; return o }()) { shot("\(name)-buttons") }
            XCTAssertTrue(springboard.buttons["30 more minutes"].firstMatch.exists)
            XCTAssertTrue(springboard.buttons["Keep counting"].firstMatch.exists)
            done.tap()
            return closedOutside(name)
        }
        word.tap()
        itIsSaved(name)
    }

    private func closedOutside(_ name: String) {
        app.activate()
        wait("dayStart", timeout: 15)
        wait("share-Internal Medicine")
        shot("\(name)-opened")
    }

    private func itIsSaved(_ name: String) {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "a tap opens the app")
        wait("savedTitle", timeout: 15)
        wait("goOnRow")
        shot("\(name)-opened")
        tap("savedDone")
        wait("dayStart", timeout: 10)
        wait("share-Internal Medicine")
    }

    func testTheWordThatTheTimeIsUp() { theTimeIsUp(alarms: false, name: "word") }
    func testTheAlarmAndTheWord() { theTimeIsUp(alarms: true, name: "alarm") }

    /// When the time is up the card says so, with what was reached and two buttons: fifteen more minutes without opening the app, and saving.
    func testTheCardWhenTheTimeIsUp() {
        study(70, alarms: false)
        XCUIDevice.shared.press(.home)
        let word = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] '1m complete'")).firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 105), "nothing dropped down")
        sleep(7)
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001)), complete = springboard.staticTexts["COMPLETE"].firstMatch, more = springboard.buttons["15 more minutes"].firstMatch
        for _ in 0..<4 where !complete.exists { top.press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8))); _ = complete.waitForExistence(timeout: 8) }
        shot("card-complete"); tree("card-complete-tree")
        XCTAssertTrue(complete.exists, "the card says that the time is up")
        XCTAssertTrue(springboard.staticTexts["1:10"].firstMatch.exists, "and what was reached")
        let allow = springboard.buttons["Allow"].firstMatch
        if allow.exists { allow.tap(); sleep(2) }
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        let runs = springboard.staticTexts.matching(NSPredicate(format: "label MATCHES '1[45]:[0-5][0-9]'")).firstMatch
        // at three in the afternoon the hour of the bell looks like that too: so first the word goes
        XCTAssertTrue(complete.waitForNonExistence(timeout: 25), "it is no longer over")
        XCTAssertTrue(runs.waitForExistence(timeout: 25), "the clock runs again")
        shot("card-more")
        app.activate()
        waitLabel("isComplete", equals: "no", timeout: 15)
    }

    /// And its other button opens what was saved.
    func testSavingFromTheCard() {
        study(70, alarms: false)
        XCUIDevice.shared.press(.home)
        let word = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] '1m complete'")).firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 105), "nothing dropped down")
        sleep(7)
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001)), saved = springboard.descendants(matching: .any)["Saved"].firstMatch
        for _ in 0..<4 where !saved.exists { top.press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8))); _ = saved.waitForExistence(timeout: 8) }
        let allow = springboard.buttons["Allow"].firstMatch
        if allow.exists { allow.tap(); sleep(2) }
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        saved.tap()
        itIsSaved("card")
    }

    /// The subject's picture stands in the ring, as the system draws it: no grey square.
    func testTheCardHasItsPicture() {
        study(900, alarms: false)
        XCUIDevice.shared.press(.home)
        sleep(2)
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001)), title = springboard.staticTexts["Internal Medicine"].firstMatch
        for _ in 0..<4 where !title.exists { top.press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8))); _ = title.waitForExistence(timeout: 6) }
        sleep(2)
        shot("card-picture"); tree("card-picture-tree")
        if !title.exists {
            // the real Lock Screen: off, and on again
            for i in 0..<2 {
                let lock = NSSelectorFromString("pressLockButton")
                guard XCUIDevice.shared.responds(to: lock) else { break }
                XCUIDevice.shared.perform(lock); sleep(3)
                XCUIDevice.shared.perform(lock); sleep(6)
                shot("card-locked-\(i)"); tree("card-locked-tree-\(i)")
                if title.exists { break }
            }
        }
        XCTAssertTrue(title.exists, "the card is there")
        // the ring stands left of the title: what is inside it must be a picture with many colours
        let picture = XCUIScreen.main.screenshot().image, f = title.frame, k = picture.size.width / springboard.frame.width
        let left: CGFloat = f.minX - 66, up: CGFloat = f.midY - 44
        let box = CGRect(x: left * k, y: up * k, width: 34 * k, height: 34 * k)
        XCTAssertGreaterThan(colours(in: picture, box), 40, "a picture, not a grey square")
    }

    /// How many different colours a part of the picture has.
    private func colours(in image: UIImage, _ box: CGRect) -> Int {
        let w = 34, side = CGFloat(w), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let kx: CGFloat = side / box.width, ky: CGFloat = side / box.height
        let whole = CGRect(x: -box.minX * kx, y: -box.minY * ky, width: image.size.width * kx, height: image.size.height * ky)
        let small = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in image.draw(in: whole) }
        let a = XCTAttachment(image: small)
        a.name = "inside-the-ring"; a.lifetime = .keepAlways
        add(a)
        guard let cg = small.cgImage else { return 0 }
        var px = [UInt8](repeating: 0, count: w * w * 4)
        let ctx = CGContext(data: &px, width: w, height: w, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        var seen = Set<Int>()
        for i in 0..<(w * w) {
            let r = Int(px[i * 4]) / 16, g = Int(px[i * 4 + 1]) / 16, b = Int(px[i * 4 + 2]) / 16
            seen.insert(r * 256 + g * 16 + b)
        }
        return seen.count
    }
}
