import XCTest
import SwiftUI
@testable import SlidePace

/// The books about weeks, months and years.
@MainActor
final class ReviewTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var subjects: [Subject] = []

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("re-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "re-\(UUID().uuidString)")!)
        subjects = ["Pathology", "Microbiology", "Pharmacology", "Clinical Skills", "Public Health"].enumerated().map { store.addSubject(name: $1, colorIndex: [0, 5, 3, 4, 6][$0], secondsPerSlide: 240) }
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir); Lang.code = "en" }

    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Double = 12) -> Date { AppCalendar.current.date(from: DateComponents(year: y, month: m, day: d))!.addingTimeInterval(h * 3600) }

    func study(_ start: Date, _ minutes: Double, _ s: Int, file: String = "", slides: Int? = nil, stops: [(Double, Double, String?)] = [], way: String? = nil, note: String = "") {
        var at = start, before = 0.0, l: [StudyPause] = []
        for p in stops { at = at.addingTimeInterval((p.0 - before) * 60); l.append(StudyPause(start: at, seconds: p.1 * 60, after: p.0 * 60, reason: p.2)); at = at.addingTimeInterval(p.1 * 60); before = p.0 }
        var x = StudySession(subjectID: subjects[s].id, subjectName: subjects[s].name, fileName: file, startedAt: start, endedAt: at.addingTimeInterval((minutes - before) * 60), activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch, note: note)
        x.pauses = l; x.pagesDone = slides; x.method = way
        store.addSession(x)
    }

    func testPeriods() {
        // Monday 21 December 2026 to Sunday 27 December: week 52
        let w = ReviewPeriod(.week, containing: at(2026, 12, 25))
        XCTAssertEqual(w.start, at(2026, 12, 21, 0)); XCTAssertEqual(w.end, at(2026, 12, 28, 0)); XCTAssertEqual(w.number, 52); XCTAssertEqual(w.days, 7)
        XCTAssertEqual(w.id, "week-2026-12-21"); XCTAssertEqual(ReviewPeriod(id: w.id), w); XCTAssertEqual(w.title, "Week 52"); XCTAssertEqual(w.dates, "21 – 27 December 2026")
        XCTAssertEqual(w.previous.end, w.start); XCTAssertEqual(w.next.start, w.end)
        XCTAssertFalse(w.isOver(at(2026, 12, 27, 23.9))); XCTAssertTrue(w.isOver(at(2026, 12, 28, 0)))
        // the week belongs to the year that has most of it
        let turn = ReviewPeriod(.week, containing: at(2027, 1, 2))
        XCTAssertEqual(turn.number, 53); XCTAssertEqual(turn.year, 2026)
        let m = ReviewPeriod(.month, containing: at(2026, 12, 25)), y = ReviewPeriod(.year, containing: at(2026, 12, 25))
        XCTAssertEqual(m.title, "December"); XCTAssertEqual(m.dates, "2026"); XCTAssertEqual(m.days, 31); XCTAssertEqual(y.title, "2026"); XCTAssertEqual(y.days, 365); XCTAssertEqual(ReviewPeriod(id: y.id), y)
        AppCalendar.weekStart = 1
        XCTAssertEqual(ReviewPeriod(.week, containing: at(2026, 12, 25)), w, "a book's week begins on Monday whatever the app's week is")
        AppCalendar.weekStart = 2
        XCTAssertNil(ReviewPeriod(id: "week-")); XCTAssertNil(ReviewPeriod(id: "day-2026-12-21"))
    }

    func testTheNumbers() throws {
        study(at(2026, 12, 15, 10), 120, 0, slides: 30)                                                     // the week before
        for d in 8...13 { study(at(2026, 12, d, 9), 60, 1) }                                                 // something to beat
        study(at(2026, 12, 21, 9), 90, 0, file: "Shock", slides: 30, stops: [(40, 10, "messages")])
        study(at(2026, 12, 22, 20), 180, 0, file: "Neoplasia", slides: 60, way: "reading,questions", note: "Ask about grading")
        study(at(2026, 12, 23, 23), 120, 1, file: "Virus", slides: 20)                                       // past midnight: an hour belongs to Thursday
        store.addCoffee(id: UUID(), at: at(2026, 12, 22, 8)); store.addCoffee(id: UUID(), at: at(2026, 12, 22, 14)); store.addCoffee(id: UUID(), at: at(2026, 12, 24, 14))
        let now = at(2026, 12, 28, 8), r = store.review(ReviewPeriod(.week, containing: at(2026, 12, 25)), now: now)
        XCTAssertEqual(r.seconds, 390 * 60, accuracy: 1); XCTAssertEqual(r.before, 120 * 60, accuracy: 1); XCTAssertEqual(r.sessions, 3); XCTAssertEqual(r.slides, 110); XCTAssertEqual(r.studied, 4); XCTAssertEqual(r.past, 7)
        XCTAssertEqual(r.best?.date, at(2026, 12, 22, 0)); XCTAssertEqual(r.best?.seconds ?? 0, 180 * 60, accuracy: 1)
        XCTAssertEqual(r.subjects.map(\.name), ["Pathology", "Microbiology"]); XCTAssertEqual(r.subjects[0].before, 120 * 60, accuracy: 1)
        XCTAssertEqual(r.days[2].seconds, 3600, accuracy: 1); XCTAssertEqual(r.days[3].seconds, 3600, accuracy: 1)
        XCTAssertEqual(r.peak, 20); XCTAssertEqual(r.longest?.seconds ?? 0, 180 * 60, accuracy: 0.1); XCTAssertEqual(r.stops.lost, 600, accuracy: 0.1)
        XCTAssertEqual(r.cups, 3); XCTAssertEqual(r.streak, 4); XCTAssertEqual(r.ways.map(\.way.name), ["reading", "questions"]); XCTAssertEqual(r.words.map(\.text), ["Ask about grading"])
        XCTAssertTrue(r.records.contains { $0.picture == "trophy" }); XCTAssertFalse(r.soFar)
        XCTAssertEqual(r.pace ?? 0, (270.0 * 60 / 90) / 240 - 1, accuracy: 0.001)
        // while it is still on, it is compared with the same stretch of the week before
        let half = store.review(ReviewPeriod(.week, containing: at(2026, 12, 21)), now: at(2026, 12, 21, 12))
        XCTAssertTrue(half.soFar); XCTAssertEqual(half.before, 0); XCTAssertEqual(half.past, 1)
        // stories: something to put on top, no story twice, and four small ads at most
        let s = r.stories
        XCTAssertGreaterThanOrEqual(s.count, 5); XCTAssertEqual(Set(s.map(\.head)).count, s.count); XCTAssertEqual(s.map(\.weight), s.map(\.weight).sorted(by: >)); XCTAssertLessThanOrEqual(r.ads.count, 4)
        XCTAssertEqual(s[0].head, "Tuesday breaks every record")
        for x in s { XCTAssertFalse(x.text.contains("%@"), x.text); XCTAssertNotNil(ArtFiles.image(x.picture, pixel: false), x.picture) }
        // nothing at all
        let empty = store.review(ReviewPeriod(.week, containing: at(2026, 6, 1)), now: now)
        XCTAssertTrue(empty.isEmpty); XCTAssertEqual(empty.stories.count, 1)
        XCTAssertEqual(ReviewPeriod.all(.week, store: store, now: now).map(\.id), ["week-2026-12-21", "week-2026-12-14", "week-2026-12-07"])
        XCTAssertEqual(ReviewPeriod.all(.month, store: store, now: now).count, 1)
        XCTAssertEqual(ReviewPeriod.all(.month, store: store, now: now).map { store.review($0, now: now).parts.count }, [5])
    }

    func testTheBells() {
        for d in 21...25 { study(at(2026, 12, d, 9), 60, d % 2) }
        settings.ownerName = "Sara"
        let l = ReviewBell.rings(store: store, settings: settings, now: at(2026, 12, 25, 20))
        XCTAssertEqual(l.map(\.book), ["week-2026-12-21", "month-2026-12-01", "year-2026-01-01"])
        XCTAssertEqual(l.map(\.date), [at(2026, 12, 28, 9), at(2027, 1, 1, 9).addingTimeInterval(300), at(2027, 1, 1, 9).addingTimeInterval(600)])
        XCTAssertEqual(l[0].title, "Sara, your week is ready to read"); XCTAssertEqual(l[0].body, "5h, most of it Microbiology. Monday was the best day. Open the book.")
        // early on Monday, before it rang
        XCTAssertTrue(ReviewBell.rings(store: store, settings: settings, now: at(2026, 12, 28, 7)).contains { $0.book == "week-2026-12-21" })
        settings.readBooks = ["week-2026-12-21"]
        XCTAssertFalse(ReviewBell.rings(store: store, settings: settings, now: at(2026, 12, 28, 7)).contains { $0.book == "week-2026-12-21" }, "you have read it already")
        settings.reviewOn = false
        XCTAssertEqual(ReviewBell.rings(store: store, settings: settings, now: at(2026, 12, 25, 20)), [])
        settings.readBooks = []
        XCTAssertEqual(store.freshBook(settings: settings, now: at(2026, 12, 28, 10))?.id, "week-2026-12-21"); XCTAssertNil(store.freshBook(settings: settings, now: at(2026, 12, 26)))
        XCTAssertEqual(store.freshBook(settings: settings, now: at(2027, 1, 1, 10))?.id, "year-2026-01-01")
    }

    func testCoversAreKeptAndNeighboursDiffer() {
        study(at(2026, 12, 1), 60, 0); study(at(2026, 12, 25), 60, 0)
        let l = ReviewPeriod.all(.week, store: store, now: at(2026, 12, 26))
        for p in l.reversed() { Covers.keep(p, settings: settings) }
        XCTAssertEqual(settings.bookCovers.count, l.count)
        for (a, b) in zip(l, l.dropFirst()) { XCTAssertNotEqual(settings.bookCovers[a.id], settings.bookCovers[b.id]) }
        let was = settings.bookCovers[l[0].id]
        Covers.keep(l[0], settings: settings); XCTAssertEqual(settings.bookCovers[l[0].id], was)
        settings.bookCovers[l[0].id] = "gone"; XCTAssertNotEqual(Covers.theme(for: l[0], settings: settings).id, "gone", "a cover that no longer exists is replaced")
    }

    /// Every page of a week, a month and a year, in both languages, printed and kept as pictures.
    func testEveryPageIsPrinted() throws {
        let c = store.addCommittee(name: "304", examDate: at(2027, 1, 22))
        var seed: UInt64 = 7
        func dice() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
        let files = [["Hemodynamics 2", "Shock", "Amyloidosis", "Neoplasia 1"], ["Enterobacteria", "Mycobacteria", "Viruses"], ["Beta blockers", "Diuretics"], ["Taking a history"], ["Epidemiology 1"]]
        for back in 0..<110 {
            let day = at(2026, 12, 27, 0).addingTimeInterval(-Double(back) * 86400)
            guard dice() > 0.12 else { continue }
            var h = 8.5 + dice() * 2
            for _ in 0..<Int(1 + dice() * 4) {
                let s = min(4, Int(dice() * dice() * 5.4)), minutes = 30 + (dice() * 11).rounded() * 10, file = files[s][Int(dice() * Double(files[s].count))]
                study(day.addingTimeInterval(h * 3600), minutes, s, file: file, slides: Int(minutes / (2.5 + dice() * 2)), stops: dice() < 0.6 ? [(minutes * 0.45, 3 + dice() * 14, ["messages", "prayer", "scrolling", "coffee", nil][Int(dice() * 5)])] : [], way: ["reading", "questions", "reading,questions", "flashcards"][Int(dice() * 4)],
                      note: dice() < 0.1 ? "Ask about the difference between transudate and exudate." : "")
                h += minutes / 60 + 0.4 + dice() * 3
                if h > 22 { break }
            }
            for _ in 0..<Int(dice() * 3.4) { store.addCoffee(id: UUID(), at: day.addingTimeInterval((8 + dice() * 12) * 3600)) }
        }
        for (i, (s, n)) in [(0, "Hemodynamics 2"), (0, "Shock"), (0, "Amyloidosis"), (1, "Enterobacteria"), (1, "Mycobacteria"), (2, "Beta blockers"), (2, "Diuretics"), (3, "Taking a history"), (4, "Epidemiology 1")].enumerated() {
            if let p = store.addLesson(subjectID: subjects[s].id, committeeID: c.id, name: n, pages: 30) { store.setLessonDone(p.id, done: true, at: at(2026, 12, 21 + i % 7, 18)) }
        }
        for (d, n) in [(28, 3), (29, 2), (30, 4), (31, 1)] { for k in 0..<n { if var p = store.addLesson(subjectID: subjects[k % 5].id, committeeID: c.id, name: "Lecture \(d)-\(k)", pages: 30) { p.day = "2026-12-\(d)"; p.scheduled = true; store.updateLesson(p) } } }
        store.achievements = [("home-25", 23), ("noon-4", 24), ("bell-180", 22), ("dawn-7", 26)].map { UnlockedAchievement(key: $0.0, date: at(2026, 12, $0.1)) }
        settings.ownerName = "Sara"
        let now = at(2026, 12, 28, 9)
        for (language, kinds) in [("en", ReviewPeriod.Kind.allCases), ("ar", [.week])] {
            Lang.code = language
            if language == "ar" { settings.ownerName = "سارة" }
            for kind in kinds {
                let p = ReviewPeriod(kind, containing: at(2026, 12, 25)), book = BookContent(period: p, store: store, settings: settings, now: now), printer = BookPrinter(book)
                XCTAssertEqual(book.pages.count % 2, 0, "\(kind): every spread has two pages"); XCTAssertEqual(Set(book.pages).count, book.pages.count)
                func keep(_ i: UIImage, _ name: String) { let a = XCTAttachment(image: i, quality: .medium); a.name = "book-\(language)-\(kind.rawValue)-\(name)"; a.lifetime = .keepAlways; add(a) }
                keep(BookPrinter.cover(p, name: settings.ownerName, world: book.world, scale: 1), "00-cover")
                let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
                for i in stride(from: 0, to: book.pages.count, by: 2) {
                    let first = printer.print(i, scale: 1.25), second = printer.print(i + 1, scale: 1.25)
                    XCTAssertEqual(first.size, Print.size); XCTAssertEqual(second.size, Print.size)
                    let left = language == "ar" ? second : first, right = language == "ar" ? first : second
                    keep(UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 1000), format: f).image { _ in left.draw(in: CGRect(x: 0, y: 0, width: 750, height: 1000)); right.draw(in: CGRect(x: 750, y: 0, width: 750, height: 1000)) }, String(format: "%02d-%@-%@", i + 1, book.pages[i].rawValue, book.pages[i + 1].rawValue))
                }
                keep(printer.story(), "99-story")
            }
        }
        // almost nothing to tell: still a proper book
        Lang.code = "en"
        let bare = Store(directory: dir.appendingPathComponent("bare"), exportURL: nil), s = bare.addSubject(name: "Pathology", colorIndex: 0, secondsPerSlide: 300)
        bare.addSession(StudySession(subjectID: s.id, subjectName: s.name, fileName: "", startedAt: at(2026, 12, 22, 9), endedAt: at(2026, 12, 22, 9.5), activeSeconds: 1800, laps: [], targetSeconds: 300, mode: .stopwatch))
        settings.ownerName = ""
        let small = BookPrinter(BookContent(period: ReviewPeriod(.week, containing: at(2026, 12, 22)), store: bare, settings: settings, now: now))
        XCTAssertEqual(small.content.pages.count % 2, 0)
        for i in small.content.pages.indices { XCTAssertEqual(small.print(i, scale: 0.5).size, Print.size) }
        XCTAssertNotNil(small.file(page: 1)); XCTAssertNotNil(small.file(spread: 0)); XCTAssertNotNil(small.fileOfStory())
        let done = expectation(description: "the PDF")
        Task { let u = await small.fileOfAll { _ in }; XCTAssertEqual(u?.pathExtension, "pdf"); XCTAssertGreaterThan((try? Data(contentsOf: u!).count) ?? 0, 50_000); done.fulfill() }
        wait(for: [done], timeout: 60)
    }
}
