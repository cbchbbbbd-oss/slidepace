import XCTest
import SwiftUI
import AVKit
@testable import SlidePace

@MainActor
final class SessionControllerTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ctl-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func make(_ seconds: Int = 60) -> (SessionController, FakeTime, SoundPlayer, Subject) {
        let subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: seconds)
        let t = FakeTime()
        let sound = SoundPlayer()
        let c = SessionController(subject: subject, fileName: "L3.pdf", store: store, settings: settings, sound: sound, time: t, startTimer: false)
        return (c, t, sound, subject)
    }

    func testAlertPlaysChosenSoundAndMuteSilencesIt() {
        settings.sound = .chime
        let (c, t, sound, _) = make()
        t.advance(61); c.tick()
        XCTAssertEqual(sound.playCount, 1)
        XCTAssertEqual(sound.lastPlayed, "chime")
        c.muted = true
        c.nextSlide()
        t.advance(61); c.tick()
        XCTAssertEqual(c.engine.alertCount, 2, "the alert still happens visually")
        XCTAssertEqual(sound.playCount, 1, "but no sound while muted")
        c.end(syncAfter: false)
    }

    func testNoSoundOptionStaysSilent() {
        settings.sound = .none
        let (c, t, sound, _) = make()
        t.advance(61); c.tick()
        XCTAssertEqual(c.engine.alertCount, 1)
        XCTAssertEqual(sound.playCount, 0)
        c.end(syncAfter: false)
    }

    func testRepeatSettingIsLive() {
        let (c, t, sound, _) = make()
        settings.repeatSeconds = 30
        t.advance(61); c.tick()
        t.advance(31); c.tick()
        XCTAssertEqual(sound.playCount, 2)
        c.end(syncAfter: false)
    }

    func testEndAndSaveStoresSessionAndClearsSafetyCopy() {
        let (c, t, _, subject) = make()
        t.advance(50); c.nextSlide()
        t.advance(40); c.togglePause()
        t.advance(500); c.togglePause()
        t.advance(10)
        c.setTarget(95)
        XCTAssertEqual(store.subject(subject.id)?.secondsPerSlide, 90, "changing the limit during a session updates the subject")
        let s = c.end(pagesDone: 4, note: " ok ", syncAfter: false)
        XCTAssertEqual(s.pagesDone, 4)
        XCTAssertEqual(s.note, "ok")
        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.sessions[0].laps, [50, 50])
        XCTAssertEqual(store.sessions[0].activeSeconds, 100, accuracy: 0.01)
        XCTAssertEqual(Store(directory: dir, exportURL: nil).sessions.count, 1, "no duplicate from the safety copy")
    }

    func testEverySessionIsKeptEvenAShortOne() {
        let (c, t, _, _) = make()
        t.advance(3)
        c.end(syncAfter: false)
        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(Store(directory: dir, exportURL: nil).sessions.count, 1)
    }

    func testStopwatchSessionWindowButtonPauses() {
        let subject = store.addSubject(name: "Renal", colorIndex: 5, secondsPerSlide: 300)
        let t = FakeTime()
        let c = SessionController(subject: subject, fileName: "Renal.pdf", mode: .stopwatch, pagesPlanned: 20, store: store,
                                  settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(120)
        c.floating.handleWindowPlayPause()
        XCTAssertTrue(c.engine.isPaused)
        c.floating.handleWindowPlayPause()
        XCTAssertFalse(c.engine.isPaused)
        let s = c.end(pagesDone: 18, syncAfter: false)
        XCTAssertEqual(s.mode, .stopwatch)
        XCTAssertEqual(s.pagesPlanned, 20)
        XCTAssertEqual(s.pagesDone, 18)
    }

    func testRunningSessionLeavesSafetyCopy() {
        let (c, t, _, _) = make()
        t.advance(30); c.nextSlide()
        t.advance(20); c.togglePause()
        let reopened = Store(directory: dir, exportURL: nil)
        XCTAssertEqual(reopened.sessions.count, 0, "it is not over: it opens again")
        XCTAssertEqual(reopened.resumable?.asSession().laps, [30, 20])
        _ = c
    }
}

@MainActor
final class FloatingTests: XCTestCase {
    func makeEngine(_ seconds: Int = 300) -> (SessionEngine, FakeTime) {
        let t = FakeTime()
        return (SessionEngine(subject: Subject(name: "Pharmacology", colorIndex: 0, secondsPerSlide: seconds), fileName: "", time: t), t)
    }

    func testFrameRendersAtFloatingSizeWithVisibleContent() throws {
        let (e, t) = makeEngine()
        t.advance(42)
        let state = FrameState(engine: e)
        XCTAssertEqual(state.timeText, "4:18")
        XCTAssertFalse(state.isOver)
        let pb = try XCTUnwrap(FrameRenderer.pixelBuffer(state))
        XCTAssertEqual(CVPixelBufferGetWidth(pb), 640)
        XCTAssertEqual(CVPixelBufferGetHeight(pb), 360)

        let img = FrameRenderer.image(state)
        let cg = try XCTUnwrap(img.cgImage)
        let data = try XCTUnwrap(cg.dataProvider?.data) as Data
        var distinct = Set<UInt32>()
        let bpr = cg.bytesPerRow
        for y in stride(from: 0, to: cg.height, by: 7) {
            for x in stride(from: 0, to: cg.width, by: 7) {
                let o = y * bpr + x * 4
                distinct.insert(UInt32(data[o]) << 16 | UInt32(data[o + 1]) << 8 | UInt32(data[o + 2]))
            }
        }
        XCTAssertGreaterThan(distinct.count, 20, "frame should contain text and the progress bar, not a flat colour")
        attach(img, "floating-normal")

        t.advance(300)
        let over = FrameState(engine: e)
        XCTAssertTrue(over.isOver)
        XCTAssertEqual(over.timeText, "+0:42")
        attach(FrameRenderer.image(over), "floating-over")
        e.pause()
        attach(FrameRenderer.image(FrameState(engine: e)), "floating-paused")
    }

    func testWindowPlayPauseButtonMeansNextSlideOrResume() {
        let (e, t) = makeEngine()
        let f = FloatingTimer()
        f.attach(e)
        t.advance(90)
        f.handleWindowPlayPause()
        XCTAssertEqual(e.completedLaps, [90])
        e.pause()
        f.handleWindowPlayPause()
        XCTAssertFalse(e.isPaused, "while paused, the window button resumes")
        XCTAssertEqual(e.completedLaps.count, 1)
        XCTAssertEqual(f.windowButtonPresses, 2)
        f.detach()
    }

    func testPlaybackDelegateAnswers() {
        let (e, _) = makeEngine()
        let f = FloatingTimer()
        f.attach(e)
        if AVPictureInPictureController.isPictureInPictureSupported() {
            XCTAssertTrue(f.isSupported)
        }
        f.detach()
    }

    func attach(_ image: UIImage, _ name: String) {
        let a = XCTAttachment(image: image)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}

/// Renders the timer screen at Slide Over and full-screen widths, for review.
@MainActor
final class LayoutRenderTests: XCTestCase {
    func render(width: CGFloat, height: CGFloat, name: String, locale: String) throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("render-\(UUID().uuidString)")
        let store = Store(directory: dir, exportURL: nil)
        let settings = AppSettings(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        let subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        let t = FakeTime()
        let c = SessionController(subject: subject, fileName: "Inflammation – Lecture 3.pdf", store: store, settings: settings,
                                  sound: SoundPlayer(), time: t, startTimer: false)
        for lap in [250.0, 330, 280] { t.advance(lap); c.nextSlide() }
        t.advance(131)
        let view = SessionView(controller: c, onClose: {})
            .environmentObject(store)
            .environmentObject(settings)
            .environment(\.locale, Locale(identifier: locale))
            .environment(\.layoutDirection, locale.hasPrefix("ar") ? .rightToLeft : .leftToRight)
            .frame(width: width, height: height)
        let r = ImageRenderer(content: view)
        r.scale = 2
        let img = try XCTUnwrap(r.uiImage, "render failed")
        XCTAssertEqual(img.size.width, width, accuracy: 1)
        let a = XCTAttachment(image: img)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        c.end(syncAfter: false)
        try? FileManager.default.removeItem(at: dir)
    }

    func testSlideOverWidth() throws { try render(width: 340, height: 760, name: "layout-slideover-340", locale: "en") }
    func testNarrowWindow() throws { try render(width: 500, height: 700, name: "layout-window-500", locale: "en") }
    func testFullScreen() throws { try render(width: 1032, height: 1376, name: "layout-full-1032", locale: "en") }
    func testFullScreenLandscape() throws { try render(width: 1376, height: 1032, name: "layout-landscape-1376", locale: "en") }
}
