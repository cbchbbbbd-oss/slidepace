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
     "challenge": {"day": "2026-12-10", "made": "2026-12-10T07:52:30Z", "hours": 4, "lessons": ["L", "M", "N", "O"]}, "takes": {"L": 5400, "M": 3000, "N": 600, "O": 600},
     "lessons": [{"id": "L", "subject": "A", "committee": "K", "name": "Shock", "done": "2026-12-10T11:00:00Z"}, {"id": "M", "subject": "B", "committee": "K", "name": "Kinetics"}, {"id": "N", "subject": "A", "committee": "K", "name": "Edema"}, {"id": "O", "subject": "A", "committee": "K", "name": "Oxygen", "cancelled": true}],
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
     "coming": {"days": 28, "all": [0, 0], "work": {}, "exams": {}, "heaviest": null, "waiting": [0, 0]}},

    {"name": "a year with the 29th of February, seen on its last day", "now": "2028-08-31T23:00:00Z", "year": {"start": "2027-09-01", "days": 366, "today": 365, "lanes": 0, "bars": []}},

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
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2026-12-11"}, {"id": "B", "subject": "B", "committee": "K", "day": "2026-12-11"}, {"id": "C", "subject": "A", "committee": "K", "day": "2026-12-14"}, {"id": "D", "subject": "A", "committee": "K", "day": "2026-12-10"},
                 {"id": "E", "subject": "A", "committee": "K", "day": "2026-12-01"}, {"id": "F", "subject": "A", "committee": "K"}, {"id": "G", "subject": "A", "committee": "K", "day": "2026-12-15", "done": "2026-12-10T08:00:00Z"}, {"id": "H", "subject": "A", "committee": "L", "day": "2026-12-01"}, {"id": "I", "subject": "A", "committee": "K", "day": "2026-12-16"}],
     "coming": {"days": 36, "all": [10840, 4], "work": {"1": [9000, 2], "4": [1800, 1], "6": [40, 1]}, "exams": {"36": ["K"]}, "heaviest": "2026-12-11", "waiting": [1500, 2]}},

    {"name": "no more than eight weeks, over the day in spring that has 23 hours", "zone": "Europe/Berlin", "now": "2027-03-10T10:00:00Z", "takes": {"A": 3600, "B": 3600},
     "committees": [{"id": "K", "exam": "2027-06-15T06:00:00Z", "created": "2026-11-20T08:00:00Z"}],
     "lessons": [{"id": "A", "subject": "A", "committee": "K", "day": "2027-03-29"}, {"id": "B", "subject": "A", "committee": "K", "day": "2027-06-01"}],
     "coming": {"days": 56, "all": [3600, 1], "work": {"19": [3600, 1]}, "exams": {}, "heaviest": "2027-03-29", "waiting": [0, 0]}}
    ]
    """#
}
