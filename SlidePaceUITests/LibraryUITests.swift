import XCTest

/// The library with a real finger: a book is taken from the shelf, opened by its cover, leafed through and put back.
final class LibraryUITests: SlidePaceUITestCase {

    override func setUp() {
        super.setUp()
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    private func waitState(_ s: String, timeout: TimeInterval = 120, line: UInt = #line) { waitLabel("libraryState", contains: s, timeout: timeout, line: line) }
    private func at(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    /// A button of the page, by what it is called.
    private func press(_ title: String, line: UInt = #line) {
        let b = app.webViews.buttons[title].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 20), "no button '\(title)'", line: line)
        b.tap()
    }

    /// Takes the newest book off the shelf. On a very slow Mac a tap is lost, or lasts so long that the page holds it for the finger that arranges the shelves: then once more, as anybody would.
    private func takeBook(_ p: [Double], line: UInt = #line) {
        for _ in 0..<3 {
            at(p[0], p[1]).tap()
            let end = Date().addingTimeInterval(40)
            while Date() < end { if label("libraryState").contains("closed 2026-12") { return }; sleep(1) }
            let done = app.webViews.buttons["Done"].firstMatch
            if done.exists, done.isHittable { done.tap(); sleep(3) }
        }
        waitState("closed 2026-12", line: line)
    }

    /// A closed book in his hand comes to rest after a while. The page must hear the finger then as well as before.
    func testABookAtRest() {
        launch(extra: ["-seedDemo", "-demoStops"])
        tap("libraryButton")
        waitState("shelf", timeout: 300)
        let p = label("libraryBook").split(separator: " ").compactMap { Double($0) }
        guard p.count == 2 else { XCTFail(label("libraryBook")); return }
        takeBook(p)
        sleep(100)
        shot("library-at-rest")
        press("Back on the shelf")
        waitState("shelf", timeout: 90)
    }

    func testABookFromTheShelfAndBack() {
        launch(extra: ["-seedDemo", "-demoStops"])
        shot("home-with-library")
        tap("libraryButton")
        waitState("shelf", timeout: 300)
        sleep(2)
        shot("library-shelf")
        // where the newest book stands is told by the page
        let p = label("libraryBook").split(separator: " ").compactMap { Double($0) }
        XCTAssertEqual(p.count, 2, label("libraryBook"))
        guard p.count == 2 else { return }
        takeBook(p)
        waitLabel("librarySound", equals: "pull", timeout: 5)
        sleep(1)
        shot("library-closed")
        // the cover is opened with the finger
        at(0.68, 0.5).press(forDuration: 0.05, thenDragTo: at(0.30, 0.5), withVelocity: 700, thenHoldForDuration: 0)
        waitState("open 2026-12 0")
        sleep(2)
        shot("library-open")
        at(0.90, 0.6).press(forDuration: 0.05, thenDragTo: at(0.25, 0.55), withVelocity: 900, thenHoldForDuration: 0)
        waitState("open 2026-12 1")
        sleep(2)
        shot("library-title")
        // a tap on the edge turns too, and back
        at(0.94, 0.5).tap(); waitState("open 2026-12 2")
        sleep(3); shot("library-contents")
        at(0.94, 0.5).tap(); waitState("open 2026-12 3")
        sleep(3); shot("library-sky")
        at(0.06, 0.5).tap(); waitState("open 2026-12 2")
        // the chapters
        press("Chapter Three"); waitState("open 2026-12 ", timeout: 60)
        sleep(6); shot("library-chapter")
        at(0.94, 0.5).tap(); sleep(8); shot("library-mountains")
        // giving it away
        press("Share"); sleep(1); shot("library-share")
        press("These two pages")
        waitLabel("libraryShared", contains: ".jpg", timeout: 150)
        XCTAssertFalse(label("librarySaid").hasPrefix("error"), label("librarySaid"))
        sleep(3)
        shot("library-share-sheet")
        at(0.5, 0.03).tap(); sleep(2)
        press("Close the book"); waitState("closed 2026-12", timeout: 60)
        press("Back on the shelf"); waitState("shelf", timeout: 60)
        sleep(1)
        // a month that has not begun only shows itself
        at(p[0] + 0.12, p[1]).tap()
        waitState("later 2027-", timeout: 20)
        press("Leave the library")
        wait("dayStart", timeout: 12)
    }

    func testTheCoversAndTheSwitchesInSettings() {
        launch(extra: ["-seedDemo"])
        tap("settingsButton")
        wait("reviewToggle")
        XCTAssertEqual(toggleSwitch("reviewToggle"), "0")
        waitGone("reviewHour")
        XCTAssertEqual(toggleSwitch("reviewToggle"), "1")
        wait("reviewHour")
        type(into: "ownerName", "Sara\n")
        tap("settingsCovers")
        wait("cover-2026-12"); wait("cover-2027-01")
        sleep(1)
        shot("library-covers")
        tap("cover-2026-12")
        XCTAssertTrue(app.buttons["Choose a picture"].firstMatch.waitForExistence(timeout: 5))
        dismissDialog(cancelTitle: "Cancel")
        goBack()
        tap("settingsLibrary")
        waitState("shelf", timeout: 300)
        press("Leave the library")
        wait("settingsLibrary", timeout: 12)
    }

    /// A book beside the lectures: its card, its picture, reading in it, and closing it again.
    func testABookHeReads() {
        launch(extra: ["-seedDemo"])
        let row = el("homeAddBook")
        for _ in 0..<12 where !row.isHittable { app.swipeUp() }
        shot("home-reading-empty")
        row.tap()
        waitState("craft", timeout: 240)
        sleep(2)
        shot("book-card")
        let title = app.webViews.textFields["Title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 20))
        // without a title nothing is put on the shelf
        press("Put it on the shelf"); sleep(2)
        waitState("craft")
        title.tap(); title.typeText("The Old Man\n")
        app.typeText("Hemingway\n"); app.typeText("127\n")
        sleep(1)
        press("One picture"); waitLabel("librarySaid", equals: "copied", timeout: 10)
        press("Paste")
        // one picture with back, spine and front on it: they are found by themselves
        let cut = app.webViews.staticTexts["Front, spine and back are on the book. Pull a corner if a frame does not fit."].firstMatch
        if !cut.waitForExistence(timeout: 60) { shot("book-card-without-picture"); XCTFail("the picture did not arrive: \(label("libraryState")), \(label("librarySaid"))") }
        sleep(2)
        shot("book-card-picture")
        // looked at from behind, and from the side
        press("Back"); sleep(2); shot("book-card-back")
        press("Spine"); sleep(2); shot("book-card-spine")
        press("Front"); sleep(2)
        press("Put it on the shelf")
        waitLabel("librarySaid", equals: "book The Old Man", timeout: 60)
        waitState("shelf", timeout: 60)
        sleep(2)
        shot("books-shelf")
        let p = label("libraryBook").split(separator: " ").compactMap { Double($0) }
        guard p.count == 2 else { XCTFail(label("libraryBook")); return }
        at(p[0], p[1]).tap()
        waitState("closed", timeout: 60)
        sleep(2)
        shot("book-in-hand")
        press("Read now")
        sleep(3)
        shot("reading-start-first")

        // sitting down with it
        wait("readingTitle", timeout: 20); waitLabel("readingTitle", equals: "The Old Man")
        shot("reading-start")
        let up = app.staticTexts["The clock counts up until you close the book."].firstMatch
        XCTAssertTrue(up.waitForExistence(timeout: 6))
        app.segmentedControls["readingClock"].firstMatch.buttons["Count down"].tap(); XCTAssertTrue(up.waitForNonExistence(timeout: 8))
        tap("length-25")
        shot("reading-start-down")
        app.segmentedControls["readingClock"].firstMatch.buttons["Count up"].tap(); XCTAssertTrue(up.waitForExistence(timeout: 8))
        type(into: "readingFrom", "5", clear: true)
        for _ in 0..<3 { tap("readingStart"); if el("timerLabel").waitForExistence(timeout: 6) { break } }
        waitLabel("sessionSubject", equals: "The Old Man"); waitLabel("dialStatus", contains: "eading"); waitLabel("readingWhere", contains: "5")
        XCTAssertFalse(el("nowBar").exists, "there are no files to finish"); XCTAssertFalse(el("sessionMethod").exists)
        shot("reading")
        tap("pauseButton"); wait("pausePanel"); tap("pauseButton"); waitGone("pausePanel")
        sleep(2)
        tap("endButton")
        wait("readingTime", timeout: 10); wait("pageSlider")
        tap("pagePlus"); tap("pagePlus")
        XCTAssertEqual(el("pageField").value as? String, "7")
        tap("pageMinus"); XCTAssertEqual(el("pageField").value as? String, "6")
        shot("reading-end")
        _ = toggleSwitch("readingFinished"); wait("star-4"); tap("star-4"); shot("reading-finished"); _ = toggleSwitch("readingFinished"); waitGone("star-4")
        type(into: "readingNote", "He was an old man who fished alone.")
        tap("keepReading"); waitGone("readingTime"); wait("timerLabel")
        tap("endButton"); wait("readingTime", timeout: 10); tap("pagePlus")
        tap("saveReading")
        wait("dayStart", timeout: 15)

        // on the home screen, and back in the library
        let go = el("homeReadNow")
        for _ in 0..<12 where !go.isHittable { app.swipeUp() }
        waitLabel("homeReadNow", contains: "Go on reading")
        shot("home-reading")
        tap("homeBook")
        waitState("closed", timeout: 240)
        sleep(2)
        shot("book-again")
        // its card once more: off the shelf, asked twice
        press("Change this book"); waitState("craft", timeout: 60); sleep(2)
        press("Take it off the shelf"); press("Press once more to take it off")
        waitLabel("librarySaid", equals: "away", timeout: 30); waitState("shelf", timeout: 60)
        press("Leave the library")
        wait("dayStart", timeout: 12)
    }

    /// Everything on the shelves is his to arrange: a finger that rests on a book takes it, and it stays where it was put.
    func testAFingerArrangesTheShelves() {
        launch(extra: ["-seedDemo"])
        tap("libraryButton")
        waitState("shelf", timeout: 300); sleep(2)
        let p = label("libraryBook").split(separator: " ").compactMap { Double($0) }
        guard p.count == 2 else { XCTFail(label("libraryBook")); return }
        at(p[0], p[1]).press(forDuration: 1.1, thenDragTo: at(p[0] + 0.22, p[1]), withVelocity: 260, thenHoldForDuration: 0.6)
        waitLabel("librarySaid", contains: "places", timeout: 20)
        XCTAssertTrue(app.webViews.buttons["Done"].firstMatch.waitForExistence(timeout: 8), "it goes on until he says so")
        sleep(2); shot("arranging")
        // what he has won lies in the drawer: one is pulled out onto a shelf
        let won = app.webViews.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'thing-'")).firstMatch
        if won.waitForExistence(timeout: 5), won.isHittable {
            won.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(forDuration: 0.1, thenDragTo: at(0.62, 0.42), withVelocity: 420, thenHoldForDuration: 0.5)
            sleep(2); shot("arranging-won")
        }
        press("Done"); sleep(2); shot("arranged")
        press("Leave the library"); wait("dayStart", timeout: 12)
        // and there it still stands
        tap("libraryButton"); waitState("shelf", timeout: 300); sleep(2)
        let q = label("libraryBook").split(separator: " ").compactMap { Double($0) }
        shot("arranged-again")
        guard q.count == 2 else { XCTFail(label("libraryBook")); return }
        XCTAssertGreaterThan(q[0] - p[0], 0.08, "it stays where it was put")
        press("Leave the library"); wait("dayStart", timeout: 12)
    }

    /// The way in, once with doors and lamps.
    func testTheDoors() {
        launch(extra: ["-seedDemo", "-libraryGate"])
        tap("libraryButton")
        for i in 0..<5 { sleep(2); shot("doors-\(i)") }
        waitState("shelf", timeout: 300)
        waitLabel("librarySound", equals: "door", timeout: 5)
        press("Books I read"); sleep(4); waitState("shelf"); shot("books-shelf-empty")
        press("The months"); sleep(4); waitState("shelf")
        press("Leave the library"); wait("dayStart", timeout: 12)
    }
}
