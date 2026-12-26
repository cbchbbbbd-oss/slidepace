import SwiftUI
import UIKit
import XCTest
@testable import SlidePace

/// Books beside the lectures: their cards, the hours with them, and that neither ever gets into the study hours or gets lost.
@MainActor
final class ReadingTests: XCTestCase {
    private var dir: URL!
    private var store: Store!
    private var settings: AppSettings!
    private var written: [UUID] = []

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("reading-\(UUID().uuidString)")
        store = Store(directory: dir)
        settings = AppSettings(defaults: UserDefaults(suiteName: "reading-\(UUID().uuidString)")!)
        written = []
    }
    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: dir)
        for id in written { for s in BookPictures.Side.allCases { try? FileManager.default.removeItem(at: BookPictures.file(id, s)) } }
    }

    private func book(_ title: String = "The Alchemist", pages: Int? = 208) -> Book { let b = Book(title: title, author: "Paulo Coelho", pages: pages); store.save(b); return b }
    private func picture(_ c: UIColor, _ size: CGSize = CGSize(width: 300, height: 450)) -> Data { UIGraphicsImageRenderer(size: size).jpegData(withCompressionQuality: 0.8) { x in c.setFill(); x.fill(CGRect(origin: .zero, size: size)) } }
    private func read(_ b: Book, from: Int? = nil, countdown: Int? = nil, _ t: FakeTime) -> SessionController { SessionController(reading: b, from: from, countdown: countdown, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false) }

    func testTheHoursGoToTheBookAndNowhereElse() throws {
        let t = FakeTime(), began = t.now(), b = book()
        store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        let subjects = store.subjects.count, awards = store.achievements.count
        let c = read(b, from: 12, t)
        XCTAssertTrue(c.engine.isStopwatch); XCTAssertEqual(c.stage.subject, "The Alchemist"); XCTAssertEqual(c.stage.place, "Reading"); XCTAssertTrue(c.engine.subject.isBook)
        t.advance(3600)
        c.togglePause(); t.advance(600); c.stopFor("prayer"); c.togglePause()
        c.park("The part about the desert"); t.advance(1800)
        let r = try XCTUnwrap(c.endReading(page: 60, note: "Go back to the crystal shop", syncAfter: false))
        XCTAssertEqual(r.seconds, 5400, accuracy: 0.01); XCTAssertEqual(r.startedAt, began); XCTAssertEqual(r.endedAt, began.addingTimeInterval(6000))
        XCTAssertEqual(r.from, 12); XCTAssertEqual(r.to, 60); XCTAssertEqual(r.pauses?.count, 1); XCTAssertEqual(r.pauses?.first?.reason, "prayer")
        XCTAssertTrue(r.note.hasPrefix("Go back to the crystal shop\n")); XCTAssertTrue(r.note.hasSuffix("The part about the desert"))
        // not a second of it is study time
        XCTAssertEqual(store.sessions, []); XCTAssertEqual(store.subjects.count, subjects, "a book never becomes a subject"); XCTAssertEqual(store.achievements.count, awards)
        XCTAssertEqual(store.todaySeconds(now: began), 0); XCTAssertEqual(store.pendingSync, [])
        XCTAssertEqual(store.readings, [r]); XCTAssertNil(store.book(b.id)?.done)
        XCTAssertNil(SessionController.current)
        let k = store.record(of: b.id)
        XCTAssertEqual(k.at, 60); XCTAssertEqual(k.pace ?? 0, 32, accuracy: 0.01); XCTAssertEqual(k.left(of: 208) ?? 0, 148.0 / 32 * 3600, accuracy: 0.1); XCTAssertEqual(k.sittings, 1); XCTAssertEqual(k.days, 1)
        XCTAssertNil(k.left(of: nil)); XCTAssertNil(BookRecord([]).at)
    }

    func testDownToTheBellAndToTheLastPage() throws {
        let t = FakeTime(), b = book(), c = read(b, from: 190, countdown: 1800, t)
        XCTAssertTrue(c.engine.isCountdown); XCTAssertEqual(c.engine.remaining, 1800, accuracy: 0.01)
        t.advance(1800); c.tick()
        XCTAssertTrue(c.engine.isComplete)
        let w = SessionController.words(for: Pomodoro.Bell(date: t.now(), kind: .end, round: 1), plan: nil, length: 1800, reading: true)
        XCTAssertEqual(w.title, "30m complete"); XCTAssertFalse(w.body.contains("studied"))
        c.endReading(page: 200, finished: true, rating: 5, words: " Follow your legend. ", syncAfter: false)
        let done = try XCTUnwrap(store.book(b.id))
        XCTAssertNotNil(done.done); XCTAssertEqual(done.rating, 5); XCTAssertEqual(done.words, "Follow your legend.")
        XCTAssertEqual(store.readings.first?.to, 208, "read to the end means the last page"); XCTAssertEqual(store.readings.first?.target, 1800)
        XCTAssertNil(store.readingNow, "it stands among the finished ones now")
        // read once more: the day it was finished stays
        let first = done.done, again = read(done, from: 1, t)
        t.advance(700)
        again.endReading(page: 20, finished: true, syncAfter: false)
        XCTAssertEqual(store.book(b.id)?.done, first); XCTAssertEqual(store.book(b.id)?.rating, 5); XCTAssertEqual(store.readings.count, 2)
    }

    func testAWrongTapIsNotWrittenDown() {
        let t = FakeTime(), c = read(book(), t)
        t.advance(20); XCTAssertTrue(c.canDiscard); c.discard()
        XCTAssertEqual(store.readings, []); XCTAssertNil(store.resumable)
        let d = read(book("Other"), t); t.advance(120); XCTAssertFalse(d.canDiscard); d.endReading(syncAfter: false); XCTAssertEqual(store.readings.count, 1); XCTAssertNil(store.readings[0].to)
    }

    /// The iPad closed the app in the middle of a chapter: it goes on where it was.
    func testItGoesOnAfterTheAppWasClosed() throws {
        let t = FakeTime(), b = book(), c = read(b, from: 40, t)
        t.advance(900); c.park("A thought")
        withExtendedLifetime(c) {}
        let later = Store(directory: dir), snap = try XCTUnwrap(later.resumable)
        XCTAssertEqual(snap.book, b.id); XCTAssertEqual(snap.fromPage, 40); XCTAssertEqual(later.sessions, [], "it is not saved as study time")
        let again = SessionController(resuming: snap, store: later, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        XCTAssertEqual(again.book?.id, b.id); XCTAssertEqual(again.fromPage, 40); XCTAssertTrue(again.engine.subject.isBook); XCTAssertEqual(again.jots.count, 1)
        t.advance(300)
        let r = try XCTUnwrap(again.endReading(page: 55, syncAfter: false))
        XCTAssertEqual(r.seconds, 1200, accuracy: 0.01); XCTAssertEqual(r.from, 40); XCTAssertEqual(later.sessions, [])
    }

    func testNothingOfItIsEverLost() throws {
        let t = FakeTime()
        var b = book()
        for i in 0..<3 { let c = read(b, from: i * 10 + 1, t); t.advance(1200); c.endReading(page: i * 10 + 11, syncAfter: false); t.advance(86400) }
        b.words = "x"; b.done = t.now(); b.changed = t.now()
        store.save(b)
        store.save(b)                                       // the same card again writes nothing
        let journal = try String(contentsOf: dir.appendingPathComponent("ledger.jsonl"), encoding: .utf8)
        XCTAssertEqual(journal.components(separatedBy: "\"book\":{").count - 1, 2); XCTAssertEqual(journal.components(separatedBy: "\"reading\":{").count - 1, 3)
        // even without its main file everything comes back from the journal
        try FileManager.default.removeItem(at: dir.appendingPathComponent("data.json"))
        let again = Store(directory: dir)
        XCTAssertEqual(again.readings.map(\.to), [11, 21, 31]); XCTAssertEqual(again.books.map(\.words), ["x"], "the newest card counts"); XCTAssertEqual(again.books[0].title, "The Alchemist")
        // off the shelf: the card and the hours stay in the records
        again.takeOff(b.id)
        XCTAssertEqual(again.shelf, []); XCTAssertEqual(again.books.count, 1); XCTAssertEqual(again.readings.count, 3)
        XCTAssertEqual(Store(directory: dir).shelf, []); XCTAssertEqual(Store(directory: dir).readings.count, 3)
    }

    func testTheBackupBringsThemBack() throws {
        let t = FakeTime(), b = book(), c = read(b, from: 1, t)
        t.advance(2400); c.endReading(page: 30, note: "n", syncAfter: false)
        let d = try store.backupData(settings: [:]), copy = try Store.decodeBackup(d), other = Store(directory: dir.appendingPathComponent("other"))
        let r = other.merge(copy)
        XCTAssertEqual(r.books, 1); XCTAssertEqual(r.readings, 1); XCTAssertEqual(other.books.map(\.title), ["The Alchemist"]); XCTAssertEqual(other.readings, store.readings)
        XCTAssertEqual(other.merge(copy).total, 0, "a second time brings nothing")
        // two devices, two cards: the newer one counts, whichever way they meet
        var here = b, there = b
        here.words = "older"; here.changed = b.changed.addingTimeInterval(10); store.save(here)
        there.words = "newer"; there.changed = b.changed.addingTimeInterval(20); other.save(there)
        store.merge(other.makeBackup(settings: [:])); XCTAssertEqual(store.book(b.id)?.words, "newer")
        other.merge(store.makeBackup(settings: [:])); XCTAssertEqual(other.book(b.id)?.words, "newer")
        // a backup from before there were books still opens
        var old = try JSONSerialization.jsonObject(with: d) as! [String: Any]
        old["books"] = nil; old["readings"] = nil
        XCTAssertNil(try Store.decodeBackup(JSONSerialization.data(withJSONObject: old)).books)
    }

    func testTimeIsSharedAcrossMidnight() {
        let cal = AppCalendar.current, midnight = cal.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000)), b = book()
        store.addReading(Reading(book: b.id, title: b.title, startedAt: midnight.addingTimeInterval(-1800), endedAt: midnight.addingTimeInterval(1800), seconds: 3000))
        XCTAssertEqual(store.readingToday(now: midnight.addingTimeInterval(3600)), 1500, accuracy: 0.01)
        XCTAssertEqual(store.readingToday(now: midnight.addingTimeInterval(-60)), 1500, accuracy: 0.01)
        XCTAssertEqual(store.readingSeconds(in: DateInterval(start: midnight.addingTimeInterval(-9000), duration: 3000)), 0)
    }

    /// The card, as the pages of the library fill it in.
    func testTheCardFromTheLibrary() throws {
        let desk = LibraryDesk(), id = UUID(), now = Date()
        desk.store = store
        written.append(id)
        let url = { (d: Data) in "data:image/jpeg;base64," + d.base64EncodedString() }
        func card(_ change: (inout [String: Any]) -> Void = { _ in }, _ rest: [String: Any] = [:]) -> [String: Any] {
            var b: [String: Any] = ["id": id.uuidString, "title": "  Moby Dick ", "author": "Herman Melville", "pages": 635, "cloth": "#1f4a3a", "emblem": "ship", "ratio": 0.667, "added": now.timeIntervalSince1970 * 1000, "done": NSNull(), "rating": 0, "words": ""]
            change(&b)
            return ["t": "book", "book": b].merging(rest) { $1 }
        }
        let b = try XCTUnwrap(desk.keepBook(card({ _ in }, ["front": url(picture(.red)), "spine": url(picture(.blue, CGSize(width: 40, height: 450)))])))
        XCTAssertEqual(b.title, "Moby Dick"); XCTAssertEqual(b.pages, 635); XCTAssertEqual(b.front, 1); XCTAssertEqual(b.spine, 1); XCTAssertNil(b.done)
        XCTAssertTrue(BookPictures.has(id, .front)); XCTAssertEqual(BookPictures.path(b, .front), "books/\(id.uuidString)-front.jpg?1"); XCTAssertFalse(BookPictures.lacks(b))
        XCTAssertNotNil(LibraryFiles.file("/books/\(id.uuidString)-front.jpg")); XCTAssertNil(LibraryFiles.file("/books/../Info.plist"))
        // only the title: the pictures stay as they are
        XCTAssertEqual(desk.keepBook(card({ $0["title"] = "Moby-Dick" }))?.front, 1)
        // finished, with a new front
        let f = try XCTUnwrap(desk.keepBook(card({ $0["done"] = now.timeIntervalSince1970 * 1000; $0["rating"] = 9 }, ["front": url(picture(.green)), "spineless": true])))
        XCTAssertEqual(f.front, 2); XCTAssertNil(f.spine); XCTAssertEqual(f.rating, 5); XCTAssertNotNil(f.done); XCTAssertEqual(f.added.timeIntervalSince1970, now.timeIntervalSince1970, accuracy: 1)
        // cloth and gold instead
        XCTAssertNil(desk.keepBook(card({ _ in }, ["bare": true]))?.front)
        // nonsense is refused
        XCTAssertNil(desk.keepBook(card({ $0["title"] = "   " }))); XCTAssertNil(desk.keepBook(["t": "book"])); XCTAssertNil(desk.keepBook(card({ $0["id"] = "../x" })))
        let g = desk.keepBook(card({ $0["cloth"] = "javascript:"; $0["pages"] = -4; $0["ratio"] = 77.0 }, ["front": "data:image/jpeg;base64,AAAA"]))
        XCTAssertNil(g?.cloth); XCTAssertNil(g?.pages); XCTAssertNil(g?.ratio); XCTAssertNil(g?.front, "what is no picture is not kept"); XCTAssertEqual(store.books.count, 1)
    }

    func testWhatThePagesAreToldAboutHisBooks() throws {
        let t = FakeTime(), b = book(), c = read(b, from: 12, t)
        t.advance(1800); c.endReading(page: 30, note: "A line", syncAfter: false)
        store.save(Book(title: "Gone")); store.takeOff(store.books.first { $0.title == "Gone" }!.id)
        store.achievements = [UnlockedAchievement(key: "hour-day", date: Date(timeIntervalSince1970: 1_780_000_000))]
        let now = t.now().addingTimeInterval(60)
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: LibraryData.json(store: store, settings: settings, open: b.id.uuidString, gate: "ajar", now: now)) as? [String: Any]), d = try XCTUnwrap(all["data"] as? [String: Any])
        XCTAssertEqual(all["side"] as? Int, 1, "it stands in the second bookcase"); XCTAssertEqual(all["gate"] as? String, "ajar"); XCTAssertEqual(all["open"] as? String, b.id.uuidString)
        let l = try XCTUnwrap(d["books"] as? [[String: Any]])
        XCTAssertEqual(l.map { $0["title"] as? String }, ["The Alchemist"]); XCTAssertEqual(l[0]["pages"] as? Int, 208)
        let r = try XCTUnwrap((l[0]["r"] as? [[Any]])?.first)
        XCTAssertEqual(r[2] as? Int, 1800); XCTAssertEqual(r[3] as? Int, 12); XCTAssertEqual(r[4] as? Int, 30); XCTAssertEqual(r[5] as? String, "A line")
        XCTAssertEqual((d["sessions"] as? [Any])?.count, 0)
        XCTAssertEqual((d["things"] as? [[String: Any]])?.count, 1, "what he won before December stands on the shelf too"); XCTAssertEqual((d["awards"] as? [Any])?.count, 0)
        let add = try XCTUnwrap(JSONSerialization.jsonObject(with: LibraryData.json(store: store, settings: settings, open: LibraryBell.addBook, now: now)) as? [String: Any])
        XCTAssertEqual(add["add"] as? Bool, true); XCTAssertNil(add["open"])
        // the doors open once a day
        let u = UserDefaults(suiteName: "gate-\(UUID().uuidString)")!
        XCTAssertEqual(LibraryGate.next(now: now, defaults: u), "gate"); XCTAssertEqual(LibraryGate.next(now: now, defaults: u), "ajar"); XCTAssertEqual(LibraryGate.next(now: now.addingTimeInterval(86400), defaults: u), "gate")
    }

    /// Each book goes to Google Drive as a file of its own, once, and comes back from there after installing anew.
    func testPicturesGoToDriveAndComeBack() async throws {
        var drive: [String: String] = [:], saves = 0
        StubProtocol.requests = []
        StubProtocol.responder = { _, body in
            let b = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:], name = b["name"] as? String ?? ""
            if b["action"] as? String == "save" { drive[name] = b["content"] as? String; saves += 1; return (200, Data("{\"ok\":true}".utf8)) }
            guard let c = drive[name] else { return (200, Data("{\"ok\":false,\"error\":\"not found\"}".utf8)) }
            return (200, try! JSONSerialization.data(withJSONObject: ["ok": true, "content": c]))
        }
        defer { StubProtocol.responder = nil }
        let relay = RelaySync(defaults: UserDefaults(suiteName: "relay-\(UUID().uuidString)")!, keychainPrefix: "test-\(UUID().uuidString)-")
        relay.session = StubProtocol.session()
        relay.configure(url: "https://script.example/exec", token: "t")
        defer { relay.forget() }
        var b = book()
        written.append(b.id)
        await relay.sendBooks(store: store); XCTAssertEqual(saves, 0, "a book in cloth has no pictures")
        let red = picture(.red)
        BookPictures.write(red, b.id, .front); b.front = 1; b.changed = Date(); store.save(b); BookPictures.keep(b)
        await relay.sendBooks(store: store); await relay.sendBooks(store: store)
        XCTAssertEqual(saves, 1, "and none is sent twice"); XCTAssertNotNil(drive["SlidePace-book-\(b.id.uuidString).json"]); XCTAssertFalse(drive.values.contains { $0.contains("\"token\"") })
        let sent = await relay.send(store: store, settings: settings, force: true)
        XCTAssertTrue(sent); XCTAssertNotNil(drive["SlidePace-backup.json"]); XCTAssertEqual(saves, 3, "the backup and the log, the book is there already")
        // a new iPad: the pictures are gone, the backup is not
        try FileManager.default.removeItem(at: BookPictures.file(b.id, .front))
        XCTAssertTrue(BookPictures.lacks(b))
        let fresh = Store(directory: dir.appendingPathComponent("fresh")), r = await relay.restore(store: fresh, settings: settings)
        XCTAssertEqual(r?.books, 1); XCTAssertEqual(BookPictures.data(b.id, .front), red); XCTAssertFalse(BookPictures.lacks(b))
        let n = await relay.fetchBooks(store: fresh); XCTAssertEqual(n, 0, "nothing is missing, nothing is asked for")
        // a picture that is not there yet is no trouble
        var other = Book(title: "Other"); other.front = 1; written.append(other.id); fresh.save(other)
        let m = await relay.fetchBooks(store: fresh); XCTAssertEqual(m, 0); XCTAssertNil(BookPictures.path(other, .front))
    }

    func testCoversAreDrawnSmallToo() async {
        var b = Book(title: "عبقرية عمر", author: "العقاد", pages: 288); b.cloth = "#5b1f24"
        for (i, x) in [b, Book(title: "When Breath Becomes Air")].enumerated() {
            let r = ImageRenderer(content: BookCover(book: x, width: 120).padding(20).background(Color.black)); r.scale = 2
            let i0 = r.uiImage
            XCTAssertNotNil(i0)
            if let i0 { let a = XCTAttachment(image: i0); a.name = "book-cover-\(i)"; a.lifetime = .keepAlways; add(a) }
        }
        XCTAssertNotNil(Palette.cloth("#10141a")); XCTAssertNil(Palette.cloth("nope"))
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0
        Palette.cloth("#10141a")!.getHue(&h, saturation: &s, brightness: &v, alpha: nil); XCTAssertGreaterThan(v, 0.7, "light enough to read on a dark screen")
    }
}
