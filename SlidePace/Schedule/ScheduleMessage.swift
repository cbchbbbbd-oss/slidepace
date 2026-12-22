import Foundation

/// A lecture as the message reader sees it (taken from the lessons already in the app).
struct ScheduledItem: Equatable {
    var id: UUID
    var title: String
    var subject: String
    var lecturer: String?
    var day: String?
    var start: String?
    var end: String?
    var done = false
}

/// One thing a group message changes. Nothing is applied until you accept it.
struct ScheduleChange: Identifiable, Equatable {
    enum Kind: Equatable {
        case cancel
        /// nil day = postponed, date not known yet
        case move(day: String?, start: String?, end: String?)
        case online(Bool)
        case add(day: String?, start: String?, end: String?, subject: String, title: String, lecturer: String?)
        case exam(day: String, start: String?)
    }
    var id = UUID()
    var kind: Kind
    /// The lectures it touches (each can be left out).
    var items: [UUID] = []
    /// The part of the message it came from.
    var source: String
    /// The message didn't name the lecture exactly; this is the most likely one.
    var guessed = false
    static func == (a: ScheduleChange, b: ScheduleChange) -> Bool { a.kind == b.kind && a.items == b.items && a.guessed == b.guessed }
}

/// Understands "the schedule changed" messages from the class group, in Arabic, English or Turkish. No internet needed.
struct ScheduleMessage {
    let today: String
    let items: [ScheduledItem]

    private enum Op { case cancel, move, add, online, inPerson, exam }

    // folded word lists (see ScheduleDates.fold)
    private static let cancelWords = ["الغ", "ملغ", "تلغ", "يلغ", "كنسل", "تكنسل", "مافي", "ما في", "ما فيه", "مافيه", "ماكو", "لن تكون", "لا يوجد", "لا توجد", "ما راح يكون", "cancel", "will not be held", "won't be", "wont be", "no lecture", "no class", "not take place", "iptal", "yapilmayacak"]
    private static let moveWords = ["تاجل", "تتاجل", "موجل", "تاجيل", "اجلو", "اجلت", "انتقل", "تنتقل", "انتقال", "نقل", "تنقل", "اتنقل", "تغير", "تغيير", "تعدل", "تعديل", "صار", "صارت", "تصير", "بيصير", "بتصير", "قدمو", "تقدم", "تبكير", "postpon", "reschedul", "moved", "move to", "shift", "delay", "changed", "change to", "will be on ", "will be held", "instead", "ertelen", "alindi", "tasindi", "degisti"]
    private static let addWords = ["اضاف", "انضاف", "اضيف", "زاد", "زياده", "تعويض", "extra", "additional", "added", "add ", "make-up", "makeup", "make up", "compensat", "new lecture", "eklen", "telafi"]
    private static let onlineWords = ["اونلاين", "اون لاين", "عن بعد", "on-line", "online", "on line", "zoom", "زوم", "teams", "تيمز", "cevrimici"]
    private static let faceWords = ["حضوري", "face to face", "face-to-face", "in person", "in-person", "yuz yuze"]
    private static let examWords = ["امتحان", "الامتحان", "اختبار", "الاختبار", "exam", "sinav"]
    private static let allWords = ["كل ", "كلها", "جميع", "دوام", "all ", "every", "whole day", "tum ", "butun"]

    static func has(_ s: String, _ words: [String]) -> Bool { words.contains { s.contains($0) } }

    func read(_ message: String) -> [ScheduleChange] {
        var out: [ScheduleChange] = []
        var carried: (day: String?, op: Op?, subject: MedSubject?) = (nil, nil, nil)
        for part in ScheduleMessage.sentences(message) {
            let f = ScheduleDates.fold(part)
            guard f.contains(where: \.isLetter) || f.contains(where: \.isNumber) else { continue }
            let days = mentionedDays(f), times = ScheduleDates.times(in: f), subjects = MedSubject.mentioned(in: f)
            var ops = operations(f)
            // a heading such as "Tuesday 22 December:" sets the day for the lines under it
            if ops.isEmpty && times.isEmpty && subjects.isEmpty && titleMatches(f).isEmpty && lecturers(f).isEmpty {
                if let d = days.first { carried.day = d.day }
                continue
            }
            if ops.isEmpty, let c = carried.op, !subjects.isEmpty || !titleMatches(f).isEmpty { ops = [c] }
            if ops.isEmpty && !days.isEmpty && (!subjects.isEmpty || !titleMatches(f).isEmpty) && has(f, ["بدل", "instead", "->", "→", "الي", "ل ", " to "]) { ops = [.move] }
            guard !ops.isEmpty else { continue }
            let made = change(part: part, f: f, ops: ops, days: days, times: times, subjects: subjects, headingDay: carried.day)
            if ops.contains(.cancel) || ops.contains(.move) || ops.contains(.online) { carried.op = made.isEmpty ? ops.first : nil }
            out += made
        }
        // the same change said twice (Arabic then English) counts once
        var kept: [ScheduleChange] = []
        for c in out where !kept.contains(where: { $0.kind == c.kind && Set($0.items) == Set(c.items) }) { kept.append(c) }
        return kept
    }

    private func has(_ s: String, _ w: [String]) -> Bool { ScheduleMessage.has(s, w) }

    static func sentences(_ m: String) -> [String] {
        var parts: [String] = []
        for line in m.components(separatedBy: .newlines) {
            // full stops end a sentence, but not in "08.30" or "Dr."
            let l = line.replacingOccurrences(of: "(?<=[\\p{L}\\d)])\\.(?=\\s+\\p{L})(?<!\\b(Dr|dr|Prof|prof|Doc|Assoc|Assist|Lec|vs)\\.)", with: "\u{1}", options: .regularExpression)
                .replacingOccurrences(of: "[؛;!]", with: "\u{1}", options: .regularExpression)
            parts += l.components(separatedBy: "\u{1}")
        }
        var out: [String] = []
        for p in parts {
            // "X cancelled and Y moved to …": two changes in one line
            let f = ScheduleDates.fold(p)
            let verbs = (cancelWords + moveWords + addWords).filter { f.contains($0) }.count
            if verbs >= 2, let r = p.range(of: "(،\\s*و|,?\\s+and\\s+|\\s+و(?=(ال)?\\p{L}{3,}))", options: .regularExpression) {
                let a = String(p[..<r.lowerBound]), b = String(p[r.upperBound...])
                let fa = ScheduleDates.fold(a), fb = ScheduleDates.fold(b)
                if has(fa, cancelWords + moveWords + addWords) && has(fb, cancelWords + moveWords + addWords) { out += [a, b]; continue }
            }
            out.append(p)
        }
        return out.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private func operations(_ f: String) -> [Op] {
        var o: [Op] = []
        if has(f, ScheduleMessage.addWords) { o.append(.add) }
        if has(f, ScheduleMessage.moveWords) { o.append(.move) }
        if has(f, ScheduleMessage.cancelWords) { o.append(.cancel) }
        if has(f, ScheduleMessage.onlineWords) { o.append(.online) }
        if has(f, ScheduleMessage.faceWords) { o.append(.inPerson) }
        if has(f, ScheduleMessage.examWords) { o.append(.exam) }
        return o
    }

    // MARK: Days

    struct Day: Equatable { var day: String; var at: Int; var target: Bool; var source: Bool; var weekdayOnly = false }

    /// Every day in the sentence, in order, with "to …" and "from …" marked.
    func mentionedDays(_ f: String) -> [Day] {
        var found: [(String, Range<Int>)] = ScheduleDates.dates(in: f).compactMap { d in ScheduleDates.resolve(d, schoolYear: nil, today: today).map { ($0, d.range) } }
        let ns = f as NSString
        func words(_ list: [String], _ offset: Int) {
            for w in list {
                var from = 0
                while from < ns.length {
                    let r = ns.range(of: w, range: NSRange(location: from, length: ns.length - from))
                    guard r.location != NSNotFound else { break }
                    from = r.location + r.length
                    let range = r.location..<from
                    let after = from < ns.length ? ns.substring(with: NSRange(location: from, length: 1)) : " "
                    if after.first?.isLetter == true || found.contains(where: { $0.1.overlaps(range) }) { continue }
                    found.append((ScheduleDates.add(offset, to: today), range))
                }
            }
        }
        words(["بعد بكره", "بعد بكرا", "بعد غد", "day after tomorrow", "obur gun"], 2)
        words(["بكره", "بكرا", "باكر", "غدا", "tomorrow", "yarin"], 1)
        words(["اليوم", "today", "tonight", "الليله", "bugun"], 0)
        var bare = Set<Int>()
        for (w, r) in ScheduleDates.weekday(in: f) {
            // a weekday next to a date is the same day
            if found.contains(where: { abs($0.1.lowerBound - r.upperBound) < 8 || abs(r.lowerBound - $0.1.upperBound) < 8 }) { continue }
            var ahead = (w - ScheduleDates.weekday(of: today) + 7) % 7
            let near = ns.substring(with: NSRange(location: max(0, r.lowerBound - 12), length: min(ns.length, r.upperBound + 14) - max(0, r.lowerBound - 12)))
            if has(near, ["الجاي", "القادم", "next", "المقبل"]) && ahead == 0 { ahead = 7 }
            found.append((ScheduleDates.add(ahead, to: today), r))
            if ahead < 7 { bare.insert(r.lowerBound) }
        }
        return found.sorted { $0.1.lowerBound < $1.1.lowerBound }.map { d, r in
            let before = ns.substring(with: NSRange(location: max(0, r.lowerBound - 14), length: r.lowerBound - max(0, r.lowerBound - 14)))
            let b = before.trimmingCharacters(in: .whitespaces)
            let own = ns.substring(with: NSRange(location: r.lowerBound, length: min(2, ns.length - r.lowerBound)))
            let target = ["الي", "الي يوم", "ليوم", "ل يوم", "يوم ال", " to", "to the", "until", "onto", "->", "→", "صارت", "صار", "صارت يوم", "صار يوم", "بيوم", "on", "to be on", "held on", "will be on"].contains { b == $0.trimmingCharacters(in: .whitespaces) || b.hasSuffix(" " + $0.trimmingCharacters(in: .whitespaces)) } || own.hasPrefix("لل") || b.hasSuffix("ليوم") || own.hasPrefix("لي")
            let source = ["من", "من يوم", "from", "from the", "بدل", "بدل يوم", "instead of", "بدال", "حق", "حق يوم", "تبع", "of"].contains { b == $0 || b.hasSuffix(" " + $0) }
            return Day(day: d, at: r.lowerBound, target: target && !source, source: source, weekdayOnly: bare.contains(r.lowerBound))
        }
    }

    // MARK: Which lecture

    private static let noise: Set<String> = ["lecture", "lectures", "lesson", "class", "hour", "hours", "diseases", "disease", "drugs", "system", "and", "the", "for", "with", "from", "will", "been", "has", "have", "was", "are", "treatment", "used", "pathology", "introduction", "today", "tomorrow", "instead", "time", "room", "prof", "assoc", "our", "your", "dear", "students", "that", "this", "held", "change", "changed", "schedule"]

    /// Lectures whose title is (mostly) in the message.
    func titleMatches(_ f: String) -> [ScheduledItem] {
        let words = Set(MedSubject.plain(f).split(separator: " ").map(String.init))
        var best = 0.0, hits: [(ScheduledItem, Double)] = []
        for i in items {
            let plain = MedSubject.plain(i.title)
            let title = plain.split(separator: " ").map(String.init)
            let key = title.filter { $0.count > 3 && !ScheduleMessage.noise.contains($0) }
            guard !key.isEmpty else { continue }
            var n = Double(key.filter { k in words.contains { $0 == k || ($0.count > 5 && k.count > 5 && $0.prefix(5) == k.prefix(5)) } }.count) / Double(key.count)
            if (" " + MedSubject.plain(f) + " ").contains(" " + plain + " ") { n = 2 }
            // "Stomach Diseases II" is not "Stomach Diseases I"
            if n >= 0.6, let last = title.last, ["i", "ii", "iii", "iv", "v", "1", "2", "3"].contains(last) { n += words.contains(last) ? 0.2 : -0.05 }
            guard n >= 0.6 else { continue }
            hits.append((i, n)); best = max(best, n)
        }
        return hits.filter { $0.1 >= best - 0.01 }.map(\.0)
    }

    /// Consonants only, so "ايجريدره" and "Eğridere" look alike.
    static func skeleton(_ s: String) -> String {
        let map: [Character: String] = ["ب": "b", "پ": "b", "p": "b", "ت": "t", "ط": "t", "ث": "t", "ج": "g", "غ": "g", "ق": "k", "ك": "k", "q": "k", "c": "k", "ح": "h", "خ": "h", "ه": "h", "د": "d", "ض": "d", "ذ": "z", "ز": "z", "ظ": "z", "ر": "r", "س": "s", "ص": "s", "ش": "s", "ف": "f", "v": "f", "ل": "l", "م": "m", "ن": "n", "چ": "k", "گ": "g", "ڤ": "f", "j": "g", "x": "k"]
        var out = ""
        for ch in ScheduleDates.fold(s) {
            let c: String
            if let m = map[ch] { c = m } else if "bdfghklmnrstz".contains(ch) { c = String(ch) } else { continue }
            if !out.hasSuffix(c) { out += c }
        }
        // a final ه is only a vowel ("بغداده")
        if out.hasSuffix("h"), let l = ScheduleDates.fold(s).last, l == "ه" { out.removeLast() }
        return out
    }

    /// Lecturers named in the message, by surname, first name after "Dr", or the same sounds in Arabic.
    func lecturers(_ f: String) -> [String] {
        let tokens = f.split(whereSeparator: { !$0.isLetter }).map(String.init)
        let arabic = tokens.enumerated().filter { i, t in t.first.map { $0 >= "\u{0600}" } == true && i > 0 && ["د", "دكتور", "الدكتور", "دكتوره", "الدكتوره", "بروف", "البروف", "دكتورنا", "استاذ"].contains(tokens[i - 1]) }.map { ScheduleMessage.skeleton($0.element) }
        let latin = Set(tokens.map { MedSubject.plain($0) })
        return Array(Set(items.compactMap(\.lecturer))).filter { name in
            let parts = MedSubject.plain(name).split(separator: " ").map(String.init).filter { $0.count > 2 }
            if let last = parts.last, latin.contains(last) { return true }
            if parts.contains(where: { p in p.count > 3 && latin.contains(p) }) && latin.contains(where: { ["dr", "prof", "hoca", "doctor", "assoc"].contains($0) }) { return true }
            return arabic.contains { a in a.count >= 2 && parts.contains { ScheduleMessage.skeleton($0) == a } }
        }.sorted()
    }

    /// The lectures a sentence is about.
    private func pick(_ f: String, subjects: [MedSubject], day: String?) -> (items: [ScheduledItem], guessed: Bool) {
        let open = items.filter { !$0.done }
        let named = titleMatches(f).filter { !$0.done }
        let who = Set(lecturers(f)), keys = Set(subjects.map(\.key))
        func ofSubject(_ l: [ScheduledItem]) -> [ScheduledItem] { keys.isEmpty ? l : l.filter { keys.contains(MedSubject.key(for: $0.subject)) } }
        func ofLecturer(_ l: [ScheduledItem]) -> [ScheduledItem] { who.isEmpty ? l : l.filter { $0.lecturer.map(who.contains) ?? false } }
        if !named.isEmpty {
            let onDay = named.filter { day == nil || $0.day == day }
            return (onDay.isEmpty ? named : onDay, false)
        }
        if !keys.isEmpty || !who.isEmpty {
            var l = ofLecturer(ofSubject(open))
            if l.isEmpty { l = who.isEmpty ? ofSubject(open) : ofLecturer(open) }
            if let day { let d = l.filter { $0.day == day }; return (d, false) }
            // no day given: the next day that has it
            let next = l.compactMap(\.day).filter { $0 >= today }.min()
            return (l.filter { $0.day == next && next != nil }, true)
        }
        if let day, has(f + " ", ScheduleMessage.allWords) || has(f, ["محاضرات", "lectures", "classes", "dersler", "محاضره اليوم", "المحاضره"]) { return (open.filter { $0.day == day }, !has(f + " ", ScheduleMessage.allWords)) }
        return ([], true)
    }

    // MARK: Putting it together

    private func change(part: String, f: String, ops: [Op], days: [Day], times: [ScheduleDates.Time], subjects: [MedSubject], headingDay: String?) -> [ScheduleChange] {
        let newTime = times.last
        func end(_ t: ScheduleDates.Time?) -> String? { t.flatMap { $0.end ?? ScheduleDates.clock(ScheduleDates.minutes($0.start) + 50) } }
        let named = !titleMatches(f).isEmpty || !lecturers(f).isEmpty

        // the exam itself
        if ops.contains(.exam), !named, subjects.isEmpty || has(f, ["committee", "الكوميتي", "كوميتي", "اللجنه"]), let d = days.last {
            return [ScheduleChange(kind: .exam(day: d.day, start: newTime?.start), source: part)]
        }

        if ops.contains(.add), !(ops.contains(.move) && days.count > 1) {
            let day = days.last?.day ?? headingDay
            let subject = subjects.first.map { s in items.first { MedSubject.key(for: $0.subject) == s.key }?.subject ?? s.name } ?? lecturers(f).first.flatMap { n in items.first { $0.lecturer == n }?.subject } ?? ""
            var title = ScheduleMessage.quoted(part) ?? ""
            let who = lecturers(f).first
            if title.isEmpty { title = subject.isEmpty ? "Extra lecture" : "\(subject) – extra lecture" }
            guard day != nil || !subject.isEmpty else { return [] }
            return [ScheduleChange(kind: .add(day: day, start: newTime?.start, end: end(newTime), subject: subject, title: title, lecturer: who), source: part, guessed: day == nil || ScheduleMessage.quoted(part) == nil)]
        }

        if ops.contains(.cancel), !(ops.contains(.move) && days.contains { $0.target }) {
            let day = days.first { !$0.target }?.day ?? days.first?.day ?? headingDay
            let p = pick(f, subjects: subjects, day: day)
            if !p.items.isEmpty { return [ScheduleChange(kind: .cancel, items: p.items.map(\.id), source: part, guessed: p.guessed)] }
            // "no lectures tomorrow"
            if let day, subjects.isEmpty, !named { let l = items.filter { $0.day == day && !$0.done }; return l.isEmpty ? [] : [ScheduleChange(kind: .cancel, items: l.map(\.id), source: part)] }
            return []
        }

        if ops.contains(.move) || (ops.contains(.cancel) && days.contains { $0.target }) {
            var source: String?, target: String?
            if days.count >= 2 {
                target = days.last { $0.target }?.day ?? days.last { !$0.source }?.day
                source = days.first { $0.source }?.day ?? days.first { $0.day != target }?.day
            } else if let d = days.first {
                if d.target { target = d.day } else if d.source { source = d.day } else {
                    // "the pathology lecture today is postponed" or "pathology is now Thursday"
                    let there = pick(f, subjects: subjects, day: d.day).items
                    if there.isEmpty { target = d.day } else { source = d.day }
                }
            } else { source = headingDay }
            var p = pick(f, subjects: subjects, day: source)
            // "Monday's lecture" written on Tuesday is about yesterday
            if p.items.isEmpty, let s = source, days.contains(where: { $0.day == s && $0.weekdayOnly }) {
                let before = pick(f, subjects: subjects, day: ScheduleDates.add(-7, to: s))
                if !before.items.isEmpty { p = before; source = ScheduleDates.add(-7, to: s) }
            }
            if p.items.isEmpty, source != nil { p = pick(f, subjects: subjects, day: nil); p.guessed = true }
            guard !p.items.isEmpty else { return [] }
            let start = newTime?.start
            // a bare weekday means the one in the lecture's own week, or the next one when it is pushed back
            if let t = target, days.contains(where: { $0.day == t && $0.weekdayOnly }), let from = p.items.compactMap(\.day).min() {
                let wanted = ScheduleDates.weekday(of: t), monday = ScheduleDates.add(-((ScheduleDates.weekday(of: from) + 5) % 7), to: from)
                var d = ScheduleDates.add((wanted + 5) % 7, to: monday)
                let later = has(f, ["تاجل", "اجل", "موجل", "تاجيل", "postpon", "delay", "ertelen"])
                while d < today || (later && d <= from) { d = ScheduleDates.add(7, to: d) }
                target = d
            }
            // only the hour changes
            if target == nil && start != nil { target = source ?? p.items.first?.day }
            if start != nil && p.items.count > 1 {
                // several lectures move together and keep their order
                return p.items.sorted { ($0.day ?? "", $0.start ?? "") < ($1.day ?? "", $1.start ?? "") }.enumerated().map { n, i in
                    let s = ScheduleDates.minutes(start!) + n * 60
                    return ScheduleChange(kind: .move(day: target, start: ScheduleDates.clock(s), end: ScheduleDates.clock(s + 50)), items: [i.id], source: part, guessed: p.guessed)
                }
            }
            return [ScheduleChange(kind: .move(day: target, start: start, end: end(newTime)), items: p.items.map(\.id), source: part, guessed: p.guessed)]
        }

        if ops.contains(.online) || ops.contains(.inPerson) {
            let p = pick(f, subjects: subjects, day: days.first?.day ?? headingDay)
            return p.items.isEmpty ? [] : [ScheduleChange(kind: .online(!ops.contains(.inPerson)), items: p.items.map(\.id), source: part, guessed: p.guessed)]
        }
        return []
    }

    /// The lecture's name when the message writes it in quotes, brackets or after a colon.
    static func quoted(_ s: String) -> String? {
        for p in ["[\"“”«»']([^\"“”«»']{4,90})[\"“”«»']", "\\(([A-Za-z][^()]{5,90})\\)", ":\\s*([A-Za-z][^:.،,()]{5,90})\\s*$"] {
            if let r = s.range(of: p, options: .regularExpression) {
                let t = s[r].trimmingCharacters(in: CharacterSet(charactersIn: " \"“”«»'():"))
                if ScheduleDates.times(in: ScheduleDates.fold(t)).isEmpty && ScheduleDates.dates(in: ScheduleDates.fold(t)).isEmpty { return t }
            }
        }
        return nil
    }
}
