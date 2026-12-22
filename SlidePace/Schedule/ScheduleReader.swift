import Foundation

/// A committee's timetable as read from a file, before it goes into the app.
struct ScheduleDraft: Equatable {
    struct Lecture: Identifiable, Equatable {
        var id = UUID()
        var day: String?
        var start: String? = nil
        var end: String? = nil
        /// "Pathology"; empty when the file doesn't say.
        var subject = ""
        var title: String
        var lecturer: String? = nil
        var online = false
        var cancelled = false
        var pages: Int? = nil
        /// Lecture hours (a two-hour lecture is one lesson).
        var hours = 1
        var include = true
        static func == (a: Lecture, b: Lecture) -> Bool {
            a.day == b.day && a.start == b.start && a.end == b.end && a.subject == b.subject && a.title == b.title && a.lecturer == b.lecturer
                && a.online == b.online && a.cancelled == b.cancelled && a.pages == b.pages && a.hours == b.hours && a.include == b.include
        }
    }
    var name = ""
    var detail = ""
    var examDay: String?
    var examStart: String?
    var lectures: [Lecture] = []
    /// Things the reader was not sure about. Shown before anything is saved.
    var notes: [Note] = []
    struct Note: Equatable, Hashable { var key: String; var args: [String] = [] }

    var days: [String] { Array(Set(lectures.compactMap(\.day))).sorted() }
}

/// Turns tables, text or JSON into a ScheduleDraft.
struct ScheduleReader {
    var today: String
    var fileName = ""
    private var schoolYear: Int?
    private var people = Set<String>()
    private var lecturerSubject: [String: String] = [:]

    /// `lecturers`: who teaches what, learned from schedules already in the app.
    init(today: String, fileName: String = "", lecturers: [String: String] = [:]) {
        self.today = today; self.fileName = fileName
        for (n, s) in lecturers { lecturerSubject[MedSubject.plain(n)] = s; people.insert(n) }
    }

    enum ReadError: Error { case nothingFound }

    // MARK: Entry points

    static func read(data: Data, fileName: String, today: String, lecturers: [String: String] = [:]) throws -> ScheduleDraft {
        var r = ScheduleReader(today: today, fileName: fileName, lecturers: lecturers)
        let ext = fileName.lowercased().split(separator: ".").last.map(String.init) ?? ""
        if ext == "docx" || ext == "xlsx" || data.prefix(2) == Data([0x50, 0x4B]) {
            if let w = DocumentGrids.docx(data) ?? DocumentGrids.xlsx(data) { return try r.read(grids: w.grids, text: w.text) }
            throw ReadError.nothingFound
        }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) ?? String(data: data, encoding: .isoLatin1) else { throw ReadError.nothingFound }
        if ext == "csv" || ext == "tsv" { return try r.read(grids: [DocumentGrids.csv(text)], text: text) }
        return try r.read(text: text)
    }

    /// JSON (from ChatGPT, Sanad or SlidePace itself), a table pasted as text, or plain lines.
    mutating func read(text: String) throws -> ScheduleDraft {
        if let d = ScheduleReader.json(in: text) { return try read(json: d) }
        let lines = text.components(separatedBy: .newlines)
        if lines.filter({ $0.contains("|") }).count >= 3 {
            var id = 0
            let rows = lines.filter { $0.contains("|") && !$0.allSatisfy { "|-: \t".contains($0) } }.map { l -> [GridCell] in
                var parts = l.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.first == "" { parts.removeFirst() }; if parts.last == "" { parts.removeLast() }
                return parts.map { id += 1; return GridCell(text: $0.replacingOccurrences(of: "<br>", with: "\n"), id: id) }
            }
            if let d = try? read(grids: [Grid(rows: rows)], text: text) { return d }
        }
        if lines.filter({ $0.contains("\t") }).count >= 3, let d = try? read(grids: [DocumentGrids.csv(text)], text: text) { return d }
        return try readLines(lines, text: text)
    }

    mutating func read(grids: [Grid], text: String) throws -> ScheduleDraft {
        let folded = ScheduleDates.fold(text + "\n" + fileName)
        schoolYear = ScheduleDates.schoolYear(in: folded)
        learnPeople(grids)
        var d = ScheduleDraft()
        for g in grids where g.rows.count > 1 {
            if !weekly(g, into: &d) { let t = transposed(g); if !weekly(t, into: &d) { list(g, into: &d) } }
        }
        guard !d.lectures.isEmpty else { return try readLines(text.components(separatedBy: .newlines), text: text) }
        finish(&d, text: text)
        return d
    }

    private func transposed(_ g: Grid) -> Grid {
        let n = g.columns
        return Grid(rows: (0..<n).map { c in g.rows.indices.map { g.cell($0, c) } }, before: g.before)
    }

    // MARK: A week: days across the top, hours down the side

    private mutating func weekly(_ g: Grid, into d: inout ScheduleDraft) -> Bool {
        var found = false, r = 0
        while r < g.rows.count {
            guard let header = dayHeader(g, r, notes: &d.notes) else { r += 1; continue }
            // the hours are in the first column that has them
            var end = r + 1
            while end < g.rows.count, dayHeader(g, end, quiet: true) == nil { end += 1 }
            let firstDay = header.keys.min() ?? 1
            let timeColumn = (0..<max(1, firstDay)).max { a, b in timeCount(g, a, r + 1, end) < timeCount(g, b, r + 1, end) } ?? 0
            guard timeCount(g, timeColumn, r + 1, end) >= 1 else { r += 1; continue }
            found = true
            var slots: [Int: (String, String)] = [:], guessed = false, previous: (String, String)?
            for row in (r + 1)..<end {
                let t = ScheduleDates.times(in: ScheduleDates.fold(g.cell(row, timeColumn).text))
                if let f = t.first {
                    let stop = f.end ?? (t.count > 1 ? t[1].start : ScheduleDates.clock(ScheduleDates.minutes(f.start) + 50))
                    slots[row] = (f.start, stop); previous = slots[row]
                } else if let p = previous, header.keys.contains(where: { !g.cell(row, $0).text.isEmpty }) {
                    let s = ScheduleDates.minutes(p.1) + 10
                    slots[row] = (ScheduleDates.clock(s), ScheduleDates.clock(s + 50)); previous = slots[row]; guessed = true
                }
            }
            if guessed { note(&d, .init(key: "Some rows have no hours in the file, so they were guessed from the row above.")) }
            for (c, day) in header.sorted(by: { $0.key < $1.key }) {
                var lastID = -2
                for row in (r + 1)..<end {
                    let cell = g.cell(row, c)
                    guard !cell.text.isEmpty, cell.id != lastID, let slot = slots[row] else { if cell.id == lastID, let s = slots[row], var l = d.lectures.last, l.day == day { l.end = s.1; l.hours += 1; d.lectures[d.lectures.count - 1] = l }; continue }
                    lastID = cell.id
                    if !take(cell.text, day: day, slot: slot, into: &d) { lastID = -2 }
                }
            }
            r = end
        }
        return found
    }

    private func timeCount(_ g: Grid, _ c: Int, _ a: Int, _ b: Int) -> Int {
        guard a < b else { return 0 }
        return (a..<b).filter { !ScheduleDates.times(in: ScheduleDates.fold(g.cell($0, c).text)).isEmpty }.count
    }

    /// Which column is which day, or nil when this row isn't a header. A date that breaks the run of days is corrected.
    private func dayHeader(_ g: Grid, _ r: Int, quiet: Bool = false) -> [Int: String]? { var n: [ScheduleDraft.Note] = []; return dayHeader(g, r, notes: &n) }
    private func dayHeader(_ g: Grid, _ r: Int, notes: inout [ScheduleDraft.Note]) -> [Int: String]? {
        guard r < g.rows.count else { return nil }
        var dates: [Int: String] = [:], names: [Int: Int] = [:], seen = Set<Int>()
        for c in g.rows[r].indices {
            let cell = g.cell(r, c)
            guard !cell.text.isEmpty, cell.text.count < 60, seen.insert(cell.id).inserted else { continue }
            let f = ScheduleDates.fold(cell.text)
            if !ScheduleDates.times(in: f).isEmpty { continue }
            let ds = ScheduleDates.dates(in: f)
            if ds.count == 1, let s = ScheduleDates.resolve(ds[0], schoolYear: schoolYear, today: today) { dates[c] = s }
            if let w = ScheduleDates.weekday(in: f).first { names[c] = w.0 }
        }
        if dates.count >= 2 || (dates.count == 1 && names.count >= 2) {
            // consecutive days: let the columns vote for the first day, then repair the odd one out
            let cols = Set(dates.keys).union(names.keys).sorted()
            var votes: [String: Int] = [:]
            for (i, c) in cols.enumerated() { if let s = dates[c] { votes[ScheduleDates.add(-i, to: s), default: 0] += 1 } }
            if let best = votes.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), best.value * 2 > dates.count || dates.count == 1 {
                var out: [Int: String] = [:]
                for (i, c) in cols.enumerated() {
                    let right = ScheduleDates.add(i, to: best.key)
                    if let s = dates[c], s != right { let n = ScheduleDraft.Note(key: "A date didn't fit its week and was corrected: %@ → %@", args: [s, right]); if !notes.contains(n) { notes.append(n) } }
                    out[c] = right
                }
                return out
            }
            return dates
        }
        guard names.count >= 3 else { return nil }
        // only day names: the week's dates are written above ("19 - 23 October 2026")
        var above = g.before
        for k in stride(from: r - 1, through: max(0, r - 4), by: -1) where k >= 0 { var s = Set<Int>(); above += "\n" + g.rows[k].filter { s.insert($0.id).inserted }.map(\.text).joined(separator: " ") }
        guard let monday = weekStart(ScheduleDates.fold(above)) else { return nil }
        var out: [Int: String] = [:]
        for (c, w) in names { out[c] = ScheduleDates.add((w + 5) % 7, to: monday) }
        return out
    }

    /// The Monday of the last week written in this text.
    private func weekStart(_ f: String) -> String? {
        let line = f.components(separatedBy: "\n").last { l in !ScheduleDates.dates(in: l).isEmpty } ?? ""
        guard let last = ScheduleDates.dates(in: line).last, let s = ScheduleDates.resolve(last, schoolYear: schoolYear, today: today) else { return nil }
        return ScheduleDates.add(-((ScheduleDates.weekday(of: s) + 5) % 7), to: s)
    }

    // MARK: One cell

    private static let skip = try! NSRegularExpression(pattern: "^(independent |self |free )?(study|studying)( hours?| time)?$|^free( hours?| time)?$|^midday.*$|^lunch.*$|^break$|^ogle.*$|^serbest.*$|^bos$|^no (class|classes|lecture|lectures)$|^x+$|^self learning$|^independent learning$|^استراحه$|^بريك$")
    static func isBreak(_ text: String) -> Bool { hit(skip, MedSubject.plain(text)) }
    private static let holiday = try! NSRegularExpression(pattern: "holiday|christmas|new year|bayram|tatil|republic day|national day|\\beid\\b|ramadan|yilbasi|عطله|اجازه|عيد")
    private static let exam = try! NSRegularExpression(pattern: "\\b(exam|exams|examination|sinav|sinavi)\\b|امتحان|اختبار")
    private static let examNot = try! NSRegularExpression(pattern: "system examination|examination of|physical examination|clinical examination|examination methods|cvs examination|review")
    private static let online = try! NSRegularExpression(pattern: "\\(?\\bon ?-? ?line\\b\\)?|\\(?\\bzoom\\b\\)?|\\(?\\bms teams\\b\\)?|اونلاين", options: [.caseInsensitive])
    private static let cancelled = try! NSRegularExpression(pattern: "\\(?\\b(cancelled|canceled|iptal)\\b\\)?|ملغي|الغيت", options: [.caseInsensitive])
    private static let room = try! NSRegularExpression(pattern: "^(library|lecture|class|class ?room|hall|amphi|amphitheatre|derslik|room|rm|lab|laboratory|conference|faculty|location|place)\\b.{0,34}$", options: [.caseInsensitive])
    private static func hit(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
    private static func strip(_ r: NSRegularExpression, _ s: String) -> String { r.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "") }

    /// Reads one cell. False when it isn't a lecture.
    private mutating func take(_ raw: String, day: String, slot: (String, String), into d: inout ScheduleDraft) -> Bool {
        let f = MedSubject.plain(raw)
        if f.isEmpty || ScheduleReader.hit(ScheduleReader.skip, f) { return false }
        if raw.contains("\n"), raw.components(separatedBy: "\n").allSatisfy({ ScheduleReader.hit(ScheduleReader.skip, MedSubject.plain($0)) }) { return false }
        if ScheduleReader.hit(ScheduleReader.exam, f), !ScheduleReader.hit(ScheduleReader.examNot, f), f.count < 70 {
            if d.examDay == nil || day > d.examDay! { d.examDay = day; d.examStart = slot.0 }
            return false
        }
        if f.count < 60, ScheduleReader.hit(ScheduleReader.holiday, f) { return false }
        guard var l = lecture(from: raw) else { return false }
        l.day = day; l.start = slot.0; l.end = slot.1
        if var last = d.lectures.last, last.day == day, last.title.caseInsensitiveCompare(l.title) == .orderedSame, last.lecturer == l.lecturer || l.lecturer == nil {
            last.end = slot.1; last.hours += 1
            d.lectures[d.lectures.count - 1] = last
        } else { d.lectures.append(l) }
        return true
    }

    /// Splits a cell into subject, title, lecturer and "on-line".
    func lecture(from raw: String) -> ScheduleDraft.Lecture? {
        var l = ScheduleDraft.Lecture(day: nil, title: "")
        var text = raw
        if ScheduleReader.hit(ScheduleReader.online, text) { l.online = true; text = ScheduleReader.strip(ScheduleReader.online, text) }
        if ScheduleReader.hit(ScheduleReader.cancelled, text) { l.cancelled = true; text = ScheduleReader.strip(ScheduleReader.cancelled, text) }
        let trim = CharacterSet(charactersIn: " \t·•-–—|/,;:*()").union(.whitespaces)
        func tidy(_ s: String) -> String {
            var t = s.trimmingCharacters(in: CharacterSet(charactersIn: " \t·•-–—|/,;:*").union(.whitespaces))
            if t.hasPrefix("("), t.hasSuffix(")"), !t.dropFirst().dropLast().contains("(") { t = String(t.dropFirst().dropLast()) }
            if t.filter({ $0 == "(" }).count != t.filter({ $0 == ")" }).count { t = t.trimmingCharacters(in: trim) }
            return t
        }
        let edge = CharacterSet(charactersIn: " \t·•-–—|").union(.whitespaces)
        var lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: edge) }.filter { $0.contains { $0.isLetter || $0.isNumber } }
        if lines.count > 1 { let kept = lines.filter { !ScheduleReader.hit(ScheduleReader.room, $0) }; if !kept.isEmpty { lines = kept } }
        // "Pathology: Cirrhosis"
        if let first = lines.first, let colon = first.firstIndex(of: ":"), let s = MedSubject.subject(ofLine: String(first[..<colon])) {
            l.subject = s.name; lines[0] = tidy(String(first[first.index(after: colon)...])); if lines[0].isEmpty { lines.removeFirst() }
        }
        // a subject written over two lines
        if l.subject.isEmpty, lines.count > 2, let s = MedSubject.subject(ofLine: lines[0] + " " + lines[1]) { l.subject = s.name; lines.removeFirst(2) }
        if l.subject.isEmpty, let i = lines.firstIndex(where: { MedSubject.subject(ofLine: $0) != nil }), lines.count > 1 {
            l.subject = MedSubject.subject(ofLine: lines[i])!.name; lines.remove(at: i)
        }
        // the lecturer is on the last lines
        if lines.count >= 2, let last = lines.last.map(tidy), isPerson(last) { l.lecturer = cleanName(last); lines.removeLast() } else if lines.count >= 2, isTitled(lines[0]) { l.lecturer = cleanName(lines[0]); lines.removeFirst() }
        var title = lines.joined(separator: " ")
        if l.lecturer == nil {
            // "Cirrhosis – Prof. Dr. X" or a name we know from elsewhere in the file
            for p in people.sorted(by: { $0.count > $1.count }) where p.count > 5 {
                if let r = title.range(of: p, options: [.caseInsensitive, .diacriticInsensitive, .backwards]), title.distance(from: title.startIndex, to: r.lowerBound) > 3 {
                    l.lecturer = p
                    title = String(title[..<r.lowerBound]) + String(title[r.upperBound...])
                    title = title.replacingOccurrences(of: "(?i)[,(–—-]?\\s*((prof|assoc|assist|asst|doc|doç|dr|uzm|yrd|öğr|üyesi|gör|spec|lecturer|md)\\.?\\s*)+\\)?\\s*$", with: "", options: .regularExpression)
                    break
                }
            }
            if l.lecturer == nil, let r = title.range(of: "(?i)[,(–—-]?\\s*\\b(prof|assoc|assist|asst|doç|dr|uzm|yrd)\\b\\.?.{4,60}$", options: .regularExpression), title.distance(from: title.startIndex, to: r.lowerBound) > 3 {
                l.lecturer = cleanName(tidy(String(title[r]))); title = String(title[..<r.lowerBound])
            }
        }
        title = tidy(title.split(separator: " ").joined(separator: " "))
        guard title.filter(\.isLetter).count >= 3 else { return nil }
        l.title = title
        return l
    }

    private static let titleRx = try! NSRegularExpression(pattern: "(?i)(^|[\\s(,])(prof|assoc|assist|asst|doç|doc|dr|uzm|yrd|öğr|spec|lecturer|md)\\b\\.?")
    private func isTitled(_ s: String) -> Bool { s.count < 80 && ScheduleReader.hit(ScheduleReader.titleRx, s) }

    private func cleanName(_ s: String) -> String {
        var t = s
        let rx = "(?i)(^|\\s|,|\\()(prof|assoc|assist|asst|doç|doc|dr|uzm|yrd|öğr|üyesi|gör|spec|lecturer|professor|md|phd|msc)\\b\\.?"
        while let r = t.range(of: rx, options: .regularExpression) { t.replaceSubrange(r, with: " ") }
        t = t.split(separator: " ").joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .,()-–·"))
        return t.isEmpty ? s : t
    }

    private static let common: Set<String> = Set("""
    liver failure disease diseases disorders disorder syndrome syndromes system systems drugs drug treatment tract tumors tumours cancer cancers lung heart small large intestine stomach portal hypertension \
    hypotension introduction approach clinical medical general acute chronic infection infections viral bacterial fungal congenital acquired methods imaging function functions structure group groups grp panel student \
    case cases study studies hour hours practical lab laboratory review question questions sample part session skills training history physical examination nervous endocrine immune blood bone skin kidney renal \
    cardiac pulmonary respiratory gastric peptic ulcer hepatic biliary pancreatic exocrine pancreas gallbladder colon rectum oral cavity salivary glands vascular metabolic autoimmune inflammatory bowel gene therapy \
    genetic genetics cell cells tissue repair injury inflammation neoplasia neoplasms edema shock wound healing health public primary care emergency basic advanced principles overview evaluation diagnosis management \
    radiology pathology pharmacology microbiology surgery medicine pediatrics cardiology hall library room class online faculty topic topics other all committee week english turkish
    """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

    /// "Ayşe Nur Eğridere", "Prof. Dr. X Y": two to five capitalised words, none of them an ordinary lecture word.
    func isPerson(_ s: String) -> Bool {
        if isTitled(s) { return true }
        if people.contains(cleanName(s)) { return true }
        let words = s.replacingOccurrences(of: ".", with: " ").split(whereSeparator: { " ,/&".contains($0) }).map(String.init)
        guard (2...6).contains(words.count), !s.contains(where: \.isNumber) else { return false }
        for w in words {
            guard let f = w.first, f.isUppercase || (f.isLetter && !f.isLowercase) else { return false }
            let p = MedSubject.plain(w)
            if ScheduleReader.common.contains(p) || ["itis", "osis", "emia", "aemia", "ology", "opathy", "oma", "omas", "ectomy", "graphy", "scopy", "ics", "tion", "tions", "ment", "ide", "ides"].contains(where: { p.count > $0.count + 2 && p.hasSuffix($0) }) { return false }
            if ["of", "and", "the", "in", "for", "to", "with", "on", "ii", "iii", "iv", "vs"].contains(p) { return false }
        }
        return true
    }

    /// The staff table says who teaches what; names also come from lines like "Prof. Dr. …".
    private mutating func learnPeople(_ grids: [Grid]) {
        var count: [String: Int] = [:]
        for g in grids {
            for r in g.rows.indices {
                var seen = Set<Int>()
                let cells = g.rows[r].filter { seen.insert($0.id).inserted && !$0.text.isEmpty }
                // Subject | names…
                if cells.count >= 2, cells.count <= 5, let s = cells.prefix(2).compactMap({ MedSubject.subject(ofLine: $0.text) }).first {
                    for c in cells { for line in c.text.components(separatedBy: CharacterSet(charactersIn: "\n,;/")) where MedSubject.subject(ofLine: line) == nil && isPerson(line.trimmingCharacters(in: .whitespaces)) {
                        let n = cleanName(line); people.insert(n); lecturerSubject[MedSubject.plain(n)] = s.name
                    } }
                }
                for c in cells {
                    let lines = c.text.components(separatedBy: "\n").filter { !ScheduleReader.hit(ScheduleReader.online, $0) || $0.count > 12 }
                    if lines.count >= 2, let last = lines.last {
                        let n = cleanName(ScheduleReader.strip(ScheduleReader.online, last).trimmingCharacters(in: CharacterSet(charactersIn: " ·-–()")))
                        if isTitled(last) { people.insert(n) } else if isPerson(n) { count[n, default: 0] += 1 }
                    }
                }
            }
        }
        for (n, k) in count where k >= 2 { people.insert(n) }
    }

    // MARK: Lists: one lecture per row (Excel, CSV, a table from ChatGPT)

    private mutating func list(_ g: Grid, into d: inout ScheduleDraft) {
        guard let head = g.rows.prefix(6).firstIndex(where: { r in r.filter { ["date", "day", "tarih", "title", "topic", "lecture", "lesson", "subject", "konu", "ders", "time", "hour", "saat", "التاريخ", "اليوم", "الدرس", "الموضوع", "الماده", "الوقت"].contains(MedSubject.plain($0.text)) }.count >= 2 }) else {
            var day: String?
            for r in g.rows { day = row(r.map(\.text), kinds: nil, day: day, into: &d) }
            return
        }
        let kinds = g.rows[head].map { c -> String in
            switch MedSubject.plain(c.text) {
            case "date", "tarih", "التاريخ", "day", "اليوم": return "day"
            case "time", "hour", "hours", "saat", "start", "الوقت", "from": return "time"
            case "end", "to", "until": return "end"
            case "subject", "department", "ders", "course", "الماده": return "subject"
            case "title", "topic", "lecture", "lesson", "konu", "name", "الدرس", "الموضوع", "المحاضره", "pdf", "file": return "title"
            case "lecturer", "teacher", "instructor", "doctor", "ogretim uyesi", "الدكتور", "professor": return "lecturer"
            case "pages", "slides", "page", "الصفحات", "صفحات": return "pages"
            case "online", "type", "notes": return "extra"
            default: return ""
            }
        }
        var day: String?
        for r in g.rows.dropFirst(head + 1) { day = row(r.map(\.text), kinds: kinds, day: day, into: &d) }
    }

    private mutating func row(_ cells: [String], kinds: [String]?, day: String?, into d: inout ScheduleDraft) -> String? {
        var day = day, time: (String, String?)?, l = ScheduleDraft.Lecture(day: nil, title: ""), rest: [String] = []
        for (i, c) in cells.enumerated() where !c.isEmpty {
            let kind = kinds.flatMap { i < $0.count ? $0[i] : "" } ?? "", f = ScheduleDates.fold(c)
            if kind == "title" { rest.append(c); continue }
            if kind == "pages" { l.pages = Int(c.filter(\.isNumber)); continue }
            if kind == "lecturer" { l.lecturer = cleanName(c); continue }
            if kind == "subject" { l.subject = MedSubject.subject(ofLine: c)?.name ?? c; continue }
            if kind == "end" { if let t = ScheduleDates.times(in: f).first { time = (time?.0 ?? t.start, t.start) }; continue }
            if c.count < 50, let x = ScheduleDates.dates(in: f).first, let s = ScheduleDates.resolve(x, schoolYear: schoolYear, today: today) {
                day = s
                if let t = ScheduleDates.times(in: f).first { time = (t.start, t.end) }
                continue
            }
            if c.count < 40, let t = ScheduleDates.times(in: f).first { time = (t.start, t.end); continue }
            if kind == "extra" { if ScheduleReader.hit(ScheduleReader.online, c) { l.online = true }; if ScheduleReader.hit(ScheduleReader.cancelled, c) { l.cancelled = true }; continue }
            if kind == "day" { continue }
            if l.subject.isEmpty, let s = MedSubject.subject(ofLine: c) { l.subject = s.name; continue }
            if kinds == nil, l.lecturer == nil, !rest.isEmpty, isPerson(c) { l.lecturer = cleanName(c); continue }
            if kinds == nil || kind == "" , !ScheduleReader.hit(ScheduleReader.online, c) { rest.append(c) } else if ScheduleReader.hit(ScheduleReader.online, c) { l.online = true }
        }
        guard day != nil || kinds != nil, let longest = rest.max(by: { $0.count < $1.count }) else { return day }
        let f = MedSubject.plain(longest)
        if ScheduleReader.hit(ScheduleReader.skip, f) { return day }
        if f.count < 60, ScheduleReader.hit(ScheduleReader.exam, f), !ScheduleReader.hit(ScheduleReader.examNot, f) { if let day { d.examDay = day; d.examStart = time?.0 }; return day }
        if f.count < 40, ScheduleReader.hit(ScheduleReader.holiday, f) { return day }
        guard let read = lecture(from: longest) else { return day }
        l.title = read.title
        if l.subject.isEmpty { l.subject = read.subject }
        if l.lecturer == nil { l.lecturer = read.lecturer }
        l.online = l.online || read.online; l.cancelled = l.cancelled || read.cancelled
        l.day = day; l.start = time?.0; l.end = time?.1
        d.lectures.append(l)
        return day
    }

    // MARK: Plain lines: a date, then its lectures

    private mutating func readLines(_ lines: [String], text: String) throws -> ScheduleDraft {
        schoolYear = ScheduleDates.schoolYear(in: ScheduleDates.fold(text + " " + fileName))
        var d = ScheduleDraft(), day: String?, subject = ""
        for raw in lines {
            let line = raw.trimmingCharacters(in: CharacterSet(charactersIn: " \t-•*#▪️").union(.whitespaces))
            guard line.count > 2 else { continue }
            let f = ScheduleDates.fold(line)
            let ds = ScheduleDates.dates(in: f), ts = ScheduleDates.times(in: f)
            var body = f.count == line.count ? line : line
            if let x = ds.first, let s = ScheduleDates.resolve(x, schoolYear: schoolYear, today: today) {
                day = s
                if ts.isEmpty && line.count < 45 && !ScheduleReader.hit(ScheduleReader.exam, f) { subject = ""; continue }
            }
            // take the date and the hours out of the line
            body = body.replacingOccurrences(of: "\\d{1,2}[.:]\\d{2}\\s*([-–—]\\s*\\d{1,2}[.:]\\d{2})?", with: " ", options: .regularExpression)
            if ds.first != nil { body = body.replacingOccurrences(of: "^\\D{0,14}\\d{1,2}[\\s./-]+(\\p{L}+|\\d{1,2})([\\s./-]+20\\d\\d)?", with: " ", options: .regularExpression) }
            if ts.isEmpty, let s = MedSubject.subject(ofLine: body) { subject = s.name; continue }
            guard let day else { continue }
            let p = MedSubject.plain(body)
            if ScheduleReader.hit(ScheduleReader.skip, p) || p.isEmpty { continue }
            if ScheduleReader.hit(ScheduleReader.exam, p), !ScheduleReader.hit(ScheduleReader.examNot, p), p.count < 60 { d.examDay = day; d.examStart = ts.first?.start; continue }
            let parts = body.components(separatedBy: CharacterSet(charactersIn: "|–—")).flatMap { $0.components(separatedBy: " - ") }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard var l = lecture(from: parts.joined(separator: "\n")) else { continue }
            if l.subject.isEmpty { l.subject = subject }
            l.day = day; l.start = ts.first?.start; l.end = ts.first?.end
            d.lectures.append(l)
        }
        guard !d.lectures.isEmpty else { throw ReadError.nothingFound }
        finish(&d, text: text)
        return d
    }

    // MARK: JSON

    static func json(in text: String) -> [String: Any]? {
        var candidates = [text]
        if let a = text.firstIndex(of: "{"), let b = text.lastIndex(of: "}"), a < b { candidates.append(String(text[a...b])) }
        for c in candidates { if let o = try? JSONSerialization.jsonObject(with: Data(c.utf8)) as? [String: Any], o["lectures"] != nil || o["days"] != nil { return o } }
        if let a = text.firstIndex(of: "["), let b = text.lastIndex(of: "]"), a < b, let o = try? JSONSerialization.jsonObject(with: Data(text[a...b].utf8)) as? [[String: Any]], o.first?["title"] != nil { return ["lectures": o] }
        return nil
    }

    private mutating func read(json o: [String: Any]) throws -> ScheduleDraft {
        var d = ScheduleDraft()
        func str(_ x: Any?) -> String? { (x as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty }
        d.name = str(o["committee"]) ?? str(o["name"]) ?? str(o["id"]) ?? ""
        func day(_ x: Any?) -> String? { str(x).flatMap { ScheduleDates.dates(in: ScheduleDates.fold($0)).first }.flatMap { ScheduleDates.resolve($0, schoolYear: nil, today: today) } }
        d.examDay = day(o["exam_date"] ?? o["exam"])
        d.examStart = str(o["exam_start"])
        func add(_ m: [String: Any], _ dy: String?) {
            guard let t = str(m["title"]) ?? str(m["lecture"]) ?? str(m["name"]) else { return }
            var l = ScheduleDraft.Lecture(day: dy ?? day(m["date"] ?? m["day"]), title: t)
            l.start = str(m["start"]).flatMap { ScheduleDates.times(in: $0).first?.start } ?? str(m["time"]).flatMap { ScheduleDates.times(in: $0).first?.start }
            l.end = str(m["end"]).flatMap { ScheduleDates.times(in: $0).first?.start } ?? str(m["time"]).flatMap { ScheduleDates.times(in: $0).first?.end }
            l.subject = str(m["subject"]).map { MedSubject.subject(ofLine: $0)?.name ?? $0 } ?? ""
            l.lecturer = str(m["lecturer"]) ?? str(m["teacher"])
            l.online = m["online"] as? Bool ?? false
            l.cancelled = m["cancelled"] as? Bool ?? false
            l.pages = (m["pages"] as? NSNumber)?.intValue
            d.lectures.append(l)
        }
        if let days = o["days"] as? [String: [[String: Any]]] { for (k, v) in days.sorted(by: { $0.key < $1.key }) { v.forEach { add($0, day(k)) } } }
        (o["lectures"] as? [[String: Any]])?.forEach { add($0, nil) }
        guard !d.lectures.isEmpty else { throw ReadError.nothingFound }
        finish(&d, text: d.name)
        return d
    }

    // MARK: The last pass

    private func note(_ d: inout ScheduleDraft, _ s: ScheduleDraft.Note) { if !d.notes.contains(s) { d.notes.append(s) } }

    private mutating func finish(_ d: inout ScheduleDraft, text: String) {
        let from = fileName + "\n" + text
        if d.name.isEmpty || d.name.count > 24 {
            let source = d.name.isEmpty ? from : d.name + "\n" + from
            if let r = source.range(of: "(?i)\\bMED[\\s_-]*\\d{3}\\b", options: .regularExpression) {
                let code = source[r].filter(\.isNumber)
                let after = source[r.upperBound...].prefix(90).components(separatedBy: CharacterSet(charactersIn: "\n|(—")).first ?? ""
                let words = after.replacingOccurrences(of: "[_-]+", with: " ", options: .regularExpression).replacingOccurrences(of: "\\.(pdf|docx|xlsx|json|csv|txt|png|jpe?g).*", with: "", options: [.regularExpression, .caseInsensitive])
                    .components(separatedBy: " ").filter { !$0.isEmpty && !["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december", "week", "programme", "program", "schedule", "last", "taslak", "starred", "draft", ":"].contains($0.lowercased()) && !$0.lowercased().hasPrefix("ver") && !$0.contains(where: \.isNumber) }
                d.detail = words.prefix(7).joined(separator: " ")
                d.name = "MED \(code)"
            } else if let r = source.range(of: "(?i)\\bcommittee\\s*\\d{1,3}\\b", options: .regularExpression) { d.name = String(source[r]).capitalized }
        }
        // the same lecturer teaches one subject
        var votes: [String: [String: Int]] = [:]
        for l in d.lectures where !l.subject.isEmpty { if let t = l.lecturer { votes[MedSubject.plain(t), default: [:]][l.subject, default: 0] += 1 } }
        for (k, v) in votes where lecturerSubject[k] == nil { lecturerSubject[k] = v.max { $0.value < $1.value }?.key }
        for i in d.lectures.indices where d.lectures[i].subject.isEmpty {
            if let t = d.lectures[i].lecturer, let s = lecturerSubject[MedSubject.plain(t)] { d.lectures[i].subject = s } else if let g = MedSubject.guess(title: d.lectures[i].title) { d.lectures[i].subject = g.name }
        }
        // a lecturer whose other lectures gave the subject away
        var second: [String: [String: Int]] = [:]
        for l in d.lectures where !l.subject.isEmpty { if let t = l.lecturer { second[MedSubject.plain(t), default: [:]][l.subject, default: 0] += 1 } }
        for i in d.lectures.indices where d.lectures[i].subject.isEmpty { if let t = d.lectures[i].lecturer, let s = second[MedSubject.plain(t)]?.max(by: { $0.value < $1.value })?.key { d.lectures[i].subject = s } }
        let n = d.lectures.filter { $0.subject.isEmpty }.count
        if n > 0 { note(&d, .init(key: "Lectures without a subject in the file: %@. Choose it below.", args: [String(n)])) }
        d.lectures.sort { ($0.day ?? "9", $0.start ?? "") < ($1.day ?? "9", $1.start ?? "") }
    }

    /// What to ask ChatGPT (or Sanad) when a file can't be read here. The answer pastes straight back in.
    static let prompt = """
    Read the attached medical school timetable completely and answer with JSON only, no other text, in exactly this shape:
    {"committee":"MED 304","exam_date":"2027-01-08","exam_start":"09:30","lectures":[{"date":"2026-12-21","start":"08:30","end":"09:20","subject":"Pathology","title":"Liver Histology and Functions","lecturer":"Deniz Aksoy","online":false}]}
    Rules: one item per lecture, in order. Skip study hours, breaks and holidays. A lecture that lasts several hours in a row is one item. Keep titles exactly as written. Use short subject names (Pathology, Pharmacology, Microbiology, Internal Medicine, Surgery, Radiology, Pediatrics, Genetics, Oncology, Infectious Diseases).
    """
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
