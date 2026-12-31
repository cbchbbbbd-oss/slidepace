import XCTest
@testable import SlidePace

/// The roads, the skies and the long journeys. What is expected here was worked out by the laptop (windows/src/model/roads.js): both devices write the same words into one ledger.
@MainActor
final class RoadTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var subject: Subject!
    let three = ["fjord", "abyss", "canyon"]

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("road-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "road-\(UUID().uuidString)")!)
        subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    private func session(_ road: String?, day: Double, active: Double = 5400, sitting: Sitting? = nil) -> StudySession {
        let start = Date(timeIntervalSince1970: 1_800_000_000 + day * 86400)
        var s = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: "", startedAt: start, endedAt: start.addingTimeInterval(active), activeSeconds: active, laps: [], targetSeconds: 5400, mode: .countdown)
        s.road = road
        s.sitting = sitting
        return s
    }

    func testTheFilesAreThere() {
        XCTAssertEqual(Roads.roads.count, 20)
        XCTAssertEqual(Roads.skies.count, 20)
        XCTAssertEqual(Roads.longs.map(\.id), ["silk", "river", "summit", "ocean", "express"])
        XCTAssertEqual(Roads.longs[0].stages.map(\.id), ["silk.1", "silk.2", "silk.3", "silk.4", "silk.5", "silk.6"])
        XCTAssertEqual(Roads.longs[0].stages.map(\.pic), ["silk1", "silk2", "silk3", "silk4", "silk5", "silk6"])
        XCTAssertEqual(Roads.longs[0].stages.map { Int($0.to.rounded()) }, [1067, 2133, 3200, 4267, 5333, 6400])
        XCTAssertEqual(Roads.road("silk.2")?.camp?.en, "Mesa Spring")
        for r in Roads.roads { XCTAssertNotNil(Roads.url(r.pic, "webp"), r.id); XCTAssertNotNil(Roads.url(r.pic + "-small", "webp"), r.id) }
    }

    // MARK: How far

    private func told(_ active: Double, _ all: Double?, complete: Bool = false) -> (stage: RoadStage, text: String?) {
        let s = Roads.stage(three, active: active, all: all, complete: complete)
        return (stage: s, text: Roads.travelled(three, s))
    }

    func testOneRoadForAnHour() {
        let a = told(1620, 3600)
        XCTAssertEqual(a.stage, RoadStage(id: "fjord", i: 0, n: 1, share: 0.45))
        XCTAssertEqual(a.text, "fjord:0.45")
        XCTAssertEqual(told(5000, 5400).text, "fjord:0.93")
        XCTAssertEqual(told(60, 3600).text, "fjord:0.02")
        XCTAssertNil(told(20, 3600).text, "hardly begun: nothing to tell")
        XCTAssertNil(Roads.travelled([], Roads.stage([], active: 1620, all: 3600, complete: false)))
    }

    func testThreeRoadsForThreeHours() {
        let a = told(5112, 10800)
        XCTAssertEqual(a.stage.id, "abyss")
        XCTAssertEqual(a.stage.i, 1)
        XCTAssertEqual(a.stage.n, 3)
        XCTAssertEqual(a.stage.share, 0.42, accuracy: 1e-9)
        XCTAssertEqual(a.text, "fjord:1,abyss:0.42")
        let end = told(10800, 10800, complete: true)
        XCTAssertEqual(end.stage, RoadStage(id: "canyon", i: 2, n: 3, share: 1))
        XCTAssertEqual(end.text, "fjord:1,abyss:1,canyon:1")
    }

    func testWithoutAnEndARoadForEveryHour() {
        let a = told(5112, nil)
        XCTAssertNil(a.stage.n)
        XCTAssertEqual(a.text, "fjord:1,abyss:0.42")
        let b = told(16200, nil)
        XCTAssertEqual(b.stage, RoadStage(id: "abyss", i: 4, n: nil, share: 0.5))
        XCTAssertEqual(b.text, "fjord:1,abyss:1,canyon:1,fjord:1,abyss:0.5")
    }

    func testTheEngineKnowsHowLongTheWayIs() {
        let t = FakeTime()
        let slides = SessionEngine(subject: subject, fileName: "", pagesPlanned: 40, time: t)
        slides.road = three
        t.advance(9000)
        XCTAssertEqual(slides.way, RoadStage(id: "canyon", i: 2, n: 3, share: 0.25))
        let free = SessionEngine(subject: subject, fileName: "", mode: .stopwatch, time: t)
        XCTAssertNil(free.way.n)
        XCTAssertNil(free.way.id, "the round clock has no road")
    }

    // MARK: What is written down

    func testARecordTellsOfItsRoadAndOneWithoutARoadIsAsBefore() throws {
        let t = FakeTime()
        let plain = SessionEngine(subject: subject, fileName: "", mode: .countdown, countdown: 3600, time: t)
        let way = SessionEngine(subject: subject, fileName: "", mode: .countdown, countdown: 3600, time: t)
        way.road = three
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(plain.snapshot()), as: UTF8.self).contains("\"road\""))
        t.advance(1620)
        XCTAssertEqual(SessionEngine(resuming: way.snapshot(), subject: subject, time: t).road, three)
        let a = String(decoding: try JSONEncoder().encode(plain.finish()), as: UTF8.self), b = try JSONEncoder().encode(way.finish())
        XCTAssertFalse(a.contains("\"road\""))
        XCTAssertEqual(try JSONDecoder().decode(StudySession.self, from: b).road, "fjord:0.45")
    }

    func testPlansWithoutARoadReadAsBefore() throws {
        let old = Data(#"{"focus":5400,"rest":900,"rounds":3,"goesOn":true}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(Pomodoro.self, from: old).road)
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(Pomodoro(focus: 5400, rest: 900, rounds: 3)), as: UTF8.self).contains("road"))
    }

    func testSettingsTravelUnderTheNamesOfTheLaptop() {
        XCTAssertEqual(settings.studyLook, .road)
        settings.studyLook = .sky; settings.roadPick = "orion"; settings.roadNames = false; settings.longHours = 0; settings.longPick = "ocean"
        let v = settings.backupValues()
        XCTAssertEqual(["studyLook", "roadPick", "roadNames", "longHours", "longPick"].map { v[$0] }, ["sky", "orion", "0", "0", "ocean"])
        let other = AppSettings(defaults: UserDefaults(suiteName: "road-\(UUID().uuidString)")!)
        other.apply(backup: v)
        XCTAssertEqual(other.studyLook, .sky); XCTAssertEqual(other.roadPick, "orion"); XCTAssertFalse(other.roadNames); XCTAssertEqual(other.longHours, 0); XCTAssertEqual(other.longPick, "ocean")
        XCTAssertTrue(Set(["studyLook", "roadPick", "roadNames", "longHours", "longPick"]).isSubset(of: AppSettings.later))
    }

    // MARK: Long journeys

    /// Hours, the stage he starts from, and what the laptop gives for it (dayPlan in windows/src/model/roads.js).
    func testADayOnALongJourney() {
        func day(_ h: Int, _ at: Int) -> Pomodoro { Roads.dayPlan(h, "silk", at: at) }
        func plan(_ focus: Double, _ legs: [Double], _ steps: [Int]) -> Pomodoro { Pomodoro(focus: focus, rest: 600, rounds: legs.count, goesOn: true, road: "silk", legs: legs, steps: steps) }
        XCTAssertEqual(day(5, 0), plan(5400, [5400, 5400, 3600, 3600], [2, 2, 1, 1]))
        XCTAssertEqual(day(5, 2), plan(5400, [5400, 3600, 3600], [2, 1, 1]))
        XCTAssertEqual(day(8, 0), plan(5400, [5400, 5400, 5400, 5400, 3600, 3600], [1, 1, 1, 1, 1, 1]))
        XCTAssertEqual(day(8, 2), plan(5400, [5400, 5400, 3600, 3600], [1, 1, 1, 1]))
        XCTAssertEqual(day(10, 0), plan(6000, [6000, 6000, 6000, 6000, 6000, 6000], [1, 1, 1, 1, 1, 1]))
        XCTAssertEqual(day(10, 2), plan(6000, [6000, 6000, 6000, 6000], [1, 1, 1, 1]))
        for at in [0, 2] { XCTAssertEqual(day(0, at), Pomodoro(focus: 5400, rest: 600, rounds: 0, goesOn: true, road: "silk")) }
        for h in [5, 8, 10] { XCTAssertEqual(day(h, 0).study, Double(h) * 3600, "\(h) hours of study") }
        XCTAssertEqual(day(5, 0).whole, 5 * 3600 + 3 * 600)
        XCTAssertNil(day(0, 0).whole)
    }

    func testAnOldPlanStillReads() throws {
        let old = try JSONDecoder().decode(Pomodoro.self, from: Data(#"{"focus":1500,"rest":300,"rounds":4,"goesOn":true,"road":"silk"}"#.utf8))
        XCTAssertEqual(old.focus(of: 3), 1500)
        XCTAssertEqual(old.stages(of: 3), 1)
        XCTAssertEqual(old.study, 6000)
    }

    func testOnFromTheLastCamp() {
        var l = [session("silk.1:1", day: 0), session("silk.2:1", day: 1), session("silk.3:0.42", day: 2, active: 2268)]
        XCTAssertEqual(Roads.longAt("silk", l), LongAt(stage: 2, whole: 0, seconds: 13068))
        XCTAssertEqual(Roads.longAt("ocean", l), LongAt())
        XCTAssertEqual(Roads.ways(.road, startedAt: Date(), pick: "silk", sessions: l), ["silk.3", "silk.4", "silk.5", "silk.6", "silk.1", "silk.2"])
        l += (3...6).map { session("silk.\($0):1", day: Double($0)) }
        XCTAssertEqual(Roads.longAt("silk", l), LongAt(stage: 0, whole: 1, seconds: 34668), "the end is the beginning")
        l.append(session("silk.1:1", day: 7))
        XCTAssertEqual(Roads.longAt("silk", l).stage, 1, "he has set off again")
        // the order in which they are kept says nothing
        XCTAssertEqual(Roads.longAt("silk", l.reversed()).stage, 1)
    }

    func testTheNextRoundIsTheNextStage() throws {
        let t = FakeTime()
        let c = SessionController(subject: subject, mode: .countdown, pomodoro: Roads.dayPlan(5, "summit"), store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        c.pave()
        XCTAssertEqual(c.engine.road?.first, "summit.1")
        XCTAssertEqual(c.engine.stages, 2, "two stages before the first rest")
        t.advance(5401); c.tick()
        XCTAssertEqual(c.rest?.length, 600)
        t.advance(600); c.tick()
        XCTAssertEqual(c.round, 2)
        XCTAssertEqual(store.sessions.first?.road, "summit.1:1,summit.2:1")
        XCTAssertEqual(c.engine.road?.first, "summit.3")
        c.pave(.dial, pick: "")
        XCTAssertNil(c.engine.road)
        XCTAssertNil(c.pomodoro?.road)
    }

    // MARK: Which road

    func testSomewhereNewEachTime() {
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(Roads.ways(.road, startedAt: at, pick: "", sessions: []), ["jungle", "coast", "dunes", "isles", "steppe", "fjord", "alps", "delta"])
        XCTAssertEqual(Roads.ways(.sky, startedAt: at, pick: "", sessions: []), ["taurus", "gemini", "cassiopeia", "sagittarius", "delphinus", "orion", "leo", "carina"])
        let l = [session("jungle:1,coast:0.5", day: 0)]
        XCTAssertEqual(Array(Roads.ways(.road, startedAt: at, pick: "coast", sessions: l).prefix(3)), ["coast", "dunes", "isles"])
        XCTAssertEqual(Roads.travels(l), ["jungle": RoadTold(times: 1, whole: 1, seconds: 3600), "coast": RoadTold(times: 1, whole: 0, seconds: 1800)])
    }

    /// Two subjects on one clock are two records of one sitting: the road was walked once, and all of the time belongs to it.
    func testOneSittingIsOneWalk() {
        let whole = Sitting(id: UUID(), seconds: 5400, target: 5400)
        let l = [session("fjord:1", day: 0, active: 3600, sitting: whole), session("fjord:1", day: 0.01, active: 1800, sitting: whole)]
        XCTAssertEqual(Roads.travels(l)["fjord"], RoadTold(times: 1, whole: 1, seconds: 5400))
    }

    // MARK: The sky

    func testTheStarsOfOrionAreLitInTheOrderOfTheLaptop() throws {
        let o = try XCTUnwrap(Roads.road("orion"))
        XCTAssertEqual(o.places.map(\.en), ["Meissa", "Betelgeuse", "Bellatrix", "Mintaka", "Alnilam", "Alnitak", "Saiph", "Rigel"])
        XCTAssertEqual(o.places.map(\.star), [0, 1, 2, 3, 4, 5, 6, 7])
        for (a, b) in zip(o.places.map(\.at), [0, 0.099819, 0.224808, 0.341322, 0.388203, 0.434472, 0.720944, 0.856155]) { XCTAssertEqual(a, b, accuracy: 1e-5) }
        XCTAssertEqual(o.steps.last?.to, 1)
        XCTAssertEqual(o.place(at: 0.3), 2)
    }
}
