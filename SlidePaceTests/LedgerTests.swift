import XCTest
@testable import SlidePace

/// The day in cells, the year on one line, and what is coming. The laptop reads the very same table out of this file (windows/test/ledger.mjs),
/// so both devices must come to the same numbers. One letter stands for one subject, lecture or committee; "48-50" are the cells 48, 49 and 50.
final class LedgerTests: XCTestCase {
    // MARK: The table

    static let table = #"""
    [
    {"name": "a session across midnight, on the day it began", "day": "2026-12-10",
     "sessions": [{"subject": "A", "from": "2026-12-10T22:55:00Z", "to": "2026-12-11T00:25:00Z", "active": 5400}],
     "studied": {"seconds": 3900, "cells": {"137": ["A", 300], "138-143": ["A", 600]}, "subjects": [["A", 3900]]}, "hours": [8, 24]},

    {"name": "and on the day it ended", "day": "2026-12-11",
     "sessions": [{"subject": "A", "from": "2026-12-10T22:55:00Z", "to": "2026-12-11T00:25:00Z", "active": 5400}],
     "studied": {"seconds": 1500, "cells": {"0-1": ["A", 600], "2": ["A", 300]}, "subjects": [["A", 1500]]}, "hours": [0, 22]},

    {"name": "a session with two stops: their cells stay empty", "day": "2026-12-10",
     "sessions": [{"subject": "A", "from": "2026-12-10T09:00:00Z", "to": "2026-12-10T10:30:00Z", "active": 3300, "stops": [["2026-12-10T09:20:00Z", 1500], ["2026-12-10T10:05:00Z", 600]]}],
     "studied": {"seconds": 3300, "cells": {"54-55": ["A", 600], "58": ["A", 300], "59": ["A", 600], "60": ["A", 300], "61": ["A", 300], "62": ["A", 600]}, "subjects": [["A", 3300]]}, "hours": [8, 22]},

    {"name": "a session that knows of no stops, but was on for longer than was studied", "day": "2026-12-10",
     "sessions": [{"subject": "A", "from": "2026-12-10T09:00:00Z", "to": "2026-12-10T10:00:00Z", "active": 1800}],
     "studied": {"seconds": 1800, "cells": {"54-59": ["A", 300]}, "subjects": [["A", 1800]]}, "hours": [8, 22]},

    {"name": "two subjects in one cell: the larger wins", "day": "2026-12-10",
     "sessions": [{"subject": "B", "from": "2026-12-10T09:06:00Z", "to": "2026-12-10T09:20:00Z", "active": 840}, {"subject": "A", "from": "2026-12-10T08:50:00Z", "to": "2026-12-10T09:06:00Z", "active": 960}],
     "studied": {"seconds": 1800, "cells": {"53": ["A", 600], "54": ["A", 600], "55": ["B", 600]}, "subjects": [["A", 960], ["B", 840]]}, "hours": [8, 22]},

    {"name": "two equal ones: always the same, whichever came first", "day": "2026-12-10",
     "sessions": [{"subject": "B", "from": "2026-12-10T09:00:00Z", "to": "2026-12-10T09:05:00Z", "active": 300}, {"subject": "A", "from": "2026-12-10T09:05:00Z", "to": "2026-12-10T09:10:00Z", "active": 300}],
     "studied": {"seconds": 600, "cells": {"54": ["A", 600]}, "subjects": [["A", 300], ["B", 300]]}, "hours": [8, 22]},

    {"name": "one subject before and after another: its two pieces count together", "day": "2026-12-10",
     "sessions": [{"subject": "A", "from": "2026-12-10T09:00:00Z", "to": "2026-12-10T09:02:00Z", "active": 120}, {"subject": "B", "from": "2026-12-10T09:02:00Z", "to": "2026-12-10T09:05:00Z", "active": 180}, {"subject": "A", "from": "2026-12-10T09:05:00Z", "to": "2026-12-10T09:07:00Z", "active": 120}],
     "studied": {"seconds": 420, "cells": {"54": ["A", 420]}, "subjects": [["A", 240], ["B", 180]]}, "hours": [8, 22]},

    {"name": "less than a minute is counted, but fills no cell", "day": "2026-12-10",
     "sessions": [{"subject": "A", "from": "2026-12-10T05:09:10Z", "to": "2026-12-10T05:10:59Z", "active": 109}],
     "studied": {"seconds": 109, "cells": {}, "subjects": [["A", 109]]}, "hours": [8, 22]},

    {"name": "a record without a length lies where it began", "day": "2026-12-10",
     "sessions": [{"subject": "A", "from": "2026-12-10T09:15:00Z", "to": "2026-12-10T09:15:00Z", "active": 600}],
     "studied": {"seconds": 600, "cells": {"55": ["A", 600]}, "subjects": [["A", 600]]}, "hours": [8, 22]},

    {"name": "the night in which an hour comes twice", "zone": "Europe/Berlin", "day": "2026-10-25",
     "sessions": [{"subject": "A", "from": "2026-10-24T23:50:00Z", "to": "2026-10-25T02:10:00Z", "active": 8400}],
     "studied": {"seconds": 8400, "cells": {"11": ["A", 600], "12-17": ["A", 1200], "18": ["A", 600]}, "subjects": [["A", 8400]]}, "hours": [1, 22]},

    {"name": "a day without a plan and without study", "day": "2026-12-10",
     "lessons": [{"id": "L", "subject": "A", "committee": "K", "day": "2026-12-11", "start": "09:00", "end": "09:50"}],
     "studied": {"seconds": 0, "cells": {}, "subjects": []}, "planned": {"from": null, "blocks": [], "seconds": 0, "cells": {}, "subjects": []}, "hours": [8, 22]},

    {"name": "what he took on, one after the other from the next quarter of an hour", "day": "2026-12-10",
     "challenge": {"day": "2026-12-10", "made": "2026-12-10T07:52:30Z", "hours": 4, "lessons": ["P", "L", "M", "N", "O"]}, "takes": {"L": 5400, "M": 3000, "N": 600, "O": 600, "P": 3600},
     "lessons": [{"id": "P", "subject": "A", "committee": "K", "name": "Pleura", "done": "2026-12-10T07:52:30Z"}, {"id": "L", "subject": "A", "committee": "K", "name": "Shock", "done": "2026-12-10T11:00:00Z"}, {"id": "M", "subject": "B", "committee": "K", "name": "Kinetics"}, {"id": "N", "subject": "A", "committee": "K", "name": "Edema"}, {"id": "O", "subject": "A", "committee": "K", "name": "Oxygen", "cancelled": true}],
     "sessions": [{"subject": "A", "committee": "K", "file": "shock", "from": "2026-12-09T09:00:00Z", "to": "2026-12-09T09:40:00Z", "active": 2400}, {"subject": "A", "file": "Shock", "from": "2026-12-10T09:00:00Z", "to": "2026-12-10T09:30:00Z", "active": 1800}],
     "planned": {"from": "day", "blocks": [["A", "L", "2026-12-10T08:00:00Z", "2026-12-10T09:00:00Z"], ["B", "M", "2026-12-10T09:10:00Z", "2026-12-10T10:10:00Z"], ["A", "N", "2026-12-10T10:20:00Z", "2026-12-10T10:35:00Z"]],
                 "seconds": 8100, "cells": {"48-53": ["A", 600], "55-60": ["B", 600], "62": ["A", 600], "63": ["A", 300]}, "subjects": [["A", 4500], ["B", 3600]]}, "hours": [8, 22]},

    {"name": "only hours were said: they belong to no subject, and the night cuts them", "day": "2026-12-10",
     "challenge": {"day": "2026-12-10", "made": "2026-12-10T22:30:00Z", "hours": 3, "lessons": []},
     "planned": {"from": "day", "blocks": [[null, null, "2026-12-10T22:30:00Z", "2026-12-11T01:30:00Z"]], "seconds": 5400, "cells": {"135-143": [null, 600]}, "subjects": [[null, 5400]]}, "hours": [8, 24]},

    {"name": "he took on nothing: the lectures stand where the timetable has them", "day": "2026-12-10",
     "challenge": {"day": "2026-12-09", "made": "2026-12-09T07:00:00Z", "hours": 4, "lessons": ["L"]},
     "lessons": [{"id": "M", "subject": "B", "committee": "K", "day": "2026-12-10", "start": "09:30", "end": "10:15"}, {"id": "L", "subject": "A", "committee": "K", "day": "2026-12-10", "start": "07:30"}, {"id": "N", "subject": "A", "committee": "K", "day": "2026-12-10", "start": "11:00", "end": "11:45", "cancelled": true}, {"id": "O", "subject": "A", "committee": "K", "day": "2026-12-10"}],
     "planned": {"from": "timetable", "blocks": [["A", "L", "2026-12-10T07:30:00Z", "2026-12-10T08:20:00Z"], ["B", "M", "2026-12-10T09:30:00Z", "2026-12-10T10:15:00Z"]],
                 "seconds": 5700, "cells": {"45-49": ["A", 600], "57-60": ["B", 600], "61": ["B", 300]}, "subjects": [["A", 3000], ["B", 2700]]}, "hours": [7, 22]},

    {"name": "an empty year", "now": "2027-02-01T10:00:00Z", "year": {"start": "2026-09-01", "days": 365, "today": 153, "lanes": 0, "bars": []},
     "coming": {"days": 28, "all": [0, []], "work": {}, "exams": {}, "heaviest": null, "waiting": [0, []]}},

    {"name": "a year with the 29th of February, seen on its last day", "now": "2028-08-31T23:00:00Z", "year": {"start": "2027-09-01", "days": 366, "today": 365, "lanes": 0, "bars": []}},

    {"name": "the first of September begins the next one; an exam before the first lecture is a single day", "now": "2026-09-01T00:00:00Z", "committees": [{"id": "K", "exam": "2026-09-03T06:00:00Z", "created": "2026-08-01T08:00:00Z"}],
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2026-09-21"}], "year": {"start": "2026-09-01", "days": 365, "today": 0, "lanes": 1, "bars": [["K", 2, 3, 2, 0, 1, 0]]}},

    {"name": "one committee after the other: the second begins after the exam of the first, the last has no date yet", "now": "2026-12-10T10:00:00Z", "current": "M",
     "committees": [{"id": "M", "created": "2026-11-20T08:00:00Z"}, {"id": "K", "exam": "2026-10-20T06:00:00Z", "created": "2026-09-14T08:00:00Z"}, {"id": "L", "exam": "2026-11-27T06:00:00Z", "created": "2026-10-10T08:00:00Z"}],
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2026-09-21", "done": "2026-09-22T08:00:00Z"}, {"id": "B", "subject": "A", "committee": "K", "day": "2026-09-28"}, {"id": "C", "subject": "A", "committee": "K", "cancelled": true, "day": "2026-09-01"}, {"id": "D", "subject": "A", "committee": "M", "day": "2026-12-03"}],
     "sessions": [{"subject": "A", "committee": "L", "from": "2026-10-15T09:00:00Z", "to": "2026-10-15T10:00:00Z", "active": 3600}, {"subject": "A", "committee": "M", "from": "2026-12-01T09:00:00Z", "to": "2026-12-01T10:00:00Z", "active": 3600}],
     "year": {"start": "2026-09-01", "days": 365, "today": 100, "lanes": 1, "bars": [["K", 20, 50, 49, 1, 2, 0], ["L", 50, 88, 87, 0, 0, 0], ["M", 93, 101, null, 0, 1, 0]]}},

    {"name": "a committee without a date that is long over ends with what is known of it; one with nothing at all is a single day", "now": "2027-03-01T10:00:00Z", "current": null,
     "committees": [{"id": "K", "created": "2026-09-14T08:00:00Z"}, {"id": "L", "created": "2026-12-01T08:00:00Z"}],
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2026-10-01"}, {"id": "B", "subject": "A", "committee": "K", "day": "2026-10-05"}],
     "sessions": [{"subject": "A", "committee": "K", "from": "2026-10-11T09:00:00Z", "to": "2026-10-11T10:00:00Z", "active": 3600}],
     "year": {"start": "2026-09-01", "days": 365, "today": 181, "lanes": 1, "bars": [["K", 30, 41, null, 0, 2, 0], ["L", 91, 92, null, 0, 0, 0]]}},

    {"name": "two at the same time stand one below the other, and the year cuts what reaches over it", "now": "2026-12-10T10:00:00Z", "current": "L",
     "committees": [{"id": "K", "exam": "2026-12-18T06:00:00Z", "created": "2026-08-20T08:00:00Z"}, {"id": "L", "exam": "2026-12-21T06:00:00Z", "created": "2026-09-01T08:00:00Z"}, {"id": "M", "exam": "2027-09-10T06:00:00Z", "created": "2027-08-01T08:00:00Z"}, {"id": "N", "exam": "2026-08-28T06:00:00Z", "created": "2026-06-01T08:00:00Z"}],
     "year": {"start": "2026-09-01", "days": 365, "today": 100, "lanes": 2, "bars": [["K", 0, 109, 108, 0, 0, 0], ["L", 0, 112, 111, 0, 0, 1], ["M", 334, 365, null, 0, 0, 0]]}},

    {"name": "of names that differ in a number the number is enough", "names": ["Committee 303", "Committee 304b", "Elective 1", "Heart and lungs", "Heart and blood", "Committee"], "brief": ["303", "304b", "Elective 1", "Heart and lungs", "Heart and blood", "Committee"]},
    {"name": "one name stays whole", "names": ["Committee 303"], "brief": ["Committee 303"]},

    {"name": "what is coming", "now": "2026-12-10T21:30:00Z", "takes": {"A": 3600, "B": 5400, "C": 1800, "D": 7200, "E": 900, "F": 600, "G": 9000, "H": 9000, "I": 40},
     "committees": [{"id": "K", "exam": "2027-01-15T06:00:00Z", "created": "2026-11-20T08:00:00Z"}, {"id": "L", "exam": "2026-12-09T06:00:00Z", "created": "2026-10-20T08:00:00Z"}],
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2026-12-11", "start": "10:30"}, {"id": "B", "subject": "B", "committee": "K", "day": "2026-12-11", "start": "08:30"}, {"id": "C", "subject": "A", "committee": "K", "day": "2026-12-14"}, {"id": "D", "subject": "A", "committee": "K", "day": "2026-12-10"},
                 {"id": "E", "subject": "A", "committee": "K", "day": "2026-12-01"}, {"id": "F", "subject": "A", "committee": "K"}, {"id": "G", "subject": "A", "committee": "K", "day": "2026-12-15", "done": "2026-12-10T08:00:00Z"}, {"id": "H", "subject": "A", "committee": "L", "day": "2026-12-01"}, {"id": "I", "subject": "A", "committee": "K", "day": "2026-12-16"}],
     "coming": {"days": 36, "all": [10840, ["B", "A", "C", "I"]], "work": {"1": [9000, ["B", "A"]], "4": [1800, ["C"]], "6": [40, ["I"]]}, "exams": {"36": ["K"]}, "heaviest": "2026-12-11", "waiting": [1500, ["E", "F"]]}},

    {"name": "no more than eight weeks, over the day in spring that has 23 hours", "zone": "Europe/Berlin", "now": "2027-03-10T10:00:00Z", "takes": {"A": 3600, "B": 3600},
     "committees": [{"id": "K", "exam": "2027-06-15T06:00:00Z", "created": "2026-11-20T08:00:00Z"}],
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2027-03-29"}, {"id": "B", "subject": "A", "committee": "K", "day": "2027-06-01"}],
     "coming": {"days": 56, "all": [3600, ["A"]], "work": {"19": [3600, ["A"]]}, "exams": {}, "heaviest": "2027-03-29", "waiting": [0, []]}}
    ]
    """#

    // MARK: What the letters stand for

    private typealias Entry = [String: Any]

    /// Always the same, and in the order of the letters.
    private func id(_ letter: Any?) -> UUID? {
        (letter as? String)?.unicodeScalars.first.map { UUID(uuidString: String(format: "%08X-0000-4000-8000-000000000000", $0.value))! }
    }
    private func letter(_ id: UUID?) -> Any {
        guard let id, let n = UInt32(id.uuidString.prefix(8), radix: 16), let c = Unicode.Scalar(n) else { return NSNull() }
        return String(Character(c))
    }
    private func orNull(_ x: Any?) -> Any { x ?? NSNull() }
    private let iso = ISO8601DateFormatter()
    private func date(_ s: Any?) -> Date? { (s as? String).flatMap { iso.date(from: $0) } }
    private func entries(_ x: Any?) -> [Entry] { x as? [Entry] ?? [] }

    private func session(_ e: Entry) throws -> StudySession {
        let from = try XCTUnwrap(date(e["from"])), to = try XCTUnwrap(date(e["to"]))
        var s = StudySession(subjectID: try XCTUnwrap(id(e["subject"])), subjectName: "", fileName: e["file"] as? String ?? "", startedAt: from, endedAt: to,
                             activeSeconds: try XCTUnwrap(e["active"] as? Double), laps: [], targetSeconds: 300, mode: .stopwatch)
        s.committeeID = id(e["committee"])
        s.pauses = (e["stops"] as? [[Any]])?.compactMap { p in date(p[0]).map { StudyPause(start: $0, seconds: p[1] as? Double ?? 0, after: 0) } }
        return s
    }
    private func lesson(_ e: Entry) throws -> PlannedLesson {
        var p = PlannedLesson(id: try XCTUnwrap(id(e["id"])), subjectID: try XCTUnwrap(id(e["subject"])), committeeID: try XCTUnwrap(id(e["committee"])),
                              name: e["name"] as? String ?? "", doneAt: date(e["done"]))
        p.day = e["day"] as? String
        p.start = e["start"] as? String
        p.end = e["end"] as? String
        p.cancelled = e["cancelled"] as? Bool ?? false
        p.scheduled = true
        return p
    }

    /// "48-50" are the cells 48, 49 and 50.
    private func wanted(_ e: Entry) throws -> Entry {
        var out = [Any](repeating: NSNull(), count: 144)
        for (k, v) in try XCTUnwrap(e["cells"] as? Entry) {
            let ends = k.split(separator: "-").compactMap { Int($0) }
            for i in ends[0]...ends[ends.count - 1] { out[i] = v }
        }
        return ["seconds": e["seconds"]!, "cells": out, "subjects": e["subjects"]!]
    }
    private func round(_ x: Double) -> Double { (x * 1000).rounded() / 1000 }
    private func told(_ s: Ledger.Side) -> Entry {
        ["seconds": round(s.seconds), "cells": s.cells.map { c in orNull(c.map { [letter($0.subject), round($0.seconds)] as [Any] }) },
         "subjects": s.subjects.map { [letter($0.subject), round($0.seconds)] as [Any] }]
    }
    private func same(_ a: Any, _ b: Any?, _ why: String, line: UInt = #line) { XCTAssertEqual(a as? NSObject, b as? NSObject, why, line: line) }

    // MARK: The tests

    func testEveryCaseOfTheTable() throws {
        let cases = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Self.table.utf8)) as? [Entry])
        XCTAssertGreaterThan(cases.count, 20)
        for c in cases {
            let why = try XCTUnwrap(c["name"] as? String)
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = try XCTUnwrap(TimeZone(identifier: c["zone"] as? String ?? "UTC"))
            cal.firstWeekday = 2
            func stamp(_ d: Date) -> String { let x = cal.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", x.year!, x.month!, x.day!) }
            let sessions = try entries(c["sessions"]).map(session), lessons = try entries(c["lessons"]).map(lesson), takes = c["takes"] as? [String: Double] ?? [:]
            func time(_ p: PlannedLesson) -> Double { takes[letter(p.id) as? String ?? ""] ?? 0 }
            let committees = try entries(c["committees"]).map { Committee(id: try XCTUnwrap(id($0["id"])), name: "", examDate: date($0["exam"]), createdAt: try XCTUnwrap(date($0["created"]))) }

            if let day = c["day"] as? String {
                let p = day.split(separator: "-").compactMap { Int($0) }, start = try XCTUnwrap(cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])))
                let had = Ledger.studied(on: start, sessions: sessions, calendar: cal)
                let taken = try (c["challenge"] as? Entry).map { x in
                    DailyChallenge(day: try XCTUnwrap(x["day"] as? String), lessonIDs: (x["lessons"] as? [Any] ?? []).compactMap { id($0) }, hours: try XCTUnwrap(x["hours"] as? Double), createdAt: try XCTUnwrap(date(x["made"])))
                }
                let plan = Ledger.planned(on: start, challenges: taken.map { [$0] } ?? [], lessons: lessons, sessions: sessions, calendar: cal, total: time)
                if let x = c["studied"] as? Entry { same(told(had), try wanted(x), why) }
                if let x = c["planned"] as? Entry {
                    same(orNull(plan.source?.rawValue), x["from"], why)
                    same(plan.blocks.map { [letter($0.subject), letter($0.lesson), iso.string(from: $0.start), iso.string(from: $0.end)] }, x["blocks"], why)
                    same(told(plan.side), try wanted(x), why)
                }
                let hours = Ledger.hours(plan.side, had)
                same([hours.lowerBound, hours.upperBound], c["hours"], why)
            }
            if let names = c["names"] as? [String] { same(Ledger.brief(names), c["brief"], why) }
            if let x = c["year"] {
                for list in [committees, committees.reversed()] {
                    let y = Ledger.yearLine(now: try XCTUnwrap(date(c["now"])), committees: list, lessons: lessons, sessions: sessions, current: id(c["current"]), calendar: cal)
                    same(["start": stamp(y.start), "days": y.days, "today": y.today, "lanes": y.lanes,
                          "bars": y.bars.map { [letter($0.id), $0.from, $0.to, orNull($0.exam), $0.done, $0.total, $0.lane] as [Any] }] as Entry, x, why)
                }
            }
            if let x = c["coming"] {
                let got = Ledger.ahead(now: try XCTUnwrap(date(c["now"])), lessons: lessons, committees: committees, calendar: cal, left: time)
                func told(_ w: Ledger.Work) -> [Any] { [round(w.seconds), w.lessons.map { letter($0.id) }] }
                var work: Entry = [:], exams: Entry = [:]
                for (i, d) in got.days.enumerated() {
                    if !d.work.lessons.isEmpty { work[String(i + 1)] = told(d.work) }
                    if !d.exams.isEmpty { exams[String(i + 1)] = d.exams.map { letter($0) } }
                }
                same(["days": got.days.count, "all": told(got.all), "work": work, "exams": exams, "heaviest": orNull(got.heaviest.map(stamp)), "waiting": told(got.waiting)] as Entry, x, why)
            }
        }
    }

    func testADayGetsDarkerUpToAFullOne() {
        XCTAssertEqual([0, 59, 1800, 3600, 9000].map { Ledger.shade($0, full: 3600) }, [0, 0, 0.5, 1, 1])
    }

    /// A term of made-up studying: the cells of a day come to the hours that the statistics show.
    @MainActor func testTheCellsComeToTheHoursOfTheStatistics() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ledger-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = Store(directory: dir, exportURL: nil)
        store.seedDemo()
        let days = store.daySeconds(), cal = AppCalendar.current, today = cal.startOfDay(for: Date())
        XCTAssertFalse(days.isEmpty)
        for i in 0..<60 {
            let day = cal.date(byAdding: .day, value: -i, to: today)!
            XCTAssertEqual(Ledger.studied(on: day, sessions: store.sessions).seconds, days[day] ?? 0, accuracy: 0.001)
        }
    }
}
