import UIKit
import WebKit
import XCTest
@testable import SlidePace

/// The months as books: which chapters they have, what goes into them, and when they ring.
@MainActor
final class LibraryTests: XCTestCase {
    private var dir: URL!
    private var store: Store!
    private var settings: AppSettings!
    private var path: Subject!
    private let cal = MonthBook.calendar

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        store = Store(directory: dir)
        settings = AppSettings(defaults: UserDefaults(suiteName: "library-\(UUID().uuidString)")!)
        path = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
    @discardableResult
    private func study(_ at: Date, minutes: Double, _ s: Subject? = nil, file: String = "Shock", change: (inout StudySession) -> Void = { _ in }) -> StudySession {
        let sub = s ?? path!
        var x = StudySession(subjectID: sub.id, subjectName: sub.name, fileName: file, startedAt: at, endedAt: at.addingTimeInterval(minutes * 60), activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch)
        change(&x)
        store.addSession(x)
        return x
    }

    func testTheFirstBookIsDecember2026AndEveryWeekIsAChapter() {
        XCTAssertEqual(MonthBook.all(now: day(2026, 12, 25)).map(\.id), ["2026-12"])
        XCTAssertEqual(MonthBook.all(now: day(2027, 12, 1, 0, 1)).count, 13)
        XCTAssertEqual(MonthBook.all(now: day(2026, 11, 30, 23)), [], "nothing before it")
        let b = MonthBook.first
        XCTAssertEqual(b.volume, 1); XCTAssertEqual(MonthBook(year: 2027, month: 12).volume, 13)
        XCTAssertEqual(b.chapters.map { cal.component(.day, from: $0.start) }, [1, 7, 14, 21, 28])
        XCTAssertEqual(b.chapters.last?.end, day(2027, 1, 1))
        XCTAssertEqual(b.chapters[0].end, day(2026, 12, 7), "the first week ends with its Sunday")
        XCTAssertEqual(MonthBook(year: 2027, month: 2).chapters.count, 4, "a February that begins on a Monday")
        XCTAssertEqual(b.chapter(at: day(2026, 12, 25, 12)), 4); XCTAssertNil(b.chapter(at: day(2027, 1, 1)))
        for k in 0..<40 {
            var x = MonthBook.first; for _ in 0..<k { x = x.next }
            let l = x.chapters
            XCTAssertEqual(l.first?.start, x.start); XCTAssertEqual(l.last?.end, x.end); XCTAssertTrue((4...6).contains(l.count))
            for (a, c) in zip(l, l.dropFirst()) { XCTAssertEqual(a.end, c.start); XCTAssertEqual(cal.component(.weekday, from: c.start), 2, "chapters begin on a Monday") }
            XCTAssertEqual(MonthBook(id: x.id), x); XCTAssertEqual(x.next.previous, x)
        }
        XCTAssertNil(MonthBook(id: "week-2026")); XCTAssertNil(MonthBook(id: "2026-13")); XCTAssertNil(MonthBook(id: "../2026-12"))
    }

    func testEveryBookHasANameOfItsOwn() {
        var b = MonthBook.first, en = Set<String>()
        for _ in 0..<25 {
            let e = MonthBook.entries[b.id]
            XCTAssertNotNil(e, b.id)
            XCTAssertTrue(en.insert(e?.en ?? "").inserted)
            XCTAssertNil(b.name.range(of: "[\\u0600-\\u06FF]", options: .regularExpression), "the names of the months are English")
            XCTAssertNotNil(ArtFiles.file(e?.seal ?? "", pixel: false), "\(b.id) \(e?.seal ?? "")")
            XCTAssertFalse(e?.line["ar"]?.isEmpty ?? true)
            b = b.next
        }
        XCTAssertNotEqual(MonthBook.first.name, MonthBook(year: 2027, month: 12).name, "two Decembers are two books")
        XCTAssertNotNil(MonthBook(year: 2031, month: 5).entry, "and it goes on after the list")
        XCTAssertNotEqual(LibraryData.world(for: MonthBook.first), LibraryData.world(for: MonthBook(year: 2027, month: 12)), "nor do they borrow the same picture")
    }

    func testOnlyWhatWasStudiedSinceDecemberGoesIn() throws {
        study(day(2026, 11, 20, 10), minutes: 90, file: "Old lecture")
        let pharma = store.addSubject(name: "Pharmacology", colorIndex: 0, secondsPerSlide: 240)
        study(day(2026, 12, 3, 9), minutes: 60) { x in
            x.pauses = [StudyPause(start: self.day(2026, 12, 3, 9, 20), seconds: 300, after: 1200, reason: "messages"), StudyPause(start: self.day(2026, 12, 3, 9, 40), seconds: 60, after: 2100)]
            x.note = "10:02 Ask about oedema"; x.method = "reading,Group work"
        }
        study(day(2026, 12, 4, 22), minutes: 30, pharma) { x in x.parts = [StudyPart(name: "Diuretics", pages: 20, done: 8, finished: false, seconds: 1200), StudyPart(name: "Beta blockers", done: 5, finished: true, seconds: 600)]; x.sitting = Sitting(id: UUID(), seconds: 3600, target: 3600) }
        store.coffee = [CoffeeEntry(date: day(2026, 11, 1)), CoffeeEntry(date: day(2026, 12, 3, 8)), CoffeeEntry(date: day(2026, 12, 3, 11)), CoffeeEntry(date: day(2026, 12, 3, 11, 1), delta: -1)]
        settings.ownerName = "Sara"
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: LibraryData.json(store: store, settings: settings, open: "2026-12", now: day(2026, 12, 25))) as? [String: Any]), d = try XCTUnwrap(all["data"] as? [String: Any])
        XCTAssertEqual(all["open"] as? String, "2026-12"); XCTAssertEqual(d["name"] as? String, "Sara")
        let l = try XCTUnwrap(d["sessions"] as? [[String: Any]]).sorted { ($0["a"] as! Int) < ($1["a"] as! Int) }
        XCTAssertEqual(l.count, 2, "November stays outside")
        XCTAssertFalse(String(decoding: try JSONSerialization.data(withJSONObject: all), as: UTF8.self).contains("Old lecture"))
        XCTAssertEqual(l[0]["t"] as? Int, 3600); XCTAssertEqual(l[0]["a"] as? Int, Int(day(2026, 12, 3, 9).timeIntervalSince1970 * 1000))
        let p = try XCTUnwrap(l[0]["p"] as? [[Any]])
        XCTAssertEqual(p[0][1] as? Int, 300); XCTAssertEqual(p[0][2] as? String, "Messages"); XCTAssertEqual(p[0][3] as? Int, 1); XCTAssertTrue(p[1][2] is NSNull)
        XCTAssertEqual(l[0]["w"] as? [String], ["Reading", "Group work"]); XCTAssertEqual(l[0]["n"] as? String, "10:02 Ask about oedema")
        let f = try XCTUnwrap(l[1]["f"] as? [[Any]])
        XCTAssertEqual(f.map { $0[0] as? String }, ["Diuretics", "Beta blockers"]); XCTAssertEqual(f[0][1] as? Int, 1200); XCTAssertEqual(f[0][2] as? Int, 8); XCTAssertEqual(f[1][3] as? Int, 1); XCTAssertNotNil(l[1]["g"])
        XCTAssertEqual((d["coffee"] as? [Int])?.count, 1, "a cup that was taken back is not drunk")
        XCTAssertEqual(Set((d["subjects"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }), ["Pathology", "Pharmacology"])
        for s in d["subjects"] as? [[String: Any]] ?? [] { XCTAssertNotNil((s["color"] as? String)?.range(of: "^#[0-9a-f]{6}$", options: .regularExpression)) }
        XCTAssertNotNil((all["pictures"] as? [String: String])?["2026-12"]); XCTAssertGreaterThan((all["scenes"] as? [String])?.count ?? 0, 3)
        for s in all["scenes"] as? [String] ?? [] { XCTAssertNotNil(LibraryFiles.file("/" + s), s) }
        // nothing secret is ever handed to the pages
        let text = String(decoding: LibraryData.json(store: store, settings: settings), as: UTF8.self).lowercased()
        for w in ["token", "relay", "password", "forest", "webhook"] { XCTAssertFalse(text.contains(w), w) }
    }

    func testItRingsOnMondayAndOnTheFirst() {
        settings.ownerName = ""; settings.reviewHour = 9
        for d in 21...24 { study(day(2026, 12, d, 10), minutes: d == 22 ? 120 : 60) }
        let r = LibraryBell.rings(store: store, settings: settings, now: day(2026, 12, 25, 12))
        XCTAssertEqual(r.map(\.id), ["slidepace.library.2026-12/4"])
        XCTAssertEqual(r[0].date, day(2026, 12, 28, 9)); XCTAssertEqual(r[0].title, "Chapter four is written")
        XCTAssertEqual(r[0].body, "5h of study. Tuesday was the best day. Read it in “The Longest Night”."); XCTAssertEqual(r[0].book, "2026-12")
        // the last chapter and the book end together: one notification, on the first
        study(day(2026, 12, 29, 10), minutes: 60)
        settings.ownerName = "Sara"
        let end = LibraryBell.rings(store: store, settings: settings, now: day(2026, 12, 30, 12))
        XCTAssertEqual(end.map(\.date), [day(2027, 1, 1, 9)]); XCTAssertEqual(end[0].title, "Sara, “The Longest Night” is finished"); XCTAssertTrue(end[0].body.hasSuffix("“The First Footprint” begins today."))
        // on the morning itself it is still told; a week with nothing in it is not
        XCTAssertEqual(LibraryBell.rings(store: store, settings: settings, now: day(2026, 12, 28, 7)).first?.id, "slidepace.library.2026-12/4")
        XCTAssertEqual(LibraryBell.rings(store: store, settings: settings, now: day(2026, 12, 16, 7)), [])
        settings.reviewOn = false
        XCTAssertEqual(LibraryBell.rings(store: store, settings: settings, now: day(2026, 12, 25, 12)), [])
    }

    func testANewChapterIsShownUntilItIsRead() {
        study(day(2026, 12, 15, 10), minutes: 90)
        XCTAssertNil(LibraryBell.fresh(store: store, settings: settings, now: day(2026, 12, 20, 20)), "its week is not over")
        let f = LibraryBell.fresh(store: store, settings: settings, now: day(2026, 12, 21, 8))
        XCTAssertEqual(f?.book.id, "2026-12"); XCTAssertEqual(f?.chapter, 3); XCTAssertEqual(f?.line, "1h 30m of study.")
        LibraryBell.read("2026-12", chapter: 4, settings: settings, now: day(2026, 12, 21, 9))
        XCTAssertEqual(settings.readBooks, ["2026-12/1", "2026-12/2", "2026-12/3"], "the fourth is still being written")
        XCTAssertNil(LibraryBell.fresh(store: store, settings: settings, now: day(2026, 12, 21, 10)))
        XCTAssertNil(LibraryBell.fresh(store: store, settings: settings, now: day(2026, 12, 27, 10)), "after some days it only stands on the shelf")
        let b = LibraryBell.fresh(store: store, settings: settings, now: day(2027, 1, 2))
        XCTAssertEqual(b?.book.id, "2026-12"); XCTAssertNil(b?.chapter, "the whole book")
        LibraryBell.read("2026-12", chapter: 5, settings: settings, now: day(2027, 1, 2))
        XCTAssertTrue(settings.readBooks.contains("2026-12")); XCTAssertNil(LibraryBell.fresh(store: store, settings: settings, now: day(2027, 1, 2)))
        LibraryBell.read("nonsense", chapter: 1, settings: settings)
    }

    func testThePagesGetTheirFilesAndNothingElse() {
        for p in ["/index.html", "/library.js", "/names.json", "/paper.jpg", "/cloth.jpg", "/fonts/SPBook-Regular.ttf", "/fonts/SPFraunces-SemiBold.ttf", "/fonts/SPNaskh-Bold.ttf", "/fonts/SPChakra-SemiBold.ttf", "/art/painted/owl.webp", "/art/pixel/owl.webp", "/sounds/pull.m4a", "/sounds/riffle.m4a"] {
            XCTAssertNotNil(LibraryFiles.file(p), p)
        }
        for p in ["/../Info.plist", "/art/../../Info.plist", "/art/painted/../../Info.plist", "/Info.plist", "/.hidden", "/covers/../Library/names.json", "/worlds/../Info.plist", "/", "", "/embedded.mobileprovision", "/fonts/../Info.plist", "/data/x/y"] {
            XCTAssertNil(LibraryFiles.file(p), p)
        }
        // every lettering that the pages ask for is there
        let html = (try? String(contentsOf: LibraryFiles.file("/index.html")!, encoding: .utf8)) ?? ""
        let fonts = html.components(separatedBy: "url(").dropFirst().compactMap { $0.components(separatedBy: ")").first }
        XCTAssertGreaterThan(fonts.count, 10)
        for f in fonts { XCTAssertNotNil(LibraryFiles.file("/" + f), f) }
        for s in ["pull", "open", "close", "flip1", "flip2", "flip3", "riffle", "place1", "place2", "lock", "lamp", "door"] { XCTAssertNotNil(Bundle.main.url(forResource: s, withExtension: "m4a", subdirectory: "Library/sounds"), s) }
    }

    func testACoverOfYourOwn() throws {
        let b = MonthBook(year: 2029, month: 3)
        defer { try? LibraryData.setCover(nil, for: b) }
        XCTAssertNil(LibraryData.cover(b))
        let big = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 2300)).image { c in UIColor.red.setFill(); c.fill(CGRect(x: 0, y: 0, width: 1500, height: 2300)) }
        try LibraryData.setCover(big, for: b)
        let u = try XCTUnwrap(LibraryData.cover(b)), i = try XCTUnwrap(UIImage(contentsOfFile: u.path))
        XCTAssertLessThanOrEqual(max(i.size.width, i.size.height) * i.scale, 1701); XCTAssertEqual(i.size.width / i.size.height, 1500.0 / 2300, accuracy: 0.01)
        XCTAssertEqual(LibraryFiles.file("/covers/\(b.id).jpg")?.lastPathComponent, "\(b.id).jpg")
        XCTAssertTrue(LibraryData.pictures(now: day(2029, 3, 5))[b.id]?.hasPrefix("covers/2029-03.jpg?") ?? false)
        try LibraryData.setCover(nil, for: b)
        XCTAssertNil(LibraryData.cover(b))
    }

    /// The small books of the home screen carry the covers of the library: gold on a dark sky, dark letters on a light one, and the picture makes room for the name.
    func testTheSmallCovers() throws {
        func picture(_ sky: UIColor, from: CGFloat) throws -> CGImage {
            let f = UIGraphicsImageRendererFormat(); f.scale = 1
            return try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 600, height: 900), format: f).image { c in
                sky.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 900))
                for y in stride(from: from * 900, to: 900, by: 60) { for x in stride(from: CGFloat(0), to: 600, by: 60) { ((Int(x + y) / 60) % 2 == 0 ? UIColor.black : UIColor.white).setFill(); c.fill(CGRect(x: x, y: y, width: 60, height: 60)) } }
            }.cgImage)
        }
        let light = try XCTUnwrap(MiniCover.Sky(picture(UIColor(red: 0.8, green: 0.9, blue: 1, alpha: 1), from: 0.3))), dark = try XCTUnwrap(MiniCover.Sky(picture(UIColor(red: 0.05, green: 0.05, blue: 0.2, alpha: 1), from: 0.4)))
        XCTAssertEqual(light.end, 0.3, accuracy: 0.03); XCTAssertEqual(dark.end, 0.4, accuracy: 0.03)
        XCTAssertGreaterThan(light.part(0.05, 0.25).light, 0.8); XCTAssertLessThan(dark.part(0.05, 0.25).light, 0.1); XCTAssertLessThan(light.part(0.05, 0.2).busy, 0.1)
        XCTAssertEqual(light.part(2, 3).light, light.part(0.98, 1).light, accuracy: 0.5, "a place below the picture is no trap")
        XCTAssertEqual(MiniCover.Words.roman(1), "I"); XCTAssertEqual(MiniCover.Words.roman(14), "XIV"); XCTAssertEqual(MiniCover.Words.roman(49), "XLIX")
        for language in ["en", "ar"] {
            Lang.code = language
            defer { Lang.code = "en" }
            var books: [MonthBook] = [], b = MonthBook.first
            while books.count < 14 { books.append(b); b = b.next }
            let w: CGFloat = 146, h = w * 1212 / 900, sheet = UIGraphicsImageRenderer(size: CGSize(width: 7 * (w + 12) + 100, height: 2 * (h + 12))).image { c in
                UIColor(white: 0.12, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 2000, height: 2000))
                for (i, b) in books.enumerated() {
                    let u = LibraryData.cover(b) ?? LibraryData.world(for: b).flatMap(LibraryData.worldFile), p = u.flatMap { UIImage(contentsOfFile: $0.path)?.cgImage }
                    XCTAssertNotNil(p, b.id)
                    let i1 = MiniCover.draw(.init(b), picture: p, width: w)
                    XCTAssertEqual(i1.size.width, w); XCTAssertEqual(i1.size.height, h, accuracy: 0.5)
                    i1.draw(at: CGPoint(x: CGFloat(i % 7) * (w + 12), y: CGFloat(i / 7) * (h + 12)))
                    if i < 2 { MiniCover.draw(.init(b), picture: p, width: 84).draw(at: CGPoint(x: 7 * (w + 12), y: CGFloat(i) * (h + 12))) }
                }
            }
            let a = XCTAttachment(image: sheet); a.name = "small-covers-\(language)"; a.lifetime = .keepAlways; add(a)
        }
        // without a picture it is a book of cloth
        XCTAssertEqual(MiniCover.draw(.init(.first), picture: nil, width: 90).size.width, 90)
    }

    /// The pages themselves, run by the system's own engine: the shelf comes to stand, a book opens, every page is drawn, and a chapter becomes a PDF.
    func testTheWholeLibraryRuns() async throws {
        for d in 1...24 where d % 5 != 0 { study(day(2026, 12, d, 9 + d % 6), minutes: Double(40 + d * 6 % 90), file: ["Shock", "Amyloidosis", "Neoplasia"][d % 3]) { x in x.pagesDone = 12; x.pauses = [StudyPause(start: x.startedAt.addingTimeInterval(1200), seconds: 240, after: 1200, reason: "messages")] } }
        let desk = LibraryDesk(), c = WKWebViewConfiguration()
        c.setURLSchemeHandler(LibraryFiles { [store, settings, self] in LibraryData.json(store: store!, settings: settings!, now: self.day(2026, 12, 25, 12)) }, forURLScheme: LibraryFiles.scheme)
        c.userContentController.add(desk, name: "library")
        let v = WKWebView(frame: CGRect(x: 0, y: 0, width: 1032, height: 774), configuration: c)
        let w = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first)
        w.addSubview(v)
        defer { v.removeFromSuperview() }
        desk.page = v
        v.load(URLRequest(url: LibraryFiles.home))
        func until(_ s: String, _ seconds: Double = 150) async { let end = Date().addingTimeInterval(seconds); while Date() < end, !desk.state.hasPrefix(s) { try? await Task.sleep(for: .milliseconds(200)) }; XCTAssertTrue(desk.state.hasPrefix(s), "it is '\(desk.state)', not '\(s)'") }
        await until("shelf")
        let web = try? await v.evaluateJavaScript("(() => { const g = SPLibrary.L.stage.renderer.getContext(); return g.getParameter(g.VERSION) + ' | ' + SPLibrary.L.volumes.length })()")
        print("library:", web ?? "?")
        _ = try? await v.evaluateJavaScript("SPLibrary.L.take(SPLibrary.L.books[0]); 1")
        await until("closed 2026-12", 90)
        _ = try? await v.evaluateJavaScript("SPLibrary.L.unfold(0); 1")
        await until("open 2026-12 0", 90)
        // every page can be drawn
        let bad = try await v.callAsyncJavaScript("const B = SPLibrary.L.b.bound, bad = []; for (let i = 0; i < B.pages.length; i++) { const p = B.pages[i]; if (!p) continue; const c = document.createElement('canvas'); c.width = p.double ? 1200 : 600; c.height = 800; try { await p.draw(c.getContext('2d'), i % 2 ? 'r' : 'l'); const d = c.getContext('2d').getImageData(0, 0, c.width, 800).data; let n = new Set(); for (let k = 0; k < d.length && n.size < 3; k += 4004) n.add(d[k] + ',' + d[k + 1] + ',' + d[k + 2]); if (n.size < 2 && p.id !== 'blank') bad.push(p.id + ' is empty'); } catch (e) { bad.push(p.id + ': ' + e.message); } c.width = 0; } return JSON.stringify({ bad, pages: B.pages.length, chapters: B.chapters.filter(c => c.open).length })", arguments: [:], in: nil, contentWorld: .page) as? String
        print("library pages:", bad ?? "?")
        XCTAssertTrue(bad?.hasPrefix("{\"bad\":[],") ?? false, bad ?? "nothing came back"); XCTAssertTrue(bad?.contains("\"chapters\":4") ?? false)
        _ = try? await v.evaluateJavaScript("SPLibrary.share('spread'); 1")
        let end = Date().addingTimeInterval(60)
        while Date() < end, desk.lastShared.isEmpty { try? await Task.sleep(for: .milliseconds(200)) }
        XCTAssertTrue(desk.lastShared.hasSuffix(".jpg"), desk.lastShared)
        let shot = XCTAttachment(image: try await v.takeSnapshot(configuration: nil)); shot.name = "library-open"; shot.lifetime = .keepAlways; add(shot)
        c.userContentController.removeScriptMessageHandler(forName: "library")
    }

    /// The laptop writes a file of its own in Google Drive. This iPad adds what is in it, once, and never writes that file.
    func testWhatWasStudiedOnTheLaptopComesIn() async throws {
        let committee = store.addCommittee(name: "304"), lesson = try XCTUnwrap(store.addLesson(subjectID: path.id, committeeID: committee.id, name: "Shock", pages: 30))
        study(day(2026, 12, 20, 9), minutes: 30)
        let other = Store(directory: dir.appendingPathComponent("laptop"))
        other.merge(store.makeBackup(settings: [:]))
        var x = StudySession(subjectID: path.id, subjectName: "Pathology", fileName: "Shock", startedAt: day(2026, 12, 21, 20), endedAt: day(2026, 12, 21, 21), activeSeconds: 3600, laps: [], targetSeconds: 3600, mode: .countdown)
        x.pagesDone = 12
        other.addSession(x)
        var ticked = lesson
        ticked.doneAt = day(2026, 12, 21, 21)
        ticked.pages = 99                       // not among the fields that were changed there
        func file(_ changes: [(Double, PlannedLesson)]) throws -> String {
            var d = try JSONSerialization.jsonObject(with: other.backupData(settings: [:])) as! [String: Any]
            d["changes"] = try changes.map { ["at": $0.0, "fields": ["doneAt"], "lesson": try JSONSerialization.jsonObject(with: Store.makeEncoder().encode($0.1))] }
            return String(decoding: try JSONSerialization.data(withJSONObject: d), as: UTF8.self)
        }
        let then = 1_798_000_000.125
        var there = try file([(then, ticked)])
        StubProtocol.requests = []
        StubProtocol.responder = { _, body in
            let b = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
            XCTAssertEqual(b?["action"] as? String, "get"); XCTAssertEqual(b?["name"] as? String, "SlidePace-laptop.json"); XCTAssertEqual(b?["folder"] as? String, "SlidePace")
            return (200, try! JSONSerialization.data(withJSONObject: ["ok": true, "content": there]))
        }
        defer { StubProtocol.responder = nil }
        let prefix = "test-\(UUID().uuidString)-", relay = RelaySync(defaults: UserDefaults(suiteName: "relay-\(UUID().uuidString)")!, keychainPrefix: prefix)
        relay.session = StubProtocol.session()
        relay.configure(url: "https://script.example/exec", token: "t")
        defer { relay.forget() }
        let r = await relay.collectLaptop(store: store, force: true)
        XCTAssertEqual(r?.sessions, 1); XCTAssertEqual(store.sessions.count, 2); XCTAssertEqual(store.sessions.first?.pagesDone, 12)
        XCTAssertNotNil(store.lesson(lesson.id)?.doneAt, "ticked off there, ticked off here"); XCTAssertEqual(store.lesson(lesson.id)?.pages, 30)
        XCTAssertEqual(relay.laptopSeen, then, "and the laptop will hear that it came in")
        // the same file again changes nothing
        store.setLessonDone(lesson.id, done: false)
        let again = await relay.collectLaptop(store: store, force: true)
        XCTAssertNil(again); XCTAssertEqual(store.sessions.count, 2); XCTAssertNil(store.lesson(lesson.id)?.doneAt)
        // a newer file brings only what is newer
        other.addSession(StudySession(subjectID: path.id, subjectName: "Pathology", fileName: "", startedAt: day(2026, 12, 22, 9), endedAt: day(2026, 12, 22, 10), activeSeconds: 3600, laps: [], targetSeconds: 300, mode: .stopwatch))
        there = try file([(then, ticked)])
        let third = await relay.collectLaptop(store: store, force: true)
        XCTAssertEqual(third?.sessions, 1); XCTAssertEqual(store.sessions.count, 3); XCTAssertNil(store.lesson(lesson.id)?.doneAt, "an old tick does not come back")
        // something that is no backup is left alone
        there = "<html>not found</html>"
        let nonsense = await relay.collectLaptop(store: store, force: true)
        XCTAssertNil(nonsense); XCTAssertEqual(store.sessions.count, 3)
    }
}
