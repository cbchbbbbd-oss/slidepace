import XCTest
import SwiftUI
@testable import SlidePace

/// The countdown, what it earns, the day's challenges, and what the iPad shows while the app is closed.
@MainActor
final class CountdownTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var subject: Subject!
    let cal = AppCalendar.current

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("cd-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "cd-\(UUID().uuidString)")!)
        subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func engine(minutes: Int) -> (SessionEngine, FakeTime) {
        let t = FakeTime()
        return (SessionEngine(subject: subject, fileName: "L3.pdf", mode: .countdown, countdown: Double(minutes * 60), time: t), t)
    }

    /// A saved countdown today: `studied` of `length` minutes.
    @discardableResult
    func save(_ studied: Double, of length: Int, to s: Subject? = nil, ended: Date? = nil) -> StudySession {
        let end = ended ?? cal.startOfDay(for: Date()).addingTimeInterval(20 * 3600)
        let who = s ?? subject!
        let x = StudySession(subjectID: who.id, subjectName: who.name, fileName: "", startedAt: end.addingTimeInterval(-studied * 60), endedAt: end,
                             activeSeconds: studied * 60, laps: [], targetSeconds: length * 60, mode: .countdown)
        store.addSession(x)
        return x
    }

    // MARK: The clock

    func testCountdownRunsToZeroRingsOnceAndStandsStill() {
        let (e, t) = engine(minutes: 90)
        var rings = 0
        e.onAlert = { rings += 1 }
        XCTAssertEqual(e.displayTime, "1:30:00")
        t.advance(3600); e.tick()
        XCTAssertEqual(e.displayTime, "30:00")
        XCTAssertEqual(e.missing, 1800, accuracy: 0.01)
        XCTAssertFalse(e.isOver); XCTAssertEqual(rings, 0)
        XCTAssertEqual(e.ringsAt, t.now().addingTimeInterval(1800))
        // the app sleeps and only notices 10 minutes late
        t.advance(2400); e.tick(); e.tick()
        XCTAssertEqual(rings, 1)
        XCTAssertTrue(e.isComplete)
        XCTAssertEqual(e.activeSeconds, 5400, "the time studied is the length you chose, not a second more")
        XCTAssertEqual(e.completedAt, t.now().addingTimeInterval(-600))
        t.advance(9999); e.tick(); e.resume(); e.nextSlide()
        XCTAssertEqual(e.activeSeconds, 5400)
        let s = e.finish()
        XCTAssertTrue(s.finishedCountdown); XCTAssertTrue(s.countsForAwards)
        XCTAssertEqual(s.endedAt, e.completedAt, "it ended when the bell rang, not when you saved it")
        XCTAssertEqual(s.laps, []); XCTAssertEqual(s.slides, 0)
    }

    func testPausingMovesTheBellAndStoppingEarlyIsRemembered() {
        let (e, t) = engine(minutes: 60)
        t.advance(600); e.pause()
        XCTAssertNil(e.ringsAt)
        t.advance(5000); e.tick()
        XCTAssertFalse(e.isComplete, "a paused countdown never rings")
        XCTAssertEqual(e.remaining, 3000, accuracy: 0.01)
        e.resume()
        t.advance(1200)
        let s = e.finish()
        XCTAssertEqual(s.activeSeconds, 1800, accuracy: 0.01)
        XCTAssertTrue(s.stoppedEarly); XCTAssertFalse(s.countsForAwards)
    }

    func testMakingItLongerKeepsWhatWasReached() {
        let (e, t) = engine(minutes: 25)
        e.extendCountdown(by: 300)
        XCTAssertEqual(e.target, 1800)
        t.advance(1800); e.tick()
        XCTAssertTrue(e.isComplete)
        e.extendCountdown(by: 900)
        XCTAssertFalse(e.isComplete); XCTAssertFalse(e.isPaused)
        XCTAssertEqual(e.missing, 0)
        t.advance(300)
        let s = e.finish()
        XCTAssertEqual(s.targetSeconds, 1800, "the 30 minutes you did reach")
        XCTAssertEqual(s.activeSeconds, 2100, accuracy: 0.01)
        XCTAssertTrue(s.countsForAwards)

        let (f, _) = engine(minutes: 175)
        f.extendCountdown(by: 900)
        XCTAssertEqual(f.target, 180 * 60, "3 hours is the most")
        XCTAssertFalse(f.canExtend)
    }

    func testLengthsStayBetweenFiveMinutesAndThreeHours() {
        XCTAssertEqual(Countdown.clamp(0), 5); XCTAssertEqual(Countdown.clamp(1000), 180)
        XCTAssertEqual(Countdown.clamp(100), 100); XCTAssertEqual(Countdown.clamp(62), 60)
        XCTAssertEqual(Countdown.covering(61 * 60), 65)
        XCTAssertEqual(Countdown.covering(9999 * 60), 180)
    }

    // MARK: Time counts, awards don't

    func testStoppingEarlyCountsAsTimeButEarnsNothing() {
        store.quiet = false
        save(70, of: 90)
        XCTAssertEqual(store.todaySeconds(), 4200, accuracy: 1)
        XCTAssertEqual(store.seconds(in: nil), 4200, accuracy: 1)
        XCTAssertGreaterThan(store.daySeconds().values.reduce(0, +), 4000, "it is on the heatmap")
        XCTAssertEqual(store.streak(now: cal.startOfDay(for: Date()).addingTimeInterval(21 * 3600)), 1)
        XCTAssertTrue(store.achievements.isEmpty, "not even the first session: \(store.achievements.map(\.key))")
        XCTAssertEqual(store.todayAwardSeconds(), 0, accuracy: 1)
        XCTAssertEqual(store.weekAwardSeconds(), 0)

        save(90, of: 90, ended: cal.startOfDay(for: Date()).addingTimeInterval(23 * 3600))
        for k in ["first-session", "hour-day", "bell-1", "bell-90"] { XCTAssertTrue(store.hasAchievement(k), k) }
        XCTAssertEqual(store.todayAwardSeconds(), 5400, accuracy: 1)
        XCTAssertEqual(store.todaySeconds(), 9600, accuracy: 1)
    }

    func testAFullThreeHourCountdownIsAMarathonAndAShortOneIsNot() {
        save(179, of: 180)
        XCTAssertFalse(store.hasAchievement("marathon"))
        save(180, of: 180, ended: cal.startOfDay(for: Date()).addingTimeInterval(24 * 3600 - 60))
        XCTAssertTrue(store.hasAchievement("marathon"))
    }

    // MARK: No subject

    func testStudyWithoutASubjectAndChoosingOneAtTheEnd() {
        let g = store.generalSubject()
        XCTAssertEqual(store.generalSubject().id, g.id)
        XCTAssertEqual(store.activeSubjects.map(\.name), ["Pathology"], "it is not in the list of subjects")
        let t = FakeTime(); t.current = Date()
        let c = SessionController(subject: g, fileName: "", mode: .countdown, countdown: 1500, method: .questions, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(1500); c.tick()
        let s = c.end(subject: subject, lesson: "Neoplasia", syncAfter: false)
        XCTAssertEqual(s.subjectID, subject.id); XCTAssertEqual(s.subjectName, "Pathology"); XCTAssertEqual(s.fileName, "Neoplasia")
        XCTAssertEqual(store.sessions.first?.method, "questions")

        let d = SessionController(subject: g, fileName: "", mode: .stopwatch, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(120)
        XCTAssertFalse(d.canDiscard, "after a minute it is study time and stays")
        XCTAssertEqual(d.end(syncAfter: false).subjectID, Subject.generalID)
        XCTAssertEqual(store.todayShares().count, 2)

        let before = store.sessions.count
        let m = SessionController(subject: g, fileName: "", mode: .stopwatch, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(20)
        XCTAssertTrue(m.canDiscard)
        m.discard()
        XCTAssertEqual(store.sessions.count, before)
        XCTAssertNil(Store(directory: dir, exportURL: nil).resumable, "nothing comes back after a mistake")
    }

    func testTheDayIsSharedBetweenSubjectsAndSplitAtMidnight() {
        let other = store.addSubject(name: "Physiology", colorIndex: 5, secondsPerSlide: 300)
        let midnight = cal.startOfDay(for: Date())
        save(60, of: 60, ended: midnight.addingTimeInterval(1800))          // half of it belongs to yesterday
        save(120, of: 120, to: other, ended: midnight.addingTimeInterval(10 * 3600))
        let shares = store.todayShares()
        XCTAssertEqual(shares.map(\.name), ["Physiology", "Pathology"])
        XCTAssertEqual(shares[1].seconds, 1800, accuracy: 1)
        XCTAssertEqual(store.todaySeconds(), 9000, accuracy: 1)
        XCTAssertEqual(store.todaySeconds(subjectID: other.id), 7200, accuracy: 1)
    }

    // MARK: The bell and the safety copy

    func testTheBellRingsUnlessMutedOrLate() {
        let sound = SoundPlayer(), t = FakeTime()
        func run(_ late: Double, muted: Bool = false) -> Int {
            let c = SessionController(subject: subject, fileName: "", mode: .countdown, countdown: 300, store: store, settings: settings, sound: sound, time: t, startTimer: false)
            c.muted = muted
            let before = sound.playCount
            t.advance(300 + late); c.tick()
            XCTAssertTrue(c.engine.isComplete)
            c.end(syncAfter: false)
            return sound.playCount - before
        }
        XCTAssertEqual(run(0.2), 1)
        XCTAssertEqual(sound.lastPlayed, "bell")
        XCTAssertEqual(run(0.2, muted: true), 0)
        XCTAssertEqual(run(1200), 0, "the notification rang while the app slept")
        XCTAssertNotNil(Bundle.main.url(forResource: "bell", withExtension: "wav"))
        settings.sound = .none
        XCTAssertEqual(run(0.2), 0)
    }

    func testASessionGoesOnAfterTheAppWasClosed() throws {
        let t = FakeTime()
        let c = SessionController(subject: subject, fileName: "L3.pdf", mode: .countdown, countdown: 3600, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(600); c.togglePause(); c.togglePause()   // writes the safety copy
        let again = Store(directory: dir, exportURL: nil)
        let snap = try XCTUnwrap(again.resumable)
        XCTAssertEqual(again.sessions.count, 0, "nothing is closed behind your back")
        t.advance(1200)
        let e = SessionEngine(resuming: snap, subject: subject, time: t)
        XCTAssertEqual(e.activeSeconds, 1800, accuracy: 0.01)
        XCTAssertNil(e.gap, "a countdown simply goes on")
        t.advance(3000); e.tick()
        XCTAssertTrue(e.isComplete)
        XCTAssertEqual(e.activeSeconds, 3600)
        // closed again after the bell: still complete
        let done = SessionEngine(resuming: e.snapshot(), subject: subject, time: t)
        XCTAssertTrue(done.isComplete)
        c.end(syncAfter: false)
    }

    func testAStopwatchAsksAboutTheTimeItWasClosed() {
        let t = FakeTime()
        let a = SessionEngine(subject: subject, fileName: "", mode: .stopwatch, time: t)
        t.advance(600)
        let snap = a.snapshot()
        t.advance(4000)
        let keep = SessionEngine(resuming: snap, subject: subject, time: t)
        XCTAssertEqual(keep.gap ?? 0, 4000, accuracy: 0.01)
        keep.keepGap()
        XCTAssertEqual(keep.activeSeconds, 4600, accuracy: 0.01)
        let drop = SessionEngine(resuming: snap, subject: subject, time: t)
        drop.dropGap()
        XCTAssertNil(drop.gap)
        XCTAssertEqual(drop.activeSeconds, 600, accuracy: 0.01)
        t.advance(60)
        XCTAssertEqual(drop.activeSeconds, 660, accuracy: 0.01)
        // or the first part of it was study; never more than there was
        let part = SessionEngine(resuming: snap, subject: subject, time: t)
        part.dropGap(keep: 900)
        XCTAssertNil(part.gap); XCTAssertEqual(part.activeSeconds, 1500, accuracy: 0.01)
        let much = SessionEngine(resuming: snap, subject: subject, time: t), all = much.gap ?? 0
        much.dropGap(keep: 1e6)
        XCTAssertEqual(much.activeSeconds, 600 + all, accuracy: 0.01)

        // slides keep their places; a paused session has nothing to ask
        let s = SessionEngine(subject: subject, fileName: "", time: t)
        t.advance(100); s.nextSlide(); t.advance(50); s.pause()
        let back = SessionEngine(resuming: s.snapshot(), subject: subject, time: { t.advance(5000); return t }())
        XCTAssertEqual(back.completedLaps, [100]); XCTAssertTrue(back.isPaused); XCTAssertNil(back.gap)
        XCTAssertEqual(back.currentLapElapsed, 50, accuracy: 0.01)
    }

    // MARK: Outside the app

    func testTheCardSaysWhereYouStand() {
        let t = FakeTime()
        let e = SessionEngine(subject: subject, fileName: "Inflammation.pdf", time: t)
        t.advance(200); e.nextSlide(); t.advance(100)
        var s = SessionCardCenter.state(e, today: 1000, now: t.now())
        XCTAssertEqual(s.subject, "Pathology"); XCTAssertEqual(s.mode, "slides"); XCTAssertEqual(s.slidesDone, 1)
        XCTAssertEqual(s.studied, 300, accuracy: 0.01)
        XCTAssertEqual(s.partEnd, t.now().addingTimeInterval(200)); XCTAssertEqual(s.studyStart, t.now().addingTimeInterval(-300))
        e.pause()
        s = SessionCardCenter.state(e, today: 1000, now: t.now())
        XCTAssertTrue(s.paused); XCTAssertEqual(s.partLeft, 200, accuracy: 0.01)
        XCTAssertTrue(SessionCardCenter.quietText(e, today: 1000, now: t.now()).contains("21m"))

        let (c, u) = engine(minutes: 60)
        u.advance(600)
        s = SessionCardCenter.state(c, today: 0, now: u.now())
        XCTAssertEqual(s.partEnd, c.startedAt.addingTimeInterval(3600))
        XCTAssertTrue(SessionCardCenter.quietText(c, today: 0, now: u.now()).contains("Rings at"))
        u.advance(3000); c.tick()
        s = SessionCardCenter.state(c, today: 0, now: u.now())
        XCTAssertTrue(s.finished); XCTAssertFalse(s.paused, "the time is up: nobody has paused"); XCTAssertEqual(s.studied, 3600, accuracy: 0.01); XCTAssertEqual(SessionCardView.longest, Double(Countdown.range.upperBound * 60))
        XCTAssertFalse(SessionCardCenter.quietText(c, today: 0, now: u.now()).contains("Paused"))
        let size = try? JSONEncoder().encode(s).count + JSONEncoder().encode(SessionCardCenter.words).count
        XCTAssertLessThan(size ?? 9999, 3000, "the system takes at most 4 KB")
    }

    /// Pictures of the card in every state, at the two widths an iPad gives it. It must fit in 160 points.
    func testTheCardFitsInEveryState() throws {
        let t = FakeTime(); t.current = Date()
        func slides(_ gone: Double, pause: Bool = false) -> SessionEngine {
            let e = SessionEngine(subject: subject, fileName: "Inflammation – Lecture 3.pdf", time: t)
            for _ in 0..<11 { t.advance(280); e.nextSlide() }
            t.advance(gone); if pause { e.pause() }
            return e
        }
        func countdown(_ gone: Double, pause: Bool = false) -> SessionEngine {
            let e = SessionEngine(subject: store.generalSubject(), fileName: "", mode: .countdown, countdown: 5400, time: t)
            e.ways = [StudyWay(.questions)]
            t.advance(gone); if pause { e.pause() } else { e.tick() }
            return e
        }
        let watch = SessionEngine(subject: subject, fileName: "Neoplasia", mode: .stopwatch, pagesPlanned: 30, estimate: 4000, time: t)
        t.advance(1500)
        for (name, make) in [("slides", { slides(75) }), ("over", { slides(340) }), ("slides-paused", { slides(75, pause: true) }), ("countdown", { countdown(1980) }),
                             ("countdown-paused", { countdown(1980, pause: true) }), ("done", { countdown(5400) }), ("stopwatch", { watch })] as [(String, () -> SessionEngine)] {
            for language in ["en", "ar"] {
                Lang.code = language
                defer { Lang.code = "en" }
                let e = make()
                let s = SessionCardCenter.state(e, today: 6100)
                for width in [500.0, 425.0] where language == "en" || width == 500 {
                    let view = SessionCardView(words: SessionCardCenter.words, s: s, stale: e.isOver, isArabic: language == "ar")
                        .frame(width: width).background(Color.cardInk).clipShape(RoundedRectangle(cornerRadius: 26))
                    let r = ImageRenderer(content: view); r.scale = 2
                    let img = try XCTUnwrap(r.uiImage)
                    XCTAssertLessThanOrEqual(img.size.height, 160, "\(name) \(language) \(width)")
                    XCTAssertGreaterThanOrEqual(img.size.height, 84)
                    let a = XCTAttachment(image: img); a.name = "card-\(name)-\(language)-\(Int(width))"; a.lifetime = .keepAlways; add(a)
                }
            }
        }
    }

    /// The day clock and the challenges beside other apps (Slide Over) and in a small window.
    func testTheNewPanelsInNarrowWindows() throws {
        for (n, m) in [("Pathology", 95.0), ("Pharmacology and therapeutics", 40), ("Physiology", 65)] {
            let s = store.subjects.first { $0.name == n } ?? store.addSubject(name: n, colorIndex: store.subjects.count, secondsPerSlide: 300)
            save(m, of: Int(m), to: s, ended: cal.startOfDay(for: Date()).addingTimeInterval(m * 600))
        }
        store.makeDailyChallenge(hours: 5, defaultHours: 3)
        settings.dailyGoalHours = 5
        for (width, name) in [(308.0, "narrow"), (468, "window"), (587, "portrait"), (882, "landscape")] {
            let view = VStack(spacing: 20) { DayClock(width: width); ChallengesPanel(onStartLesson: { _ in }).frame(width: min(width, 430)) }
                .environmentObject(store!).environmentObject(settings!).environment(\.theme, settings.theme)
                .frame(width: width).padding(16).background(Color(uiColor: .systemGroupedBackground))
            let r = ImageRenderer(content: view); r.scale = 2
            let img = try XCTUnwrap(r.uiImage)
            XCTAssertEqual(img.size.width, width + 32, accuracy: 1, "nothing pushes the layout wider")
            let a = XCTAttachment(image: img); a.name = "panels-\(name)"; a.lifetime = .keepAlways; add(a)
        }
    }

    func testButtonsOutsideTheAppReachTheSession() async {
        let t = FakeTime()
        let c = SessionController(subject: subject, fileName: "", store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        SessionController.connectOutside()
        t.advance(20)
        await SessionActions.next?()
        XCTAssertEqual(c.engine.lapMarks.count, 1)
        await SessionActions.pause?()
        XCTAssertTrue(c.engine.isPaused)
        c.end(syncAfter: false)
    }

    func testTheFloatingWindowStaysOffUntilAskedFor() {
        XCTAssertFalse(settings.autoFloat)
        XCTAssertTrue(settings.sessionCard)
        let old = AppSettings(defaults: { let d = UserDefaults(suiteName: "cd-\(UUID().uuidString)")!; d.set(true, forKey: "autoFloat"); return d }())
        XCTAssertFalse(old.autoFloat, "what older versions saved doesn't turn it on")
        old.apply(backup: ["autoFloat": "1", "countdownMinutes": "90", "quickMode": "stopwatch"])
        XCTAssertFalse(old.autoFloat)
        XCTAssertEqual(old.countdownMinutes, 90); XCTAssertEqual(old.quickMode, .stopwatch)
        let fresh = AppSettings(defaults: UserDefaults(suiteName: "cd-\(UUID().uuidString)")!)
        old.autoFloat = true
        fresh.apply(backup: old.backupValues())
        XCTAssertTrue(fresh.autoFloat)
    }

    // MARK: The day's challenges

    func testTheSameDayAlwaysGivesTheSameChallenges() {
        for day in 0..<21 {
            let a = Quest.pick(day: day, hour: 8, hours: 6, lessons: 3, subjects: 4, usesSlides: true)
            XCTAssertEqual(a, Quest.pick(day: day, hour: 8, hours: 6, lessons: 3, subjects: 4, usesSlides: true))
            XCTAssertEqual(a.count, 4)
            XCTAssertEqual(Set(a.map(\.id)).count, 4)
            // later in the day, with other hours, those already handed out stay
            let b = Quest.pick(day: day, hour: 20, hours: 2, lessons: 1, subjects: 4, usesSlides: true, old: a)
            XCTAssertEqual(b.first { $0.kind == .countdown }, a.first { $0.kind == .countdown })
            XCTAssertEqual(b.last, a.last)
            XCTAssertEqual(b.first { $0.kind == .hours }?.target, 120)
        }
        XCTAssertFalse(Quest.pick(day: 2, hour: 15, hours: 3, lessons: 0, subjects: 0, usesSlides: false).contains { [.early, .lessons, .subjects, .slides].contains($0.kind) })
    }

    func testWinningEveryChallengeGivesTheCrown() throws {
        store.quiet = false
        let now = cal.startOfDay(for: Date()).addingTimeInterval(21 * 3600)
        store.dailyChallenges = [DailyChallenge(day: AppSettings.dayStamp(now), lessonIDs: [], hours: 2, quests: [Quest(.hours, 120), Quest(.countdown, 60), Quest(.bells, 2)])]
        let c = try XCTUnwrap(store.todaysChallenge(now: now))
        save(50, of: 60, ended: now.addingTimeInterval(-9000))
        XCTAssertEqual(store.progress(c.quests![0], in: c, now: now), 0, accuracy: 0.1, "stopped early: nothing")
        save(60, of: 60, ended: now.addingTimeInterval(-5000))
        XCTAssertTrue(store.isDone(c.quests![1], in: c, now: now))
        XCTAssertFalse(store.hasAchievement("quest-day"))
        XCTAssertTrue(store.celebrations.contains { $0.key == "quest:countdown" })
        XCTAssertEqual(store.questWeek(now: now).last!.share, 1.0 / 3, accuracy: 0.01)
        save(60, of: 60, ended: now)
        XCTAssertTrue(store.hasAchievement("quest-day", detail: c.day))
        XCTAssertTrue(store.questWeek(now: now).last!.conquered)
        XCTAssertEqual(store.timesUnlocked("quest-day"), 1)
        store.evaluateAchievements(announce: true, now: now)
        XCTAssertEqual(store.timesUnlocked("quest-day"), 1)
        // kept in the backup, and the old kind of challenge still opens
        let data = try store.backupData(settings: [:])
        let fresh = Store(directory: dir.appendingPathComponent("fresh"), exportURL: nil)
        fresh.merge(try Store.decodeBackup(data))
        XCTAssertTrue(fresh.questWeek(now: now).last!.conquered)
        let old = try Store.makeDecoder().decode(DailyChallenge.self, from: Data(#"{"day":"2026-12-20","lessonIDs":[],"hours":3,"createdAt":"2026-12-20T08:00:00Z"}"#.utf8))
        XCTAssertNil(old.quests)
        XCTAssertNotNil(AchievementInfo.info("quest:countdown"))
        XCTAssertNil(AchievementInfo.info("quest:nothing"))
    }

    func testEveryChallengeCanBeWonAndHasWordsAndAPicture() {
        let other = store.addSubject(name: "Physiology", colorIndex: 5, secondsPerSlide: 300)
        let c = DailyChallenge(day: AppSettings.dayStamp(), lessonIDs: [], hours: 1)
        let morning = cal.startOfDay(for: Date()).addingTimeInterval(9 * 3600)
        save(30, of: 25, ended: morning); save(25, of: 25, to: other, ended: morning.addingTimeInterval(3600))
        store.addSession(StudySession(subjectID: subject.id, subjectName: "Pathology", fileName: "", startedAt: morning, endedAt: morning.addingTimeInterval(600), activeSeconds: 600,
                                      laps: Array(repeating: 30, count: 20), targetSeconds: 60))
        for q in [Quest(.hours, 60), Quest(.countdown, 25), Quest(.bells, 2), Quest(.subjects, 2), Quest(.early, 30), Quest(.slides, 20), Quest(.lessons, 1)] {
            XCTAssertGreaterThanOrEqual(store.progress(q, in: c, now: morning.addingTimeInterval(7200)), Double(q.target), q.id)
            XCTAssertFalse(q.title.isEmpty); XCTAssertFalse(q.detail.isEmpty)
            XCTAssertNotNil(Art.image(q.image, pixel: false), q.image)
        }
        XCTAssertLessThan(store.progress(Quest(.subjects, 3), in: c), 3)
    }

    // MARK: Files

    func testCountdownsSurviveTheLogTheBackupAndSanad() throws {
        var x = StudySession(subjectID: subject.id, subjectName: "Pathology", fileName: "Neo", startedAt: Date(timeIntervalSince1970: 1_800_000_000), endedAt: Date(timeIntervalSince1970: 1_800_003_600),
                             activeSeconds: 3600, laps: [], targetSeconds: 3600, mode: .countdown)
        x.method = "flashcards"
        store.addSession(x)
        let back = StudyLog.restore(from: StudyLog.csv(sessions: store.sessions, notes: []))
        XCTAssertEqual(back.sessions.first?.mode, .countdown); XCTAssertEqual(back.sessions.first?.method, "flashcards")
        XCTAssertTrue(back.sessions.first!.finishedCountdown)
        let b = try Store.decodeBackup(store.backupData(settings: [:]))
        XCTAssertEqual(b.sessions.first, store.sessions.first)
        let sanad = SanadSession(x)
        XCTAssertEqual(sanad.planned_minutes, 60); XCTAssertEqual(sanad.completed, true)
        XCTAssertTrue(sanad.summaryArabic.contains("60"))
        XCTAssertNil(SanadSession(StudySession(subjectID: subject.id, subjectName: "x", fileName: "", startedAt: Date(), endedAt: Date(), activeSeconds: 60, laps: [], targetSeconds: 300, mode: .stopwatch)).completed)
        // a mode from a newer version doesn't make the file unreadable
        let odd = try JSONDecoder().decode([StudyMode].self, from: Data(#"["countdown","hologram"]"#.utf8))
        XCTAssertEqual(odd, [.countdown, .slides])
    }

    // MARK: The time of day on the home screen

    func testTheMinuteClockMovesOnlyWhenTheMinuteIsAnotherOne() {
        var t = Date(timeIntervalSinceReferenceDate: 13_000_000 * 60 + 10)
        XCTAssertEqual(MinuteClock.untilNext(t), 50, accuracy: 0.001)
        let c = MinuteClock(clock: { t })
        let first = t
        t.addTimeInterval(40); c.look()
        XCTAssertEqual(c.now, first, "still the same minute: the screen is left alone")
        t.addTimeInterval(11); c.look()
        XCTAssertEqual(c.now, t)
        t.addTimeInterval(-3600); c.look()
        XCTAssertEqual(c.now, t, "the iPad's clock was set back")
        t.addTimeInterval(9 * 3600); c.look()
        XCTAssertEqual(c.now, t, "the iPad slept all night")
    }

    func testTheMinuteClockMovesByItself() {
        let ahead = MinuteClock.untilNext(Date()) - 0.6   // as if the minute ended in 0.6 seconds
        let c = MinuteClock(clock: { Date().addingTimeInterval(ahead) })
        let first = c.now, end = Date().addingTimeInterval(5)
        while c.now == first, Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        XCTAssertNotEqual(c.now, first, "nobody touched it, the minute passed")
        XCTAssertEqual(Fmt.time(c.now), Fmt.time(first.addingTimeInterval(60)))
    }

    func testTheFloatingWindowKnowsTheCountdown() {
        let (e, t) = engine(minutes: 60)
        t.advance(60)
        let s = FrameState(engine: e)
        XCTAssertEqual(s.timeText, "59:00"); XCTAssertEqual(s.slideText, "Countdown"); XCTAssertTrue(s.statusText.contains("Rings at"))
        XCTAssertNotNil(FrameRenderer.pixelBuffer(s))
        t.advance(3540); e.tick()
        let done = FrameState(engine: e)
        XCTAssertEqual(done.timeText, "1:00:00", "what was reached, not a zero"); XCTAssertEqual(done.statusText, "Complete"); XCTAssertTrue(done.isPast, "in gold")
        let a = XCTAttachment(image: FrameRenderer.image(done)); a.name = "floating-complete"; a.lifetime = .keepAlways; add(a)
    }

    func testFifteenMoreMinutesFromTheCard() async {
        let t = FakeTime()
        let c = SessionController(subject: subject, fileName: "Neoplasia", mode: .countdown, countdown: 3600, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        SessionController.connectOutside()
        t.advance(3600); c.engine.tick()
        XCTAssertTrue(c.engine.isComplete)
        await SessionActions.more?()
        XCTAssertEqual(store.sessions.map(\.activeSeconds), [3600], "the hour is written down first")
        XCTAssertFalse(c.engine.isComplete); XCTAssertFalse(c.engine.isPaused); XCTAssertEqual(c.engine.target, 900, accuracy: 0.01)
        t.advance(900); c.tick()
        XCTAssertEqual(store.sessions.map(\.activeSeconds), [900, 3600], "a sitting of its own, beside the first")
        XCTAssertEqual(store.sessions[0].startedAt, store.sessions[1].endedAt)
        c.leave()
    }

    // MARK: The time is up

    func countdown(_ minutes: Int = 60, of s: Subject? = nil, parts: [StudyPart] = [], pomodoro: Pomodoro? = nil, time: FakeTime) -> SessionController {
        SessionController(subject: s ?? subject, mode: .countdown, countdown: minutes * 60, parts: parts, pomodoro: pomodoro, store: store, settings: settings, sound: SoundPlayer(), time: time, startTimer: false)
    }

    func testTheBellWritesItDownWithoutATouchAndNothingGoesOn() throws {
        let t = FakeTime(), began = t.now(), c = countdown(parts: [StudyPart(name: "Neoplasia", pages: 40)], time: t)
        t.advance(3590); c.tick()
        XCTAssertEqual(store.sessions.count, 0); XCTAssertFalse(c.ends)
        t.advance(25); c.tick()
        let s = try XCTUnwrap(store.sessions.first, "nobody pressed anything, and there it is")
        XCTAssertEqual(s.activeSeconds, 3600); XCTAssertEqual(s.startedAt, began); XCTAssertEqual(s.endedAt, began.addingTimeInterval(3600)); XCTAssertEqual(s.fileName, "Neoplasia"); XCTAssertTrue(s.finishedCountdown)
        XCTAssertTrue(c.ends); XCTAssertEqual(c.banked?.records, [s])
        XCTAssertNil(Store(directory: dir, exportURL: nil).resumable, "there is nothing left to pick up")
        // neither the time nor the button of the floating window sets the clock going again
        t.advance(5000); c.tick(); c.togglePause(); c.floating.handleWindowPlayPause(); c.tick()
        XCTAssertEqual(c.engine.activeSeconds, 3600); XCTAssertTrue(c.engine.isComplete); XCTAssertEqual(c.today, c.todayBefore + 3600, accuracy: 0.01)
        XCTAssertFalse(c.canDiscard); c.discard()
        XCTAssertEqual(store.sessions, [s])
        c.leave()
        XCTAssertTrue(c.isOver); XCTAssertNil(SessionController.current); XCTAssertEqual(store.sessions, [s])
    }

    func testGoingOnIsHisOwnWordAndASittingOfItsOwn() throws {
        let t = FakeTime(), c = countdown(25, parts: [StudyPart(name: "A", pages: 20), StudyPart(name: "B", pages: 10)], time: t)
        t.advance(600); c.tally(to: 5)
        t.advance(900); c.tick()
        let first = try XCTUnwrap(store.sessions.first)
        t.advance(300)
        c.more()
        XCTAssertTrue(c.engine.isStopwatch, "without an end"); XCTAssertFalse(c.ends); XCTAssertEqual(c.engine.activeSeconds, 0, accuracy: 0.01)
        XCTAssertEqual(c.today, c.todayBefore + 1500, accuracy: 0.01, "today goes on from where it was")
        XCTAssertEqual(c.parts.map(\.pages), [15, 10], "what was done is behind him"); XCTAssertEqual(c.parts.map(\.done), [nil, nil])
        t.advance(700)
        let second = c.end(syncAfter: false)
        XCTAssertEqual(second.activeSeconds, 700, accuracy: 0.01); XCTAssertEqual(store.sessions, [second, first], "the first one is as it was")
        // for so many minutes, as often as he wants; three hours are the most a countdown has
        let d = countdown(25, time: t)
        t.advance(1500); d.tick(); d.extendCountdown(minutes: 30)
        XCTAssertTrue(d.engine.isCountdown); XCTAssertEqual(d.engine.target, 1800)
        t.advance(1800); d.tick(); d.more(minutes: 999)
        XCTAssertEqual(d.engine.target, 180 * 60); XCTAssertEqual(store.sessions.prefix(2).map(\.activeSeconds), [1800, 1500])
        d.discard()
        XCTAssertEqual(store.sessions.count, 4)
        // before the bell more minutes still make the same countdown longer
        let e = countdown(25, time: t)
        t.advance(600); e.extendCountdown(minutes: 5)
        XCTAssertEqual(e.engine.target, 1800); XCTAssertEqual(store.sessions.count, 4)
        e.end(syncAfter: false)
    }

    func testStudyWithoutASubjectWaitsTwoMinutesForItsName() {
        let g = store.generalSubject(), t = FakeTime(), c = countdown(25, of: g, time: t)
        t.advance(1500); c.tick()
        XCTAssertTrue(c.ends); XCTAssertTrue(c.wantsSubject); XCTAssertEqual(store.sessions.count, 0)
        t.advance(100); c.tick()
        XCTAssertNil(c.banked, "he can still say what it was")
        XCTAssertTrue(c.bank(subject))
        XCTAssertEqual(store.sessions.map(\.subjectName), ["Pathology"]); XCTAssertEqual(store.sessions[0].subjectID, subject.id); XCTAssertEqual(store.sessions[0].activeSeconds, 1500)
        c.leave()
        // he says nothing: then it is written down as it is
        let d = countdown(25, of: g, time: t)
        t.advance(1500); d.tick(); t.advance(121); d.tick()
        XCTAssertEqual(store.sessions.count, 2); XCTAssertEqual(store.sessions[0].subjectID, Subject.generalID); XCTAssertEqual(store.sessions[0].activeSeconds, 1500)
        d.leave()
        // he leaves at once: it is not lost
        let e = countdown(25, of: g, time: t)
        t.advance(1500); e.tick(); e.leave()
        XCTAssertEqual(store.sessions.count, 3)
    }

    func testATimeThatRanOutWhileTheAppWasClosedIsWrittenDownOnce() throws {
        let t = FakeTime()
        t.advance(0.7)          // the safety copy keeps whole seconds only
        let c = countdown(parts: [StudyPart(name: "Neoplasia", pages: 40)], time: t)
        t.advance(600); c.tally(to: 7)
        let live = dir.appendingPathComponent("live.json"), copy = try Data(contentsOf: live)
        t.advance(9000)
        func reopen() throws -> (Store, SessionController) {
            let s = Store(directory: dir, exportURL: nil)
            return (s, SessionController(resuming: try XCTUnwrap(s.resumable), store: s, settings: settings, sound: SoundPlayer(), time: t, startTimer: false))
        }
        let (again, d) = try reopen()
        XCTAssertEqual(again.sessions.count, 1, "written down at the next start, without a touch")
        let s = again.sessions[0]
        XCTAssertEqual(s.activeSeconds, 3600); XCTAssertEqual(s.pagesDone, 7); XCTAssertEqual(s.endedAt.timeIntervalSince(s.startedAt), 3600, accuracy: 1.1, "it ended at its bell, not when the app was opened")
        XCTAssertNotNil(d.banked); XCTAssertNil(Store(directory: dir, exportURL: nil).resumable)
        // closed once more before it could say that it is written down
        try copy.write(to: live)
        let (third, e) = try reopen()
        XCTAssertEqual(third.sessions.map(\.id), [s.id], "it stands there already"); XCTAssertEqual(e.banked?.records.map(\.id), [s.id])
        e.leave()
        // and the clock that was never closed gives it the same name
        c.tick()
        XCTAssertEqual(store.sessions.map(\.id), [s.id])
        XCTAssertEqual(Store(directory: dir, exportURL: nil).sessions.count, 1)
    }

    func testTwoDevicesThatSawTheSameEndWriteItOnce() throws {
        let other = store.addSubject(name: "Physiology", colorIndex: 5, secondsPerSlide: 300)
        let t = FakeTime(), c = countdown(90, parts: [StudyPart(name: "A", pages: 20)], time: t)
        t.advance(1800); c.turn(to: StudyPart(name: "P"), of: other)
        let snap = try XCTUnwrap(Store(directory: dir, exportURL: nil).resumable)
        t.advance(9000)
        let both = ["one", "two"].map { Store(directory: dir.appendingPathComponent($0), exportURL: nil) }
        for s in both { SessionController(resuming: snap, store: s, settings: settings, sound: SoundPlayer(), time: t, startTimer: false).leave() }
        XCTAssertEqual(both.map { $0.sessions.map(\.activeSeconds) }, [[3600, 1800], [3600, 1800]], "each subject its own time")
        both[0].merge(try Store.decodeBackup(both[1].backupData(settings: [:])))
        XCTAssertEqual(both[0].sessions.count, 2); XCTAssertEqual(both[0].seconds(in: nil), 5400, accuracy: 0.01)
        _ = c
    }

    func testOnlyTheLastRoundIsWrittenDownByItself() {
        let t = FakeTime(), c = countdown(parts: [StudyPart(name: "A", pages: 20)], pomodoro: Pomodoro(focus: 1500, rest: 300, rounds: 2), time: t)
        t.advance(1500); c.tick()
        XCTAssertNotNil(c.rest); XCTAssertFalse(c.ends); XCTAssertNil(c.banked); XCTAssertEqual(store.sessions.count, 0, "with a round still to come the break is as it was")
        t.advance(300); c.tick()
        XCTAssertEqual(c.round, 2); XCTAssertEqual(store.sessions.count, 1)
        t.advance(1500); c.tick()
        XCTAssertNil(c.rest); XCTAssertTrue(c.ends); XCTAssertEqual(store.sessions.map(\.activeSeconds), [1500, 1500])
        c.more(minutes: 5)
        t.advance(300); c.tick()
        XCTAssertNil(c.pomodoro); XCTAssertNil(c.rest, "five more minutes are no round"); XCTAssertEqual(store.sessions.map(\.activeSeconds), [300, 1500, 1500])
        c.leave()
    }

    func testABookAStopwatchAndTheTimeBeyondTheBellStayAsTheyWere() {
        let t = FakeTime(), c = SessionController(reading: Book(title: "The Island"), countdown: 1800, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(1800); c.tick()
        XCTAssertTrue(c.engine.isComplete); XCTAssertFalse(c.ends); XCTAssertNil(c.banked); XCTAssertEqual(store.readings, [], "the page still has to be said")
        XCTAssertFalse(c.canTally)
        c.extendCountdown(minutes: 15)
        XCTAssertEqual(c.engine.target, 2700, "the same clock goes on")
        t.advance(900); c.tick(); c.endReading(page: 30, syncAfter: false)
        XCTAssertEqual(store.readings.map(\.seconds), [2700]); XCTAssertEqual(store.sessions, [])
        let d = SessionController(subject: subject, mode: .stopwatch, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(9000); d.tick()
        XCTAssertFalse(d.ends); XCTAssertEqual(store.sessions, [])
        XCTAssertEqual(d.end(syncAfter: false).activeSeconds, 9000, accuracy: 0.01)
        let f = PaceModel.Forecast(seconds: 1200, low: 1000, high: 1500, slides: 10, learned: 0, seen: 0)
        let e = SessionController(subject: subject, mode: .countdown, countdown: 1200, parts: [StudyPart(name: "A", pages: 10)], forecast: f, goesPast: true, store: store, settings: settings, sound: SoundPlayer(), time: t, startTimer: false)
        t.advance(1500); e.tick()
        XCTAssertTrue(e.engine.isPast); XCTAssertFalse(e.ends); XCTAssertEqual(store.sessions.count, 1)
        e.end(syncAfter: false)
    }

    func testTheWordsAtTheBellSayThatItIsSaved() {
        let bell = Pomodoro.Bell(date: Date(), kind: .end, round: 1)
        XCTAssertEqual(SessionController.words(for: bell, plan: nil, length: 3600).body, "Your time is up, and it is saved. Go on only if you want to.")
        let aim = PrayerAim(call: PrayerCall(kind: .asr, day: "2026-12-28", at: Date()), early: 0)
        XCTAssertEqual(SessionController.words(for: bell, plan: nil, length: 3600, aim: aim).body, "You studied 1h. It is saved.")
        XCTAssertEqual(SessionController.words(for: bell, plan: nil, length: 3600, reading: true).body, "Your reading time is over. Which page did you get to?")
        XCTAssertEqual(SessionCardCenter.words["save"], "Saved"); XCTAssertEqual(SessionCardCenter.words(reading: true)["save"], "Save it")
    }
}
