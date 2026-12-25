import XCTest

/// The shelf and the books: opening, turning, sharing, covers.
final class BooksUITests: SlidePaceUITestCase {

    private func closeShare() {
        let named = [app.buttons["header.closeButton"], app.navigationBars["UIActivityContentView"].buttons["Close"], app.buttons["Close"]].first { $0.waitForExistence(timeout: 3) && $0.isHittable }
        if let named { named.tap() }
        if app.otherElements["ActivityListView"].exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))) }
        waitLabel("bookFiles", equals: "-", timeout: 10)
    }

    func testReadingABook() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(extra: ["-seedDemo", "-demoStops", "-liveWorld"])
        shot("home-books")
        tap("homeBooks")
        let weeks = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'book-week-'"))
        XCTAssertTrue(weeks.firstMatch.waitForExistence(timeout: 10)); XCTAssertGreaterThan(weeks.count, 2)
        sleep(2)
        shot("shelf")
        // last week's
        weeks.element(boundBy: 1).tap()
        waitLabel("bookState", equals: "open", timeout: 20)
        let count = Int(label("bookCount")) ?? 0
        XCTAssertGreaterThanOrEqual(count, 14); XCTAssertEqual(count % 2, 0)
        sleep(1)
        shot("book-01")
        XCTAssertFalse(el("bookBack").isEnabled)
        for i in stride(from: 2, to: count, by: 2) {
            tap("bookNext"); waitLabel("bookIndex", equals: "\(i)")
            sleep(2)
            shot(String(format: "book-%02d", i + 1))
        }
        XCTAssertFalse(el("bookNext").isEnabled)
        tap("bookBack"); waitLabel("bookIndex", equals: "\(count - 4)")
        sleep(1)
        // with a finger, both ways
        let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.6)), right = app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.6))
        left.press(forDuration: 0.05, thenDragTo: right); waitLabel("bookIndex", equals: "\(count - 6)", timeout: 10)
        sleep(1)
        right.press(forDuration: 0.05, thenDragTo: left); waitLabel("bookIndex", equals: "\(count - 4)", timeout: 10)
        sleep(1)

        for (id, title, part) in [("sharePage", "This page", "page"), ("shareSpread", "Both pages", "pages"), ("shareStory", "One picture for a story", "story"), ("shareBook", "The whole book (PDF)", ".pdf")] {
            tap("bookShare"); tapButton(id: id, title: title)
            waitLabel("bookFiles", contains: part, timeout: 60)
            sleep(1)
            shot("share-\(id)")
            closeShare()
        }
        tap("bookShare"); tapButton(id: "bookCover", title: "Another cover")
        wait("cover-arena"); shot("covers"); tap("cover-arena"); waitGone("cover-arena")
        waitLabel("bookState", equals: "open", timeout: 20)
        tap("bookClose"); waitGone("bookClose", timeout: 12)
        sleep(1)
        shot("shelf-after")
        // a month and a year
        for kind in ["month", "year"] {
            let b = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'book-\(kind)-'")).firstMatch
            for _ in 0..<4 where !b.isHittable { app.scrollViews.firstMatch.swipeUp() }
            b.tap()
            waitLabel("bookState", equals: "open", timeout: 25)
            tap("bookNext"); sleep(2); tap("bookNext"); sleep(2)
            shot("book-\(kind)")
            tap("bookClose"); waitGone("bookClose", timeout: 12)
        }
    }

    /// Turned upright there is one page at a time; the settings say when and to whom.
    func testUprightAndSettings() {
        launch(extra: ["-seedDemo", "-demoStops"])
        tap("settingsButton")
        wait("reviewToggle"); type(into: "ownerName", "Sara\n")
        XCTAssertEqual(toggleSwitch("reviewToggle"), "0"); waitGone("reviewHour"); XCTAssertEqual(toggleSwitch("reviewToggle"), "1"); wait("reviewHour")
        shot("settings-books")
        tap("settingsShelf")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'book-week-'")).firstMatch.tap()
        waitLabel("bookState", equals: "open", timeout: 20)
        shot("book-upright-1")
        tap("bookNext"); waitLabel("bookIndex", equals: "1"); sleep(2); shot("book-upright-2")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(3)
        waitLabel("bookIndex", equals: "0"); shot("book-turned")
        tap("bookClose"); waitGone("bookClose", timeout: 12)
    }
}
