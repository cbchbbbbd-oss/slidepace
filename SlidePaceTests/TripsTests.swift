import XCTest
@testable import SlidePace

/// The journeys are counted here as on the laptop (windows/src/model/trips.js).
@MainActor
final class TripsTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let a = UUID(), b = UUID()

    /// `at` and `min` in minutes from the beginning.
    private func round(_ road: String, at: Double, min: Double, slides: Int, file: String, subject: UUID, again: Bool = false) -> StudySession {
        let start = t0.addingTimeInterval(at * 60)
        var s = StudySession(subjectID: subject, subjectName: "Pathology", fileName: file, startedAt: start, endedAt: start.addingTimeInterval(min * 60), activeSeconds: min * 60, laps: [], targetSeconds: Int(min * 60), mode: .countdown, pagesDone: slides)
        s.road = road
        if again { s.markAgain() }
        return s
    }
    /// 90 + 90 + 60 + 60 minutes with rests of `rest`, at `rate` slides an hour.
    private func day(_ at: Double, rate: Double, rest: Double) -> [StudySession] {
        var now = at, l: [StudySession] = []
        for (i, x) in [("silk.1:1,silk.2:1", 90.0), ("silk.3:1,silk.4:1", 90), ("silk.5:1", 60), ("silk.6:1", 60)].enumerated() {
            l.append(round(x.0, at: now, min: x.1, slides: Int(rate * x.1 / 60), file: "File \(i)", subject: a))
            now += x.1 + rest
        }
        return l
    }

    func testAnOrdinaryDay() throws {
        // 300 minutes of study, three rests of 10: 330 in all; 20 slides an hour: 30 + 30 + 20 + 20 = 100
        let l = Trip.all(day(0, rate: 20, rest: 10)), t = try XCTUnwrap(l.first)
        XCTAssertEqual(l.count, 1)
        XCTAssertTrue(t.done)
        XCTAssertEqual(t.active, 18000); XCTAssertEqual(t.wall, 19800)
        XCTAssertEqual(t.rests.n, 3); XCTAssertEqual(t.rests.seconds, 1800)
        XCTAssertEqual(t.slides, 100); XCTAssertEqual(t.rate, 20); XCTAssertEqual(t.kind, .new)
        XCTAssertEqual(t.whole, 6); XCTAssertEqual(t.days, 1); XCTAssertEqual(t.files.count, 4)
        XCTAssertEqual(t.speed, 6400 / 5, accuracy: 0.5)
        // the first is the fastest when all are alike
        XCTAssertEqual(t.weigh(before: []), [.peak(stage: 2, rate: 20)])
    }

    func testHeAgainstHimself() throws {
        // the next day 24 slides an hour (36 + 36 + 24 + 24 = 120) and rests of 20 minutes: 20 % faster; an hour of study had 6 minutes of rest and now has 12
        let l = Trip.all(day(0, rate: 20, rest: 10) + day(1440, rate: 24, rest: 20))
        XCTAssertEqual(l.map(\.done), [true, true])
        XCTAssertEqual(l[1].weigh(before: [l[0]]), [.faster(20, than: t0), .moreRest(720), .peak(stage: 2, rate: 24)])
    }

    func testALongBreakIsNoRestAndRevisionStandsApart() throws {
        let l = Trip.all([round("silk.1:1,silk.2:1", at: 0, min: 90, slides: 30, file: "New", subject: a),
                          // three hours later: he had gone home
                          round("silk.3:1,silk.4:1", at: 270, min: 90, slides: 90, file: "Old", subject: b, again: true)])
        let t = try XCTUnwrap(l.first)
        XCTAssertFalse(t.done, "he has not arrived")
        XCTAssertEqual(t.whole, 4); XCTAssertEqual(t.days, 2); XCTAssertEqual(t.rests.n, 0)
        XCTAssertEqual(t.wall, 10800, "the hours at home do not count")
        XCTAssertEqual(t.rate, 20, "the speed of what was new")
        XCTAssertEqual(t.files.map(\.again), [false, true])
        XCTAssertEqual(t.with(said: [StudyPart(name: "New", done: 45)], was: [StudyPart(name: "New", done: 30)], loose: 0).slides, 135)
    }

    func testSettingOffAgainEndsTheOneBefore() {
        let l = Trip.all([round("silk.1:1", at: 0, min: 60, slides: 10, file: "", subject: a), round("silk.1:1", at: 2000, min: 60, slides: 10, file: "", subject: a)])
        XCTAssertEqual(l.map(\.done), [false, false])
        XCTAssertEqual(Roads.stagesIn("silk.2:1,fjord:1,silk.3:0.5").map(\.stage), [2, 3])
    }
}
