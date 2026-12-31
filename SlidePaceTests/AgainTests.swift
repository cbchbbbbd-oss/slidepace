import XCTest
@testable import SlidePace

@MainActor
final class AgainTests: XCTestCase {
    private var dir: URL!
    private var savedRevisionSpeed: Double = 0

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("again-\(UUID().uuidString)")
        savedRevisionSpeed = AppSettings.shared.revisionSpeed
        AppSettings.shared.revisionSpeed = 0
    }

    override func tearDown() async throws {
        AppSettings.shared.revisionSpeed = savedRevisionSpeed
        try? FileManager.default.removeItem(at: dir)
    }

    func testFinishAndReviseWithFewerSlides() throws {
        let store = Store(directory: dir)
        let committee = store.addCommittee(name: "Committee 304")
        let pathology = store.addSubject(name: "Pathology", colorIndex: 0, secondsPerSlide: 300)
        let t0 = Date(timeIntervalSince1970: 1_798_000_000)

        // First reading: finish Oral Cavity with 50 slides in 1500s (30s per slide).
        let firstEnd = t0.addingTimeInterval(1500)
        let firstPart = StudyPart(name: "Oral Cavity", done: 50, finished: true)
        var first = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: "",
                                 startedAt: t0, endedAt: firstEnd, activeSeconds: 1500, laps: [],
                                 targetSeconds: 300, mode: .stopwatch)
        first.committeeID = committee.id
        first.fill(with: [firstPart])
        store.addSession(first)
        store.written(firstPart, subjectID: pathology.id, at: firstEnd)

        XCTAssertTrue(store.fileMark("Oral Cavity", subjectID: pathology.id).done)
        XCTAssertEqual(store.knownPages("Oral Cavity", subjectID: pathology.id), 50)
        XCTAssertEqual(store.pagesDone(of: "Oral Cavity", subjectID: pathology.id, first: true), 50)
        XCTAssertEqual(try XCTUnwrap(store.secondsPerPage(subjectID: pathology.id)), 30, accuracy: 0.001)
        let newBefore = store.paceModel.pace(subject: pathology.id, file: "Oesophagus", fallback: 30).log

        // Revision on the next day with fewer slides: 20 slides in 200s (10s per slide).
        let revStart = t0.addingTimeInterval(86_400)
        let revEnd = revStart.addingTimeInterval(200)
        let revPart = StudyPart(name: "Oral Cavity", done: 20, finished: true, again: true)
        var rev = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: "",
                               startedAt: revStart, endedAt: revEnd, activeSeconds: 200, laps: [],
                               targetSeconds: 300, mode: .stopwatch)
        rev.committeeID = committee.id
        rev.fill(with: [revPart])
        store.addSession(rev)
        store.written(revPart, subjectID: pathology.id, at: revEnd)

        // 1. Stays finished, with its original finish date and one counted revision day.
        let mark = store.fileMark("Oral Cavity", subjectID: pathology.id)
        XCTAssertTrue(mark.done)
        XCTAssertEqual(mark.at, firstEnd)
        XCTAssertEqual(store.lectureOf("Oral Cavity", subjectID: pathology.id)?.revisedAt.count, 1)
        XCTAssertEqual(store.revisions("Oral Cavity", subjectID: pathology.id).times, 1)
        XCTAssertEqual(store.finishedOf(pathology.id).map(\.name), ["Oral Cavity"])
        XCTAssertEqual(store.partOf("Oral Cavity", subjectID: pathology.id).again, true)
        XCTAssertEqual(store.partOf("Oral Cavity", subjectID: pathology.id).pages, 50)

        // 2. The slides of the first time stand.
        XCTAssertEqual(store.pagesDone(of: "Oral Cavity", subjectID: pathology.id, first: true), 50)
        XCTAssertEqual(store.knownPages("Oral Cavity", subjectID: pathology.id), 50)

        // 3. The pace of new slides is untouched.
        XCTAssertEqual(try XCTUnwrap(store.secondsPerPage(subjectID: pathology.id, file: "Oral Cavity")), 30, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(store.estimate(pages: 10, subjectID: pathology.id, file: "Oesophagus")), 300, accuracy: 0.001)
        let newAfter = store.paceModel.pace(subject: pathology.id, file: "Oesophagus", fallback: 30)
        XCTAssertEqual(exp(newAfter.log), exp(newBefore), accuracy: 4.0)

        // 4. The revision has its own speed.
        let model = store.paceModel
        let newForecast = try XCTUnwrap(model.forecast(subject: pathology.id, parts: [StudyPart(name: "Oesophagus", pages: 50)], fallback: 300))
        let revForecast = try XCTUnwrap(model.forecast(subject: pathology.id, parts: [StudyPart(name: "Oral Cavity", pages: 50, again: true)], fallback: 300))
        XCTAssertLessThan(revForecast.perSlide, newForecast.perSlide * 0.65)
        XCTAssertEqual(store.revisionSpeed, 0.5, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(store.estimate(parts: [StudyPart(name: "Oral Cavity", pages: 50, again: true)], subjectID: pathology.id)), 750, accuracy: 0.001)

        // An unplanned file finished earlier and only partly revised also stays finished.
        var looseFirst = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: "",
                                      startedAt: t0, endedAt: firstEnd, activeSeconds: 600, laps: [],
                                      targetSeconds: 300, mode: .stopwatch)
        looseFirst.fill(with: [StudyPart(name: "Handout", pages: 30, done: 30, finished: true),
                               StudyPart(name: "Atlas", pages: 20, done: 10, finished: false)])
        var looseRev = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: "",
                                    startedAt: revStart, endedAt: revEnd, activeSeconds: 90, laps: [],
                                    targetSeconds: 300, mode: .stopwatch)
        looseRev.fill(with: [StudyPart(name: "Handout", done: 10, finished: false, again: true)])
        store.addSessions([looseFirst, looseRev])
        XCTAssertTrue(store.fileMark("Handout", subjectID: pathology.id).done)

        // Once three lectures are revised, learnedRevision measures his own revision ratio.
        for (i, name) in ["Stomach", "Liver"].enumerated() {
            let s0 = t0.addingTimeInterval(Double(i + 2) * 3600)
            let s1 = s0.addingTimeInterval(1000)
            var a = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: name,
                                 startedAt: s0, endedAt: s1, activeSeconds: 1000, laps: [], targetSeconds: 300, mode: .stopwatch, pagesDone: 25)
            a.committeeID = committee.id
            store.addSession(a)
            store.completeLesson(named: name, subjectID: pathology.id, pages: 25, at: s1)
            let r0 = revStart.addingTimeInterval(Double(i + 2) * 3600)
            let r1 = r0.addingTimeInterval(400)
            var b = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: "",
                                 startedAt: r0, endedAt: r1, activeSeconds: 400, laps: [], targetSeconds: 300, mode: .stopwatch)
            b.committeeID = committee.id
            b.fill(with: [StudyPart(name: name, pages: 25, done: 25, finished: true, again: true)])
            store.addSession(b)
            store.revisedFile(name, subjectID: pathology.id, at: r1)
        }
        XCTAssertEqual(try XCTUnwrap(store.learnedRevision()), 0.4, accuracy: 0.001)
        XCTAssertEqual(store.revisionSpeed, 0.4, accuracy: 0.001)

        // 5. The encoded record has no `again`, and a plain part encodes byte-for-byte as before.
        XCTAssertTrue(rev.isAgain)
        XCTAssertEqual(rev.method, "revision")
        let revJSON = String(decoding: try Store.makeEncoder().encode(rev), as: UTF8.self)
        XCTAssertFalse(revJSON.contains("again"))

        var multi = StudySession(subjectID: pathology.id, subjectName: pathology.name, fileName: "",
                                 startedAt: revStart, endedAt: revEnd, activeSeconds: 500, laps: [],
                                 targetSeconds: 300, mode: .stopwatch)
        multi.fill(with: [StudyPart(name: "Oral Cavity", pages: 50, done: 20, finished: true, again: true),
                          StudyPart(name: "Stomach", pages: 25, done: 25, finished: true, again: true)])
        XCTAssertTrue(multi.isAgain)
        let multiJSON = String(decoding: try Store.makeEncoder().encode(multi), as: UTF8.self)
        XCTAssertFalse(multiJSON.contains("again"))

        let plainPartJSON = String(decoding: try Store.makeEncoder().encode(StudyPart(name: "Oesophagus", pages: 40)), as: UTF8.self)
        XCTAssertEqual(plainPartJSON, #"{"finished":false,"name":"Oesophagus","pages":40}"#)
    }
}
