import XCTest
import PDFKit
@testable import SlidePace

/// The timetable: reading files, the group's messages, the day's lectures and revising it all.
@MainActor
final class ScheduleTests: XCTestCase {
    private var dir: URL!
    private var store: Store!
    private let today = "2026-12-22"

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = Store(directory: dir)
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    private func data(_ name: String) throws -> Data {
        let b = Bundle(for: ScheduleTests.self), parts = name.split(separator: ".")
        let ext = String(parts.last!), base = parts.dropLast().joined(separator: ".")
        return try Data(contentsOf: XCTUnwrap(b.url(forResource: base, withExtension: ext) ?? b.url(forResource: base, withExtension: ext, subdirectory: "Fixtures"), "missing \(name)"))
    }
    private func read(_ name: String, lecturers: [String: String] = [:]) async throws -> ScheduleDraft {
        try await ScheduleFileReader.read(data: data(name), fileName: name, today: today, lecturers: lecturers)
    }
    private func truth() async throws -> ScheduleDraft { try await read("MED304-truth.json") }

    private func compare(_ d: ScheduleDraft, with t: ScheduleDraft, subjects: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(d.name, "MED 304", file: file, line: line)
        XCTAssertEqual(d.examDay, "2027-01-08", file: file, line: line)
        XCTAssertEqual(d.lectures.count, t.lectures.count, "extra: \(d.lectures.map(\.title).filter { x in !t.lectures.contains { $0.title == x } })", file: file, line: line)
        for want in t.lectures {
            guard let got = d.lectures.first(where: { $0.title == want.title }) else { XCTFail("missing “\(want.title)”", file: file, line: line); continue }
            XCTAssertEqual(got.day, want.day, want.title, file: file, line: line)
            XCTAssertEqual(got.start, want.start, want.title, file: file, line: line)
            XCTAssertEqual(got.lecturer, want.lecturer, want.title, file: file, line: line)
            XCTAssertEqual(got.online, want.online, want.title, file: file, line: line)
            if subjects { XCTAssertEqual(got.subject, want.subject, want.title, file: file, line: line) }
        }
    }

    // MARK: Files

    func testWordFileIsReadCompletely() async throws {
        let t = try await truth()
        XCTAssertEqual(t.lectures.count, 49)
        let d = try await read("MED-304-Gastrointestinal_System_Diseases_Programme.docx")
        compare(d, with: t)
        XCTAssertEqual(d.detail, "Gastrointestinal System Diseases")
        XCTAssertTrue(d.notes.contains { $0.key.hasPrefix("A date didn't fit") && $0.args == ["2027-01-31", "2026-12-31"] }, "the wrong date in the draft is corrected and reported")
        compare(try await read("MED-304-no-subject-lines.docx"), with: t)
    }

    func testExcelFileUsesKnownLecturersForSubjects() async throws {
        let t = try await truth()
        compare(try await read("MED304_schedule.xlsx"), with: t, subjects: false)
        let known = Dictionary(t.lectures.compactMap { l in l.lecturer.map { ($0, l.subject) } }, uniquingKeysWith: { a, _ in a })
        compare(try await read("MED304_schedule.xlsx", lecturers: known), with: t)
    }

    func testPDFTimetablesAreReadCompletely() async throws {
        let t = try await truth()
        compare(try await read("MED304_Schedule_2026-2027.pdf"), with: t)
        compare(try await read("MED-304-word.pdf"), with: t)
    }

    func testPhotoOfOneWeek() async throws {
        let t = try await truth()
        let d = try await read("photo-week2.png")
        let week = t.lectures.filter { ($0.day ?? "") >= "2026-12-28" && ($0.day ?? "") <= "2026-12-30" }
        func plain(_ s: String) -> String { MedSubject.plain(s).filter { !" il1".contains($0) } }
        let found = week.filter { w in d.lectures.contains { $0.day == w.day && $0.start == w.start && plain($0.title) == plain(w.title) } }
        XCTAssertGreaterThanOrEqual(found.count, week.count - 2, "read: \(d.lectures.map { "\($0.day ?? "") \($0.start ?? "") \($0.title)" })")
    }

    func testPastedTextAndUnreadableFiles() async throws {
        let text = "Committee 305\nMonday 11 January\n08:30-09:20 Pathology – Glomerular Diseases – Prof. Dr. Deniz Aksoy\n09:30 Pharmacology - Diuretics\nTuesday 12 January\n10:30 Radiology: Kidney Imaging\nFriday 22 January 09:00 Committee Exam"
        let d = try await ScheduleFileReader.read(data: Data(text.utf8), fileName: "pasted.txt", today: today, lecturers: [:])
        XCTAssertEqual(d.name, "Committee 305")
        XCTAssertEqual(d.lectures.map(\.title), ["Glomerular Diseases", "Diuretics", "Kidney Imaging"])
        XCTAssertEqual(d.lectures.map(\.day), ["2027-01-11", "2027-01-11", "2027-01-12"])
        XCTAssertEqual(d.lectures.map(\.subject), ["Pathology", "Pharmacology", "Radiology"])
        XCTAssertEqual(d.lectures[0].lecturer, "Deniz Aksoy")
        XCTAssertEqual(d.examDay, "2027-01-22")
        do { _ = try await ScheduleFileReader.read(data: Data("hello there".utf8), fileName: "a.txt", today: today, lecturers: [:]); XCTFail("nothing to read") } catch { XCTAssertFalse(error.localizedDescription.isEmpty) }
        do { _ = try await ScheduleFileReader.read(data: Data([0xD0, 0xCF, 0x11, 0xE0, 0, 0]), fileName: "old.doc", today: today, lecturers: [:]); XCTFail("old Word") } catch { XCTAssertTrue(error.localizedDescription.contains(".doc")) }
    }

    /// The iPad reports text boxes taller than the letters; they are pulled in to the ink, lines of the table left out.
    func testTallTextBoxesArePulledIn() {
        var px = [UInt8](repeating: 255, count: 100 * 60)
        for x in 0..<100 { px[10 * 100 + x] = 0 }                        // a table line
        for y in 20..<30 { for x in stride(from: 20, to: 60, by: 3) { px[y * 100 + x] = 0 } }
        let img = GrayImage(width: 100, height: 60, pixels: px, scale: 1)
        let w = PageGrid.tighten([PageWord(text: "a", x0: 20, y0: 8, x1: 60, y1: 34)], to: img)[0]
        XCTAssertEqual(w.y0, 20); XCTAssertEqual(w.y1, 30)
        XCTAssertEqual(img.lines(from: 0, to: 59, x0: 0, x1: 99), [10])
    }

    func testANewDayOpensItself() {
        var f = LectureFolds("", today: "2026-12-23")
        XCTAssertEqual(f.days, ["2026-12-23"])
        XCTAssertFalse(f.pile)
        let patho = UUID()
        f.toggle(day: "2026-12-21"); f.toggle(day: "2026-12-23"); f.pile = true; f.toggle(subject: patho)
        XCTAssertEqual(LectureFolds(f.saved, today: "2026-12-23"), f, "the same day stays as it was left")
        let next = LectureFolds(f.saved, today: "2026-12-24")
        XCTAssertEqual(next.days, ["2026-12-24"], "only the new day is open")
        XCTAssertNil(next.subject)
        f.toggle(subject: patho)
        XCTAssertNil(f.subject)
        XCTAssertEqual(LectureFolds("nonsense", today: "2026-12-24").days, ["2026-12-24"])
    }

    // MARK: Into the app

    private func load() async throws -> Committee {
        store.addSubject(name: "Patho", colorIndex: 2, secondsPerSlide: 300)
        store.importSchedule(try await truth(), into: nil)
        return try XCTUnwrap(store.currentCommittee)
    }

    func testImportUsesYourSubjectsAndNeverDoubles() async throws {
        let c = try await load()
        XCTAssertEqual(c.name, "MED 304")
        XCTAssertEqual(c.examDate.map { AppSettings.dayStamp($0) }, "2027-01-08")
        XCTAssertEqual(store.lessons.count, 49)
        XCTAssertEqual(store.subjects.filter { MedSubject.key(for: $0.name) == "pathology" }.map(\.name), ["Patho"], "Medical Pathology goes to the subject you already had")
        XCTAssertEqual(store.lectures(on: today).count, 8)
        XCTAssertEqual(store.piledUp(before: today).count, 8)
        XCTAssertEqual(store.lectureDays(through: today), ["2026-12-21", today], "days that have come, nothing ahead")
        XCTAssertEqual(store.lectureDays(through: "2026-12-20"), [])
        let piles = store.piles(before: today)
        XCTAssertEqual(piles.map(\.lessons.count).reduce(0, +), 8)
        XCTAssertEqual(piles.map(\.lessons.count), piles.map(\.lessons.count).sorted(by: >))
        XCTAssertEqual(piles[0].lessons.map { $0.start ?? "" }, piles[0].lessons.map { $0.start ?? "" }.sorted(), "numbered in the order they were taught")
        // a newer version of the file: one lecture moved, one new
        var newer = try await truth()
        newer.lectures[0].day = "2026-12-23"
        newer.lectures.append(.init(day: "2026-12-31", start: "10:30", end: "11:20", subject: "Radiology", title: "Abdominal CT"))
        let r = store.importSchedule(newer, into: c.id)
        XCTAssertEqual(r, ScheduleImportResult(added: 1, moved: 1, unchanged: 48, subjects: 0, committee: "MED 304"))
        XCTAssertEqual(store.lessons.count, 50)
        // everything is still there after a restart, and in the backup
        let again = Store(directory: dir)
        XCTAssertEqual(again.lessons.filter(\.scheduled).count, 50)
        XCTAssertEqual(again.lectures(on: "2026-12-23").count, 8)
        let copy = Store(directory: dir.appendingPathComponent("copy"))
        copy.merge(try Store.decodeBackup(store.backupData(settings: [:])))
        XCTAssertEqual(copy.lectures(on: today).map(\.name), store.lectures(on: today).map(\.name))
    }

    func testLecturesPileUpUntilStudiedAndCostIsCounted() async throws {
        _ = try await load()
        let p = store.lectures(on: "2026-12-21")[0]
        let subject = store.subject(p.subjectID)!
        let now = Date()
        store.addSession(StudySession(subjectID: subject.id, subjectName: subject.name, fileName: p.name, startedAt: now.addingTimeInterval(-3600), endedAt: now.addingTimeInterval(-600),
                                      activeSeconds: 3000, laps: [], targetSeconds: 300, mode: .stopwatch))
        store.finishLesson(p.id, pages: 40, extraSeconds: 600, at: now)
        let cost = store.cost(of: store.lesson(p.id)!)
        XCTAssertEqual(cost.seconds, 3600, accuracy: 1)
        XCTAssertEqual(cost.pages, 40)
        XCTAssertEqual(cost.perPage ?? 0, 90, accuracy: 0.1)
        XCTAssertEqual(store.sessions.filter { $0.source == .manual }.count, 1)
        XCTAssertEqual(store.piledUp(before: today).count, 7)
        // crossed off or cancelled lectures leave the pile too
        store.dropLesson(store.piledUp(before: today)[0].id)
        XCTAssertEqual(store.piledUp(before: today).count, 6)
        // the challenge never picks a lecture that hasn't been given yet
        let c = store.makeDailyChallenge(hours: 16, defaultHours: 1, now: AppSettings.date(from: today)!.addingTimeInterval(43200))
        XCTAssertFalse(c.lessonIDs.isEmpty)
        XCTAssertTrue(c.lessonIDs.allSatisfy { (store.lesson($0)?.day ?? "") <= today })
    }

    func testLecturesAheadAreCountedOnTheirDays() async throws {
        _ = try await load()
        let now = try XCTUnwrap(AppSettings.date(from: today)).addingTimeInterval(10 * 3600)
        let ahead = store.lessons.filter { $0.counts && !$0.isDone && ($0.day ?? "") > today }
        XCTAssertFalse(ahead.isEmpty)
        let load = store.comingLectures(after: now)
        XCTAssertEqual(load.values.reduce(0, +), ahead.count, "today's and earlier ones are not ahead")
        for (day, n) in load { XCTAssertEqual(n, store.lectures(on: AppSettings.dayStamp(day)).filter(\.counts).count) }
        // one subject alone, and a lecture taken off no longer waits
        let one = ahead[0]
        XCTAssertEqual(store.comingLectures(after: now, subjectID: one.subjectID).values.reduce(0, +), ahead.filter { $0.subjectID == one.subjectID }.count)
        store.dropLesson(one.id)
        XCTAssertEqual(store.comingLectures(after: now).values.reduce(0, +), ahead.count - 1)
    }

    func testRevisionCost() async throws {
        let c = try await load()
        let ps = Array(store.lectures(on: "2026-12-21").prefix(4))
        let t0 = Date().addingTimeInterval(-86400 * 5)
        func study(_ p: PlannedLesson, _ secs: Double, _ at: Date) {
            store.addSession(StudySession(subjectID: p.subjectID, subjectName: "x", fileName: p.name, startedAt: at, endedAt: at.addingTimeInterval(secs), activeSeconds: secs, laps: [], targetSeconds: 300, mode: .stopwatch))
        }
        for p in ps { study(p, 4000, t0); store.finishLesson(p.id, pages: 20, at: t0.addingTimeInterval(4100)) }
        var plan = store.revisionPlan(committeeID: c.id, speed: 1, defaultHours: 1)
        XCTAssertEqual(plan.lessons, 49)
        XCTAssertEqual(plan.guessed, 45)
        XCTAssertEqual(plan.first, plan.again, accuracy: 1)
        XCTAssertEqual(plan.spent, 16000, accuracy: 1)
        XCTAssertNil(plan.learned)
        XCTAssertEqual(store.revisionPlan(committeeID: c.id, speed: 0.3, defaultHours: 1).again, plan.first * 0.3, accuracy: 1)
        // after revising three lessons at a quarter of the time, the app knows your own speed
        store.startRevision(committeeID: c.id, at: t0.addingTimeInterval(80000))
        for p in ps.prefix(3) { study(p, 1000, t0.addingTimeInterval(90000)); store.finishLesson(p.id, pages: nil, at: t0.addingTimeInterval(92000)) }
        plan = store.revisionPlan(committeeID: c.id, speed: nil, defaultHours: 1)
        XCTAssertEqual(plan.learned ?? 0, 0.25, accuracy: 0.001)
        XCTAssertEqual(ps.filter { store.isRevised(store.lesson($0.id)!) }.count, 3)
        store.setRevised(ps[0].id, false)
        XCTAssertFalse(store.isRevised(store.lesson(ps[0].id)!))
        store.stopRevision(committeeID: c.id)
        XCTAssertNil(store.currentCommittee?.revisionStartedAt)
    }

    // MARK: The group's messages

    private func changes(_ text: String) -> [ScheduleChange] { ScheduleMessage(today: today, items: store.scheduledItems).read(text) }
    private func names(_ c: ScheduleChange) -> [String] { c.items.compactMap { store.lesson($0)?.name } }

    func testArabicMessages() async throws {
        _ = try await load()
        var c = changes("مادة الباثو اليوم تأجلت")
        XCTAssertEqual(c.map(\.kind), [.move(day: nil, start: nil, end: nil)])
        XCTAssertEqual(c.first?.items.count, 4)
        c = changes("محاضرة الباثو اليوم تأجلت ليوم الخميس الساعة 4:30")
        XCTAssertEqual(c.first?.kind, .move(day: "2026-12-24", start: "16:30", end: "17:20"))
        XCTAssertEqual(c.count, 4, "four hours move and keep their order")
        c = changes("بكرة ما في دوام")
        XCTAssertEqual(c.map(\.kind), [.cancel]); XCTAssertEqual(c.first?.items.count, 7)
        c = changes("تم إلغاء محاضرة Liver Tumours يوم 23 ديسمبر")
        XCTAssertEqual(c.map(\.kind), [.cancel]); XCTAssertEqual(names(c[0]), ["Liver Tumours"])
        XCTAssertEqual(changes("امتحان الكوميتي تأجل إلى 11 يناير الساعة 9:30").map(\.kind), [.exam(day: "2027-01-11", start: "09:30")])
        c = changes("محاضرة دكتور ايجريدره الغيت")
        XCTAssertEqual(c.map(\.kind), [.cancel]); XCTAssertEqual(c.first?.items.count, 4); XCTAssertEqual(c.first?.guessed, true)
        c = changes("الغيت محاضرة الجينات اليوم والاونكولوجي بكرة صارت الساعة 2")
        XCTAssertEqual(c.first?.kind, .cancel)
        XCTAssertEqual(c.dropFirst().first?.kind, .move(day: "2026-12-23", start: "14:00", end: "14:50"))
        c = changes("الفارما حق الاثنين اتنقلت لـ 30/12 الساعة 11:30")
        XCTAssertEqual(c.map(\.kind), [.move(day: "2026-12-30", start: "11:30", end: "12:20")]); XCTAssertEqual(names(c[0]), ["Laxatives & Purgatives"])
        XCTAssertTrue(changes("صباح الخير شباب كيف الحال").isEmpty)
    }

    func testEnglishAndTurkishMessages() async throws {
        _ = try await load()
        var c = changes("The Pathology lectures of Dr. Eğridere on 22 December have been postponed to 25 December at 13:30.")
        XCTAssertEqual(c.first?.kind, .move(day: "2026-12-25", start: "13:30", end: "14:20")); XCTAssertEqual(c.count, 4)
        c = changes("Dear students, tomorrow's Internal Medicine lectures will be online.")
        XCTAssertEqual(c.map(\.kind), [.online(true)]); XCTAssertEqual(c.first?.items.count, 3)
        c = changes("Extra lecture: Radiology on 31 December at 10:30-11:20 (Abdominal CT Basics)")
        XCTAssertEqual(c.map(\.kind), [.add(day: "2026-12-31", start: "10:30", end: "11:20", subject: "Radiology", title: "Abdominal CT Basics", lecturer: nil)])
        c = changes("Obstructive Jaundice will be on Tuesday at 15:30 instead of Wednesday")
        XCTAssertEqual(c.map(\.kind), [.move(day: "2026-12-29", start: "15:30", end: "16:20")])
        c = changes("Prof. Dr. Ali Özkan'ın dersi iptal edildi")
        XCTAssertEqual(c.map(\.kind), [.cancel])
        c = changes("Tuesday 29 December:\nPathology cancelled\nInternal medicine online")
        XCTAssertEqual(c.map(\.kind), [.cancel, .online(true)])
    }

    func testChangesApplyAndUndo() async throws {
        _ = try await load()
        let before = store.lectures(on: today).map(\.name)
        let undo = store.apply(changes("مادة الباثو اليوم تأجلت") + changes("Extra lecture: Radiology on 31 December at 10:30 (Abdominal CT Basics)") + changes("The exam is postponed to 11 January"))
        XCTAssertEqual(store.lectures(on: today).count, before.count - 4)
        XCTAssertEqual(store.undated.count, 4)
        XCTAssertEqual(store.lectures(on: "2026-12-31").map(\.name), ["Abdominal CT Basics"])
        XCTAssertEqual(store.currentCommittee?.examDate.map { AppSettings.dayStamp($0) }, "2027-01-11")
        store.revert(undo)
        XCTAssertEqual(store.lectures(on: today).map(\.name), before)
        XCTAssertTrue(store.undated.isEmpty)
        XCTAssertTrue(store.lectures(on: "2026-12-31").isEmpty)
        XCTAssertEqual(store.currentCommittee?.examDate.map { AppSettings.dayStamp($0) }, "2027-01-08")
    }

    // MARK: Worlds

    func testEveryThemeHasItsWorldPostcardAndFont() throws {
        for t in Theme.all {
            let id = t.worldID(.dark)
            let scene = try XCTUnwrap(WorldLibrary.shared.scene(id), "\(t.id) has no world")
            for u in [scene.image, try XCTUnwrap(scene.map1), try XCTUnwrap(scene.map2)] { XCTAssertTrue(FileManager.default.fileExists(atPath: u.path), "\(u.lastPathComponent) is missing") }
            XCTAssertNotNil(WorldLibrary.shared.postcard(id), "\(t.id) has no postcard")
            if case .custom(let name, _) = t.face { XCTAssertNotNil(UIFont(name: name, size: 20), "font \(name)") }
        }
        XCTAssertNotNil(UIFont(name: "SPAlexandria-SemiBold", size: 20))
    }
}
