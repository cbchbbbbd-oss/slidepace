import XCTest
@testable import SlidePace

/// The second season of achievements, and the two sets of pictures.
@MainActor
final class FeatTests: XCTestCase {
    private var dir: URL!
    private var store: Store!
    private let cal = AppCalendar.current
    /// A Monday in the season.
    private lazy var day0 = cal.date(from: DateComponents(year: 2027, month: 1, day: 4))!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("feats-\(UUID().uuidString)")
        store = Store(directory: dir)
        store.quiet = true
        for (i, n) in ["Anatomy", "Physiology", "Biochemistry", "Microbiology", "Pathology"].enumerated() { store.addSubject(name: n, colorIndex: i, secondsPerSlide: 300) }
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    private func study(_ hours: Double, on day: Int, from hour: Double = 9, subject: UUID? = nil, mode: StudyMode = .stopwatch, target: Int = 0, slides: Int = 0) -> StudySession {
        make(cal.date(byAdding: .day, value: day, to: day0)!.addingTimeInterval(hour * 3600), hours, subject: subject, mode: mode, target: target, slides: slides)
    }
    private func make(_ start: Date, _ hours: Double, subject: UUID? = nil, mode: StudyMode = .stopwatch, target: Int = 0, slides: Int = 0, source: EntrySource = .app) -> StudySession {
        let s = store.subject(subject ?? store.activeSubjects[0].id)!
        return StudySession(subjectID: s.id, subjectName: s.name, fileName: "", startedAt: start, endedAt: start.addingTimeInterval(hours * 3600), activeSeconds: hours * 3600,
                            laps: Array(repeating: 20, count: slides), targetSeconds: target, mode: mode, source: source)
    }
    private func feat(_ key: String) throws -> Feat { try XCTUnwrap(store.feats(now: cal.date(byAdding: .day, value: 90, to: day0)!).first { $0.info.key == key }, key) }
    private func won(_ key: String) throws -> Bool { let f = try feat(key); return f.value >= f.target }

    func testYearsFromForestWinNothing() throws {
        let start = Feat.season.addingTimeInterval(-400 * 86400)
        store.addSessions((0..<380).map { d in
            make(start.addingTimeInterval(Double(d) * 86400 + 2 * 3600), 13, source: .forest)
        })
        XCTAssertTrue(store.hasAchievement("total-1000"), "season one takes them")
        for f in store.feats() { XCTAssertEqual(f.value, 0, f.info.key) }
        XCTAssertFalse(store.achievements.contains { $0.key.hasPrefix("home-") || $0.key.hasPrefix("day-") || $0.key.hasPrefix("subject-") })
    }

    func testEachOneCanBeWon() throws {
        let subjects = store.activeSubjects.map(\.id)
        store.addSessions([study(8, on: 0, from: 5)])
        XCTAssertTrue(try won("day-8")); XCTAssertFalse(try won("day-12")); XCTAssertTrue(try won("noon-4")); XCTAssertTrue(try won("dry-6"))
        XCTAssertFalse(try won("home-25")); XCTAssertEqual(try feat("home-25").value, 8, accuracy: 0.01)
        XCTAssertTrue(store.hasAchievement("day-8"), "recorded, not only counted")
        store.addSessions([study(4.2, on: 0, from: 14)])
        XCTAssertTrue(try won("day-12"))
        // twelve more days: a week of goals is done, a month is not; two weeks in a row are
        store.addSessions((1..<14).map { study(7, on: $0) })
        XCTAssertTrue(try won("goal-week")); XCTAssertFalse(try won("goal-month")); XCTAssertTrue(try won("run-14")); XCTAssertFalse(try won("run-60"))
        XCTAssertTrue(try won("home-75")); XCTAssertFalse(try won("home-150"))
        // a day off is no comeback; four days off are
        store.addSessions([study(1.5, on: 15)]); XCTAssertFalse(try won("comeback"))
        store.addSessions([study(1.5, on: 20)]); XCTAssertTrue(try won("comeback"))
        // the bell
        store.addSessions([study(3, on: 21, mode: .countdown, target: 3 * 3600)])
        XCTAssertTrue(try won("bell-180")); XCTAssertEqual(try feat("bell-100").value, 1)
        store.addSessions([study(1, on: 22, mode: .countdown, target: 3 * 3600)])
        XCTAssertEqual(try feat("bell-100").value, 1, "stopped before the bell")
        store.addSessions([study(1, on: 23, slides: 60), study(1, on: 23, from: 12, slides: 45)])
        XCTAssertTrue(try won("slides-100")); XCTAssertEqual(try feat("slides-3000").value, 105)
        // dawn and midnight: seven mornings, ten nights
        store.addSessions((30..<37).map { study(0.5, on: $0, from: 5.2) }); XCTAssertTrue(try won("dawn-7"))
        store.addSessions((30..<40).map { study(0.5, on: $0, from: 23.75) }); XCTAssertTrue(try won("midnight-10"))
        store.addSessions(subjects.prefix(5).enumerated().map { study(0.4, on: 41, from: 9 + Double($0.offset), subject: $0.element) })
        XCTAssertTrue(try won("five-subjects"))
        let own = store.feats().filter(\.subject)
        XCTAssertEqual(own.count, 10)
        XCTAssertTrue(own.contains { $0.value >= $0.target }, "the first subject has more than fifteen hours")
    }

    func testLecturesExamsAndThePile() throws {
        let c = store.addCommittee(name: "304", examDate: cal.date(byAdding: .day, value: 10, to: day0)!)
        for i in 0..<12 {
            var p = try XCTUnwrap(store.addLesson(subjectID: store.activeSubjects[0].id, committeeID: c.id, name: "Lecture \(i)"))
            p.day = AppSettings.dayStamp(cal.date(byAdding: .day, value: i % 5, to: day0)!)
            store.updateLesson(p)
        }
        XCTAssertEqual(try feat("lectures-25").value, 0)
        for l in store.lessons { store.setLessonDone(l.id, done: true, at: cal.date(byAdding: .day, value: 2, to: day0)!.addingTimeInterval(20 * 3600)) }
        XCTAssertEqual(try feat("lectures-25").value, 12)
        XCTAssertEqual(try feat("same-day").value, Double(store.lessons.filter { $0.day == AppSettings.dayStamp(cal.date(byAdding: .day, value: 2, to: day0)!) }.count))
        XCTAssertTrue(try won("pile-0"))
        store.addSessions([study(5, on: 9)])
        XCTAssertTrue(try won("eve"), "five hours the day before")
    }

    func testBothSetsHoldEveryPicture() throws {
        let folder = try XCTUnwrap(ArtFiles.folder)
        let sets = try ["painted", "pixel"].map { s in Set(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent(s).path).map { ($0 as NSString).deletingPathExtension }) }
        XCTAssertEqual(sets[0], sets[1])
        XCTAssertGreaterThan(sets[0].count, 60)
        var wanted = Set(AchievementInfo.builtIn.compactMap(\.image) + store.feats().compactMap(\.info.image) + Quest.Kind.allCases.map { Quest.look($0).image })
        wanted.formUnion(["coffee", "exam", "hourglass", "notebook", "moon", "sun", "brain", "medal", "tree", "sprout", "cat", "flame", "trophy", "castle", "alarm"])
        for name in ["Anatomy", "Histology and Embryology", "Biochemistry", "Physiology", "Biophysics", "Microbiology", "Pharmacology", "Pathology", "Genetics", "Immunology", "Neurology", "Surgery", "Pediatrics", "Public Health",
                     "Ophthalmology", "Clinical Skills", "Respiratory", "تشريح", "Something else"] { wanted.insert(Art.subject(name)) }
        for w in wanted {
            XCTAssertNotNil(ArtFiles.file(w, pixel: false), "painted \(w)")
            XCTAssertNotNil(ArtFiles.file(w, pixel: true), "pixel \(w)")
        }
        XCTAssertEqual(Set(AchievementInfo.builtIn.compactMap(\.image)).count, AchievementInfo.builtIn.count, "no two share a picture")
        for (old, new) in Art.old { XCTAssertNotNil(Art.image(old, pixel: true), old); XCTAssertTrue(sets[0].contains(new)) }
    }

    func testOneSettingChangesEveryPicture() {
        let sakura = Theme.named("sakura"), pixel = Theme.named("pixel")
        XCTAssertFalse(Art.pixel(.automatic, theme: sakura)); XCTAssertTrue(Art.pixel(.automatic, theme: pixel))
        XCTAssertTrue(Art.pixel(.pixel, theme: sakura)); XCTAssertFalse(Art.pixel(.painted, theme: pixel))
        XCTAssertNotEqual(Art.image("trophy", pixel: true), Art.image("trophy", pixel: false))
        XCTAssertEqual(Art.subject("Medical Microbiology"), "bacteria"); XCTAssertEqual(Art.subject("Anatomy 304"), "skull"); XCTAssertEqual(Art.subject("Biochemistry"), "flask")
        let d = UserDefaults(suiteName: "art-\(UUID().uuidString)")!, a = AppSettings(defaults: d)
        XCTAssertEqual(a.artStyle, .automatic)
        a.artStyle = .pixel
        XCTAssertEqual(AppSettings(defaults: d).artStyle, .pixel)
        let b = AppSettings(defaults: UserDefaults(suiteName: "art-\(UUID().uuidString)")!)
        b.apply(backup: a.backupValues())
        XCTAssertEqual(b.artStyle, .pixel, "comes back with a backup")
    }
}
