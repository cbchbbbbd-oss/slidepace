import XCTest
import SwiftUI
@testable import SlidePace

@MainActor
final class FloatingFaceTests: XCTestCase {
    private var things: [FloatingFace] { FloatingFace.allCases.filter { $0 != .ring } }

    private func engine(_ mode: StudyMode = .countdown, after seconds: Double = 0) -> (SessionEngine, FakeTime) {
        let t = FakeTime()
        let e = SessionEngine(subject: Subject(name: "Pathology", colorIndex: 0, secondsPerSlide: 300), fileName: "Hepatic failure", mode: mode, countdown: mode == .countdown ? 3600 : nil, time: t)
        t.advance(seconds)
        e.tick()
        return (e, t)
    }

    private func state(_ face: FloatingFace, after seconds: Double, moving: Bool = true) -> FaceState {
        FaceState(SessionStage(engine: engine(after: seconds).0), face: face, moving: moving)
    }

    private func bytes(_ i: UIImage) throws -> Data { try XCTUnwrap(i.cgImage?.dataProvider?.data) as Data }

    private func keep(_ image: UIImage, _ name: String) {
        let a = XCTAttachment(image: image)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    // MARK: Every thing

    func testEveryThingIsDrawnAtTheStartInTheMiddleAndAtTheEnd() throws {
        XCTAssertEqual(things.count, 15)
        for face in things {
            var seen: [Data] = []
            for (name, seconds) in [("start", 0.0), ("middle", 1800), ("end", 3600)] {
                let s = state(face, after: seconds), brush = Brush()
                XCTAssertEqual(s.isUp, name == "end", face.rawValue)
                let image = brush.image(s)
                XCTAssertEqual(image.size, Brush.window)
                let data = try bytes(image)
                XCTAssertFalse(seen.contains(data), "\(face.rawValue) looks the same at the \(name) as before")
                seen.append(data)
                keep(image, "face-\(face.rawValue)-\(name)")
            }
        }
    }

    /// The words change every second anyway: here only the thing itself is looked at.
    func testTheThingItselfMovesWithTheTime() throws {
        let size = CGSize(width: 480, height: 270)
        for face in things {
            let seen = try [0.0, 1800, 3600].map { try bytes(Brush().portrait(state(face, after: $0), size: size)) }
            XCTAssertNotEqual(seen[0], seen[1], face.rawValue)
            XCTAssertNotEqual(seen[1], seen[2], face.rawValue)
            XCTAssertNotEqual(seen[0], seen[2], face.rawValue)
        }
    }

    func testEveryThingCanBePausedLateRestedAndReadInArabic() {
        let before = Lang.code
        defer { Lang.code = before }
        for code in ["en", "ar"] {
            Lang.code = code
            for face in things {
                let (e, t) = engine(.slides, after: 420)
                let late = FaceState(SessionStage(engine: e), face: face)
                XCTAssertTrue(late.isOver)
                XCTAssertEqual(late.arabic, code == "ar")
                keep(Brush().image(late), "face-\(face.rawValue)-late-\(code)")
                e.pause()
                t.advance(60)
                let paused = FaceState(SessionStage(engine: e), face: face)
                XCTAssertTrue(paused.isStill)
                XCTAssertNil(paused.next, "nothing moves while the clock stands still")
                keep(Brush().image(paused), "face-\(face.rawValue)-paused-\(code)")
                let (open, _) = engine(.stopwatch, after: 4000)
                keep(Brush().image(FaceState(SessionStage(engine: open), face: face)), "face-\(face.rawValue)-stopwatch-\(code)")
            }
        }
    }

    // MARK: What a frame costs

    func testAStillFrameIsTheSameAndNothingIsOpenedTwice() {
        for face in things {
            let brush = Brush(), (e, t) = engine(after: 1800)
            _ = brush.image(FaceState(SessionStage(engine: e), face: face))
            let opened = Mini.opened, made = brush.made
            // the next moment of the same second: what is new is the movement, no picture and no layer
            t.advance(0.26)
            _ = brush.image(FaceState(SessionStage(engine: e), face: face))
            XCTAssertEqual(Mini.opened, opened, "\(face.rawValue) opened a picture again")
            if FaceState(SessionStage(engine: e), face: face).time == "30:00" { XCTAssertLessThanOrEqual(brush.made - made, 1, "\(face.rawValue) made its layers again") }
            t.advance(60)
            _ = brush.image(FaceState(SessionStage(engine: e), face: face))
            XCTAssertEqual(Mini.opened, opened, "\(face.rawValue) opened a picture again")
            e.pause()
            let still = FaceState(SessionStage(engine: e), face: face)
            XCTAssertEqual(still.moved, FaceState(SessionStage(engine: e), face: face).moved)
            XCTAssertEqual(still, FaceState(SessionStage(engine: e), face: face), "two equal moments are one picture")
        }
    }

    func testNeverMoreThanTenPicturesASecond() {
        for face in FloatingFace.allCases { XCTAssertLessThanOrEqual(face.rate, 9, "with the one that comes with the second") }
        for face in things {
            let (e, t) = engine(after: 100)
            var different = 0, last: FaceState?
            // looked at a hundred times in one second
            for _ in 0..<100 {
                t.advance(0.01)
                let s = FaceState(SessionStage(engine: e), face: face)
                if s != last { different += 1 }
                last = s
            }
            XCTAssertLessThanOrEqual(different, 11, face.rawValue)
            if face.rate == 0, face != .flip { XCTAssertLessThanOrEqual(different, 3, "\(face.rawValue) only changes with the second") }
        }
    }

    func testAWindowNobodySeesChangesOnceASecond() {
        for face in things {
            let (e, t) = engine(after: 100.1)
            let a = FaceState(SessionStage(engine: e), face: face, moving: false)
            t.advance(0.5)
            XCTAssertEqual(a.moved, FaceState(SessionStage(engine: e), face: face, moving: false).moved)
            XCTAssertNil(a.next)
        }
    }

    func testWhatAFrameCosts() {
        for face in things {
            let brush = Brush(), (e, t) = engine(after: 1800)
            _ = FrameRenderer.buffer(Brush.window) { brush.draw(FaceState(SessionStage(engine: e), face: face)) }
            let begun = Date()
            for _ in 0..<40 {
                t.advance(0.125)
                _ = FrameRenderer.buffer(Brush.window) { brush.draw(FaceState(SessionStage(engine: e), face: face)) }
            }
            let each = Date().timeIntervalSince(begun) / 40 * 1000
            print("FRAME \(face.rawValue): \(String(format: "%.2f", each)) ms")
            XCTAssertLessThan(each, 100, "\(face.rawValue): a frame must fit well into the time between two")
        }
    }

    // MARK: Numbers

    func testTheThingsSayTheTimeOfTheClock() {
        let start = state(.flip, after: 0), late = state(.flip, after: 754)
        XCTAssertEqual(start.seconds, 3600)
        XCTAssertEqual(start.done, 0)
        XCTAssertEqual(start.left, 1)
        XCTAssertEqual(late.seconds, 2846)
        XCTAssertEqual(late.time, "47:26")
        XCTAssertEqual(late.subject, "Pathology")
        XCTAssertEqual(late.lecture, "Hepatic failure")
        let end = state(.flip, after: 3600)
        XCTAssertEqual(end.seconds, 3600, "what was reached, not a zero")
        XCTAssertEqual(end.done, 1)
        XCTAssertEqual(end.left, 0)
        XCTAssertNil(end.next)
    }

    func testALeafTurnsAtTheBeginningOfASecond() {
        XCTAssertEqual(state(.flip, after: 10).turn, 0, accuracy: 0.26)
        XCTAssertEqual(state(.flip, after: 10.25).turn, 0.5, accuracy: 0.26)
        XCTAssertEqual(state(.flip, after: 10.7).turn, 1)
        XCTAssertEqual(state(.flip, after: 10, moving: false).turn, 1)
    }

    func testAPathOfTheLaptopIsReadRight() {
        let p = Outline.pieces("M-31-17h20M0-36l2.6 5.3 5.8.8-4.2 4.1Z")
        XCTAssertEqual(p.map { String($0.0) }, ["M", "h", "M", "l", "Z"])
        XCTAssertEqual(p[0].1, [-31, -17])
        XCTAssertEqual(p[3].1, [2.6, 5.3, 5.8, 0.8, -4.2, 4.1])
        XCTAssertEqual(Outline.path("M10 10h20v30H10Z").bounds, CGRect(x: 10, y: 10, width: 20, height: 30))
    }

    /// What he wants to get done stands where "Countdown" would; slides and rounds are said before it.
    func testHisOwnWordsStandInTheWindow() {
        var open = SessionStage(engine: engine().0), slides = SessionStage(engine: engine(.slides).0)
        XCTAssertEqual(FaceState(open, face: .candle).place, Lang.t("Countdown"))
        open.intent = "Finish the liver"
        slides.intent = "Finish the liver"
        XCTAssertEqual(FaceState(open, face: .candle).place, "Finish the liver")
        XCTAssertEqual(FrameState(open).slideText, "Finish the liver")
        XCTAssertEqual(FaceState(slides, face: .candle).place, slides.place)
    }

    // MARK: The choice

    func testWhatHeHadStaysUntilHeTakesAnother() {
        let name = "faces-\(UUID().uuidString)", d = UserDefaults(suiteName: name)!
        defer { d.removePersistentDomain(forName: name) }
        XCTAssertEqual(FloatingLook(defaults: d).face, .ring)
        FloatingLook(defaults: d).face = .candle
        XCTAssertEqual(FloatingLook(defaults: d).face, .candle)
        d.set("something from later", forKey: FloatingLook.key)
        XCTAssertEqual(FloatingLook(defaults: d).face, .ring)
    }

    func testEveryPictureIsInTheApp() {
        for name in ["timer", "flip", "hourglass", "candle", "slate", "player", "arm", "moon", "cup", "orrery", "treefull", "pot", "tape", "label", "hub", "drip", "bottle", "ship", "jar"] + Mini.covers.map({ "cover-" + $0 }) {
            XCTAssertNotNil(Mini.picture(name), name)
        }
        XCTAssertEqual(Mini.cover(["ribs"]), "skull")
        XCTAssertEqual(Mini.cover(["medal", "heart"]), "heart")
        XCTAssertEqual(Mini.cover(["medal"]), "stethoscope")
    }

    func testThePageWhereHeChooses() throws {
        let before = Lang.code
        defer { Lang.code = before }
        for code in ["en", "ar"] {
            Lang.code = code
            for face in FloatingFace.allCases {
                XCTAssertEqual(FloatingChoice.window(face).size, face == .ring ? FrameRenderer.size : Brush.window)
                XCTAssertEqual(FloatingChoice.thing(face).size, CGSize(width: 480, height: 270))
            }
            let page = NavigationStack { FloatingChoice() }.environment(\.layoutDirection, Lang.direction).frame(width: 834, height: 1194)
            let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene), host = UIHostingController(rootView: page), w = UIWindow(windowScene: scene)
            w.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
            w.rootViewController = host
            w.makeKeyAndVisible()
            let end = Date().addingTimeInterval(6)
            while Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }
            let r = UIGraphicsImageRenderer(bounds: w.bounds)
            keep(r.image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) }, "face-page-\(code)")
            w.isHidden = true
        }
    }
}
