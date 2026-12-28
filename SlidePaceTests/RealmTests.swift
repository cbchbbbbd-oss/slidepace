import XCTest
@testable import SlidePace

/// The kingdom is one, whichever device it is seen on: the same study and the same deeds must give the same coins, houses and people on both.
/// `Fixtures/realm.json` is what the laptop makes of a made-up December (`windows/test/realmfile.mjs`).
@MainActor
final class RealmTests: XCTestCase {
    private struct Story: Decodable {
        var now: Date
        var backup: Backup
        var days: [RealmDay]
        var deeds: [RealmEvent]
        struct Before: Decodable { var total: Int; var today: Int; var open: Bool }
        var before: Before
        var stand: RealmBrief
        var more: [RealmDay]
        var later: RealmBrief
    }
    private var dir: URL!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("realm-\(UUID().uuidString)")
        AppCalendar.weekStart = 2
        AppSettings.shared.dailyGoalHours = 6
        AppSettings.shared.weeklyGoalHours = 30
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    private func story() throws -> Story {
        let b = Bundle(for: Self.self), url = try XCTUnwrap(b.url(forResource: "realm", withExtension: "json") ?? b.url(forResource: "realm", withExtension: "json", subdirectory: "Fixtures"))
        return try Store.makeDecoder().decode(Story.self, from: Data(contentsOf: url))
    }
    private func text(_ d: [RealmDay]) throws -> String { String(decoding: try JSONEncoder().encode(d), as: UTF8.self) }
    private func deed(_ id: String, _ kind: String = "build", at: Double = 1_798_000_000_000) -> RealmEvent { RealmEvent(id: id, v: "{\"k\":\"\(kind)\",\"id\":\"\(id)\",\"at\":\(Int(at))}") }

    func testBothDevicesTellItTheSame() throws {
        try XCTSkipIf(TimeZone.current.secondsFromGMT() != 0, "the days were written down in London's time")
        let s = try story(), store = Store(directory: dir)
        store.merge(s.backup)
        // what this app has just found out by itself is not part of the story
        store.achievements = s.backup.achievements
        let mine = store.realmDays(now: s.now)
        XCTAssertEqual(mine.map(\.d), s.days.map(\.d))
        for (a, b) in zip(mine, s.days) { XCTAssertEqual(a, b, "\(a.d): the iPad says \(a), the laptop \(b)") }
        // the second time it is remembered, and it is still the same
        XCTAssertEqual(store.realmDays(now: s.now), mine)
        // before December there is no kingdom, only a day without anything in it
        let early = store.realmDays(now: s.now.addingTimeInterval(-40 * 86400))
        XCTAssertEqual(early, [], "the first of December has not come yet")
    }

    func testTheSameKingdomComesOutOfIt() async throws {
        let s = try story(), deeds = "[" + s.deeds.map(\.v).joined(separator: ",") + "]", brain = RealmBrain.shared
        let none = await brain.brief(.init(days: try text(s.days), deeds: "[]", at: s.now)), empty = try XCTUnwrap(none)
        XCTAssertFalse(empty.founded); XCTAssertEqual(empty.total, s.before.total); XCTAssertEqual(empty.today, s.before.today); XCTAssertEqual(empty.gate.open, s.before.open)
        let one = await brain.brief(.init(days: try text(s.days), deeds: deeds, at: s.now)), now = try XCTUnwrap(one)
        XCTAssertEqual(now, s.stand)
        XCTAssertEqual(now.name, "Al Nahda"); XCTAssertFalse(now.gate.open, "an exam, and 25 minutes of study")
        let two = await brain.brief(.init(days: try text(s.more), deeds: deeds, at: s.now)), later = try XCTUnwrap(two)
        XCTAssertEqual(later, s.later); XCTAssertTrue(later.gate.open)

        // two hours of study, as they are told at the top of the screen
        let was = Lang.code
        defer { Lang.code = was }
        Lang.code = "en"
        let n = try XCTUnwrap(RealmBell.news(from: now, to: later))
        XCTAssertEqual(n.title, "Your kingdom: +\(later.total - now.total) coins"); XCTAssertTrue(n.text.contains("The gates are open"), n.text); XCTAssertTrue(n.text.contains("Opened: Scouts"), n.text)
        Lang.code = "ar"
        XCTAssertTrue(try XCTUnwrap(RealmBell.news(from: now, to: later)).title.hasPrefix("مملكتك كسبت"))
        XCTAssertNil(RealmBell.news(from: now, to: now), "nothing new: nothing is said")

        // it is told at the top of the screen only if he asked for it
        let box = try XCTUnwrap(UserDefaults(suiteName: "realm-news")); box.removePersistentDomain(forName: "realm-news")
        let mine = AppSettings(defaults: box)
        XCTAssertFalse(mine.realmNews, "the kingdom is silent while he studies")
        mine.apply(backup: ["realmNews": "1"]); XCTAssertTrue(mine.realmNews); XCTAssertEqual(mine.backupValues()["realmNews"], "1")
        XCTAssertTrue(AppSettings.common.contains("realmNews"), "the same on both devices")

        // it does not matter in which order the deeds come in, nor whether one comes twice
        let mixed = "[" + (s.deeds.reversed() + s.deeds.prefix(3)).map(\.v).joined(separator: ",") + "]"
        let three = await brain.brief(.init(days: try text(s.days), deeds: mixed, at: s.now))
        XCTAssertEqual(three, s.stand)
        // nonsense gives no answer, and the next question gets one again
        let bad = await brain.brief(.init(days: "nonsense", deeds: "[]", at: s.now))
        XCTAssertNil(bad)
        let four = await brain.brief(.init(days: try text(s.days), deeds: deeds, at: s.now))
        XCTAssertEqual(four, s.stand)
    }

    func testNothingHeDoesThereIsEverLost() throws {
        let store = Store(directory: dir), size = store.journalSize
        XCTAssertTrue(store.addDeed(deed("f", "found"))); XCTAssertTrue(store.addDeed(deed("h1")))
        XCTAssertFalse(store.addDeed(deed("h1", "sell")), "what was written down stays as it was")
        XCTAssertFalse(store.addDeed(RealmEvent(id: "", v: "{}"))); XCTAssertFalse(store.addDeed(RealmEvent(id: "x", v: String(repeating: "x", count: 70_000))))
        XCTAssertEqual(store.realm.map(\.id), ["f", "h1"])
        XCTAssertEqual(store.deedsJSON, "[\(deed("f", "found").v),\(deed("h1").v)]")

        // the app is thrown out of memory before the big file was written: the journal has it
        let again = Store(directory: dir)
        XCTAssertEqual(again.realm, store.realm)
        again.save()
        XCTAssertEqual(Store(directory: dir).realm, store.realm, "and nothing comes twice")

        // it goes to the laptop in the small file, and into every complete copy
        XCTAssertEqual(again.journal(since: size)?.realm?.map(\.id), ["f", "h1"])
        let copy = try Store.decodeBackup(again.backupData(settings: [:]))
        XCTAssertEqual(copy.realm, store.realm)

        // back into a new installation, and what the laptop did meanwhile
        let fresh = Store(directory: dir.appendingPathComponent("fresh"))
        var heard: [RealmEvent] = []
        fresh.newDeeds = { heard += $0 }
        XCTAssertEqual(fresh.merge(copy).realm, 2); XCTAssertEqual(fresh.merge(copy).realm, 0); XCTAssertEqual(heard.count, 2)
        var laptop = copy
        laptop.realm = [deed("f", "found"), deed("there")]
        XCTAssertEqual(fresh.merge(laptop).realm, 1)
        XCTAssertEqual(fresh.realm.map(\.id), ["f", "h1", "there"]); XCTAssertEqual(heard.last?.id, "there")
        XCTAssertEqual(Store(directory: dir.appendingPathComponent("fresh")).realm, fresh.realm)
        // an old copy, from before there was a kingdom
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: again.backupData(settings: [:])) as? [String: Any])
        old["realm"] = nil
        XCTAssertNil(try Store.decodeBackup(JSONSerialization.data(withJSONObject: old)).realm)
    }

    /// The pages get their own files and nothing else.
    func testThePagesOnlySeeTheirOwnFolder() throws {
        for f in ["index.html", "realm.js", "realm.css", "brain.js", "town.bin", "folk.webp", "cover.webp", "pics/a-hen.webp", "sounds/coin.m4a", "fonts/SPCinzel-Bold.ttf"] { XCTAssertNotNil(RealmFiles.file("/" + f), f) }
        for f in ["", "/", "/../Info.plist", "/pics/../../Info.plist", "/.hidden", "/Library/index.html", "/pics/a/b.webp", "/nothing.js"] { XCTAssertNil(RealmFiles.file(f), f) }
        XCTAssertEqual(RealmFiles.type("css"), "text/css; charset=utf-8"); XCTAssertEqual(RealmFiles.type("js"), "text/javascript; charset=utf-8"); XCTAssertEqual(RealmFiles.type("m4a"), "audio/mp4")
        XCTAssertNotNil(RealmFiles.cover)
        XCTAssertGreaterThan(RealmFiles.cover?.size.width ?? 0, 1000)
    }
}
