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

    func testABookFromTheShelfAndBack() {
        launch(extra: ["-seedDemo", "-demoStops"])
        shot("home-with-library")
        tap("libraryButton")
        waitState("shelf", timeout: 240)
        sleep(2)
        shot("library-shelf")
        // where the newest book stands is told by the page
        let p = label("libraryBook").split(separator: " ").compactMap { Double($0) }
        XCTAssertEqual(p.count, 2, label("libraryBook"))
        guard p.count == 2 else { return }
        at(p[0], p[1]).tap()
        waitState("closed 2026-12")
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
        waitLabel("libraryShared", contains: ".jpg", timeout: 60)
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
        waitState("shelf", timeout: 240)
        press("Leave the library")
        wait("settingsLibrary", timeout: 12)
    }
}
