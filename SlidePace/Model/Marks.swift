import Foundation

/// The name of a lecture or a file, cut into the words that matter.
struct NameWords: Equatable {
    var words: Set<String>
    /// "II" or "2".
    var part: Int?

    /// What is written around the name of a lecture in the name of its file.
    private static let noise = Set("and the of its with in for from to a an ii iii iv vi lecture lectures lec slide slides note notes pdf ppt pptx med dr prof doc copy final new updated update edited handout part week committee com ders sunum hoca pathology pharmacology medicine surgery diseases disease".split(separator: " ").map(String.init))
    private static let roman = ["i": 1, "ii": 2, "iii": 3, "iv": 4, "v": 5, "vi": 6]

    /// British and American letters and plurals are all one.
    private static func stem(_ w: String) -> String {
        var x = w.replacingOccurrences(of: "oe", with: "e").replacingOccurrences(of: "ae", with: "e")
        if x.hasSuffix("our") { x = String(x.dropLast(3)) + "or" }
        if x.hasSuffix("ours") { x = String(x.dropLast(4)) + "or" }
        return x.count > 3 && x.hasSuffix("s") && !x.hasSuffix("ss") && !x.hasSuffix("is") && !x.hasSuffix("us") ? String(x.dropLast()) : x
    }

    init(_ name: String) {
        let plain = name.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US")).replacingOccurrences(of: "ı", with: "i")
        let all = plain.split { !($0.isLetter || $0.isNumber) }.map(String.init)
        let at = all.indices.last { i in Self.roman[all[i]] != nil || (i > 0 && ["1", "2", "3", "4", "5", "6"].contains(all[i])) }
        let strong = all.filter { w in w.count > 1 && !Self.noise.contains(w) && !w.contains { $0.isASCII && $0.isNumber } }
        let weak = all.filter { $0.count > 1 && Self.noise.contains($0) && Self.roman[$0] == nil }
        words = Set((strong.isEmpty ? weak : strong).map(Self.stem))
        part = at.flatMap { Self.roman[all[$0]] ?? Int(all[$0]) }
    }

    /// How well the name of a file fits a lecture: 0 not at all, 2 completely.
    static func fits(_ file: String, _ lecture: String, lecturer: String = "") -> Double {
        var f = NameWords(file)
        let l = NameWords(lecture)
        for w in NameWords(lecturer).words where !l.words.contains(w) { f.words.remove(w) }
        guard !f.words.isEmpty, !l.words.isEmpty else { return 0 }
        if let p = l.part, f.part != p { return 0 }
        let both = Double(l.words.intersection(f.words).count), a = both / Double(l.words.count), b = both / Double(f.words.count)
        return (a == 1 && b >= 0.6) || (b == 1 && a >= 0.6) ? a + b : 0
    }
}

/// All there is to know about a file of a subject.
struct FileMark: Identifiable, Equatable {
    var name: String
    /// Finished, and since when.
    var done = false
    var at: Date?
    /// All its slides, how many were done before, and how many are left.
    var pages: Int?
    var before = 0
    var left: Int?
    var lesson: UUID?
    var day: String?
    /// Finished in the sitting that is still running.
    var just = false
    var id: String { name.lowercased() }
}

/// A finished lecture or file of a subject, ready to be gone through again.
struct FinishedFile: Identifiable, Equatable {
    var name: String
    var at: Date?
    var pages: Int?
    var times = 0
    var last: Date?
    var seen: Date
    /// In the committee that is on now.
    var now = true
    var just = false
    var id: String { name.lowercased() }
}

/// What a day has to have to count for the streak.
struct StreakRule: Equatable {
    enum Kind: String, CaseIterable { case time, slides, both, either }
    var kind = Kind.time
    var seconds = 15.0 * 60
    var slides = 20
    /// The days off in his week, 0 for Sunday. Without study such a day neither counts nor breaks the row.
    var rest: [Int] = []

    /// "5,6" as it is kept. Two at most, so that a row stays a row.
    static func restDays(_ s: String) -> [Int] {
        var out: [Int] = []
        for p in s.split(separator: ",") where p.count == 1 { if let n = Int(p), (0...6).contains(n), !out.contains(n) { out.append(n) } }
        return out.prefix(2).sorted()
    }
    func isOff(_ day: Date, calendar cal: Calendar) -> Bool { !rest.isEmpty && rest.contains(cal.component(.weekday, from: day) - 1) }
}

/// Where a day stands on its way to count.
struct StreakDay: Equatable {
    var seconds: Double, slides: Int, done: Bool, share: Double, needsSeconds: Double, needsSlides: Int
}

/// The days a heatmap shows.
enum HeatSpan: String, CaseIterable, Identifiable {
    case day, week, month, quarter, year, custom
    var id: String { rawValue }

    /// Three months: this one and the two before it; a year: the last twelve months.
    func range(now: Date = Date(), from: String = "", to: String = "", calendar cal: Calendar = AppCalendar.current) -> DateInterval {
        let first = cal.dateInterval(of: .month, for: now)!.start, today = cal.startOfDay(for: now)
        func months(_ n: Int) -> Date { cal.date(byAdding: .month, value: n, to: first)! }
        func days(_ n: Int, _ d: Date) -> Date { cal.date(byAdding: .day, value: n, to: d)! }
        switch self {
        case .day: return DateInterval(start: today, end: days(1, today))
        case .week: return cal.dateInterval(of: .weekOfYear, for: now)!
        case .month: return cal.dateInterval(of: .month, for: now)!
        case .quarter: return DateInterval(start: months(-2), end: months(1))
        case .year: return DateInterval(start: months(-11), end: months(1))
        case .custom:
            var a = AppSettings.date(from: from) ?? days(-29, today), b = AppSettings.date(from: to) ?? today
            if b < a { swap(&a, &b) }
            if b.timeIntervalSince(a) / 86400 > 800 { a = days(-800, b) }
            return DateInterval(start: a, end: days(1, b))
        }
    }
}

extension StudySession {
    /// The slides of a session: what he said he did, or what the slide timer has counted.
    var slidesStudied: Int { pagesDone ?? laps.count }
}

/// Which files are finished, how many slides a file has, how many slides a day had, and which day counts for the streak.
/// The laptop follows the same rules (windows/src/model/marks.js); LaptopTests keeps the two equal.
extension Store {
    nonisolated static func same(_ a: String, _ b: String) -> Bool { a.caseInsensitiveCompare(b) == .orderedSame }
    nonisolated static func left(_ all: Int?, before: Int) -> Int? { if let all, all > 0, before > 0, before < all { return all - before }; return all }

    // MARK: Finished or not

    /// The lecture with this very name: of the committee that is on, otherwise the newest one.
    func lectureOf(_ name: String, subjectID: UUID) -> PlannedLesson? {
        let l = lessons.filter { $0.subjectID == subjectID && $0.counts && Self.same($0.name, name) }
        return l.first { $0.committeeID == currentCommitteeID } ?? l.last
    }

    /// A file from outside: which lecture of this committee it is, if there is only one it can be.
    func lectureLike(_ file: String, subjectID: UUID? = nil) -> PlannedLesson? {
        let l = lessons.filter { $0.committeeID == currentCommitteeID && $0.counts && (subjectID == nil || $0.subjectID == subjectID) }, one = l.filter { Self.same($0.name, file) }
        if !one.isEmpty { return one.count == 1 ? one[0] : one.first { !$0.isDone } ?? one[0] }
        let m = l.map { (NameWords.fits(file, $0.name, lecturer: $0.lecturer ?? ""), $0) }.filter { $0.0 > 0 }.sorted { $0.0 > $1.0 }
        if let best = m.first, m.count == 1 || best.0 > m[1].0 + 0.01 { return best.1 }
        return subjectID == nil ? nil : lectureLike(file)
    }

    /// A lecture of the plan says itself whether it is finished; any other file is finished when he said so, or when all its slides were done.
    func fileMark(_ name: String, subjectID: UUID) -> FileMark {
        let before = pagesDone(of: name, subjectID: subjectID), pages = knownPages(name, subjectID: subjectID)
        var m = FileMark(name: name, pages: pages, before: before, left: Self.left(pages, before: before))
        if let p = lectureOf(name, subjectID: subjectID) { m.done = p.isDone; m.at = p.doneAt; return m }
        for s in sessions where s.subjectID == subjectID {
            let finished: Bool
            if let parts = s.parts { guard let q = parts.first(where: { Self.same($0.name, name) }) else { continue }; finished = q.finished } else { guard Self.same(s.fileName, name) else { continue }; finished = false }
            // what he said about a record later speaks only when it says that the file is finished
            if s.about != nil, !finished { continue }
            if finished || (pages.map { $0 > 0 && before >= $0 } ?? false) { m.done = true; m.at = s.endedAt }
            else if s.isAgain { continue }
            break
        }
        return m
    }

    /// What is known of a file at this moment, together with what was just finished in the sitting that still runs.
    func fileMark(_ name: String, subjectID: UUID, finishedHere: [StudyPart], now: Date = Date()) -> FileMark {
        var m = fileMark(name, subjectID: subjectID)
        if !m.done, finishedHere.contains(where: { Self.same($0.name, name) }) { m.done = true; m.at = now; m.just = true }
        return m
    }

    /// Every file of a subject he may want now: first what is open, in the order of the timetable, then what is finished, the last one first.
    func filesFor(_ subjectID: UUID) -> [FileMark] {
        let plan = plannedLessons(subjectID: subjectID, committeeID: currentCommitteeID)
        var seen = Set(plan.map { $0.name.lowercased() }), out = plan.map { p in var m = fileMark(p.name, subjectID: subjectID); m.lesson = p.id; m.day = p.day; return m }
        for n in recentFiles(for: subjectID, limit: 40) where seen.insert(n.lowercased()).inserted { out.append(fileMark(n, subjectID: subjectID)) }
        return out.filter { !$0.done } + out.enumerated().filter { $0.element.done }.sorted { ($1.element.at ?? .distantPast, $0.offset) < ($0.element.at ?? .distantPast, $1.offset) }.map(\.element)
    }

    /// How often a file was gone through again, and when last. A day counts once, however it was said.
    func revisions(_ name: String, subjectID: UUID, calendar cal: Calendar = AppCalendar.current) -> (times: Int, at: Date?) {
        let p = lectureOf(name, subjectID: subjectID), first = p?.doneAt
        var l = p?.revisedAt ?? []
        for s in sessions where s.subjectID == subjectID && s.isAgain && (first == nil || s.endedAt > first!) {
            if s.parts.map({ $0.contains { Self.same($0.name, name) } }) ?? Self.same(s.fileName, name) { l.append(s.endedAt) }
        }
        return (Set(l.map { cal.startOfDay(for: $0) }).count, l.max())
    }

    /// Everything of a subject you have finished, in this committee and the ones before it: the one not seen for the longest time first.
    func finishedOf(_ subjectID: UUID) -> [FinishedFile] {
        var seen = Set<String>(), out: [FinishedFile] = []
        func take(_ name: String, _ now: Bool) {
            let k = name.lowercased()
            guard !k.isEmpty, seen.insert(k).inserted else { return }
            let m = fileMark(name, subjectID: subjectID)
            guard m.done else { return }
            let r = revisions(name, subjectID: subjectID)
            out.append(FinishedFile(name: name, at: m.at, pages: m.pages, times: r.times, last: r.at, seen: max(m.at ?? .distantPast, r.at ?? .distantPast), now: now))
        }
        for p in plannedLessons(subjectID: subjectID, committeeID: currentCommitteeID) { take(p.name, true) }
        let here = Set(sessions.filter { $0.subjectID == subjectID && !$0.isAgain && $0.committeeID == currentCommitteeID }.flatMap(\.fileNames).map { $0.lowercased() })
        for n in recentFiles(for: subjectID, limit: 10_000) { take(n, here.contains(n.lowercased())) }
        for p in lessons where p.subjectID == subjectID && p.counts { take(p.name, false) }
        return out.enumerated().sorted { a, b in
            a.element.now != b.element.now ? a.element.now : (a.element.seen, a.offset) < (b.element.seen, b.offset)
        }.map(\.element)
    }

    /// Everything finished in a subject, up to this very minute.
    func finishedOf(_ subjectID: UUID, finishedHere: [StudyPart], now: Date = Date()) -> [FinishedFile] {
        let l = finishedOf(subjectID), have = Set(l.map { $0.name.lowercased() })
        let extra = finishedHere.filter { !have.contains($0.name.lowercased()) }.map { p in
            let m = fileMark(p.name, subjectID: subjectID, finishedHere: finishedHere, now: now)
            return FinishedFile(name: p.name, at: now, pages: m.pages ?? p.pages, times: 0, last: nil, seen: now, now: true, just: true)
        }
        guard !extra.isEmpty else { return l }
        return (l + extra).enumerated().sorted { a, b in
            a.element.now != b.element.now ? a.element.now : (a.element.seen, a.offset) < (b.element.seen, b.offset)
        }.map(\.element)
    }

    // MARK: Slides of a file, once and for all

    /// How many slides the whole file has: what he said, or what his sessions show.
    func knownPages(_ name: String, subjectID: UUID) -> Int? {
        guard !name.isEmpty else { return nil }
        let l = lessons.filter { $0.subjectID == subjectID && $0.counts && ($0.pages ?? 0) > 0 && Self.same($0.name, name) }
        if let n = (l.first { $0.committeeID == currentCommitteeID } ?? l.last)?.pages ?? filePages[subjectID.uuidString]?[name.lowercased()] ?? pagesSeen(name, subjectID: subjectID), n > 0 { return n }
        // finished, and only what was done of it is known: then that was all of it
        if let q = lectureOf(name, subjectID: subjectID), q.isDone {
            let first = pagesDone(of: name, subjectID: subjectID, first: true)
            if first > 0 { return first }
            let n = pagesDone(of: name, subjectID: subjectID)
            return n > 0 ? n : nil
        }
        return nil
    }

    /// `first`: without what was only gone over again.
    func pagesDone(of name: String, subjectID: UUID, first: Bool) -> Int {
        sessions.filter { $0.subjectID == subjectID && $0.source != .forest && !(first && $0.isAgain) }.reduce(0) { sum, s in
            if s.about != nil, let p = s.parts { return sum + p.filter { Self.same($0.name, name) }.reduce(0) { $0 + ($1.done ?? 0) } }
            return s.parts == nil ? sum + (Self.same(s.fileName, name) ? s.pagesDone ?? 0 : 0) : sum + (s.share(of: name)?.pages ?? 0)
        }
    }

    /// From his sessions. The second time a file was on, he may have written all its slides, or only those that were left.
    func pagesSeen(_ name: String, subjectID: UUID) -> Int? {
        var all: Int?, before = 0
        for s in sessions.reversed() where s.subjectID == subjectID && s.source != .forest {
            let pages: Int?, done: Int?
            if let parts = s.parts { guard let q = parts.first(where: { Self.same($0.name, name) }) else { continue }; pages = q.pages; done = q.done } else { guard Self.same(s.fileName, name) else { continue }; pages = s.pagesPlanned; done = s.pagesDone }
            if let p = pages, p > 0, p != all, !(all != nil && p == all! - before) { all = max(all ?? 0, p) }
            if let d = done, d > 0 { before += d; if let a = all, d > a { all = d } }
        }
        return all
    }

    /// "This one has 23 slides" is said once. A lecture of the plan keeps it itself, any other file has its line in a list; both go over to the laptop.
    func setPages(_ name: String, subjectID: UUID, _ n: Int?) {
        let x = name.trimmed
        guard !x.isEmpty, let n, n > 0 else { return }
        if var p = lectureOf(x, subjectID: subjectID) { if p.pages != n { p.pages = n; updateLesson(p) }; return }
        takePages(subjectID.uuidString, [x.lowercased(): n])
    }
    /// 0: that word was taken back.
    func takePages(_ subject: String, _ list: [String: Int]) {
        var now = filePages[subject] ?? [:], lines: [LedgerLine] = []
        for (k, v) in list where !k.isEmpty && k.count <= 300 && (v > 0 ? now[k] != v : now[k] != nil) {
            now[k] = v > 0 ? v : nil
            lines.append(LedgerLine(pages: FilePages(subject: subject, name: k, n: max(0, v))))
        }
        guard !lines.isEmpty else { return }
        filePages[subject] = now
        appendLines(lines)
        save()
    }

    /// A file as it goes onto the clock: `pages` is what is left of it.
    func partFor(_ name: String, subjectID: UUID, pages: Int? = nil) -> StudyPart {
        StudyPart(name: name, pages: Self.left(pages ?? knownPages(name, subjectID: subjectID), before: pagesDone(of: name, subjectID: subjectID)))
    }

    /// A file as it goes onto the clock. What is finished already goes there as revision, whole and by itself.
    func partOf(_ name: String, subjectID: UUID, pages: Int? = nil, finishedHere: [StudyPart] = []) -> StudyPart {
        if fileMark(name, subjectID: subjectID, finishedHere: finishedHere).done {
            return StudyPart(name: name, pages: pages ?? knownPages(name, subjectID: subjectID), again: true)
        }
        return partFor(name, subjectID: subjectID, pages: pages)
    }

    // MARK: Slides of a day

    func slidesByDay(calendar: Calendar = AppCalendar.current) -> [Date: Int] {
        if let c = slidesCache, c.count == sessions.count { return c.days }
        var out: [Date: Int] = [:]
        for s in sessions { let n = s.slidesStudied; if n != 0 { out[calendar.startOfDay(for: s.endedAt), default: 0] += n } }
        slidesCache = (sessions.count, out)
        return out
    }
    func slides(on day: Date, calendar: Calendar = AppCalendar.current) -> Int { slidesByDay(calendar: calendar)[calendar.startOfDay(for: day)] ?? 0 }

    // MARK: Which day counts

    private func counts(_ d: Date, _ rule: StreakRule, _ time: [Date: Double], _ slides: [Date: Int]) -> Bool {
        let a = (time[d] ?? 0) >= rule.seconds, b = (slides[d] ?? 0) >= rule.slides
        switch rule.kind { case .time: return a; case .slides: return b; case .both: return a && b; case .either: return a || b }
    }
    func dayCounts(_ day: Date, rule: StreakRule) -> Bool { counts(AppCalendar.current.startOfDay(for: day), rule, daySeconds(), slidesByDay()) }

    /// Days in a row, ending today, or yesterday as long as today is not there yet.
    func streak(rule: StreakRule, now: Date = Date(), calendar cal: Calendar = AppCalendar.current) -> Int {
        let time = daySeconds(calendar: cal), slides = slidesByDay(calendar: cal)
        var day = cal.startOfDay(for: now), n = 0
        if !counts(day, rule, time, slides) { day = cal.date(byAdding: .day, value: -1, to: day)! }
        while true {
            if counts(day, rule, time, slides) { n += 1 } else if !rule.isOff(day, calendar: cal) { break }
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return n
    }
    func longestRun(rule: StreakRule, calendar cal: Calendar = AppCalendar.current) -> Int {
        let time = daySeconds(calendar: cal), slides = slidesByDay(calendar: cal)
        var best = 0, n = 0, last: Date?
        for d in Set(time.keys).union(slides.keys).sorted() where counts(d, rule, time, slides) {
            var next = last.map { cal.date(byAdding: .day, value: 1, to: $0)! }
            while let x = next, x < d, rule.isOff(x, calendar: cal) { next = cal.date(byAdding: .day, value: 1, to: x)! }
            n = next == d ? n + 1 : 1
            last = d
            best = max(best, n)
        }
        return best
    }
    func streakToday(rule: StreakRule, now: Date = Date(), calendar cal: Calendar = AppCalendar.current) -> StreakDay {
        let d = cal.startOfDay(for: now), time = daySeconds(calendar: cal), slides = slidesByDay(calendar: cal), s = time[d] ?? 0, n = slides[d] ?? 0
        let a = min(1, s / rule.seconds), b = min(1, Double(n) / Double(rule.slides)), done = counts(d, rule, time, slides)
        let share: Double
        switch rule.kind { case .time: share = a; case .slides: share = b; case .both: share = (a + b) / 2; case .either: share = max(a, b) }
        return StreakDay(seconds: s, slides: n, done: done, share: done ? 1 : share, needsSeconds: rule.kind == .slides ? 0 : max(0, rule.seconds - s), needsSlides: rule.kind == .time ? 0 : max(0, rule.slides - n))
    }

    // MARK: The heatmap

    /// Each day's subject with the most study time in it.
    func dayTops(calendar cal: Calendar = AppCalendar.current) -> [Date: UUID] {
        var m: [Date: [UUID: Double]] = [:]
        for (h, by) in hourBuckets(calendar: cal) { for (id, v) in by { m[cal.startOfDay(for: h), default: [:]][id, default: 0] += v } }
        return m.compactMapValues { x in x.max { a, b in (a.value, b.key.uuidString) < (b.value, a.key.uuidString) }.flatMap { $0.value > 0 ? $0.key : nil } }
    }
}

/// "This file has 23 slides", as it stands in the journal.
struct FilePages: Codable, Hashable { var subject: String, name: String, n: Int }
