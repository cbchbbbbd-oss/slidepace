import XCTest
@testable import SlidePace

/// The iPad's half of the pair. The laptop's half hears the same story in windows/test/twin.mjs.
@MainActor
final class TwinTests: XCTestCase {
    @MainActor private final class Device {
        var s: TwinState = [:]
        var later = Set<String>()
        let twin: Twin
        init(_ first: Double) { twin = Twin(url: nil, first: first) }
        var side: Twin.Side {
            Twin.Side(state: { self.s }, apply: { what, f in
                var wait = Set<String>()
                for (k, v) in f {
                    if self.later.contains(what + "/" + k) || (["lesson:", "subject:", "committee:"].contains { what.hasPrefix($0) } && self.s[what] == nil) { wait.insert(k); continue }
                    if what.hasPrefix("picture:"), v == .none { self.s[what] = nil; continue }
                    self.s[what, default: [:]][k] = v
                }
                return wait
            })
        }
    }

    func testTheStoryOfTwoDevices() throws {
        let b0 = Bundle(for: Self.self), d = try Data(contentsOf: XCTUnwrap(b0.url(forResource: "twin", withExtension: "json") ?? b0.url(forResource: "twin", withExtension: "json", subdirectory: "Fixtures")))
        let steps = try XCTUnwrap((JSONSerialization.jsonObject(with: d) as? [String: Any])?["steps"] as? [[String: Any]])
        let a = Device(2), b = Device(1), all = ["a": a, "b": b]
        var quiet = false, asked = 0
        let values = { (x: Any?) -> [String: TwinValue] in ((x as? [String: Any]) ?? [:]).mapValues { TwinValue(json: $0) } }
        for (i, x) in steps.enumerated() {
            let me = (x["on"] as? String).flatMap { all[$0] }, now = x["now"] as? Double ?? 0, field = x["field"] as? String ?? "", at = "step \(i): \(x)"
            if let w = x["add"] as? String { me!.s[w] = values(x["fields"]) }
            else if let w = x["set"] as? String { me!.s[w, default: [:]].merge(values(x["fields"])) { $1 }; if x["record"] == nil { me!.twin.scan(me!.side, now: now) } }
            else if x["look"] != nil { me!.twin.scan(me!.side, now: now) }
            else if let w = x["later"] as? String { me!.later.insert(w + "/" + field) }
            else if let w = x["ready"] as? String { me!.later.remove(w + "/" + field) }
            else if let w = x["remove"] as? String { me!.s[w] = nil }
            else if let w = x["fetched"] as? String { let v = TwinValue(json: x["value"]); me!.s[w] = [field: v]; me!.twin.settle(w, field, v) }
            else if x["ahead"] != nil { continue }   // only the laptop's story can set the other's clock
            else if x["sync"] != nil {
                let before = [a.twin.words, b.twin.words]
                a.twin.scan(a.side, now: now)
                b.twin.absorb(try over(a.twin.words), b.side, now: now)
                b.twin.scan(b.side, now: now + 1)
                a.twin.absorb(try over(b.twin.words), a.side, now: now + 2)
                quiet = before == [a.twin.words, b.twin.words]
            } else if x["quiet"] != nil { XCTAssertTrue(quiet, at) }
            else if let w = x["said"] as? String { for (k, me) in all { XCTAssertEqual(me.twin.known[w]?[field]?.at, x["at"] as? Double, "\(k) \(at)"); asked += 1 } }
            else if let w = x["expect"] as? String {
                for (k, me) in all {
                    guard let want = x["both"] ?? x[k] else { continue }
                    if want as? String == "missing" { XCTAssertNil(me.s[w], "\(k) \(at)") } else { XCTAssertEqual(me.s[w]?[field] ?? TwinValue.none, TwinValue(json: want), "\(k) \(at)") }
                    asked += 1
                }
            }
        }
        XCTAssertGreaterThan(asked, 30)
    }
    /// As it travels: written as JSON and read again.
    private func over(_ w: TwinWords) throws -> TwinWords { try JSONDecoder().decode(TwinWords.self, from: JSONEncoder().encode(w)) }

    func testWordsAreWrittenShortly() throws {
        let w: TwinWords = ["settings": ["theme": TwinWord(1_798_243_200_123, .text("maple")), "goal": TwinWord(5, .number(6)), "x": TwinWord(6, .number(0.25)), "on": TwinWord(7, .flag(true)), "off": TwinWord(8, .none)]]
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        XCTAssertEqual(String(decoding: try e.encode(w), as: UTF8.self), #"{"settings":{"goal":[5,6],"off":[8,null],"on":[7,true],"theme":[1798243200123,"maple"],"x":[6,0.25]}}"#)
        XCTAssertEqual(try over(w), w)
        XCTAssertEqual(TwinValue(json: ["b": 1, "a": [2]] as [String: Any]), .text(#"json:{"a":[2],"b":1}"#))
        XCTAssertEqual(TwinValue(json: true), .flag(true)); XCTAssertEqual(TwinValue(json: 1), .number(1)); XCTAssertEqual(TwinValue(json: NSNull()), TwinValue.none)
        XCTAssertEqual(TwinValue.text("json:[1,2]").json as? [Int], [1, 2])
    }

    // MARK: The real iPad

    private func device(_ name: String) -> (Store, AppSettings, Twin) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("twin-\(name)-\(UUID().uuidString)")
        let d = UserDefaults(suiteName: "twin-\(UUID().uuidString)")!
        return (Store(directory: dir), AppSettings(defaults: d), Twin(url: dir.appendingPathComponent("twin.json"), first: name == "ipad" ? 2 : 1))
    }

    func testEverythingThatCanChangeGoesOverAndNothingElse() throws {
        let (s1, set1, t1) = device("ipad"), (s2, set2, t2) = device("other")
        let kidney = s1.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300), c = s1.addCommittee(name: "304"), l = try XCTUnwrap(s1.addLesson(subjectID: kidney.id, committeeID: c.id, name: "Glomerular diseases", pages: 60))
        s1.addSession(StudySession(subjectID: kidney.id, subjectName: "Pathology", fileName: l.name, startedAt: Date(timeIntervalSince1970: 1_798_200_000), endedAt: Date(timeIntervalSince1970: 1_798_203_600), activeSeconds: 3600, laps: [], targetSeconds: 300, mode: .stopwatch))
        var told: [String: ShelfPlace] = [:]
        let h1 = TwinHome(store: s1, settings: set1, pictures: OwnPictures(worlds: WorldLibrary(directory: s1.directory.appendingPathComponent("w")), covers: s1.directory.appendingPathComponent("c"))), h2 = TwinHome(store: s2, settings: set2, pictures: OwnPictures(worlds: WorldLibrary(directory: s2.directory.appendingPathComponent("w")), covers: s2.directory.appendingPathComponent("c")), placed: { told.merge($0) { $1 } })
        t1.scan(h1.side); t2.scan(h2.side)
        // the records first, as a backup does it
        s2.merge(s1.makeBackup(settings: [:])); t2.scan(h2.side)
        func over() throws { t1.scan(h1.side); t2.absorb(try self.over(t1.words), h2.side); t2.scan(h2.side); t1.absorb(try self.over(t2.words), h1.side) }
        try over()
        XCTAssertEqual(set2.themeID, set1.themeID)

        // changed there
        var k = try XCTUnwrap(s2.subject(kidney.id)); k.name = "Pathology II"; k.icon = "lungs"; k.archived = true; s2.updateSubject(k)
        s2.setLessonDone(l.id, done: true, at: Date(timeIntervalSince1970: 1_798_300_000))
        var c2 = try XCTUnwrap(s2.committee(c.id)); c2.examDate = Date(timeIntervalSince1970: 1_801_000_000); s2.updateCommittee(c2)
        set2.themeID = "dune"; set2.dailyGoalHours = 9; set2.ownWays = [StudyWay(name: "Teaching my cat", symbol: "pencil")]; set2.weeklyGoalHours = 44; set2.plannedHoursToday = 7.5
        set2.place(["thing:owl": ["c": 1, "r": 0, "x": 1.25, "at": 5.0], "book:\(UUID().uuidString)": ["c": 1, "r": 2, "x": -3.0, "p": "flat", "at": 5.0], "nonsense": ["c": 1, "r": 0, "x": 1.0, "at": 5.0]])
        // and here
        var l1 = try XCTUnwrap(s1.lesson(l.id)); l1.pages = 72; s1.updateLesson(l1); set1.ownerName = "Somebody"
        try over()
        let s = try XCTUnwrap(s1.subject(kidney.id)); XCTAssertEqual(s.name, "Pathology II"); XCTAssertEqual(s.icon, "lungs"); XCTAssertTrue(s.archived); XCTAssertEqual(s.secondsPerSlide, 300)
        for x in [s1, s2] { let l = try XCTUnwrap(x.lesson(l.id)); XCTAssertEqual(l.pages, 72); XCTAssertEqual(l.doneAt, Date(timeIntervalSince1970: 1_798_300_000)); XCTAssertEqual(l.subjectID, kidney.id); XCTAssertEqual(x.committee(c.id)?.examDate, c2.examDate) }
        for x in [set1, set2] { XCTAssertEqual(x.themeID, "dune"); XCTAssertEqual(x.dailyGoalHours, 9); XCTAssertEqual(x.ownWays.map(\.name), ["Teaching my cat"]); XCTAssertEqual(x.weeklyGoalHours, 44); XCTAssertEqual(x.ownerName, "Somebody"); XCTAssertEqual(x.plannedHoursToday, 7.5); XCTAssertEqual(x.shelf.count, 2); XCTAssertEqual(x.shelf["thing:owl"]?.x, 1.25); XCTAssertNil(x.shelf["nonsense"]) }
        // written down again and again it stays the same: nothing new to say
        for _ in 0..<20 { XCTAssertFalse(t1.scan(h1.side)); XCTAssertFalse(t2.scan(h2.side)) }
        // thrown away there is thrown away here
        set2.ownWays = []
        try over()
        XCTAssertTrue(set1.ownWays.isEmpty)
        // moved here: the open library over there is told
        set1.place(["thing:owl": ["c": 0, "r": 2, "x": 2.0, "at": Date().timeIntervalSince1970 * 1000]])
        try over()
        XCTAssertEqual(told["thing:owl"]?.r, 2); XCTAssertEqual(set2.shelf["thing:owl"]?.c, 0)
        // what was studied is untouched, and there is nothing left to say
        XCTAssertEqual(s1.sessions, s2.sessions); XCTAssertEqual(s1.sessions.count, 1)
        XCTAssertFalse(t1.scan(h1.side)); XCTAssertFalse(t2.scan(h2.side))
        // and it survives being closed
        let again = Twin(url: s1.directory.appendingPathComponent("twin.json"))
        XCTAssertEqual(again.words, t1.words); XCTAssertFalse(again.scan(h1.side))
    }

    /// What was changed here stays to be said until it has arrived, whoever noticed it and whatever happens in between.
    func testWhatWasChangedIsOwedUntilItHasArrived() {
        let d = Device(2), url = FileManager.default.temporaryDirectory.appendingPathComponent("twin-\(UUID().uuidString).json")
        d.s["settings"] = ["goal": .text("5")]
        d.twin.scan(d.side, now: 10); XCTAssertTrue(d.twin.owes)
        d.twin.passedOn(d.twin.said); XCTAssertFalse(d.twin.owes)
        d.s["settings"]?["goal"] = .text("6")
        d.twin.absorb(["settings": ["theme": TwinWord(20, .text("x"))]], d.side, now: 30); XCTAssertTrue(d.twin.owes, "noticed while something came in")
        let on = d.twin.said
        d.s["settings"]?["goal"] = .text("7"); d.twin.scan(d.side, now: 40); d.twin.passedOn(on); XCTAssertTrue(d.twin.owes, "changed while it was on its way")
        d.twin.passedOn(d.twin.said); XCTAssertFalse(d.twin.owes)
        d.twin.absorb(["settings": ["theme": TwinWord(50, .text("y"))]], d.side, now: 60); XCTAssertFalse(d.twin.owes, "what came from there is not said back")
        let kept = Twin(url: url); kept.scan(d.side, now: 70); XCTAssertTrue(Twin(url: url).owes, "and after a restart")
        kept.passedOn(kept.said); XCTAssertFalse(Twin(url: url).owes)
    }

    /// An iPad that gets everything back from a complete copy repeats what was said, at the hour it was said. What the laptop has changed since then stays.
    func testACompleteCopyDoesNotWinOverWhatWasSaidLater() throws {
        let (s1, set1, t1) = device("ipad"), (s2, set2, t2) = device("laptop"), (s3, set3, t3) = device("ipad"), now = (Date().timeIntervalSince1970 * 1000).rounded()
        func relay(_ s: Store, _ t: Twin) -> RelaySync {
            let r = RelaySync(defaults: UserDefaults(suiteName: "relay-\(UUID().uuidString)")!, keychainPrefix: "test-\(UUID().uuidString)-")
            r.twin = t; r.pictures = OwnPictures(worlds: WorldLibrary(directory: s.directory.appendingPathComponent("w")), covers: s.directory.appendingPathComponent("c"))
            return r
        }
        let r1 = relay(s1, t1), r2 = relay(s2, t2), r3 = relay(s3, t3), h1 = r1.home(s1, set1), h2 = r2.home(s2, set2), h3 = r3.home(s3, set3)
        let k = s1.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300), c = s1.addCommittee(name: "304"), l = try XCTUnwrap(s1.addLesson(subjectID: k.id, committeeID: c.id, name: "Glomerular diseases", pages: 60))
        s1.addSession(StudySession(subjectID: k.id, subjectName: "Pathology", fileName: l.name, startedAt: Date(timeIntervalSince1970: 1_798_200_000), endedAt: Date(timeIntervalSince1970: 1_798_203_600), activeSeconds: 3600, laps: [], targetSeconds: 300, mode: .stopwatch))
        t1.scan(h1.side, now: now - 90_000)
        set1.dailyGoalHours = 9; set1.themeID = "dune"; set1.weeklyGoalHours = 44; set1.place(["thing:owl": ["c": 1, "r": 0, "x": 1.25, "at": 5.0]])
        var l1 = l; l1.pages = 72; s1.updateLesson(l1)
        t1.scan(h1.side, now: now - 80_000)
        let copy = try Store.decodeBackup(s1.backupData(settings: set1.backupValues(), edits: t1.words))
        // the laptop knows all that, and changes something afterwards
        r2.bringBack(copy, store: s2, settings: set2)
        XCTAssertEqual(set2.dailyGoalHours, 9); XCTAssertEqual(set2.shelf["thing:owl"]?.x, 1.25); XCTAssertEqual(s2.lesson(l.id)?.pages, 72)
        t2.scan(h2.side, now: now - 41_000)
        set2.dailyGoalHours = 4; var l2 = try XCTUnwrap(s2.lesson(l.id)); l2.pages = 75; s2.updateLesson(l2)
        t2.scan(h2.side, now: now - 40_000)
        // the app was deleted. A new one has looked at itself before the copy comes in
        t3.scan(h3.side, now: now - 20_000); XCTAssertNotEqual(set3.dailyGoalHours, 9)
        let r = r3.bringBack(copy, store: s3, settings: set3)
        XCTAssertEqual(r.sessions, 1); XCTAssertEqual(s3.sessions, s1.sessions); XCTAssertEqual(set3.dailyGoalHours, 9); XCTAssertEqual(set3.themeID, "dune"); XCTAssertEqual(set3.weeklyGoalHours, 44)
        XCTAssertEqual(set3.shelf["thing:owl"]?.x, 1.25, "the shelves come back too"); XCTAssertEqual(s3.lesson(l.id)?.pages, 72); XCTAssertEqual(s3.currentCommitteeID, c.id)
        XCTAssertEqual(t3.known["settings"]?["dailyGoalHours"], t1.known["settings"]?["dailyGoalHours"], "at the hour he said it")
        // and the word of the laptop is the later one
        t3.absorb(try over(t2.words), h3.side)
        XCTAssertEqual(set3.dailyGoalHours, 4); XCTAssertEqual(s3.lesson(l.id)?.pages, 75); XCTAssertEqual(set3.weeklyGoalHours, 44)
        t2.absorb(try over(t3.words), h2.side)
        XCTAssertEqual(set2.dailyGoalHours, 4); XCTAssertEqual(s2.lesson(l.id)?.pages, 75)
        // the old copy once more: it only adds, and there is nothing to add
        XCTAssertEqual(r3.bringBack(copy, store: s3, settings: set3).total, 0); XCTAssertEqual(set3.dailyGoalHours, 4); XCTAssertEqual(s3.lesson(l.id)?.pages, 75); XCTAssertEqual(s3.sessions.count, 1)
    }

    /// Random histories of two devices: changes, files that cross each other, everything deleted and brought back from an old copy, clocks that differ, restarts.
    /// In the end both agree, and for every field the hour counts at which he changed it himself. The laptop's half does the same in windows/test/pairdice.mjs.
    func testManyRandomHistories() throws {
        struct Dice { var s: UInt64; mutating func next(_ n: Int) -> Int { s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Int((s >> 33) % UInt64(n)) } }
        struct Sent { var state: TwinState; var words: TwinWords }
        let fields = ["settings": ["theme", "goal", "week"], "lesson:1": ["name", "pages", "done"], "lesson:2": ["name", "pages", "done"], "place:owl": ["v"], "place:book": ["v"], "current": ["committee"]], names = fields.keys.sorted()
        var restores = 0, checked = 0
        for seed in 1...600 {
            var d = Dice(s: UInt64(seed) &* 7919), now = 1_000_000.0, id = 0
            let first = [2.0, 1.0], skew = [Double(d.next(4000) - 2000), Double(d.next(4000) - 2000)]
            var dev = [Device(2), Device(1)], file: [Sent?] = [nil, nil], copies: [[Sent]] = [[], []], when: [String: [String: [String: Double]]] = [:]
            func clock(_ i: Int) -> Double { now + skew[i] }
            func fresh(_ i: Int) -> Device { let x = Device(first[i]); x.s["settings"] = ["theme": .text("system"), "goal": .text("6"), "week": .text("30")]; return x }
            for i in 0..<2 { dev[i] = fresh(i); for l in ["lesson:1", "lesson:2"] { dev[i].s[l] = ["name": .text("L"), "pages": .number(10), "done": TwinValue.none] } }
            dev[0].s["current"] = ["committee": .text("x")]
            for i in 0..<2 { dev[i].twin.scan(dev[i].side, now: clock(i)) }
            func send(_ i: Int) throws {
                dev[i].twin.scan(dev[i].side, now: clock(i))
                let f = Sent(state: dev[i].s, words: try over(dev[i].twin.words))
                file[i] = f
                if d.next(10) < 3 { copies[i].append(f) }
                for (w, l) in f.words { for (k, x) in l { let v = "\(x.value)"; when[w, default: [:]][k, default: [:]][v] = min(x.at, when[w]?[k]?[v] ?? .infinity) } }
            }
            func hear(_ i: Int) { if let f = file[1 - i] { dev[i].twin.absorb(f.words, dev[i].side, now: clock(i)) } }
            for _ in 0..<(20 + d.next(60)) {
                now += Double(200 + d.next(20_000))
                let i = d.next(2), x = d.next(100)
                if x < 45 {
                    let w = names[d.next(names.count)], f = fields[w]!
                    id += 1
                    dev[i].s[w, default: [:]][f[d.next(f.count)]] = .text("v\(id)")
                    if d.next(10) < 7 { now += 1000; dev[i].twin.scan(dev[i].side, now: clock(i)) }
                } else if x < 70 { try send(i) } else if x < 93 { hear(i) }
                else if x < 97, !copies[i].isEmpty {
                    // everything deleted; it comes back from a copy of its own, perhaps an old one, and then from what lies in Drive
                    restores += 1
                    let n = fresh(i), f = copies[i][d.next(copies[i].count)]
                    if d.next(10) < 6 { n.twin.scan(n.side, now: clock(i)) }
                    for (w, v) in f.state { n.s[w] = v }
                    n.twin.absorb(f.words, n.side, now: clock(i))
                    if let own = file[i] { n.twin.absorb(own.words, n.side, now: clock(i)) }
                    dev[i] = n
                } else if !copies[i].isEmpty { dev[i].twin.absorb(copies[i][d.next(copies[i].count)].words, dev[i].side, now: clock(i)) }
            }
            for _ in 0..<3 { now += 5000; try send(0); hear(1); now += 5000; try send(1); hear(0) }
            func clean(_ s: TwinState) -> TwinState { s.mapValues { $0.filter { $0.value != TwinValue.none } } }
            XCTAssertEqual(clean(dev[0].s), clean(dev[1].s), "history \(seed): they do not agree")
            for (w, l) in when { for (k, m) in l {
                checked += 1
                let last = m.max { $0.value < $1.value }!.key, is_ = "\(dev[0].s[w]?[k] ?? TwinValue.none)"
                XCTAssertEqual(is_, last, "history \(seed): \(w) \(k)")
            } }
            let words = [dev[0].twin.words, dev[1].twin.words]
            now += 5000; try send(0); hear(1); try send(1); hear(0)
            XCTAssertEqual(words, [dev[0].twin.words, dev[1].twin.words], "history \(seed): it never becomes quiet")
        }
        XCTAssertGreaterThan(restores, 200); XCTAssertGreaterThan(checked, 3000)
    }

    /// The very file the laptop leaves in Google Drive after everything was changed there that both have in common (windows/test/pairfile.mjs writes it).
    func testWhatTheLaptopReallySays() async throws {
        let bundle = Bundle(for: Self.self), url = try XCTUnwrap(bundle.url(forResource: "laptop-pair", withExtension: "json") ?? bundle.url(forResource: "laptop-pair", withExtension: "json", subdirectory: "Fixtures"))
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]), want = try XCTUnwrap(all["expect"] as? [String: Any])
        func id(_ k: String) throws -> UUID { try XCTUnwrap(((want[k] ?? (want["ids"] as? [String: Any])?[k]) as? String).flatMap { UUID(uuidString: $0) }, k) }
        let (store, settings, twin) = device("ipad"), before = try Store.decodeBackup(JSONSerialization.data(withJSONObject: XCTUnwrap(all["backup"])))
        store.merge(before)
        settings.apply(backup: before.settings)
        let cups = store.coffee.count, text = String(decoding: try JSONSerialization.data(withJSONObject: XCTUnwrap(all["laptop"])), as: UTF8.self)
        StubProtocol.requests = []
        StubProtocol.responder = { _, _ in (200, try! JSONSerialization.data(withJSONObject: ["ok": true, "content": text])) }
        defer { StubProtocol.responder = nil }
        let relay = RelaySync(defaults: UserDefaults(suiteName: "relay-\(UUID().uuidString)")!, keychainPrefix: "test-\(UUID().uuidString)-")
        relay.session = StubProtocol.session(); relay.twin = twin
        relay.pictures = OwnPictures(worlds: WorldLibrary(directory: store.directory.appendingPathComponent("w")), covers: store.directory.appendingPathComponent("c"))
        relay.configure(url: "https://script.example/exec", token: "t")
        defer { relay.forget() }
        let came = await relay.collectLaptop(store: store, settings: settings, force: true)
        XCTAssertNotNil(came)

        XCTAssertEqual(settings.themeID, "dune"); XCTAssertEqual(settings.heatColorHex.uppercased(), "#E5484D"); XCTAssertEqual(settings.artStyle, .pixel); XCTAssertEqual(settings.worldMotion, .epic)
        XCTAssertFalse(settings.worldInSession); XCTAssertFalse(settings.worldGrows); XCTAssertFalse(settings.worldRests); XCTAssertTrue(settings.worldOn)
        XCTAssertEqual(settings.dailyGoalHours, 9); XCTAssertEqual(settings.weeklyGoalHours, 44); XCTAssertEqual(settings.defaultLessonHours, 2.5); XCTAssertEqual(settings.weekStart, 1); XCTAssertEqual(settings.ownerName, "Somebody")
        XCTAssertEqual(settings.countdownMinutes, 95); XCTAssertTrue(settings.pomodoroOn); XCTAssertEqual(settings.restMinutes, 15); XCTAssertEqual(settings.rounds, 4); XCTAssertFalse(settings.roundsGoOn); XCTAssertFalse(settings.paceGoesPast)
        XCTAssertEqual(settings.askAfterMinutes, 5); XCTAssertEqual(settings.callBackMinutes, 20); XCTAssertFalse(settings.reviewOn); XCTAssertEqual(settings.reviewHour, 7); XCTAssertEqual(settings.readBooks, ["2026-12/1", "2026-12/2"])
        XCTAssertEqual(settings.revisionSpeed, 0.4, accuracy: 0.001); XCTAssertFalse(settings.scheduleOn)
        XCTAssertEqual(settings.ownWays.map(\.name), ["Teaching my cat"]); XCTAssertEqual(settings.ownReasons.map(\.name), ["Gym", "A call"]); XCTAssertEqual(settings.ownReasons.map(\.lost), [false, true])
        XCTAssertEqual(settings.shelf["thing:owl"]?.c, 1); XCTAssertEqual(settings.shelf["thing:owl"]?.r, 2); XCTAssertEqual(settings.shelf["thing:owl"]?.x, 1.25); XCTAssertEqual(settings.shelf["month:2026-12"]?.x, -0.9); XCTAssertEqual(settings.shelf["month:2026-12"]?.p, "face")

        // what came with 5.4: his rule for the streak, the heatmap he has chosen, until the adhan, and the slides of a file
        XCTAssertEqual(settings.streakRule, StreakRule(kind: .both, seconds: 5400, slides: 30)); XCTAssertEqual(settings.heatSpan, .custom); XCTAssertEqual(settings.heatFrom, "2026-12-01"); XCTAssertEqual(settings.heatTo, "2026-12-20")
        XCTAssertEqual(UUID(uuidString: settings.heatSubject), try id("subject")); XCTAssertTrue(settings.heatBySubject); XCTAssertFalse(settings.heatOutside); XCTAssertTrue(settings.prayerOn); XCTAssertEqual(settings.prayerEarly, 10)
        XCTAssertEqual(store.knownPages("my own file", subjectID: try id("subject")), 23)

        let done = try XCTUnwrap(store.lesson(id("done"))); XCTAssertEqual(done.doneAt, (want["doneAt"] as? String).flatMap { Fmt.iso.date(from: $0) }); XCTAssertNotNil(done.doneAt)
        let l = try XCTUnwrap(store.lesson(id("renamed"))); XCTAssertEqual(l.name, "Renamed, with \u{201C}quotes\u{201D} and a / slash"); XCTAssertEqual(l.pages, 77); XCTAssertEqual(l.day, "2027-01-04")
        XCTAssertEqual(l.start, "10:15"); XCTAssertEqual(l.end, "11:00"); XCTAssertEqual(l.lecturer, "Prof. Muster"); XCTAssertTrue(l.online); XCTAssertNil(l.doneAt)
        XCTAssertEqual(store.lesson(try id("cancelled"))?.cancelled, true); XCTAssertEqual(store.lesson(try id("dropped"))?.dropped, true)
        let s = try XCTUnwrap(store.subject(id("subject"))); XCTAssertEqual(s.name, "Pathology II"); XCTAssertEqual(s.icon, "lungs"); XCTAssertEqual(s.colorIndex, 4); XCTAssertEqual(s.secondsPerSlide, 285); XCTAssertFalse(s.archived)
        XCTAssertEqual(store.subject(try id("archived"))?.archived, true)
        let k = try XCTUnwrap(store.committee(id("committee"))); XCTAssertEqual(k.name, "Committee 305"); XCTAssertEqual(k.examDate, Fmt.iso.date(from: "2027-01-20T09:00:00Z")); XCTAssertEqual(k.revisionStartedAt, (want["revision"] as? String).flatMap { Fmt.iso.date(from: $0) })
        XCTAssertEqual(store.lessons.first { $0.name == "Chest X-ray" }?.pages, 33); XCTAssertEqual(store.subjects.first { $0.name == "Radiology" }?.colorIndex, 3); XCTAssertEqual(store.coffee.count, cups + 1)

        // it is all as the laptop said it: there is nothing to answer, however often one looks
        let side = relay.home(store, settings).side
        for _ in 0..<5 { XCTAssertFalse(twin.scan(side)) }
        // the other way round, for a test of the laptop: what this app writes after some changes here
        settings.themeID = "sakura"; settings.dailyGoalHours = 5; settings.ownWays = []
        var l2 = l; l2.pages = 78; store.updateLesson(l2)
        settings.place(["thing:owl": ["c": 0, "r": 1, "x": -2.0, "at": Date().timeIntervalSince1970 * 1000]])
        XCTAssertTrue(twin.scan(side))
        let mine = XCTAttachment(data: try store.backupData(settings: settings.backupValues(), edits: twin.words), uniformTypeIdentifier: "public.json")
        mine.name = "ipad-pair"; mine.lifetime = .keepAlways; add(mine)
    }

    func testAThemeWaitsForItsPicture() throws {
        let (s1, set1, t1) = device("ipad"), dir = s1.directory.appendingPathComponent("w"), h = TwinHome(store: s1, settings: set1, pictures: OwnPictures(worlds: WorldLibrary(directory: dir), covers: s1.directory.appendingPathComponent("c")))
        t1.scan(h.side)
        let before = set1.themeID, now = Date().timeIntervalSince1970 * 1000
        t1.absorb(["settings": ["theme": TwinWord(now, .text("my-abcd1234"))], "picture:my-abcd1234": ["mark": TwinWord(now, .text("q1"))]], h.side)
        XCTAssertEqual(set1.themeID, before); XCTAssertFalse(t1.scan(h.side), "waiting is not a change of mind")
        XCTAssertEqual(t1.words["settings"]?["theme"]?.value, .text("my-abcd1234"), "and it is still passed on")
        XCTAssertEqual(t1.waiting.count, 1)
    }

    func testThePlacesOnTheShelves() throws {
        XCTAssertNil(ShelfPlace(["c": 9, "r": 0, "x": 1.0])); XCTAssertNil(ShelfPlace(["c": 0, "r": 0])); XCTAssertNil(ShelfPlace("x")); XCTAssertNil(ShelfPlace(["c": 0, "r": 0, "x": Double.nan]))
        let p = try XCTUnwrap(ShelfPlace(["c": 1, "r": 2, "x": -1.5, "p": "upside down", "on": "book:1", "dx": 0.25, "s": 1.2, "at": 7.0]))
        XCTAssertNil(p.p); XCTAssertEqual(p.on, "book:1"); XCTAssertEqual(p.text, #"{"c":1,"dx":0.25,"on":"book:1","r":2,"s":1.2,"x":-1.5}"#)
        XCTAssertEqual(ShelfPlace(text: p.text, at: 7), p)
        XCTAssertEqual(ShelfPlace(["off": true, "at": 3.0])?.text, #"{"off":true}"#); XCTAssertEqual(ShelfPlace(["auto": true])?.auto, true)
        let d = UserDefaults(suiteName: "shelf-\(UUID().uuidString)")!, s = AppSettings(defaults: d)
        s.place(["thing:a": ["c": 0, "r": 0, "x": 1.0, "at": 10.0]]); s.place(["thing:a": ["c": 1, "r": 0, "x": 1.0, "at": 9.0]])
        XCTAssertEqual(s.shelf["thing:a"]?.c, 0, "older words change nothing")
        XCTAssertEqual(AppSettings(defaults: d).shelf, s.shelf, "and it is kept")
    }
}
