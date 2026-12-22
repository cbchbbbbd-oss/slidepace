import XCTest
import SwiftUI
@testable import SlidePace

@MainActor
final class PlanningTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var subject: Subject!
    let cal = AppCalendar.current

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("plan-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        subject = store.addSubject(name: "Physiology", colorIndex: 5, secondsPerSlide: 300)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func reload() -> Store { Store(directory: dir, exportURL: nil) }

    func session(file: String = "Renal.pdf", start: Date = Date().addingTimeInterval(-4000), active: Double = 3600,
                 pages: Int? = nil, committee: UUID? = nil, laps: [Double] = []) -> StudySession {
        var s = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: file, startedAt: start,
                             endedAt: start.addingTimeInterval(active), activeSeconds: active, laps: laps,
                             targetSeconds: 300, mode: laps.isEmpty ? .stopwatch : .slides, pagesDone: pages)
        s.committeeID = committee
        return s
    }

    // MARK: Committees

    func testCommitteesAreSharedAndSessionsCountTowardTheCurrentOne() {
        XCTAssertNil(store.currentCommittee)
        let c1 = store.addCommittee(name: "Committee 303")
        XCTAssertEqual(store.currentCommitteeID, c1.id, "the first committee becomes current")
        let settings = AppSettings(defaults: UserDefaults(suiteName: "plan-\(UUID().uuidString)")!)
        let a = SessionController(subject: subject, fileName: "Cardio.pdf", mode: .stopwatch, store: store, settings: settings,
                                  sound: SoundPlayer(), startTimer: false)
        let first = a.end(syncAfter: false)
        XCTAssertEqual(first.committeeID, c1.id)

        let c2 = store.addCommittee(name: "  Committee 304 ", examDate: cal.date(byAdding: .day, value: 10, to: Date()))
        XCTAssertEqual(c2.name, "Committee 304")
        XCTAssertEqual(store.currentCommitteeID, c2.id)
        let other = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        let b = SessionController(subject: other, fileName: "", mode: .stopwatch, store: store, settings: settings,
                                  sound: SoundPlayer(), startTimer: false)
        XCTAssertEqual(b.end(syncAfter: false).committeeID, c2.id, "every subject shares the committee")
        XCTAssertEqual(store.sessions.first { $0.id == first.id }?.committeeID, c1.id, "old sessions keep their committee")
        XCTAssertEqual(c2.daysToExam(), 10)

        store.setCurrentCommittee(c1.id)
        XCTAssertEqual(reload().currentCommitteeID, c1.id)
        store.setCurrentCommittee(UUID())   // unknown ids are ignored
        XCTAssertEqual(store.currentCommitteeID, c1.id)
    }

    func testCommitteeBreakdownPerSubject() {
        let c1 = store.addCommittee(name: "C1"), c2 = store.addCommittee(name: "C2")
        store.addSessions([session(active: 3600, committee: c1.id),
                           session(start: Date().addingTimeInterval(-90000), active: 7200, committee: c2.id),
                           session(start: Date().addingTimeInterval(-200000), active: 1800, committee: nil)])
        let b = store.committeeBreakdown(subjectID: subject.id)
        XCTAssertEqual(b.count, 3)
        XCTAssertEqual(b.first { $0.committee?.id == c2.id }?.seconds, 7200)
        XCTAssertEqual(b.first { $0.committee == nil }?.seconds, 1800)
        XCTAssertEqual(store.seconds(subjectID: subject.id, committeeID: c1.id), 3600)
        XCTAssertEqual(store.seconds(subjectID: nil, committeeID: nil), 1800)
    }

    // MARK: Plans survive and stay editable

    func testPlansCoffeeAndAchievementsPersistEvenWithoutTheDataFile() throws {
        let c = store.addCommittee(name: "304")
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: " Renal.pdf ", pages: 30))
        XCTAssertEqual(p.name, "Renal.pdf")
        XCTAssertEqual(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "renal.PDF")?.id, p.id, "no duplicates")
        XCTAssertNil(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "  "))
        store.setLessonDone(p.id, done: true)
        store.addCoffee(); store.addCoffee()
        store.addSession(session())

        try FileManager.default.removeItem(at: dir.appendingPathComponent("data.json"))
        let b = reload()
        XCTAssertEqual(b.committees.map(\.name), ["304"])
        XCTAssertEqual(b.lessons.first?.isDone, true)
        XCTAssertEqual(b.lessons.first?.pages, 30)
        XCTAssertEqual(b.coffeeCount(), 2)
        XCTAssertTrue(b.hasAchievement("first-session"))
        XCTAssertTrue(b.hasAchievement("coffee-first"))
        XCTAssertTrue(b.hasAchievement("lesson-done"))

        b.setLessonDone(p.id, done: false)
        b.dropLesson(p.id)
        let c2 = reload()
        XCTAssertEqual(c2.plannedLessonsCount(c.id), 0, "dropped lessons leave the plan")
        XCTAssertEqual(c2.lessons.count, 1, "but stay in the record")
    }

    // MARK: Coffee

    func testCoffeeCountsAndCorrections() {
        XCTAssertEqual(store.coffeeCount(), 0)
        store.undoCoffee()                         // nothing to undo: ignored
        XCTAssertEqual(store.coffee.count, 0)
        store.addCoffee(); store.addCoffee(); store.addCoffee()
        store.undoCoffee()
        XCTAssertEqual(store.coffeeCount(), 2)
        XCTAssertEqual(store.coffee.count, 4, "a correction is a new entry, nothing is erased")
        let yesterday = cal.date(byAdding: .day, value: -1, to: Date())!
        store.addCoffee(at: yesterday)
        XCTAssertEqual(store.coffeeByDay()[cal.startOfDay(for: yesterday)], 1)
        XCTAssertEqual(store.coffeeTotal, 3)
        store.addCoffee(); store.addCoffee()
        XCTAssertTrue(store.hasAchievement("coffee-4"))
        XCTAssertEqual(store.coffeeByHour().values.reduce(0, +), 5)
    }

    // MARK: Estimates and forecast

    func testLessonEstimatesUseTheBestDataAvailable() throws {
        let c = store.addCommittee(name: "304")
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Renal.pdf"))
        var e = store.estimate(for: p, defaultHours: 3)
        XCTAssertEqual(e.basis, .standard)
        XCTAssertEqual(e.total, 3 * 3600)

        // two finished lessons: their average
        for (i, name) in ["A.pdf", "B.pdf"].enumerated() {
            store.addSession(session(file: name, start: Date().addingTimeInterval(Double(-10000 - i * 9000)), active: Double(3600 * (i + 1))))
            store.completeLesson(named: name, subjectID: subject.id)
        }
        e = store.estimate(for: p, defaultHours: 3)
        XCTAssertEqual(e.basis, .lessons)
        XCTAssertEqual(e.total, 5400, accuracy: 1)

        // pages and a known pace per page win
        store.addSession(session(file: "Renal.pdf", active: 1200, pages: 10))
        var withPages = p; withPages.pages = 40
        store.updateLesson(withPages)
        e = store.estimate(for: store.lesson(p.id)!, defaultHours: 3)
        XCTAssertEqual(e.basis, .pages)
        XCTAssertEqual(e.studied, 1200)
        XCTAssertGreaterThan(e.total, 0)
        XCTAssertEqual(e.remaining, max(0, e.total - 1200), accuracy: 0.5)
    }

    func testForecastSaysWhetherYouAreOnTrack() throws {
        let now = Date()
        let c = store.addCommittee(name: "304", examDate: cal.date(byAdding: .day, value: 4, to: now))
        for name in ["1.pdf", "2.pdf", "3.pdf", "4.pdf"] { store.addLesson(subjectID: subject.id, committeeID: c.id, name: name) }
        // 2 hours a day for the last 14 days
        store.addSessions((0..<14).map { d in
            session(file: "old.pdf", start: cal.startOfDay(for: cal.date(byAdding: .day, value: -d, to: now)!).addingTimeInterval(3600),
                    active: 7200, committee: c.id)
        })
        let f = store.forecast(subjectID: subject.id, committeeID: c.id, defaultHours: 3, now: now)
        XCTAssertEqual(f.lessonsLeft, 4)
        XCTAssertEqual(f.remaining, 12 * 3600, accuracy: 1)
        XCTAssertEqual(f.dailyPace, 7200, accuracy: 1)
        XCTAssertEqual(f.daysToExam, 4)
        XCTAssertEqual(f.neededPerDay ?? 0, 3 * 3600, accuracy: 1)
        XCTAssertEqual(f.onTrack, false)
        let finish = try XCTUnwrap(f.finishDate)
        XCTAssertEqual(finish.timeIntervalSince(now), 6 * 86400, accuracy: 1)

        for p in store.plannedLessons(subjectID: subject.id, committeeID: c.id) { store.setLessonDone(p.id, done: true) }
        let done = store.forecast(subjectID: subject.id, committeeID: c.id, defaultHours: 3, now: now)
        XCTAssertEqual(done.lessonsLeft, 0)
        XCTAssertNil(done.neededPerDay)
        XCTAssertTrue(store.hasAchievement("committee-done"))
    }

    // MARK: Challenges

    func testDailyChallengePicksLessonsThatFitTheHours() {
        let c = store.addCommittee(name: "304")
        for name in ["1.pdf", "2.pdf", "3.pdf"] { store.addLesson(subjectID: subject.id, committeeID: c.id, name: name) }
        let two = store.makeDailyChallenge(hours: 6, defaultHours: 3)
        XCTAssertEqual(two.lessonIDs.count, 2, "two 3-hour PDFs fit in 6 hours")
        XCTAssertEqual(store.todaysChallenge()?.lessonIDs, two.lessonIDs)
        let one = store.makeDailyChallenge(hours: 1, defaultHours: 3)
        XCTAssertEqual(one.lessonIDs.count, 1, "always at least one")
        XCTAssertEqual(store.dailyChallenges.count, 1, "one challenge per day")

        // a lesson already started comes first
        store.addSession(session(file: "3.pdf", active: 1800, committee: c.id))
        let next = store.makeDailyChallenge(hours: 3, defaultHours: 3)
        XCTAssertEqual(store.lesson(next.lessonIDs[0])?.name, "3.pdf")

        XCTAssertFalse(store.isComplete(next))
        store.celebrations = []
        store.quiet = false
        for id in next.lessonIDs { store.setLessonDone(id, done: true) }
        XCTAssertTrue(store.isComplete(next))
        XCTAssertTrue(store.hasAchievement("daily-challenge", detail: next.day))
        XCTAssertTrue(store.celebrations.contains { $0.key == "daily-challenge" }, "a banner is queued")
    }

    func testChallengeWithoutPlanIsAboutHours() {
        let c = store.makeDailyChallenge(hours: 2, defaultHours: 3)
        XCTAssertTrue(c.lessonIDs.isEmpty)
        XCTAssertFalse(store.isComplete(c))
        store.addSession(session(start: cal.startOfDay(for: Date()).addingTimeInterval(60), active: 7300))
        XCTAssertTrue(store.isComplete(c))
    }

    // MARK: Achievements

    func testAchievementsUnlockOnceAndOldHistoryIsQuiet() {
        let now = Date()
        // 8 days in a row, 1 hour each, one with 10 slides inside the limit
        store.addSessions((0..<8).map { d in
            session(start: cal.startOfDay(for: cal.date(byAdding: .day, value: -d, to: now)!).addingTimeInterval(10 * 3600), active: 3600,
                    laps: d == 0 ? Array(repeating: 200, count: 10) + [400] : [])
        })
        for key in ["first-session", "hour-day", "streak-3", "streak-7", "on-pace"] {
            XCTAssertTrue(store.hasAchievement(key), key)
        }
        XCTAssertFalse(store.hasAchievement("streak-30"))
        XCTAssertEqual(store.timesUnlocked("streak-7"), 1)
        store.evaluateAchievements(announce: true)
        XCTAssertEqual(store.timesUnlocked("streak-7"), 1, "never twice")
        XCTAssertEqual(store.longestStreak(days: store.daySeconds()), 8)

        let b = reload()
        XCTAssertTrue(b.celebrations.isEmpty, "loading the app never pops old achievements")
        XCTAssertEqual(b.achievements.count, store.achievements.count)
    }

    func testNewSessionsQueueABanner() {
        store.quiet = false
        store.celebrations = []
        store.addSession(session())
        XCTAssertEqual(store.celebrations.first?.key, "first-session")
        XCTAssertNotNil(AchievementInfo.info("first-session"))
        XCTAssertEqual(Set(AchievementInfo.all.map(\.key)).count, AchievementInfo.all.count)
    }

    // MARK: Sharing the plan

    func testPromptCalendarBlocksAndDriveLog() throws {
        let c = store.addCommittee(name: "Committee 304", examDate: cal.date(byAdding: .day, value: 9, to: Date()))
        store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Renal.pdf", pages: 20)
        store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Cardio.pdf")
        store.addSession(session(file: "Renal.pdf", active: 1800, committee: c.id))
        let prompt = store.planningPrompt(defaultHours: 3, availableToday: 5)
        for part in ["Committee 304", "exam in 9 days", "Physiology", "Renal.pdf", "Cardio.pdf", "Hours I can study today: 5.0"] {
            XCTAssertTrue(prompt.contains(part), part)
        }

        let ch = store.makeDailyChallenge(hours: 8, defaultHours: 3)
        let start = cal.date(bySettingHour: 9, minute: 7, second: 30, of: Date())!
        let blocks = CalendarExport.blocks(store: store, challenge: ch, defaultHours: 3, now: start)
        XCTAssertEqual(blocks.count, 2)
        XCTAssertEqual(cal.component(.minute, from: blocks[0].start), 15, "starts at the next quarter hour")
        XCTAssertEqual(blocks[1].start.timeIntervalSince(blocks[0].end), 600, "10 minute break")
        XCTAssertTrue(blocks[0].title.contains("Physiology"))

        let csv = StudyLog.csv(sessions: store.sessions, notes: store.notes, committees: store.committeeNames)
        XCTAssertTrue(csv.contains("Committee 304"))
        let fresh = Store(directory: dir.appendingPathComponent("other"), exportURL: nil)
        XCTAssertEqual(fresh.restore(StudyLog.restore(from: csv)), 1)
        XCTAssertEqual(fresh.committees.first?.id, c.id)
        XCTAssertEqual(fresh.sessions.first?.committeeID, c.id)
    }

    // MARK: Backup: everything comes back after deleting the app

    func testFullBackupBringsEverythingBackAfterReinstall() async throws {
        let folder = dir.appendingPathComponent("Drive")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let c = store.addCommittee(name: "Committee 304", examDate: cal.date(byAdding: .day, value: 9, to: Date()))
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Renal.pdf", pages: 20))
        store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Cardio.pdf")
        store.addSession(session(file: "Renal.pdf", committee: c.id))
        store.addNote("was actually 25 pages", to: store.sessions[0].id)
        store.setLessonDone(p.id, done: true)
        store.addCoffee(); store.addCoffee()
        store.makeDailyChallenge(hours: 5, defaultHours: 3)
        var renamed = store.subject(subject.id)!; renamed.secondsPerSlide = 240; renamed.colorIndex = 3
        store.updateSubject(renamed)

        let mine = AppSettings(defaults: UserDefaults(suiteName: "bk-\(UUID().uuidString)")!)
        mine.themeID = "midnight-green"; mine.weeklyGoalHours = 42; mine.dailyGoalHours = 8; mine.webhookSecret = "do-not-copy"
        let drive = DriveSync(defaults: UserDefaults(suiteName: "bk-\(UUID().uuidString)")!)
        drive.testFolder = folder
        await drive.sync(store: store, settings: mine)
        XCTAssertNil(drive.error)
        let backupText = try String(contentsOf: folder.appendingPathComponent(Backup.fileName), encoding: .utf8)
        XCTAssertFalse(backupText.contains("do-not-copy"), "the webhook secret is never written to the backup")

        // the app is deleted: a new, empty store and default settings, same folder
        let fresh = Store(directory: dir.appendingPathComponent("reinstalled"), exportURL: nil)
        let newSettings = AppSettings(defaults: UserDefaults(suiteName: "bk-\(UUID().uuidString)")!)
        let drive2 = DriveSync(defaults: UserDefaults(suiteName: "bk-\(UUID().uuidString)")!)
        drive2.testFolder = folder
        await drive2.sync(store: fresh, settings: newSettings)
        XCTAssertNil(drive2.error)
        XCTAssertEqual(fresh.sessions.map(\.id), store.sessions.map(\.id))
        XCTAssertEqual(fresh.notes.map(\.text), ["was actually 25 pages"])
        XCTAssertEqual(fresh.subjects.first?.secondsPerSlide, 240)
        XCTAssertEqual(fresh.subjects.first?.colorIndex, 3)
        XCTAssertEqual(fresh.committees.map(\.id), [c.id])
        XCTAssertEqual(fresh.committees.first?.examDate?.timeIntervalSince1970 ?? 0, c.examDate!.timeIntervalSince1970, accuracy: 1)
        XCTAssertEqual(fresh.currentCommitteeID, c.id)
        XCTAssertEqual(fresh.lessons.count, 2)
        XCTAssertEqual(fresh.lesson(p.id)?.isDone, true)
        XCTAssertEqual(fresh.lesson(p.id)?.pages, 20)
        XCTAssertEqual(fresh.coffeeCount(), 2)
        XCTAssertEqual(Set(fresh.achievements.map(\.id)), Set(store.achievements.map(\.id)))
        XCTAssertTrue(fresh.celebrations.isEmpty, "restored achievements don't pop again")
        XCTAssertNotNil(fresh.todaysChallenge())
        XCTAssertEqual(newSettings.themeID, "midnight-green")
        XCTAssertEqual(newSettings.weeklyGoalHours, 42)
        XCTAssertEqual(newSettings.dailyGoalHours, 8)
        XCTAssertEqual(newSettings.webhookSecret, "")
        XCTAssertEqual(drive2.lastRestore.lessons, 2)
        XCTAssertEqual(drive2.lastRestore.coffee, 2)

        // and it survives the next launch on its own
        let again = Store(directory: dir.appendingPathComponent("reinstalled"), exportURL: nil)
        XCTAssertEqual(again.sessions.count, 1)
        XCTAssertEqual(again.lessons.count, 2)
        XCTAssertEqual(again.coffeeCount(), 2)

        // syncing twice adds nothing twice
        await drive2.sync(store: fresh, settings: newSettings)
        XCTAssertEqual(fresh.sessions.count, 1)
        XCTAssertEqual(fresh.coffee.count, 2)
        XCTAssertEqual(fresh.achievements.count, store.achievements.count)
    }

    func testBackupFromTwoIPadsIsMergedNotReplaced() async throws {
        let folder = dir.appendingPathComponent("Drive")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store.addSession(session(file: "A.pdf"))
        let drive = DriveSync(defaults: UserDefaults(suiteName: "bk-\(UUID().uuidString)")!)
        drive.testFolder = folder
        await drive.sync(store: store)
        let other = Store(directory: dir.appendingPathComponent("second"), exportURL: nil)
        let s2 = other.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        other.addSession(StudySession(subjectID: s2.id, subjectName: "Pathology", fileName: "B.pdf", startedAt: Date().addingTimeInterval(-900),
                                      endedAt: Date(), activeSeconds: 900, laps: [], targetSeconds: 300, mode: .stopwatch))
        other.addCoffee()
        await drive.sync(store: other)
        XCTAssertEqual(other.sessions.count, 2)
        await drive.sync(store: store)
        XCTAssertEqual(store.sessions.count, 2, "each side keeps its own and gets the other's")
        XCTAssertEqual(store.coffeeCount(), 1)
        XCTAssertEqual(Set(store.subjects.map(\.name)), ["Physiology", "Pathology"])
    }

    func testAnUnreadableBackupIsNeverOverwritten() async throws {
        let folder = dir.appendingPathComponent("Drive")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(Backup.fileName)
        try Data("{ not json".utf8).write(to: file)
        store.addSession(session())
        let drive = DriveSync(defaults: UserDefaults(suiteName: "bk-\(UUID().uuidString)")!)
        drive.testFolder = folder
        await drive.sync(store: store)
        XCTAssertNotNil(drive.error)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "{ not json", "left exactly as it was")
        XCTAssertEqual(drive.rows, 0)
    }

    // MARK: Content packs: new achievements without a new app

    func testContentPackAddsAchievementsChallengesQuotesAndPictures() async throws {
        let content = ContentStore.shared
        defer { content.install(json: Data("{}".utf8), images: [:]) }
        let png = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).pngData { ctx in
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        let json = """
        {"quotes": ["Pack quote one.", "  "],
         "achievements": [
           {"id": "two-hours", "title": "Two Hours", "title_ar": "ساعتين", "image": "pic.png", "metric": "totalHours", "target": 2},
           {"id": "physio", "title": "Physio Fan", "metric": "totalHours", "target": 0.5, "subject": "physiology"},
           {"id": "nope", "title": "Unknown", "metric": "flyingHours", "target": 1}],
         "challenges": [
           {"id": "dec", "title": "December sprint", "metric": "totalHours", "target": 1, "from": "2000-01-01", "to": "2999-12-31"},
           {"id": "old", "title": "Old sprint", "metric": "totalHours", "target": 1, "from": "2000-01-01", "to": "2000-01-31"}]}
        """
        XCTAssertTrue(content.install(json: Data(json.utf8), images: ["pic.png": png, "../evil.png": png, "fake.png": Data("x".utf8)]))
        XCTAssertEqual(content.pack.achievements?.map(\.id), ["two-hours", "physio"], "unknown measures are dropped")
        XCTAssertEqual(content.quotes, ["Pack quote one."])
        XCTAssertTrue(Motivation.all.contains("Pack quote one."))
        XCTAssertNotNil(ContentStore.image(named: "pic.png"))
        XCTAssertNil(ContentStore.image(named: "../evil.png"))
        XCTAssertNil(ContentStore.image(named: "fake.png"), "only real pictures are kept")
        XCTAssertEqual(content.activeChallenges().map(\.id), ["dec"])
        XCTAssertTrue(AchievementInfo.all.contains { $0.key == "pack:two-hours" })
        XCTAssertEqual(AchievementInfo.all.count, AchievementInfo.builtIn.count + 4)

        store.quiet = false
        store.celebrations = []
        store.addSession(session(active: 3600))
        XCTAssertTrue(store.hasAchievement("pack:physio"), "subject names match without caring about case")
        XCTAssertTrue(store.hasAchievement("pack:dec"))
        XCTAssertFalse(store.hasAchievement("pack:old"), "only study inside the dates counts")
        XCTAssertFalse(store.hasAchievement("pack:two-hours"))
        XCTAssertEqual(store.progress(content.pack.achievements![0]), 1, accuracy: 0.01)
        store.addSession(session(start: Date().addingTimeInterval(-20000), active: 3700))
        XCTAssertTrue(store.hasAchievement("pack:two-hours"))
        XCTAssertTrue(store.celebrations.contains { $0.key == "pack:two-hours" })

        // a broken file changes nothing
        XCTAssertFalse(content.install(json: Data("{ nope".utf8), images: [:]))
        XCTAssertEqual(content.pack.achievements?.count, 2)
    }

    func testContentPackIsReadFromTheBackupFolder() async throws {
        let content = ContentStore.shared
        defer { content.install(json: Data("{}".utf8), images: [:]) }
        let folder = dir.appendingPathComponent("Drive")
        let packDir = folder.appendingPathComponent(ContentPack.folderName)
        try FileManager.default.createDirectory(at: packDir, withIntermediateDirectories: true)
        try Data(#"{"achievements": [{"id": "drive", "title": "From Drive", "metric": "coffeeTotal", "target": 1}]}"#.utf8)
            .write(to: packDir.appendingPathComponent(ContentPack.fileName))
        store.addCoffee()
        let drive = DriveSync(defaults: UserDefaults(suiteName: "ct-\(UUID().uuidString)")!)
        drive.testFolder = folder
        await drive.sync(store: store)
        XCTAssertEqual(content.pack.achievements?.first?.title, "From Drive")
        XCTAssertTrue(store.hasAchievement("pack:drive"))
    }

    // MARK: Home Screen widgets

    func testWidgetTapsAreRecordedOnceAndDataIsPublished() throws {
        let box = dir.appendingPathComponent("group")
        try FileManager.default.createDirectory(at: box, withIntermediateDirectories: true)
        let c = store.addCommittee(name: "304")
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Renal.pdf"))
        store.makeDailyChallenge(hours: 3, defaultHours: 3)
        store.addSession(session())
        let settings = AppSettings(defaults: UserDefaults(suiteName: "w-\(UUID().uuidString)")!)

        WidgetSync.publish(store: store, settings: settings, dir: box)
        let snap = try XCTUnwrap(WidgetBridge.readSnapshot(in: box))
        XCTAssertEqual(snap.lessons.map(\.name), ["Renal.pdf"])
        XCTAssertEqual(snap.heat.count, 18 * 7)
        XCTAssertEqual(snap.todaySeconds, store.seconds(in: StatsRange.today.interval()), accuracy: 1)
        XCTAssertEqual(snap.committee, "304")

        // two coffees and a lesson tapped on the widget
        let cup = WidgetBridge.Event(kind: "coffee", date: Date().addingTimeInterval(-60))
        WidgetBridge.append(cup, in: box)
        WidgetBridge.append(.init(kind: "coffee"), in: box)
        WidgetBridge.append(.init(kind: "lesson", lessonID: p.id.uuidString, done: true), in: box)
        XCTAssertEqual(WidgetSync.collect(store: store, dir: box), 3)
        XCTAssertEqual(store.coffeeCount(), 2)
        XCTAssertEqual(store.lesson(p.id)?.isDone, true)
        XCTAssertTrue(WidgetBridge.readEvents(in: box).isEmpty)
        // the same tap delivered twice is still one cup
        WidgetSync.apply([cup], store: store)
        XCTAssertEqual(store.coffeeCount(), 2)
        WidgetSync.publish(store: store, settings: settings, dir: box)
        XCTAssertEqual(WidgetBridge.readSnapshot(in: box)?.coffeeToday, 2)
        XCTAssertEqual(WidgetBridge.readSnapshot(in: box)?.lessons.first?.done, true)
    }

    func testDeepLinksFromWidgetsWithoutAppGroup() throws {
        let c = store.addCommittee(name: "304")
        let p = try XCTUnwrap(store.addLesson(subjectID: subject.id, committeeID: c.id, name: "Cardio.pdf"))
        XCTAssertTrue(WidgetSync.handle(URL(string: "slidepace://coffee")!, store: store))
        XCTAssertEqual(store.coffeeCount(), 1)
        XCTAssertTrue(WidgetSync.handle(URL(string: "slidepace://lesson/\(p.id.uuidString)")!, store: store))
        XCTAssertEqual(store.lesson(p.id)?.isDone, true)
        XCTAssertFalse(WidgetSync.handle(URL(string: "slidepace://lesson/nope")!, store: store))
        XCTAssertFalse(WidgetSync.handle(URL(string: "https://example.com")!, store: store))
    }

    // MARK: Coffee and study

    func testCoffeeInsightComparesWithDaysWithoutCoffee() {
        let now = Date()
        XCTAssertNil(store.coffeeInsight(now: now), "not enough cups yet")
        for d in 1...12 {
            let day = cal.startOfDay(for: cal.date(byAdding: .day, value: -d, to: now)!)
            if d % 2 == 0 {
                // coffee at 9:00, then two hours of study
                store.addCoffee(at: day.addingTimeInterval(9 * 3600))
                store.addSession(session(start: day.addingTimeInterval(9.5 * 3600), active: 7200))
            } else {
                // no coffee: half an hour at the same time
                store.addSession(session(start: day.addingTimeInterval(9.5 * 3600), active: 1800))
            }
        }
        // a late coffee, studying until 01:00
        let late = cal.startOfDay(for: cal.date(byAdding: .day, value: -14, to: now)!).addingTimeInterval(22 * 3600)
        store.addCoffee(at: late)
        store.addSession(session(start: late.addingTimeInterval(600), active: 9000))
        let late2 = cal.startOfDay(for: cal.date(byAdding: .day, value: -16, to: now)!).addingTimeInterval(22 * 3600)
        store.addCoffee(at: late2)
        store.addSession(session(start: late2.addingTimeInterval(600), active: 9000))

        let i = try! XCTUnwrap(store.coffeeInsight(now: now))
        XCTAssertEqual(i.cups, 8)
        let morning = try! XCTUnwrap(i.slots.first { $0.id == "morning" })
        XCTAssertEqual(morning.cups, 6)
        XCTAssertEqual(morning.after, 7200, accuracy: 1)
        // 8 coffee-free days since the first cup; 6 of them had half an hour at that time
        XCTAssertEqual(morning.baseline ?? 0, 6 * 1800 / 8, accuracy: 1)
        XCTAssertEqual(morning.change ?? 0, 7200 / 1350 - 1, accuracy: 0.01)
        XCTAssertEqual(i.lateCups, 2)
        XCTAssertEqual(i.lateKeepsGoing ?? 0, 9600, accuracy: 1)
        XCTAssertEqual(i.best?.id, "morning")

        // a −1 correction removes that day's cup
        let day2 = cal.startOfDay(for: cal.date(byAdding: .day, value: -2, to: now)!)
        store.undoCoffee(at: day2.addingTimeInterval(10 * 3600))
        XCTAssertEqual(store.countedCups().count, 7)
    }

    // MARK: Google Drive through Shortcuts

    func testShortcutBackupActionAndContentInsideTheBackup() async throws {
        let content = ContentStore.shared
        defer { content.install(json: Data("{}".utf8), images: [:]) }
        let png = UIGraphicsImageRenderer(size: CGSize(width: 6, height: 6)).pngData { ctx in
            UIColor.blue.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 6, height: 6))
        }
        // one file with its picture inside
        let pack = ContentPack(achievements: [.init(id: "inside", title: "Picture Inside", image: "inside.png", metric: "coffeeTotal", target: 1)],
                               images: ["inside.png": png.base64EncodedString()])
        XCTAssertTrue(content.install(json: try JSONEncoder().encode(pack), images: [:]))
        XCTAssertNotNil(ContentStore.image(named: "inside.png"))
        XCTAssertNil(content.pack.images, "pictures are stored as files, not in the pack")
        XCTAssertEqual(content.packWithImages()?.images?["inside.png"], png.base64EncodedString())

        store.addCoffee()
        let backup = try store.backupData(settings: [:])
        let decoded = try Store.decodeBackup(backup)
        XCTAssertEqual(decoded.content?.achievements?.first?.id, "inside")

        // the app is deleted: the content comes back with the backup
        content.install(json: Data("{}".utf8), images: [:])
        try? FileManager.default.removeItem(at: ContentStore.directory.appendingPathComponent("inside.png"))
        ContentStore.imageCache.removeAllObjects()
        let fresh = Store(directory: dir.appendingPathComponent("fresh"), exportURL: nil)
        fresh.merge(decoded)
        XCTAssertEqual(content.pack.achievements?.first?.id, "inside")
        XCTAssertNotNil(ContentStore.image(named: "inside.png"))
        XCTAssertTrue(fresh.hasAchievement("pack:inside"))

        // the action the Shortcuts automation runs
        UserDefaults.standard.removeObject(forKey: BackupOutbox.lastKey)
        let result = try await GetBackupIntent().perform()
        XCTAssertNotNil(result)
        XCTAssertNotNil(BackupOutbox.lastShortcutBackup)
        UserDefaults.standard.removeObject(forKey: BackupOutbox.lastKey)
    }

    func testOneTapActionsDriveTheRunningSession() async throws {
        do { _ = try await NextSlideIntent().perform(); XCTFail("needs a session") } catch {}
        let settings = AppSettings(defaults: UserDefaults(suiteName: "tap-\(UUID().uuidString)")!)
        let t = FakeTime()
        let c = SessionController(subject: subject, fileName: "Renal.pdf", mode: .slides, store: store, settings: settings,
                                  sound: SoundPlayer(), time: t, startTimer: false)
        XCTAssertTrue(SessionController.current === c)
        t.advance(30)
        _ = try await NextSlideIntent().perform()
        t.advance(30)
        _ = try await NextSlideIntent().perform()
        XCTAssertEqual(c.engine.completedLaps.count, 2)
        _ = try await UndoSlideIntent().perform()
        XCTAssertEqual(c.engine.completedLaps.count, 1)
        _ = try await PauseResumeIntent().perform()
        XCTAssertTrue(c.engine.isPaused)
        _ = try await PauseResumeIntent().perform()
        XCTAssertFalse(c.engine.isPaused)
        c.end(syncAfter: false)
        XCTAssertNil(SessionController.current)
    }

    func testThemesAndMotivation() {
        XCTAssertEqual(Set(Theme.all.map(\.id)).count, Theme.all.count)
        XCTAssertGreaterThanOrEqual(Theme.all.count, 15)
        for t in Theme.all { XCTAssertNotNil(Color(hex: t.heatHex), t.id) }
        XCTAssertEqual(Theme.named("nope").id, "system")
        XCTAssertEqual(Set(Motivation.lines).count, Motivation.lines.count)
        XCTAssertGreaterThanOrEqual(Motivation.all.count, Motivation.lines.count)
        XCTAssertNotEqual(Motivation.line(offset: 0), Motivation.line(offset: 1))
        XCTAssertNotNil(UIImage(named: "PixelCoffee"))
        XCTAssertNotNil(UIImage(named: "PixelCap"))
        XCTAssertNotNil(UIImage(named: "PixelBrain"))
        XCTAssertNotNil(UIImage(named: "PixelHourglass"))
        XCTAssertNotNil(UIFont(name: "Silkscreen-Regular", size: 12), "the pixel font is bundled")
        for name in ["PixelExam", "PixelFlame", "FireCat", "PixelMedal", "PixelTree", "PixelSprout", "PixelAlarm", "PixelNotebook", "PixelSun", "PixelMoon"] {
            XCTAssertNotNil(UIImage(named: name), name)
        }
        for info in AchievementInfo.all { if let i = info.image { XCTAssertNotNil(UIImage(named: i), info.key) } }
    }

    func testThemeSettingMigratesAndSetsHeatColour() {
        let d = UserDefaults(suiteName: "theme-\(UUID().uuidString)")!
        d.set("dark", forKey: AppSettings.Key.appearance)
        let s = AppSettings(defaults: d)
        XCTAssertEqual(s.themeID, "dark", "version 2 dark mode carries over")
        s.themeID = "midnight-blue"
        XCTAssertEqual(s.heatColorHex, "#3B9BF6")
        XCTAssertEqual(AppSettings(defaults: d).themeID, "midnight-blue")
        s.plannedHoursToday = 4.5
        XCTAssertEqual(AppSettings(defaults: d).plannedHoursToday, 4.5)
    }
}

extension Store {
    func plannedLessonsCount(_ committee: UUID) -> Int { lessons.filter { $0.committeeID == committee && !$0.dropped }.count }
}
