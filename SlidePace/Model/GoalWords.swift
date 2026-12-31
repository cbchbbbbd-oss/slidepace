import Foundation

/// The ranges in the timetable reader are UTF-16 offsets in the folded text.
/// Keep a way back to the original letters so a name keeps its spelling and accents.
enum GoalWords {
    private static let start = #"(?<![\p{L}\d])"#
    private static let end = #"(?![\p{L}\d])"#
    private static let by = #"(?:(?:by|before|until|till|due|on|for|قبل|لين|الي|حتي|بحلول|يوم)\s+(?:يوم\s+)?)"#
    private static let number = #"(\d{1,3}(?:,\d{3})+|\d+(?:\.\d+)?)"#
    private static let hints = [
        ("faith", "quran prayer pray azkar fasting قران صلاه صلاتي اذكار ورد ختمه صيام حفظ سوره"),
        ("body", "gym run running walk sleep weight sport swim water جيم نادي رياضه مشي جري نوم وزن سباحه تمرين"),
        ("people", "family mother father mom dad friends call visit اهل اهلي امي ابوي اخوي اختي صله زياره"),
        ("money", "save saving pay debt وفر توفير ادخر ادخار جمع"),
        ("study", "study exam lecture lectures chapter anki questions robbins ذاكر مذاكره محاضرات اختبار شابتر اسئله انكي راجع"),
        ("self", "read book books learn language course project اقرا قراءه كتاب كتب اتعلم تعلم لغه دوره مشروع")
    ]

    private static func match(_ pattern: String, _ s: String) -> NSTextCheckingResult? {
        let r = try? NSRegularExpression(pattern: pattern)
        return r?.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count))
    }

    private static func due(_ s: String, _ today: Int, _ facts: GoalFacts) -> (Int, NSRange)? {
        let year = Int(GoalDay.stamp(today).prefix(4))!
        func date(_ y: Int, _ m: Int, _ d: Int) -> Int? { GoalDay.number(String(format: "%04d-%02d-%02d", y, m, d)) }
        func ahead(_ d: Int, _ m: Int, _ y: Int? = nil) -> Int? {
            guard let n = date(y ?? year, m, d) else { return nil }
            return y == nil && n < today ? date(year + 1, m, d) : n
        }
        func lastDay(_ n: Int) -> Int {
            let first = String(GoalDay.stamp(n).prefix(7)) + "-01"
            let next = GoalDay.stamp(GoalDay.number(first)! + 32)
            return GoalDay.number(String(next.prefix(7)) + "-01")! - 1
        }
        func includingBy(_ range: Range<Int>) -> NSRange {
            let prefix = (s as NSString).substring(to: range.lowerBound)
            let i = match(start + by + "$", prefix)?.range.location ?? range.lowerBound
            return NSRange(location: i, length: range.upperBound - i)
        }
        for d in ScheduleDates.dates(in: s) {
            if let n = ahead(d.day, d.month, d.year) { return (n, includingBy(d.range)) }
        }
        let exam = #"(?:before|by|until|قبل|لين)\s+(?:the\s+|my\s+)?(?:next\s+)?(?:exam|committee|الاختبار|الامتحان|اختباري|الكوميتي)"#
        if let m = match(start + exam + end, s), let d = facts.exams.map(\.day).filter({ $0 >= today }).min() {
            return (max(today, d - 1), m.range)
        }
        let soon = #"(?:in|within|خلال|بعد)\s+(\d+|a|an|one)?\s*(days?|weeks?|months?|يوم|ايام|يومين|اسبوع|اسابيع|اسبوعين|شهر|اشهر|شهور|شهرين)"#
        if let m = match(start + soon + end, s) {
            let word = (s as NSString).substring(with: m.range(at: 2))
            let n = m.range(at: 1).location == NSNotFound ? 1 : Int((s as NSString).substring(with: m.range(at: 1))) ?? 1
            let days = match("^(day|يوم|ايام)", word) != nil ? 1 : match("^(week|اسبوع|اسابيع)", word) != nil ? 7 : 30
            let count = word.hasSuffix("ين") ? 2 : max(1, n)
            if count <= (date(9999, 12, 31)! - today) / days { return (today + count * days, m.range) }
        }
        let ends = #"(?:(?:by |before |until )?(?:the )?end of (?:the |this )?|this |(?:قبل |لين )?(?:نهايه |اخر )(?:هذا |هذي |هذه )?|(?:هذا |هذي |هذه )|(?=هال))(?:هال|ال)?(week|month|year|اسبوع|شهر|سنه|عام)"#
        if let m = match(start + ends + end, s) {
            let word = (s as NSString).substring(with: m.range(at: 1))
            if ["week", "اسبوع"].contains(word) { return (GoalDay.week(today, facts.weekStart) + 6, m.range) }
            if ["month", "شهر"].contains(word) { return (lastDay(today), m.range) }
            if let d = GoalDay.number(String(GoalDay.stamp(today + 15).prefix(4)) + "-12-31") { return (d, m.range) }
        }
        if let m = match(start + by + "?(tomorrow|today|بكره|باكر|اليوم)" + end, s) {
            let word = (s as NSString).substring(with: m.range(at: 1))
            return (today + (["today", "اليوم"].contains(word) ? 0 : 1), m.range)
        }
        for (w, r) in ScheduleDates.weekday(in: s) {
            let range = includingBy(r)
            if range.location < r.lowerBound { return (today + (w - GoalDay.weekday(today) + 7) % 7, range) }
        }
        let month = #"((?:(?:by|before|until|قبل|لين|في)\s+)?(?:the\s+)?(?:end of|نهايه|اخر)|by|before|until|in|قبل|لين|في)\s+(\p{L}+(?: \p{L}+)?)"#
        if let m = match(start + month, s) {
            let words = (s as NSString).substring(with: m.range(at: 2))
            for w in [words, String(words.prefix { $0 != " " })] {
                guard let mo = ScheduleDates.months.first(where: { $0.0 == w })?.1, let first = ahead(1, mo) else { continue }
                let last = match("end of$|^in$|^في$|نهايه$|اخر$", (s as NSString).substring(with: m.range(at: 1))) != nil
                let current = date(year, mo, 1).map { lastDay($0) == lastDay(today) } ?? false
                let range = NSRange(location: m.range.location, length: m.range.length - words.utf16.count + w.utf16.count)
                return (last ? lastDay(current ? today : first) : first - 1, range)
            }
        }
        return nil
    }

    static func readLine(_ line: String, today: Int, facts: GoalFacts) -> GoalFields {
        var map: [Int] = [], s = "", index = 0
        for c in line.unicodeScalars {
            let x = ScheduleDates.fold(String(c))
            map.append(contentsOf: repeatElement(index, count: x.utf16.count))
            s += x
            index += String(c).utf16.count
        }
        map.append(index)
        var left = s, cuts: [NSRange] = [], out: GoalFields = [:]
        func hide(_ r: NSRange) {
            cuts.append(r)
            left = (left as NSString).replacingCharacters(in: r, with: String(repeating: " ", count: r.length))
        }
        let times = [
            (#"(\d{1,2})\s*(?:x|times|days|مرات|مره|ايام|يوم)\s*(?:a|per|each|every|/|في|كل)?\s*(?:ب|ال|بال)?(?:week|اسبوع)"#, 0),
            (#"(?:twice a week|(?:مرتين|يومين)\s*(?:في|كل)?\s*(?:بال|ال)?اسبوع)"#, 2),
            (#"(?:once a week|مره\s*(?:في|كل)?\s*(?:بال|ال)?اسبوع)"#, 1),
            ("(?:every day|daily|كل يوم|يوميا)", 7)
        ]
        for (pattern, count) in times {
            guard let m = match(start + pattern + end, left) else { continue }
            let n = count == 0 ? Int((left as NSString).substring(with: m.range(at: 1))) ?? 0 : count
            if (1...14).contains(n) { out["unit"] = .text("weekly"); out["target"] = .number(Double(n)); hide(m.range); break }
        }
        if let (day, r) = due(left, today, facts) { out["due"] = .date(day); hide(r) }
        let dated = cuts.count
        func count(_ word: String) -> String { start + number + #"(\s*\p{L}+)?\s*("# + word + ")" + end }
        let units = [
            ("pages", count("pages?|slides?|صفحه|صفحات|سلايد|سلايدات")),
            ("lectures", count("lectures?|محاضره|محاضرات")),
            ("hours", count("hours?|hrs?|h|ساعه|ساعات")),
            ("money", #"[$€£₺]\s*"# + number),
            ("money", start + number + #"\s*(?:[$€£₺]|(?:tl|lira|usd|eur|sar|dollars?|euros?|riyals?|ريال|ليره|دولار|يورو|درهم|دينار)"# + end + ")")
        ]
        for (unit, pattern) in units where out["unit"] == nil {
            guard let m = match(pattern, left), let n = Double((left as NSString).substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: "")), n > 0 else { continue }
            out["unit"] = .text(unit)
            out["target"] = .number(n)
            if m.numberOfRanges > 3 && m.range(at: 2).location != NSNotFound { hide(m.range(at: 1)); hide(m.range(at: 3)) }
            else { hide(m.range) }
        }
        for (unit, word) in [("pages", "صفحتين"), ("lectures", "محاضرتين"), ("hours", "ساعتين")] where out["unit"] == nil {
            if let m = match(start + word + end, left) { out["unit"] = .text(unit); out["target"] = .number(2); hide(m.range) }
        }
        func without(_ ranges: [NSRange]) -> String {
            var name = line
            for r in ranges.sorted(by: { $0.location > $1.location }) {
                let a = map[r.location], b = map[NSMaxRange(r)]
                name = (name as NSString).replacingCharacters(in: NSRange(location: a, length: b - a), with: "\u{1}")
            }
            for (pattern, value) in [(#"\x01\s+(?:of|من)\s+"#, " "), (#"[\s\x01]+"#, " "), (#"\s+([,،.;])"#, "$1"),
                                     (#"([,،;])(?:\s*[,،;])+"#, "$1"), (#"^[\s,،.;:-]+|[\s,،;:-]+$"#, ""),
                                     (#"(?i)[\s,،]+(by|before|until|in|of|for|قبل|لين|خلال|في|من)$"#, "")] {
                name = name.replacingOccurrences(of: pattern, with: value, options: .regularExpression)
            }
            return name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let verbs = "read write save finish study do learn solve review watch earn pay اقرا اكتب اوفر وفر اخلص خلص اذاكر ذاكر احل راجع اراجع ادخر اجمع اسوي اتعلم".components(separatedBy: " ")
        var name = without(cuts)
        if name.isEmpty || verbs.contains(MedSubject.plain(name)) { name = without(Array(cuts.prefix(dated))) }
        out["name"] = .text(name.isEmpty ? line.trimmingCharacters(in: .whitespacesAndNewlines) : name)
        let plain = MedSubject.plain(s), keys = Set(MedSubject.mentioned(in: s).map(\.key))
        let exact = facts.subjects.first { x in
            let n = MedSubject.plain(x.name)
            return !n.isEmpty && " \(plain) ".contains(" \(n) ")
        }
        if let subject = exact ?? facts.subjects.first(where: { keys.contains(MedSubject.key(for: $0.name)) }) {
            out["subject"] = .text(subject.id)
            out["part"] = .text("study")
        } else if out["unit"] == .text("lectures") { out["part"] = .text("study") }
        else if out["unit"] == .text("money") { out["part"] = .text("money") }
        else {
            var words = Set(plain.components(separatedBy: " "))
            for w in Array(words) { words.insert(w.replacingOccurrences(of: "^(و?ال|[وبل])", with: "", options: .regularExpression)) }
            if let p = hints.first(where: { !words.isDisjoint(with: $0.1.components(separatedBy: " ")) }) { out["part"] = .text(p.0) }
        }
        return out
    }
}
