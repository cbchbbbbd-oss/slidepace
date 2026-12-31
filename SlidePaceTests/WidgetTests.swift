import SwiftUI
import XCTest
@testable import SlidePace

/// The widgets of the Home Screen: what they are told, what a touch does, and how they look.
@MainActor
final class WidgetTests: XCTestCase {
    private var dir: URL!
    private var store: Store!
    private var subject: Subject!
    private var settings: AppSettings!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("wt-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        store = Store(directory: dir, exportURL: nil, seedIfEmpty: false)
        subject = store.addSubject(name: "Physiology", colorIndex: 1, secondsPerSlide: 300)
        settings = AppSettings(defaults: UserDefaults(suiteName: "wt-\(UUID().uuidString)")!)
        QuickStart.shared.request = nil
    }

    override func tearDown() async throws {
        QuickStart.shared.request = nil
        Lang.code = "en"
        try? FileManager.default.removeItem(at: dir)
    }

    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + s) }

    // MARK: What a touch begins

    func testATouchBeginsAPomodoroOfAnHourAndAHalf() throws {
        QuickStart.shared.open(BeginKind.pomodoro.url(), store: store, settings: settings)
        let r = try XCTUnwrap(QuickStart.shared.request)
        XCTAssertEqual(r.minutes, 90)
        XCTAssertEqual(r.pomodoro, settings.plan(minutes: 90))
        XCTAssertEqual(r.mode, .countdown)
        XCTAssertFalse(r.remember)
    }

    func testEveryKindBeginsWhatItSays() throws {
        let c = store.addCommittee(name: "304")
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Renal.pdf"))
        store.makeDailyChallenge(hours: 3, defaultHours: 3)
        func ask(_ k: BeginKind, _ m: Int = 90) throws -> StartRequest {
            QuickStart.shared.request = nil
            QuickStart.shared.open(k.url(minutes: m), store: store, settings: settings)
            return try XCTUnwrap(QuickStart.shared.request, k.rawValue)
        }
        XCTAssertNil(try ask(.countdown, 60).pomodoro)
        XCTAssertEqual(try ask(.countdown, 60).minutes, 60)
        XCTAssertEqual(try ask(.stopwatch).mode, .stopwatch)
        XCTAssertNotNil(try ask(.journey).pomodoro?.road)
        XCTAssertNotNil(try ask(.prayer).aim)
        let l = try ask(.lecture)
        XCTAssertEqual(l.file, "Renal.pdf")
        XCTAssertEqual(l.subject.id, subject.id)
        XCTAssertEqual(l.minutes, 90)
        // nothing left to study: a Pomodoro all the same
        store.setLessonDone(p.id, done: true)
        XCTAssertEqual(try ask(.lecture).file, "")
        // links from before
        QuickStart.shared.open(URL(string: "slidepace://start?minutes=45")!, store: store, settings: settings)
        XCTAssertEqual(QuickStart.shared.request?.minutes, 45)
        XCTAssertNil(QuickStart.shared.request?.pomodoro)
    }

    // MARK: What the widgets are told

    func testTheSnapshotCarriesTheDayAndIsStable() throws {
        let c = store.addCommittee(name: "304", examDate: Date().addingTimeInterval(12 * 86400))
        _ = store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Renal.pdf")
        store.makeDailyChallenge(hours: 3, defaultHours: 3)
        settings.prayerOn = true
        WidgetSync.publish(store: store, settings: settings, dir: dir)
        let s = try XCTUnwrap(WidgetBridge.readSnapshot(in: dir))
        XCTAssertFalse(try XCTUnwrap(s.quests).isEmpty)
        XCTAssertGreaterThan(try XCTUnwrap(s.calls).count, 4)
        XCTAssertEqual(s.cups?.count, 7)
        XCTAssertEqual(s.lecturesAll, 1)
        XCTAssertNotNil(s.journey)
        XCTAssertNotNil(ArtFiles.road(try XCTUnwrap(s.journey).picture))
        XCTAssertEqual(WidgetMoment(data: s).examIn, 12)
        // the test before touched a widget: then the app around the tests really studies
        XCTAssertEqual(s.running == nil, SessionController.current == nil)
        // the same day again writes nothing
        let file = WidgetBridge.snapshotURL(in: dir)
        WidgetSync.publish(store: store, settings: settings, dir: dir)
        XCTAssertEqual(WidgetBridge.readSnapshot(in: dir)?.updatedAt, s.updatedAt)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
    }

    /// A file written by the version before is still read.
    func testAnOldFileIsRead() throws {
        let old = """
        {"updatedAt":"2026-12-01T10:00:00Z","todaySeconds":60,"goalSeconds":3600,"weekSeconds":60,"weeklyGoalSeconds":7200,"streak":3,"coffeeToday":1,"coffeeDay":"2026-12-01","heatHex":"#2EA043","accentHex":"#5B6BF2","heat":[1,2],"lessons":[],"subjects":[],"achievementsToday":[]}
        """
        try Data(old.utf8).write(to: WidgetBridge.snapshotURL(in: dir))
        let s = try XCTUnwrap(WidgetBridge.readSnapshot(in: dir))
        XCTAssertEqual(s.streak, 3)
        XCTAssertNil(s.quests)
    }

    // MARK: Coffee

    func testCupsAreCountedAtOnceAndWrittenDownOnce() throws {
        WidgetSync.publish(store: store, settings: settings, dir: dir)
        WidgetBridge.cup(-1, in: dir)   // nothing to take back
        XCTAssertTrue(WidgetBridge.readEvents(in: dir).isEmpty)
        for n in [1, 1, 1, -1] { WidgetBridge.cup(n, in: dir) }
        XCTAssertEqual(WidgetBridge.readSnapshot(in: dir)?.coffeeToday, 2)
        XCTAssertEqual(WidgetBridge.readSnapshot(in: dir)?.cups?.last, 2)
        // the app looks before it writes over them
        WidgetSync.publish(store: store, settings: settings, dir: dir)
        XCTAssertEqual(store.coffeeCount(), 2)
        XCTAssertEqual(store.coffee.count, 4, "a cup is taken back by an entry of its own, never erased")
        XCTAssertEqual(WidgetBridge.readSnapshot(in: dir)?.coffeeToday, 2)
        XCTAssertTrue(WidgetBridge.readEvents(in: dir).isEmpty)
    }

    func testANewDayBeginsWithNothing() {
        var s = WidgetBridge.Snapshot()
        s.coffeeToday = 3; s.coffeeDay = "2026-12-30"; s.cups = [0, 0, 0, 1, 2, 1, 3]; s.todaySeconds = 500
        let f = ISO8601DateFormatter()
        let d = s.nextDay(f.date(from: "2027-01-01T12:00:00Z")!)
        XCTAssertEqual(d.coffeeToday, 0)
        XCTAssertEqual(d.todaySeconds, 0)
        XCTAssertEqual(d.cups, [0, 1, 2, 1, 3, 0, 0])
    }

    // MARK: The session that is on

    func testTheClockTurnsItsPagesByItself() {
        var r = WidgetBridge.Running(title: "Renal", mode: "countdown", start: at(0), end: at(5400))
        XCTAssertEqual(r.at(at(100)), r)
        XCTAssertNil(r.at(at(5400)), "nothing follows: it is over")
        r.next = 600
        XCTAssertEqual(r.at(at(5500))?.mode, "rest")
        XCTAssertEqual(r.at(at(5500))?.end, at(6000))
        r = WidgetBridge.Running(title: "Renal", mode: "rest", start: at(0), end: at(600))
        XCTAssertEqual(r.at(at(700))?.paused, true, "the break is over and waits for him")
        r = WidgetBridge.Running(title: "Renal", mode: "slides", start: at(0), end: at(300), goesPast: true)
        XCTAssertNotNil(r.at(at(400)))
        XCTAssertNil(r.at(at(400))?.end)
        r.paused = true; r.end = nil
        XCTAssertEqual(r.at(at(99999)), r)
    }

    func testARunningSessionIsHandedOver() throws {
        let e = SessionEngine(subject: subject, fileName: "Renal.pdf", mode: .countdown, countdown: 5400)
        let r = try XCTUnwrap(WidgetSync.running(SessionStage(engine: e)))
        XCTAssertEqual(r.title, "Renal.pdf")
        XCTAssertEqual(try XCTUnwrap(r.end).timeIntervalSince(r.start), 5400, accuracy: 1)
        e.togglePause()
        let p = try XCTUnwrap(WidgetSync.running(SessionStage(engine: e)))
        XCTAssertTrue(p.paused)
        XCTAssertEqual(p.stands, 5400, accuracy: 2)
    }

    // MARK: Signed by somebody else

    /// He can turn the notices off: then nothing drops down, and with "only what matters" just the answers to a tap.
    func testTheNoticesObeyHisChoice() {
        let won = Notice(mark: .art("trophy"), title: "A", won: true), ring = Notice(mark: .ring(from: 0.2, to: 0.6), title: "B"), answer = Notice(mark: .sign("checkmark", .green), title: "C")
        XCTAssertEqual([won, ring, answer].map(NoticeChoice.all.lets), [true, true, true])
        XCTAssertEqual([won, ring, answer].map(NoticeChoice.few.lets), [false, false, true])
        XCTAssertEqual([won, ring, answer].map(NoticeChoice.none.lets), [false, false, false])
    }

    func testTheGroupIsFoundInAProfile() {
        let plist = "<?xml version=\"1.0\"?><!DOCTYPE plist><plist version=\"1.0\"><dict><key>Entitlements</key><dict><key>com.apple.security.application-groups</key><array><string>group.a.slidepace</string><string>group.*</string></array></dict></dict></plist>"
        XCTAssertEqual(WidgetBridge.groups(inProfile: Data([0x30, 0x82]) + Data(plist.utf8) + Data([0, 1, 2])), ["group.a.slidepace"])
        XCTAssertEqual(WidgetBridge.groups(inProfile: Data([1, 2, 3])), [])
    }

    // MARK: How they look

    func testEveryWidgetIsDrawnInBothLanguagesLightAndDark() throws {
        let now = Date()
        func data(_ ar: Bool) -> WidgetBridge.Snapshot {
            var s = WidgetBridge.Snapshot()
            s.arabic = ar; s.coffeeDay = WidgetBridge.dayStamp(now); s.todaySeconds = 12600; s.goalSeconds = 6 * 3600; s.streak = 12; s.coffeeToday = 2
            s.heat = (0..<126).map { [0, 1, 2, 3, 4, 2, 3][($0 * 5 + $0 / 7) % 7] }
            s.lessons = [.init(id: "1", name: "Renal handling of sodium.pdf", subject: "Physiology", colorHex: "#38AD57", done: false), .init(id: "2", name: "Neoplasia I.pdf", subject: "Pathology", colorHex: "#F27059", done: true)]
            s.quests = [.init(id: "a", title: ar ? "ذاكر 6 س" : "Study 6h", standing: ar ? "3 س 30 د من 6 س" : "3h 30m of 6h", share: 0.58, image: "hourglass"),
                        .init(id: "b", title: ar ? "ذاكر 40 سلايد" : "Study 40 slides", standing: ar ? "24 من 40" : "24 of 40", share: 0.6, image: "notebook"),
                        .init(id: "c", title: ar ? "عداد كامل ساعة" : "One countdown of 1h", share: 1, done: true, image: "bell")]
            s.committee = ar ? "لجنة 304" : "Committee 304"; s.examAt = now.addingTimeInterval(12 * 86400); s.lecturesDone = 18; s.lecturesAll = 42
            s.cups = [1, 2, 0, 3, 2, 1, 2]; s.lastCup = now
            s.journey = .init(name: ar ? "طريق الحرير" : "The Silk Road", stage: 3, of: 6, picture: "silk3")
            s.calls = [.init(name: ar ? "المغرب" : "Maghrib", at: now.addingTimeInterval(5400))]
            return s
        }
        for ar in [false, true] {
            for dark in [false, true] {
                let still = WidgetMoment(data: data(ar), now: now)
                var on = still
                on.data?.running = .init(title: "Renal handling.pdf", place: ar ? "جولة 2 من 4" : "Round 2 of 4", colorHex: "#38AD57", start: now.addingTimeInterval(-1000), end: now.addingTimeInterval(4400))
                let small = CGSize(width: 170, height: 170), wide = CGSize(width: 364, height: 170), large = CGSize(width: 364, height: 382), huge = CGSize(width: 764, height: 382)
                let paper = AnyView(Color(uiColor: .secondarySystemGroupedBackground)), cream = AnyView(dark ? Color(red: 0.145, green: 0.11, blue: 0.086) : Color(red: 1, green: 0.969, blue: 0.933))
                let faces: [(String, CGSize, AnyView, AnyView)] = [
                    ("start", small, AnyView(StartSmallFace(m: still)), AnyView(WidgetPainting(name: "silk3"))),
                    ("start-on", small, AnyView(StartSmallFace(m: on)), AnyView(WidgetPainting(name: "silk3"))),
                    ("start-prayer", small, AnyView(StartSmallFace(m: still, kind: .prayer)), AnyView(WidgetPainting(name: "dunes"))),
                    ("coffee", small, AnyView(CoffeeFace(m: still)), cream),
                    ("start-wide", wide, AnyView(StartWideFace(m: still)), AnyView(WidgetPainting(name: "silk3"))),
                    ("start-wide-on", wide, AnyView(StartWideFace(m: on)), AnyView(WidgetPainting(name: "silk3"))),
                    ("challenge", small, AnyView(ChallengeFace(m: still, room: .small)), paper),
                    ("exam", small, AnyView(ExamFace(m: still)), paper),
                    ("prayer", small, AnyView(PrayerFace(m: still)), AnyView(PrayerSky())),
                    ("heat", small, AnyView(HeatFace(m: still, weeks: 8)), paper),
                    ("challenge-wide", wide, AnyView(ChallengeFace(m: still)), paper),
                    ("coffee-wide", wide, AnyView(CoffeeWideFace(m: still)), cream),
                    ("today", wide, AnyView(TodayFace(m: still)), paper),
                    ("heat-wide", wide, AnyView(HeatFace(m: still)), paper),
                    ("challenge-large", large, AnyView(ChallengeFace(m: still, room: .large)), paper),
                    ("today-large", large, AnyView(TodayFace(m: on, room: .large)), paper),
                    ("today-huge", huge, AnyView(TodayFace(m: still, room: .huge)), paper)
                ]
                func tile(_ f: (String, CGSize, AnyView, AnyView)) -> some View {
                    f.2.padding(16).frame(width: f.1.width, height: f.1.height).background { f.3 }
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                let sheet = VStack(alignment: .leading, spacing: 14) {
                    ForEach([0..<4, 4..<6, 6..<10, 10..<12, 12..<14, 14..<16, 16..<17], id: \.lowerBound) { r in
                        HStack(spacing: 14) { ForEach(Array(r), id: \.self) { tile(faces[$0]) } }
                    }
                }
                .padding(20).background(dark ? Color.black : Color(white: 0.86))
                .environment(\.layoutDirection, ar ? .rightToLeft : .leftToRight)
                .environment(\.colorScheme, dark ? .dark : .light)
                let r = ImageRenderer(content: sheet); r.scale = 2
                let img = try XCTUnwrap(r.uiImage)
                XCTAssertGreaterThan(img.size.width, 700)
                let a = XCTAttachment(image: img); a.name = "widgets-\(ar ? "ar" : "en")-\(dark ? "dark" : "light")"; a.lifetime = .keepAlways; add(a)
            }
        }
    }
}
