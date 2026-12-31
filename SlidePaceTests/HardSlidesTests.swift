import XCTest
@testable import SlidePace

/// The hard slides and the thoughts. The laptop reads the very same table out of this file (windows/test/hard.mjs), so both devices must come to the same lists.
/// One letter stands for one lecture, committee, session or note. Every case is tried in the order in which it stands here, the other way round, and with everything said twice.
/// "list": committee, days to its exam, slides to see; its lectures with slides to see; their slides with the newest mark of each and whether it was seen again.
/// "do": what he does one after the other, and the event that comes of it, which is there for the next step and for the list.
final class HardSlidesTests: XCTestCase {
    // MARK: The table

    static let table = #"""
    [
    {"name": "nothing was said", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}], "events": [], "list": []},

    {"name": "one row a slide, in the order of the slides", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K", "exam": "2027-01-05T07:00:00Z"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 12, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 4, "at": "2026-12-28T10:05:00Z"}, {"k": "hard", "id": "h3", "lesson": "A", "slide": 110, "at": "2026-12-28T10:06:00Z"}],
     "list": [["K", 5, 3, [["A", 3, [[4, "h2", false], [12, "h1", false], [110, "h3", false]]]]]]},

    {"name": "marked on both devices, seen on one of them", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 4, "at": "2026-12-28T11:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:00:00Z"}],
     "list": [["K", null, 0, [["A", 0, [[4, "h2", true]]]]]]},

    {"name": "seen on both devices is seen, and not taken back", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:30:00Z"}],
     "list": [["K", null, 0, [["A", 0, [[4, "h1", true]]]]]]},

    {"name": "a second tap takes it back, a third one gives it again", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:00:00Z"}, {"k": "seen", "of": "h1", "on": false, "at": "2026-12-29T09:00:01Z"},
                {"k": "hard", "id": "h2", "lesson": "A", "slide": 5, "at": "2026-12-28T10:01:00Z"}, {"k": "seen", "of": "h2", "at": "2026-12-29T09:00:00Z"}, {"k": "seen", "of": "h2", "on": false, "at": "2026-12-29T09:00:01Z"}, {"k": "seen", "of": "h2", "on": true, "at": "2026-12-29T09:00:02Z"}],
     "list": [["K", null, 1, [["A", 1, [[4, "h1", false], [5, "h2", true]]]]]]},

    {"name": "taken back on the other mark of the same slide", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 4, "at": "2026-12-28T11:00:00Z"}, {"k": "seen", "of": "h2", "on": false, "at": "2026-12-29T10:00:00Z"}],
     "list": [["K", null, 1, [["A", 1, [[4, "h2", false]]]]]]},

    {"name": "marked again after it was seen: it is hard again", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 4, "at": "2026-12-30T10:00:00Z"}],
     "list": [["K", null, 1, [["A", 1, [[4, "h2", false]]]]]]},

    {"name": "a seen without its mark waits for it and is nothing alone", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "seen", "of": "h9", "at": "2026-12-29T09:00:00Z"}, {"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}],
     "list": [["K", null, 1, [["A", 1, [[4, "h1", false]]]]]]},

    {"name": "the clock of the other device was behind: it is seen all the same", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-28T09:58:00Z"},
                {"k": "hard", "id": "h2", "lesson": "A", "slide": 5, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h2", "at": "2026-12-28T09:57:00Z"}, {"k": "seen", "of": "h2", "on": false, "at": "2026-12-28T09:58:00Z"}],
     "list": [["K", null, 1, [["A", 1, [[4, "h1", true], [5, "h2", false]]]]]]},

    {"name": "yes and no in the same second: it is seen", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h1", "on": false, "at": "2026-12-29T09:00:00Z"}, {"k": "seen", "of": "h1", "at": "2026-12-29T09:00:00Z"},
                {"k": "hard", "id": "h2", "lesson": "A", "slide": 5, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h3", "lesson": "A", "slide": 5, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "of": "h2", "on": false, "at": "2026-12-29T09:00:00Z"}, {"k": "seen", "of": "h3", "at": "2026-12-29T09:00:00Z"}],
     "list": [["K", null, 0, [["A", 0, [[4, "h1", true], [5, "h3", true]]]]]]},

    {"name": "two marks with one id: the earlier one counts", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}, {"id": "B", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 9, "at": "2026-12-28T10:00:01Z"}, {"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "B", "slide": 2, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 6, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 5, "at": "2026-12-28T10:00:00Z"}],
     "list": [["K", null, 2, [["A", 2, [[4, "h1", false], [5, "h2", false]]]]]]},

    {"name": "what makes no sense is passed over", "now": "2026-12-31T08:00:00Z", "lessons": [{"id": "A", "committee": "K"}], "committees": [{"id": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00.250Z"}, {"k": "hard", "id": "h2", "lesson": "A", "slide": 0, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h3", "lesson": "A", "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h4", "lesson": "A", "slide": 10000, "at": "2026-12-28T10:00:00Z"},
                {"k": "hard", "id": "h5", "lesson": "A", "slide": 5, "at": "yesterday"}, {"k": "hard", "id": "", "lesson": "A", "slide": 6, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h7", "slide": 7, "at": "2026-12-28T10:00:00Z"}, {"k": "later", "id": "h8", "lesson": "A", "slide": 8, "at": "2026-12-28T10:00:00Z"}, {"k": "seen", "at": "2026-12-28T11:00:00Z"}, {"k": "seen", "of": "h1", "at": "soon"}, {"k": "jotdone", "of": "h1", "at": "2026-12-28T11:00:00Z"}],
     "list": [["K", null, 1, [["A", 1, [[4, "h1", false]]]]]]},

    {"name": "the nearest exam first, then no date, then what is over", "now": "2026-12-31T20:30:00Z",
     "committees": [{"id": "L", "exam": "2027-02-12T07:00:00Z", "made": "2026-12-21T07:00:00Z"}, {"id": "K", "exam": "2027-01-01T07:00:00Z", "made": "2026-11-01T07:00:00Z"}, {"id": "M", "made": "2026-10-02T07:00:00Z"}, {"id": "N", "made": "2026-10-01T07:00:00Z"}, {"id": "O", "exam": "2026-10-16T07:00:00Z", "made": "2026-09-07T07:00:00Z"}, {"id": "P", "exam": "2026-12-18T07:00:00Z", "made": "2026-11-20T07:00:00Z"}, {"id": "Q", "exam": "2026-12-31T07:00:00Z", "made": "2026-11-21T07:00:00Z"}],
     "lessons": [{"id": "A", "committee": "O"}, {"id": "B", "committee": "P"}, {"id": "C", "committee": "M"}, {"id": "D", "committee": "N"}, {"id": "E", "committee": "L"}, {"id": "F", "committee": "K"}, {"id": "G", "committee": "Q"}, {"id": "H", "committee": "Z"}],
     "events": [{"k": "hard", "id": "a", "lesson": "A", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "b", "lesson": "B", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "c", "lesson": "C", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "d", "lesson": "D", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "e", "lesson": "E", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "f", "lesson": "F", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "g", "lesson": "G", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h", "lesson": "H", "slide": 1, "at": "2026-12-28T10:00:00Z"}],
     "list": [["Q", 0, 1, [["G", 1, [[1, "g", false]]]]], ["K", 1, 1, [["F", 1, [[1, "f", false]]]]], ["L", 43, 1, [["E", 1, [[1, "e", false]]]]], ["N", null, 1, [["D", 1, [[1, "d", false]]]]], ["M", null, 1, [["C", 1, [[1, "c", false]]]]], [null, null, 1, [["H", 1, [[1, "h", false]]]]], ["P", -13, 1, [["B", 1, [[1, "b", false]]]]], ["O", -76, 1, [["A", 1, [[1, "a", false]]]]]]},

    {"name": "the days to the exam are those of his own time zone", "zone": "Asia/Famagusta", "now": "2026-12-31T22:30:00Z", "committees": [{"id": "K", "exam": "2027-01-02T07:00:00Z"}], "lessons": [{"id": "A", "committee": "K"}],
     "events": [{"k": "hard", "id": "a", "lesson": "A", "slide": 1, "at": "2026-12-28T10:00:00Z"}], "list": [["K", 1, 1, [["A", 1, [[1, "a", false]]]]]]},

    {"name": "the lectures as in the timetable, then as they were added", "now": "2026-12-31T08:00:00Z", "committees": [{"id": "K"}],
     "lessons": [{"id": "A", "committee": "K", "day": "2026-12-11", "start": "09:00"}, {"id": "B", "committee": "K", "day": "2026-12-10", "start": "11:00"}, {"id": "C", "committee": "K", "day": "2026-12-10", "start": "09:00"}, {"id": "D", "committee": "K", "made": "2026-12-02T08:00:00Z"}, {"id": "E", "committee": "K", "made": "2026-12-01T08:00:00Z"}, {"id": "F", "committee": "K", "made": "2026-12-01T08:00:00Z"}],
     "events": [{"k": "hard", "id": "a", "lesson": "A", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "b", "lesson": "B", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "c", "lesson": "C", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "d", "lesson": "D", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "e", "lesson": "E", "slide": 1, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "f", "lesson": "F", "slide": 1, "at": "2026-12-28T10:00:00Z"}],
     "list": [["K", null, 6, [["E", 1, [[1, "e", false]]], ["F", 1, [[1, "f", false]]], ["D", 1, [[1, "d", false]]], ["C", 1, [[1, "c", false]]], ["B", 1, [[1, "b", false]]], ["A", 1, [[1, "a", false]]]]]]},

    {"name": "a lecture with a new name, and one that went over to another committee", "now": "2026-12-31T08:00:00Z", "committees": [{"id": "K"}, {"id": "J"}, {"id": "L", "exam": "2027-01-10T07:00:00Z"}], "lessons": [{"id": "A", "committee": "K", "name": "Pneumonia, part 2"}, {"id": "B", "committee": "L"}, {"id": "C", "committee": "J"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "B", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h3", "lesson": "C", "slide": 4, "at": "2026-12-28T10:00:00Z"}],
     "list": [["L", 10, 1, [["B", 1, [[4, "h2", false]]]]], ["J", null, 1, [["C", 1, [[4, "h3", false]]]]], ["K", null, 1, [["A", 1, [[4, "h1", false]]]]]]},

    {"name": "taken off the plan, cancelled, or not here yet: not in the list", "now": "2026-12-31T08:00:00Z", "committees": [{"id": "K"}], "lessons": [{"id": "A", "committee": "K", "dropped": true}, {"id": "B", "committee": "K", "cancelled": true}, {"id": "C", "committee": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h2", "lesson": "B", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h3", "lesson": "D", "slide": 4, "at": "2026-12-28T10:00:00Z"}, {"k": "hard", "id": "h4", "lesson": "C", "slide": 4, "at": "2026-12-28T10:00:00Z"}],
     "list": [["K", null, 1, [["C", 1, [[4, "h4", false]]]]]]},

    {"name": "one key: marked, taken back in the same second, marked again; and a tick in the list", "now": "2026-12-31T08:00:00Z", "committees": [{"id": "K"}], "lessons": [{"id": "A", "committee": "K"}], "events": [],
     "do": [{"press": ["A", 4], "now": "2026-12-28T10:00:00.700Z", "gives": {"k": "hard", "id": "n1", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:00Z"}},
            {"press": ["A", 4], "now": "2026-12-28T10:00:00.900Z", "gives": {"k": "seen", "id": "n2", "of": "n1", "at": "2026-12-28T10:00:01Z"}},
            {"press": ["A", 4], "now": "2026-12-28T10:00:01.100Z", "gives": {"k": "hard", "id": "n3", "lesson": "A", "slide": 4, "at": "2026-12-28T10:00:02Z"}},
            {"press": ["A", 5], "now": "2026-12-28T10:01:00Z", "gives": {"k": "hard", "id": "n4", "lesson": "A", "slide": 5, "at": "2026-12-28T10:01:00Z"}},
            {"tick": ["A", 4], "now": "2026-12-30T10:00:00Z", "gives": {"k": "seen", "id": "n5", "of": "n3", "at": "2026-12-30T10:00:00Z"}},
            {"tick": ["A", 5], "now": "2026-12-30T10:00:01Z", "gives": {"k": "seen", "id": "n6", "of": "n4", "at": "2026-12-30T10:00:01Z"}},
            {"tick": ["A", 5], "now": "2026-12-30T10:00:01Z", "gives": {"k": "seen", "id": "n7", "of": "n4", "on": false, "at": "2026-12-30T10:00:02Z"}}],
     "list": [["K", null, 1, [["A", 1, [[4, "n3", true], [5, "n4", false]]]]]]},

    {"name": "a tick holds although the mark comes from a clock that is ahead", "now": "2026-12-31T08:00:00Z", "committees": [{"id": "K"}], "lessons": [{"id": "A", "committee": "K"}],
     "events": [{"k": "hard", "id": "h1", "lesson": "A", "slide": 4, "at": "2027-01-05T10:00:00.500Z"}],
     "do": [{"tick": ["A", 4], "now": "2026-12-31T08:00:00Z", "gives": {"k": "seen", "id": "n1", "of": "h1", "at": "2027-01-05T10:00:01Z"}}, {"tick": ["A", 4], "now": "2026-12-31T08:00:01Z", "gives": {"k": "seen", "id": "n2", "of": "h1", "on": false, "at": "2027-01-05T10:00:02Z"}}, {"tick": ["A", 4], "now": "2026-12-31T08:00:02Z", "gives": {"k": "seen", "id": "n3", "of": "h1", "at": "2027-01-05T10:00:03Z"}}],
     "list": [["K", null, 0, [["A", 0, [[4, "h1", true]]]]]]},

    {"name": "the thoughts of two sittings and of a note after the bell",
     "sessions": [{"id": "S", "subject": "B", "from": "2026-12-28T10:00:00Z", "note": "went well\n10:05 call the bank\n10:40 dose of  adrenaline? \n10:41 9:30 is too early"}, {"id": "T", "subject": "C", "from": "2026-12-29T10:00:00Z", "note": "10:15 what is S3"}, {"id": "U", "subject": "C", "from": "2026-12-30T10:00:00Z", "note": "25:00 no hour\n10:5 no hour\n10:50\n10:51 \n 10:52 no hour"}],
     "notes": [{"id": "Q", "session": "S", "text": "11:30 ask her again", "made": "2026-12-28T11:30:00Z"}, {"id": "V", "session": "S", "text": "11:20 ask about the lab", "made": "2026-12-28T11:20:00Z"}, {"id": "W", "session": "S", "text": "a word without an hour", "made": "2026-12-28T11:21:00Z"}, {"id": "X", "session": "Y", "text": "08:00 its session is not here yet", "made": "2026-12-27T08:00:00Z"}],
     "events": [{"k": "jotdone", "of": "S:2", "at": "2026-12-29T10:00:00Z"}, {"k": "jotdone", "of": "T:0", "at": "2026-12-29T11:00:00Z"}, {"k": "jotdone", "of": "T:0", "on": false, "at": "2026-12-29T11:00:05Z"}, {"k": "jotdone", "of": "T:7", "at": "2026-12-29T11:00:00Z"}, {"k": "seen", "of": "S:1", "at": "2026-12-29T11:00:00Z"}],
     "jots": [["T:0", "10:15", "what is S3", "C", false], ["S:1", "10:05", "call the bank", "B", false], ["S:2", "10:40", "dose of  adrenaline?", "B", true], ["S:3", "10:41", "9:30 is too early", "B", false], ["V:0", "11:20", "ask about the lab", "B", false], ["Q:0", "11:30", "ask her again", "B", false], ["X:0", "08:00", "its session is not here yet", null, false]]},

    {"name": "a thought of several lines is one, and a second tap takes the tick back",
     "sessions": [{"id": "S", "subject": "B", "from": "2026-12-28T10:00:00Z", "note": "10:05 buy\nmilk\n\n  bread\n10:06 sleep"}], "notes": [], "events": [],
     "do": [{"jot": "S:0", "now": "2026-12-28T12:00:00Z", "gives": {"k": "jotdone", "id": "n1", "of": "S:0", "at": "2026-12-28T12:00:00Z"}}, {"jot": "S:0", "now": "2026-12-28T12:00:00Z", "gives": {"k": "jotdone", "id": "n2", "of": "S:0", "on": false, "at": "2026-12-28T12:00:01Z"}}, {"jot": "S:4", "now": "2026-12-28T12:00:09Z", "gives": {"k": "jotdone", "id": "n3", "of": "S:4", "at": "2026-12-28T12:00:09Z"}}],
     "jots": [["S:0", "10:05", "buy\nmilk\nbread", "B", false], ["S:4", "10:06", "sleep", "B", true]]}
    ]
    """#

    // MARK: What the letters stand for

    private typealias Entry = [String: Any]

    /// Always the same, and in the order of the letters.
    private func id(_ letter: Any?) -> UUID? {
        (letter as? String)?.unicodeScalars.first.map { UUID(uuidString: String(format: "%08X-0000-4000-8000-000000000000", $0.value))! }
    }
    private func letter(_ id: UUID?) -> Any { orNull(id.map { short($0.uuidString) }) }
    /// "00000053-0000-4000-8000-000000000000:2" is "S:2". Anything else stays as it is.
    private func short(_ s: String) -> String {
        guard s.count >= 36, UUID(uuidString: String(s.prefix(36))) != nil, let n = UInt32(s.prefix(8), radix: 16), let c = Unicode.Scalar(n) else { return s }
        return String(Character(c)) + s.dropFirst(36)
    }
    private func long(_ s: String) -> String { s.contains(":") ? id(s)!.uuidString + s.dropFirst(1) : s }
    private func orNull(_ x: Any?) -> Any { x ?? NSNull() }
    private func entries(_ x: Any?) -> [Entry] { x as? [Entry] ?? [] }
    private let whole = ISO8601DateFormatter()
    private let fine: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
    private func date(_ s: Any?) -> Date? { (s as? String).flatMap { whole.date(from: $0) ?? fine.date(from: $0) } }

    private func event(_ e: Entry) -> HardEvent {
        HardEvent(k: e["k"] as? String ?? "", id: e["id"] as? String ?? "", lesson: id(e["lesson"])?.uuidString, slide: e["slide"] as? Int, of: (e["of"] as? String).map(long), on: e["on"] as? Bool, at: e["at"] as? String ?? "")
    }
    private func told(_ e: HardEvent) -> Entry {
        var out: Entry = ["k": e.k, "id": e.id, "at": e.at]
        if let x = e.lesson { out["lesson"] = short(x) }
        if let x = e.slide { out["slide"] = x }
        if let x = e.of { out["of"] = short(x) }
        if let x = e.on { out["on"] = x }
        return out
    }
    private func lesson(_ e: Entry) throws -> PlannedLesson {
        var p = PlannedLesson(id: try XCTUnwrap(id(e["id"])), subjectID: UUID(), committeeID: try XCTUnwrap(id(e["committee"])), name: e["name"] as? String ?? "", createdAt: try XCTUnwrap(date(e["made"] ?? "2026-12-01T00:00:00Z")))
        p.day = e["day"] as? String
        p.start = e["start"] as? String
        p.dropped = e["dropped"] as? Bool ?? false
        p.cancelled = e["cancelled"] as? Bool ?? false
        return p
    }
    private func committee(_ e: Entry) throws -> Committee {
        Committee(id: try XCTUnwrap(id(e["id"])), name: "", examDate: date(e["exam"]), createdAt: try XCTUnwrap(date(e["made"] ?? "2026-11-01T00:00:00Z")))
    }
    private func session(_ e: Entry) throws -> StudySession {
        let from = try XCTUnwrap(date(e["from"]))
        return StudySession(id: try XCTUnwrap(id(e["id"])), subjectID: try XCTUnwrap(id(e["subject"])), subjectName: "", fileName: "", startedAt: from, endedAt: from.addingTimeInterval(3600), activeSeconds: 3600, laps: [], targetSeconds: 300, mode: .stopwatch, note: e["note"] as? String ?? "")
    }
    private func note(_ e: Entry) throws -> SessionNote {
        SessionNote(id: try XCTUnwrap(id(e["id"])), sessionID: try XCTUnwrap(id(e["session"])), text: e["text"] as? String ?? "", createdAt: try XCTUnwrap(date(e["made"])))
    }
    private func told(_ l: [HardSlides.Block]) -> [Any] {
        l.map { b in
            let lectures = b.lectures.map { x in [letter(x.lesson.id), x.open, x.slides.map { [$0.slide, $0.id, $0.seen] as [Any] }] as [Any] }
            return [letter(b.committee?.id), orNull(b.days), b.open, lectures] as [Any]
        }
    }
    private func told(_ l: [HardSlides.Thought]) -> [Any] { l.map { [short($0.id), $0.clock, $0.text, letter($0.subject), $0.done] as [Any] } }
    private func same(_ a: Any, _ b: Any?, _ why: String, line: UInt = #line) { XCTAssertEqual(a as? NSObject, b as? NSObject, why, line: line) }

    // MARK: The tests

    func testEveryCaseOfTheTable() throws {
        let cases = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Self.table.utf8)) as? [Entry])
        XCTAssertGreaterThan(cases.count, 20)
        for c in cases {
            let why = try XCTUnwrap(c["name"] as? String)
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = try XCTUnwrap(TimeZone(identifier: c["zone"] as? String ?? "UTC"))
            let lessons = try entries(c["lessons"]).map(lesson), committees = try entries(c["committees"]).map(committee)
            let sessions = try entries(c["sessions"]).map(session), notes = try entries(c["notes"]).map(note)
            var events = entries(c["events"]).map(event)

            for (i, step) in entries(c["do"]).enumerated() {
                let now = try XCTUnwrap(date(step["now"])), name = "n\(i + 1)", slides = HardSlides.slides(events)
                let got: HardEvent
                if let x = step["press"] as? [Any] {
                    got = HardSlides.press(slides, lesson: try XCTUnwrap(id(x[0])), slide: try XCTUnwrap(x[1] as? Int), now: now, id: name)
                } else if let x = step["tick"] as? [Any] {
                    got = HardSlides.tick(try XCTUnwrap(slides.first { $0.lesson == id(x[0])?.uuidString && $0.slide == x[1] as? Int }), now: now, id: name)
                } else {
                    got = HardSlides.tick(try XCTUnwrap(HardSlides.thoughts(events, sessions: sessions, notes: notes).first { short($0.id) == step["jot"] as? String }), now: now, id: name)
                }
                same(told(got), step["gives"], "\(why), step \(i + 1)")
                events.append(got)
            }
            for l in [events, events.reversed(), events + events, events + events.reversed()] {
                if let x = c["list"] {
                    let now = try XCTUnwrap(date(c["now"]))
                    same(told(HardSlides.list(l, lessons: lessons, committees: committees, now: now, calendar: cal)), x, why)
                    same(told(HardSlides.list(l, lessons: lessons.reversed(), committees: committees.reversed(), now: now, calendar: cal)), x, why + ", the plan the other way round")
                }
                if let x = c["jots"] {
                    same(told(HardSlides.thoughts(l, sessions: sessions, notes: notes)), x, why)
                    same(told(HardSlides.thoughts(l, sessions: sessions.reversed(), notes: notes.reversed())), x, why + ", the records the other way round")
                }
            }
        }
    }

    func testWhereYouAreInALecture() {
        XCTAssertEqual(HardSlides.slideNow(), 1)
        XCTAssertEqual(HardSlides.slideNow(done: 3), 4)
        XCTAssertEqual(HardSlides.slideNow(before: 10, done: 3, pages: 40), 14)
        XCTAssertEqual(HardSlides.slideNow(before: 39, done: 1, pages: 40), 40)
        XCTAssertEqual(HardSlides.slideNow(before: 40, pages: 40), 1)
        XCTAssertEqual(HardSlides.slideNow(before: 45, done: 2, pages: 40), 8)
        XCTAssertEqual(HardSlides.slideNow(done: 20_000), 9999)
    }

    func testTheSlidesOfTheFileThatIsOn() {
        let a = UUID(), b = UUID(), now = Date()
        func leg(_ s: UUID, _ file: String, _ from: Double) -> StudyLeg { StudyLeg(subject: s, subjectName: "", file: file, from: from, startedAt: now) }
        let legs = [leg(a, "One", 0), leg(a, "Two", 100), leg(a, "one", 200)]
        XCTAssertEqual(HardSlides.flipped([], legs: Array(legs.prefix(1))), 0)
        XCTAssertEqual(HardSlides.flipped([10], legs: []), 0)
        XCTAssertEqual(HardSlides.flipped([10, 20, 100], legs: Array(legs.prefix(1))), 3)
        XCTAssertEqual(HardSlides.flipped([10, 20, 100, 150], legs: Array(legs.prefix(2))), 1)
        XCTAssertEqual(HardSlides.flipped([10, 20, 100, 150, 210], legs: legs), 4)
        XCTAssertEqual(HardSlides.flipped([10, 110], legs: [legs[0], leg(b, "One", 100)]), 1)
    }

    /// What is written down reads as the same thing again, and a line from a later version never costs the others.
    func testAnEventOnDisk() throws {
        let e = HardSlides.press([], lesson: UUID(), slide: 12), line = try Store.makeEncoder().encode(e)
        XCTAssertEqual(try Store.makeDecoder().decode(HardEvent.self, from: line), e)
        XCTAssertFalse(String(decoding: line, as: UTF8.self).contains("null"))
        let odd = #"[{"k":"hard","id":"x","lesson":"A","slide":"four","at":5},{"k":"new","more":[1]},{"k":"seen","id":"y","of":"x","at":"2026-12-29T09:00:00Z"}]"#
        let l = try Store.makeDecoder().decode([HardEvent].self, from: Data(odd.utf8))
        XCTAssertEqual(l.map(\.k), ["hard", "new", "seen"])
        XCTAssertTrue(HardSlides.slides(l).isEmpty)
    }
}
