import Foundation

/// Finds dates and times written in English, Turkish or Arabic.
enum ScheduleDates {
    struct Found: Equatable { var day: Int; var month: Int; var year: Int?; var range: Range<Int> }

    /// Lower case, no accents, one kind of alef / ya / ta marbuta, western digits. Keeps the length readable for matching.
    static func fold(_ s: String) -> String {
        var out = ""
        out.reserveCapacity(s.count)
        for u in s.decomposedStringWithCanonicalMapping.unicodeScalars {
            switch u.value {
            case 0x0300...0x036F, 0x064B...0x065F, 0x0670, 0x0640, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: continue
            case 0x0660...0x0669: out.append(Character(UnicodeScalar(48 + u.value - 0x0660)!))
            case 0x06F0...0x06F9: out.append(Character(UnicodeScalar(48 + u.value - 0x06F0)!))
            case 0x0622, 0x0623, 0x0625, 0x0671: out.append("ا")
            case 0x0629: out.append("ه")
            case 0x0649, 0x06CC: out.append("ي")
            case 0x0624: out.append("و")
            case 0x0626: out.append("ي")
            case 0x0131, 0x0130: out.append("i")
            case 0x2013, 0x2014, 0x2212, 0x2010, 0x2011: out.append("-")
            case 0x00A0: out.append(" ")
            default: out.unicodeScalars.append(u)
            }
        }
        return out.lowercased()
    }

    static let months: [(String, Int)] = {
        let lists: [[String]] = [
            ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"],
            ["ocak", "subat", "mart", "nisan", "mayis", "haziran", "temmuz", "agustos", "eylul", "ekim", "kasim", "aralik"],
            ["يناير", "فبراير", "مارس", "ابريل", "مايو", "يونيو", "يوليو", "اغسطس", "سبتمبر", "اكتوبر", "نوفمبر", "ديسمبر"],
            ["كانون الثاني", "شباط", "اذار", "نيسان", "ايار", "حزيران", "تموز", "اب", "ايلول", "تشرين الاول", "تشرين الثاني", "كانون الاول"],
            ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"],
            ["جانفي", "فيفري", "مارس", "افريل", "ماي", "جوان", "جويليه", "اوت", "سبتمبر", "اكتوبر", "نوفمبر", "ديسمبر"],
        ]
        return lists.flatMap { l in l.enumerated().map { ($0.element, $0.offset + 1) } }.sorted { $0.0.count > $1.0.count }
    }()

    /// Weekday names, Sunday = 1.
    static let weekdays: [(String, Int)] = [
        ("sunday", 1), ("monday", 2), ("tuesday", 3), ("wednesday", 4), ("thursday", 5), ("friday", 6), ("saturday", 7),
        ("pazartesi", 2), ("sali", 3), ("carsamba", 4), ("persembe", 5), ("cuma", 6), ("cumartesi", 7), ("pazar", 1),
        ("الاحد", 1), ("الاثنين", 2), ("الاتنين", 2), ("الثلاثاء", 3), ("الثلاثا", 3), ("الاربعاء", 4), ("الاربعا", 4), ("الخميس", 5), ("الجمعه", 6), ("السبت", 7),
        ("mon", 2), ("tue", 3), ("tues", 3), ("wed", 4), ("thu", 5), ("thur", 5), ("thurs", 5), ("fri", 6), ("sat", 7), ("sun", 1),
    ].sorted { $0.0.count > $1.0.count }

    private static let monthPattern = months.map { NSRegularExpression.escapedPattern(for: $0.0) }.joined(separator: "|")
    private static let weekdayPattern = weekdays.map { NSRegularExpression.escapedPattern(for: $0.0) }.joined(separator: "|")
    private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p) }
    private static let L = "(?<![\\p{L}\\d])", R = "(?![\\p{L}\\d])"
    private static let iso = rx("(?<!\\d)(20\\d\\d)-(\\d{1,2})-(\\d{1,2})(?!\\d)")
    private static let dayMonth = rx("(?<![\\d.:])(\\d{1,2})(?:st|nd|rd|th)?\\s*(?:of\\s+)?[-./ ]?\\s*(" + monthPattern + ")" + R + "(?:\\s*[,.\\-/]?\\s*(20\\d\\d))?")
    private static let monthDay = rx(L + "(" + monthPattern + ")\\s+(\\d{1,2})(?:st|nd|rd|th)?(?![\\d:.]\\d)(?:\\s*,?\\s*(20\\d\\d))?")
    private static let numeric = rx("(?<![\\d.:/-])(\\d{1,2})\\s*([./])\\s*(\\d{1,2})\\s*\\2\\s*(20\\d\\d|\\d\\d)(?!\\d)")
    private static let short = rx("(?<![\\d.:/-])(\\d{1,2})\\s*/\\s*(\\d{1,2})(?![\\d/])")
    private static let weekdayRx = rx(L + "(?:و|ل|ب)?(" + weekdayPattern + ")" + R)
    private static let rangeTime = rx("(?<![\\d./])(\\d{1,2})\\s*[.:]\\s*(\\d{2})\\s*(?:-|to|الي|حتي)\\s*(\\d{1,2})\\s*[.:]\\s*(\\d{2})(?![\\d.])")
    private static let oneTime = rx("(?<![\\d./])(\\d{1,2})\\s*[.:]\\s*(\\d{2})(?![\\d/]|\\.\\d)\\s*(am|pm|a\\.m|p\\.m|ص|م(?!\\p{L})|صباحا|مساء|الصبح|العصر|الظهر)?")
    private static let clock = rx("(?:الساعه|ساعه|at|saat|@)\\s*(\\d{1,2})(?![\\d:./])\\s*(ونص|و نص|ونصف|وربع|و ربع)?\\s*(am|pm|ص|م(?!\\p{L})|صباحا|مساء|الصبح|العصر|الظهر)?")
    private static let ampm = rx("(?<![\\d.:/])(\\d{1,2})\\s*(am|pm)(?!\\p{L})")

    private static func matches(_ r: NSRegularExpression, _ s: String) -> [NSTextCheckingResult] { r.matches(in: s, range: NSRange(s.startIndex..., in: s)) }
    private static func group(_ m: NSTextCheckingResult, _ i: Int, _ s: String) -> String? {
        guard i < m.numberOfRanges, m.range(at: i).location != NSNotFound, let r = Range(m.range(at: i), in: s) else { return nil }
        return String(s[r])
    }

    /// Dates in folded text, in the order they are written.
    static func dates(in s: String) -> [Found] {
        var out: [Found] = []
        func add(_ d: Int?, _ m: Int?, _ y: Int?, _ r: NSRange) {
            guard let d, let m, (1...31).contains(d), (1...12).contains(m) else { return }
            let range = r.location..<(r.location + r.length)
            if out.contains(where: { $0.range.overlaps(range) }) { return }
            out.append(Found(day: d, month: m, year: y.map { $0 < 100 ? 2000 + $0 : $0 }, range: range))
        }
        func month(_ n: String?) -> Int? { n.flatMap { n in months.first { $0.0 == n }?.1 } }
        for m in matches(iso, s) { add(group(m, 3, s).flatMap { Int($0) }, group(m, 2, s).flatMap { Int($0) }, group(m, 1, s).flatMap { Int($0) }, m.range) }
        for m in matches(numeric, s) { add(group(m, 1, s).flatMap { Int($0) }, group(m, 3, s).flatMap { Int($0) }, group(m, 4, s).flatMap { Int($0) }, m.range) }
        for m in matches(dayMonth, s) { add(group(m, 1, s).flatMap { Int($0) }, month(group(m, 2, s)), group(m, 3, s).flatMap { Int($0) }, m.range) }
        for m in matches(monthDay, s) { add(group(m, 2, s).flatMap { Int($0) }, month(group(m, 1, s)), group(m, 3, s).flatMap { Int($0) }, m.range) }
        for m in matches(short, s) { add(group(m, 1, s).flatMap { Int($0) }, group(m, 2, s).flatMap { Int($0) }, nil, m.range) }
        return out.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    static func weekday(in s: String) -> [(Int, Range<Int>)] {
        matches(weekdayRx, s).compactMap { m in
            guard let n = group(m, 1, s), let d = weekdays.first(where: { $0.0 == n })?.1 else { return nil }
            return (d, m.range.location..<(m.range.location + m.range.length))
        }
    }

    struct Time: Equatable { var start: String; var end: String?; var range: Range<Int> }

    static func times(in s: String) -> [Time] {
        let taken = dates(in: s).map(\.range)
        var out: [Time] = []
        func hm(_ h: Int, _ m: Int) -> String { String(format: "%02d:%02d", h, m) }
        func free(_ r: NSRange) -> Range<Int>? {
            let x = r.location..<(r.location + r.length)
            return taken.contains { $0.overlaps(x) } || out.contains { $0.range.overlaps(x) } ? nil : x
        }
        func half(_ h: Int, _ mark: String?) -> Int {
            guard let mark else { return h }
            if ["pm", "p.m", "م", "مساء", "العصر"].contains(mark) || (mark == "الظهر" && h < 11) { return h < 12 ? h + 12 : h }
            return ["am", "a.m"].contains(mark) && h == 12 ? 0 : h
        }
        for m in matches(rangeTime, s) {
            guard let r = free(m.range), let a = group(m, 1, s).flatMap({ Int($0) }), let b = group(m, 2, s).flatMap({ Int($0) }),
                  let c = group(m, 3, s).flatMap({ Int($0) }), let d = group(m, 4, s).flatMap({ Int($0) }), a < 24, b < 60, c < 24, d < 60 else { continue }
            out.append(Time(start: hm(a, b), end: hm(c, d), range: r))
        }
        for m in matches(oneTime, s) {
            guard let r = free(m.range), let a = group(m, 1, s).flatMap({ Int($0) }), let b = group(m, 2, s).flatMap({ Int($0) }), a < 24, b < 60 else { continue }
            var h = half(a, group(m, 3, s))
            if group(m, 3, s) == nil && h >= 1 && h < 7 { h += 12 }      // no lectures at 2 in the night
            out.append(Time(start: hm(h, b), end: nil, range: r))
        }
        for m in matches(clock, s) {
            guard let r = free(m.range), let a = group(m, 1, s).flatMap({ Int($0) }), a < 24 else { continue }
            let extra = group(m, 2, s)
            var h = half(a, group(m, 3, s))
            if group(m, 3, s) == nil && h >= 1 && h < 7 { h += 12 }
            out.append(Time(start: hm(h, extra == nil ? 0 : extra!.contains("ربع") ? 15 : 30), end: nil, range: r))
        }
        for m in matches(ampm, s) {
            guard let r = free(m.range), let a = group(m, 1, s).flatMap({ Int($0) }), a < 13 else { continue }
            out.append(Time(start: hm(half(a, group(m, 2, s)), 0), end: nil, range: r))
        }
        return out.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    // MARK: Days as "yyyy-MM-dd" (no time zones involved)

    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    static func stamp(_ d: Date, utc: Bool = false) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = utc ? TimeZone(identifier: "UTC")! : .current
        let p = c.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }

    static func date(_ stamp: String) -> Date? {
        let p = stamp.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        var c = DateComponents(); c.year = p[0]; c.month = p[1]; c.day = p[2]; c.hour = 12
        return calendar.date(from: c)
    }

    static func add(_ n: Int, to stamp: String) -> String { date(stamp).map { self.stamp($0.addingTimeInterval(Double(n) * 86400), utc: true) } ?? stamp }
    static func weekday(of stamp: String) -> Int { date(stamp).map { calendar.component(.weekday, from: $0) } ?? 0 }
    static func days(from a: String, to b: String) -> Int { (date(a).flatMap { x in date(b).map { Int(($0.timeIntervalSince(x) / 86400).rounded()) } }) ?? 0 }

    /// Fills in the year: from the school year in the document ("2026-27"), or the one closest to today.
    static func resolve(_ f: Found, schoolYear: Int?, today: String) -> String? {
        func make(_ y: Int) -> String? {
            let s = String(format: "%04d-%02d-%02d", y, f.month, f.day)
            guard let d = date(s), calendar.component(.day, from: d) == f.day else { return nil }
            return s
        }
        if let y = f.year { return make(y) }
        if let sy = schoolYear { return make(f.month >= 8 ? sy : sy + 1) }
        let y = Int(today.prefix(4)) ?? 2026
        return [y - 1, y, y + 1].compactMap(make).min { abs(days(from: today, to: $0)) < abs(days(from: today, to: $1)) }
    }

    private static let yearsRx = rx("(?<!\\d)(20\\d\\d)\\s*[-/]\\s*(20)?(\\d\\d)(?!\\d)")
    static func schoolYear(in folded: String) -> Int? {
        for m in matches(yearsRx, folded) {
            if let a = group(m, 1, folded).flatMap({ Int($0) }), let b = group(m, 3, folded).flatMap({ Int($0) }), (a + 1) % 100 == b { return a }
        }
        return nil
    }

    static func minutes(_ hm: String) -> Int { let p = hm.split(separator: ":").compactMap { Int($0) }; return p.count == 2 ? p[0] * 60 + p[1] : 0 }
    static func clock(_ m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, m % 60) }
}
