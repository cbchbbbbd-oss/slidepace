import XCTest

/// The kingdom with a real finger: founded, built, looked at from near and far, closed when he has not studied yet, and the same one when he comes back.
final class RealmUITests: SlidePaceUITestCase {

    override func setUp() {
        super.setUp()
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    /// The valley is put away before the next test, so that it finds a free machine.
    override func tearDown() {
        for t in ["All right", "Close", "Leave"] where app.state == .runningForeground && button(t).exists && button(t).isHittable { button(t).tap(); sleep(1) }
        quit()
        super.tearDown()
    }

    private func waitState(_ s: String, timeout: TimeInterval = 300, line: UInt = #line) { waitLabel("realmState", contains: s, timeout: timeout, line: line) }
    private func at(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    private var deeds: Int { Int(label("realmDeeds")) ?? -1 }
    private func waitDeeds(_ n: Int, timeout: TimeInterval = 60, line: UInt = #line) {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end { if deeds >= n { return }; usleep(400_000) }
        shot("too-few-deeds")
        XCTFail("\(deeds) deeds instead of \(n); the last one: \(label("realmSaid"))", line: line)
    }
    /// A button of the page, by what it says.
    private func button(_ title: String) -> XCUIElement { app.webViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch }
    private func press(_ title: String, timeout: TimeInterval = 40, line: UInt = #line) {
        let b = button(title)
        if !b.waitForExistence(timeout: timeout) { shot("no-\(title)"); print(app.webViews.firstMatch.debugDescription) }
        XCTAssertTrue(b.exists, "no button '\(title)'", line: line)
        b.tap()
        // a busy simulator loses a touch now and then. These go away once they were heard; he would press again too
        guard ["Found the kingdom", "Next", "Go to them", "Attack!"].contains(title) else { return }
        for _ in 0..<2 { sleep(3); if b.exists && b.isHittable { b.tap() } else { return } }
    }
    /// A busy simulator takes a touch away from the page now and then (the page hears "pointercancel"). He would press again, and so does this.
    private func press(_ title: String, until there: XCUIElement, line: UInt = #line) {
        press(title, line: line)
        for _ in 0..<4 { if there.waitForExistence(timeout: 12) { return }; if button(title).exists, button(title).isHittable { button(title).tap() } }
        XCTAssertTrue(there.waitForExistence(timeout: 30), "nothing came of '\(title)'", line: line)
    }
    private func openAchievements() {
        for _ in 0..<3 where !el("kingdom").exists { tap("achievementsButton"); if el("kingdom").waitForExistence(timeout: 10) { break } }
        wait("kingdom")
    }
    /// The made-up town, founded so many days ago (0: this morning, so the gates are open). `more`: what he has done since, so many hours ago; "men" are all his soldiers.
    private func town(days: Int, more: [(Double, [String: Any])] = []) throws {
        let u = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "town", withExtension: "json")), l = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: u)) as? [[Any]])
        let now = Date(), day = Calendar.current.startOfDay(for: now), start = days == 0 ? max(day.addingTimeInterval(20), now.addingTimeInterval(-4000)) : now.addingTimeInterval(-86400 * Double(days))
        var all: [[String: Any]] = try l.map { x in
            var e = try XCTUnwrap(x[1] as? [String: Any])
            e["at"] = Int(start.timeIntervalSince1970 * 1000) + Int(try XCTUnwrap(x[0] as? Double))
            if e["k"] as? String == "found" { e["tz"] = TimeZone.current.secondsFromGMT() / 60 }
            return e
        }
        let men = all.filter { $0["k"] as? String == "enlist" }.compactMap { $0["id"] as? String }
        for (i, m) in more.enumerated() {
            var e = m.1
            e["at"] = Int((now.timeIntervalSince1970 - m.0 * 3600) * 1000)
            e["id"] = "more\(i)"
            if e["men"] != nil { e["men"] = men }
            all.append(e)
        }
        let out: [[String: String]] = try all.map { ["id": ($0["eid"] ?? $0["id"]) as? String ?? "", "v": String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self)] }
        app.launchEnvironment["SP_REALM"] = String(decoding: try JSONSerialization.data(withJSONObject: out), as: UTF8.self)
    }

    /// Presses "Build here" until it stands. A busy simulator takes a touch away now and then ("pointercancel"); he would press again too.
    private func buildHere(_ n: Int) {
        for _ in 0..<3 where deeds < n && button("Build here").exists {
            press("Build here")
            let end = Date().addingTimeInterval(20)
            while Date() < end, deeds < n { usleep(400_000) }
        }
        waitDeeds(n)
    }

    /// Whatever lies open is read and put away.
    private func putSheetsAway() {
        for _ in 0..<6 { let b = ["All right", "Close", "Go on"].map(button).first { $0.exists && $0.isHittable }; if let b { b.tap(); sleep(2) } else { break } }
    }

    /// From an empty valley to the first houses, out again, and in again.
    func testFromTheFirstTent() {
        launch(extra: ["-seedDemo"])
        openAchievements()
        waitLabel("kingdomName", equals: "A valley is waiting", timeout: 20)
        waitLabel("kingdomCoins", contains: "coins", timeout: 20)
        shot("realm-card-first")
        tap("kingdomEnter")
        waitState("valley", timeout: 420)
        sleep(2)
        shot("realm-valley")
        let name = app.webViews.textFields.firstMatch
        press("Found the kingdom", until: name)
        name.tap()
        for _ in 0..<4 where app.keyboards.count == 0 { sleep(1); if app.keyboards.count == 0 { name.tap() } }
        shot("realm-keyboard")
        name.typeText("Al Nahda")
        XCTAssertTrue(name.isHittable, "the keyboard lies over what he writes")
        name.typeText("\n")
        // the key for "done" puts the keyboard away, and the whole sheet is there again
        let gone = Date().addingTimeInterval(10)
        while Date() < gone, ((try? app.keyboards.firstMatch.snapshot())?.frame.height ?? 0) > 120 { usleep(300_000) }
        sleep(1)
        shot("realm-name")
        XCTAssertTrue(button("Next").isHittable, "the way on is hidden")
        press("Next")
        sleep(8)
        shot("realm-december")
        press("Take it to the valley")
        sleep(6)
        shot("realm-place")
        // the tent is moved with the finger, and stands where it was let go
        at(0.5, 0.52).press(forDuration: 0.1, thenDragTo: at(0.58, 0.60), withVelocity: 300, thenHoldForDuration: 0.2)
        sleep(2)
        buildHere(1)
        waitState("open")
        sleep(12)
        shot("realm-founded")
        // the first chapter is told; then there is something to build
        putSheetsAway()
        press("Build")
        sleep(3)
        shot("realm-shelf")
        press("Hut")
        sleep(3)
        shot("realm-hut")
        buildHere(2)
        sleep(4)
        shot("realm-hut-stands")
        putSheetsAway()
        press("Leave")
        wait("kingdomEnter", timeout: 20)
        waitLabel("kingdomName", equals: "Al Nahda", timeout: 20)
        waitLabel("kingdomCoins", contains: "coins")
        shot("realm-card")
        // the app is closed and opened again: it is the same kingdom
        quit()
        launch(reset: false)
        openAchievements()
        waitLabel("kingdomName", equals: "Al Nahda", timeout: 20)
        tap("kingdomEnter")
        waitState("open", timeout: 420)
        sleep(4)
        shot("realm-again")
        press("Leave")
        wait("kingdomEnter", timeout: 20)
    }

    /// A town, from near and far, and everything that opens.
    func testATownByFinger() throws {
        try town(days: 0)
        launch(extra: ["-seedDemo"])
        openAchievements()
        waitLabel("kingdomName", equals: "Al Nahda", timeout: 20)
        shot("town-card")
        tap("kingdomEnter")
        waitState("open", timeout: 420)
        sleep(5)
        for _ in 0..<4 { if button("Close").exists, button("Close").isHittable { button("Close").tap(); sleep(1) } else { break } }
        shot("town")
        let page = app.webViews.firstMatch
        page.pinch(withScale: 2.6, velocity: 1.2); sleep(3); shot("town-near")
        at(0.7, 0.6).press(forDuration: 0.05, thenDragTo: at(0.4, 0.45), withVelocity: 500, thenHoldForDuration: 0); sleep(3); shot("town-moved")
        page.rotate(0.9, withVelocity: 1); sleep(3); shot("town-turned")
        page.pinch(withScale: 0.3, velocity: -1.2); sleep(3); shot("town-far")
        // a very slow Mac takes the pull for a long press, and the house is in his hand: he puts it back
        if !button("Build").exists || !button("Build").isHittable, button("Cancel").exists { button("Cancel").tap(); sleep(2) }
        for (b, n) in [("Build", "build"), ("People", "people"), ("Army", "army"), ("Market", "market")] { press(b, until: button("Close")); sleep(3); shot("town-\(n)"); press("Close"); sleep(1) }
        press("Royal book", until: button("Close")); sleep(3); shot("town-book"); press("Close"); sleep(1)
        // what the kingdom learns: he chooses, and it begins to count
        let before = deeds
        press("Learn", until: button("Close")); sleep(3); shot("town-learn"); press("Fishing"); sleep(2); shot("town-fishing"); press("Begin"); waitDeeds(before + 1); XCTAssertEqual(label("realmSaid"), "learn"); sleep(1); shot("town-learns"); press("Close"); sleep(1)
        print("shadows on this iPad: \(label("realmShade"))")
        press("Map"); sleep(7); shot("town-map")
        press("Leave")
        wait("kingdomEnter", timeout: 20)
    }

    /// The scouts have found a village, the army stands before it, and he gives his word.
    func testAVillageIsTaken() throws {
        try town(days: 9, more: [(200, ["k": "learn", "skill": "scouts", "st": 0]), (70, ["k": "scout", "region": "westwood", "c": 3, "st": 0]), (30, ["k": "march", "region": "westwood", "men": [String](), "st": 0])])
        launch(extra: ["-seedDemo", "-busyToday"])
        openAchievements()
        waitLabel("kingdomName", equals: "Al Nahda", timeout: 20)
        tap("kingdomEnter")
        waitState("open", timeout: 420)
        sleep(6)
        putSheetsAway()
        shot("village-waits")
        let waits = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Pine Hill")).firstMatch
        XCTAssertTrue(waits.waitForExistence(timeout: 20), "the army does not wait")
        // a busy simulator loses a touch now and then; he would press again too
        for _ in 0..<3 where !button("Go to them").exists { waits.tap(); sleep(4) }
        shot("village-sheet")
        press("Go to them")
        sleep(6)
        shot("village-rows")
        // his adviser may have a word to say first
        let won = button("Now it is yours"), on = button("Go on anyway")
        press("Attack!")
        for _ in 0..<5 { sleep(4); if on.exists { shot("village-adviser"); on.tap() } else if button("Attack!").exists, button("Attack!").isHittable { button("Attack!").tap() } else { break } }
        shot("village-battle")
        XCTAssertTrue(won.waitForExistence(timeout: 120), "it is his")
        sleep(1)
        shot("village-won")
        // a battle can bring a medal, which is written down right behind it
        XCTAssertTrue(["fight", "medal"].contains(label("realmSaid")), label("realmSaid"))
        won.tap()
        sleep(2)
        shot("village-mine")
        press("Visit")
        sleep(6)
        shot("village-seen")
        press("Map")
        sleep(7)
        shot("village-map")
        press("Leave")
        wait("kingdomEnter", timeout: 20)
    }

    /// An ordinary day on which he has not studied yet: the gates are closed, and they show the way to studying.
    func testTheGatesAreClosed() throws {
        try town(days: 5)
        launch(extra: ["-seedDemo", "-idleToday"], language: "ar")
        openAchievements()
        waitLabel("kingdomName", equals: "Al Nahda", timeout: 20)
        wait("kingdomGate", timeout: 20)
        shot("gate-card-ar")
        tap("kingdomEnter")
        waitState("gate")
        sleep(3)
        shot("gate-ar")
        press("إغلاق")
        wait("kingdomEnter", timeout: 20)
        tap("kingdomEnter")
        waitState("gate")
        sleep(2)
        press("ذاكر الآن")
        // straight to the first page, where studying begins
        wait("dayStart", timeout: 20)
        XCTAssertFalse(el("kingdom").exists)
        shot("gate-to-study")
    }
}
