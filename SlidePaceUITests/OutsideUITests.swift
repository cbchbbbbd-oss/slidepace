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

    /// Another app is in front, the time runs out: something drops down, says what was reached, and a tap leads to saving it.
    private func theTimeIsUp(alarms: Bool, name: String) {
        study(40, alarms: alarms)
        XCUIDevice.shared.press(.home)
        let word = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'complete' AND label CONTAINS[c] 'Internal Medicine'")).firstMatch
        let alarm = springboard.descendants(matching: .any).matching(NSPredicate(format: "label == 'Open' OR label == 'Stop'")).firstMatch
        let end = Date().addingTimeInterval(75)
        var seen = false
        while Date() < end, !seen {
            if word.exists || alarm.exists { shot("\(name)-dropped"); seen = true; sleep(1); shot("\(name)-dropped-2") } else { usleep(300_000) }
        }
        tree("\(name)-tree")
        XCTAssertTrue(seen, "nothing dropped down")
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
        word.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "a tap opens the app")
        wait("saveSession", timeout: 15)
        shot("\(name)-opened")
        tap("saveSession")
        wait("dayStart", timeout: 10)
    }

    func testTheWordThatTheTimeIsUp() { theTimeIsUp(alarms: false, name: "word") }
    func testTheAlarmAndTheWord() { theTimeIsUp(alarms: true, name: "alarm") }

    /// The subject's picture stands in the ring, as the system draws it: no grey square.
    func testTheCardHasItsPicture() {
        study(900, alarms: false)
        XCUIDevice.shared.press(.home)
        sleep(2)
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.001)), title = springboard.staticTexts["Internal Medicine"].firstMatch
        for _ in 0..<4 where !title.exists { top.press(forDuration: 0.15, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8))); _ = title.waitForExistence(timeout: 6) }
        sleep(2)
        shot("card-picture"); tree("card-picture-tree")
        XCTAssertTrue(title.exists, "the card is there")
        // the ring stands left of the title: what is inside it must be a picture with many colours
        let picture = XCUIScreen.main.screenshot().image, f = title.frame, k = picture.size.width / springboard.frame.width
        let box = CGRect(x: (f.minX - 14 - 35 - 17) * k, y: (f.midY - 27 - 17) * k, width: 34 * k, height: 34 * k)
        XCTAssertGreaterThan(colours(in: picture, box), 40, "a picture, not a grey square")
    }

    private func colours(in image: UIImage, _ box: CGRect) -> Int {
        let w = 34, f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let small = UIGraphicsImageRenderer(size: CGSize(width: w, height: w), format: f).image { _ in
            image.draw(in: CGRect(x: -box.minX * Double(w) / box.width, y: -box.minY * Double(w) / box.height, width: image.size.width * Double(w) / box.width, height: image.size.height * Double(w) / box.height))
        }
        let a = XCTAttachment(image: small); a.name = "inside-the-ring"; a.lifetime = .keepAlways; add(a)
        guard let cg = small.cgImage else { return 0 }
        var px = [UInt8](repeating: 0, count: w * w * 4)
        let ctx = CGContext(data: &px, width: w, height: w, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: w))
        return Set((0..<w * w).map { Int(px[$0 * 4] >> 4) << 8 | Int(px[$0 * 4 + 1] >> 4) << 4 | Int(px[$0 * 4 + 2] >> 4) }).count
    }
}
