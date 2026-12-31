import Foundation
import UIKit
import UserNotifications

/// A month as a book. Every week of it is a chapter, from Monday to Sunday, cut where the month begins and ends.
struct MonthBook: Identifiable, Hashable {
    let year: Int
    let month: Int

    /// The first book there is. Nothing before it is ever looked at.
    static let first = MonthBook(year: 2026, month: 12)
    static var calendar: Calendar { var c = AppCalendar.current; c.firstWeekday = 2; return c }

    init(year: Int, month: Int) { self.year = year; self.month = month }
    init(containing date: Date) {
        let c = Self.calendar.dateComponents([.year, .month], from: date)
        self.init(year: c.year ?? 2026, month: c.month ?? 12)
    }
    init?(id: String) {
        let p = id.split(separator: "-").compactMap { Int($0) }
        guard p.count == 2, (2026...2999).contains(p[0]), (1...12).contains(p[1]) else { return nil }
        self.init(year: p[0], month: p[1])
    }

    /// "2026-12"
    var id: String { String(format: "%04d-%02d", year, month) }
    var start: Date { Self.calendar.date(from: DateComponents(year: year, month: month, day: 1))! }
    var end: Date { next.start }
    var interval: DateInterval { DateInterval(start: start, end: end) }
    var next: MonthBook { month == 12 ? MonthBook(year: year + 1, month: 1) : MonthBook(year: year, month: month + 1) }
    var previous: MonthBook { month == 1 ? MonthBook(year: year - 1, month: 12) : MonthBook(year: year, month: month - 1) }
    /// 1 for December 2026.
    var volume: Int { (year - Self.first.year) * 12 + month - Self.first.month + 1 }

    /// The weeks of it.
    var chapters: [DateInterval] {
        let cal = Self.calendar, last = end
        var out: [DateInterval] = [], t = start
        while t < last {
            let to = min(cal.dateInterval(of: .weekOfYear, for: t)?.end ?? last, last)
            out.append(DateInterval(start: t, end: to))
            t = to
        }
        return out
    }
    /// Which chapter a moment belongs to, counted from 1.
    func chapter(at date: Date) -> Int? { chapters.firstIndex { date >= $0.start && date < $0.end }.map { $0 + 1 } }

    /// Every book up to the one that is being written now.
    static func all(now: Date = Date()) -> [MonthBook] {
        var out: [MonthBook] = [], b = first
        while b.start <= now, out.count < 600 { out.append(b); b = b.next }
        return out
    }

    // MARK: What it is called

    struct Entry: Decodable {
        var key: String, en: String, cloth: String, spot: String, seal: String
        var line: [String: String]
    }
    static let entries: [String: Entry] = {
        guard let u = Bundle.main.url(forResource: "names", withExtension: "json", subdirectory: "Library"), let d = try? Data(contentsOf: u), let l = try? JSONDecoder().decode([Entry].self, from: d) else { return [:] }
        return Dictionary(l.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
    }()
    /// Months beyond the list are named after an earlier one of the same month.
    var entry: Entry? { Self.entries[id] ?? stride(from: year, through: 2026, by: -1).lazy.compactMap { Self.entries[MonthBook(year: $0, month: month).id] }.first }
    /// The books carry English names only, whatever language the app speaks.
    var name: String { entry?.en ?? title }
    /// "December 2026"
    var title: String { Lang.date("LLLL yyyy", start) }

    static func chapterName(_ n: Int) -> String {
        let l = ["Chapter one", "Chapter two", "Chapter three", "Chapter four", "Chapter five", "Chapter six"]
        return Lang.t(l[min(max(n, 1), l.count) - 1])
    }
}

/// What the books are made of, handed over to the pages that draw them (see `library/` in the project).
@MainActor
enum LibraryData {
    /// Everything since the first book, as JSON. `before` is never in it.
    static func json(store: Store, settings: AppSettings, open: String? = nil, gate: String? = nil, now: Date = Date()) -> Data {
        let from = MonthBook.first.start, ms = { (d: Date) in Int((d.timeIntervalSince1970 * 1000).rounded()) }
        let sessions = store.sessions.filter { $0.endedAt > from && $0.startedAt < now && $0.activeSeconds >= 1 }
        let used = Set(sessions.map(\.subjectID)).union(store.lessons.filter { ($0.doneAt ?? .distantPast) >= from }.map(\.subjectID))
        let subjects: [[String: Any]] = store.subjects.filter { used.contains($0.id) }.map { s in
            ["id": s.id.uuidString, "name": s.isGeneral ? Lang.t(Subject.generalName) : s.name, "color": hex(s.uiColor), "icon": Art.subject(s)]
        }
        let known = Set(store.subjects.map(\.id))
        // a subject that is not there any more keeps its name
        let gone = Dictionary(sessions.filter { !known.contains($0.subjectID) }.map { ($0.subjectID, $0.shownSubject) }, uniquingKeysWith: { a, _ in a })
            .map { id, name -> [String: Any] in ["id": id.uuidString, "name": name, "color": "#8A7A68", "icon": Art.subject(name)] }
        let list: [[String: Any]] = sessions.map { s in
            var d: [String: Any] = ["id": s.id.uuidString, "s": s.subjectID.uuidString, "a": ms(s.startedAt), "b": ms(max(s.endedAt, s.startedAt.addingTimeInterval(1))), "t": Int(s.activeSeconds.rounded())]
            let finished = Set((s.parts ?? []).filter(\.finished).map { $0.name.lowercased() })
            let files = s.shares.filter { !$0.name.isEmpty || $0.pages != nil }
            if !files.isEmpty { d["f"] = files.map { f -> [Any] in [f.name, Int(f.seconds.rounded()), f.pages.map { $0 as Any } ?? NSNull(), finished.contains(f.name.lowercased()) ? 1 : 0] } }
            if let p = s.pauses { d["p"] = p.map { x -> [Any] in let r = PauseReason.read(x.reason); return [ms(x.start), Int(x.seconds.rounded()), r.map { $0.title as Any } ?? NSNull(), r?.lost == true ? 1 : 0] } }
            if let g = s.sitting { d["g"] = g.id.uuidString }
            let ways = StudyWay.read(s.method).map(\.title)
            if !ways.isEmpty { d["w"] = ways }
            if !s.note.trimmed.isEmpty { d["n"] = s.note.trimmed }
            return d
        }
        let lessons: [[String: Any]] = store.lessons.compactMap { l in
            guard let at = l.doneAt, at >= from, at <= now, !l.dropped, !l.cancelled else { return nil }
            return ["name": l.name, "s": l.subjectID.uuidString, "done": ms(at)]
        }
        let awards: [[String: Any]] = store.achievements.compactMap { a in
            guard a.date >= from, a.date <= now, let i = AchievementInfo.info(a.key), let image = i.image, Art.has(image) else { return nil }
            return ["title": Lang.t(i.title), "icon": image, "at": ms(a.date)]
        }
        var cups: [Date] = []
        for c in store.coffee.sorted(by: { $0.date < $1.date }) where c.date >= from && c.date <= now { if c.delta > 0 { cups.append(contentsOf: Array(repeating: c.date, count: c.delta)) } else { cups.removeLast(min(cups.count, -c.delta)) } }
        var data: [String: Any] = ["v": 1, "lang": Lang.isArabic ? "ar" : "en", "name": settings.ownerName.trimmed, "now": ms(now), "goal": settings.dailyGoalHours * 3600, "style": Art.pixel(settings.artStyle, theme: settings.theme) ? "pixel" : "painted",
                                   "subjects": subjects + gone, "sessions": list, "lessons": lessons, "awards": awards, "coffee": cups.map(ms)]
        if let c = store.currentCommittee, let at = c.examDate, at > now { data["exam"] = ["name": c.name, "at": ms(at)] }
        var all: [String: Any] = ["data": data, "pictures": pictures(now: now), "scenes": scenes(), "calm": UIAccessibility.isReduceMotionEnabled]
        // books he reads, with every time he sat down with them
        data["books"] = store.books.filter(\.onShelf).map { b -> [String: Any] in
            var d: [String: Any] = ["id": b.id.uuidString, "title": b.title, "author": b.author, "added": ms(b.added), "rating": b.rating, "words": b.words]
            if let n = b.pages { d["pages"] = n }
            if let c = b.cloth { d["cloth"] = c }
            if let e = b.emblem { d["emblem"] = e }
            if let r = b.ratio { d["ratio"] = r }
            if let t = b.done { d["done"] = ms(t) }
            for s in BookPictures.Side.allCases { if let p = BookPictures.path(b, s) { d[s.rawValue] = p } }
            d["r"] = store.readings(of: b.id).filter { $0.startedAt < now }.map { r -> [Any] in [ms(r.startedAt), ms(max(r.endedAt, r.startedAt.addingTimeInterval(1))), Int(r.seconds.rounded()), r.from.map { $0 as Any } ?? NSNull(), r.to.map { $0 as Any } ?? NSNull(), r.note] }
            return d
        }
        // what he has won stands beside the months, also what he won before there were books
        data["things"] = store.achievements.compactMap { a -> [String: Any]? in
            guard a.date <= now, let i = AchievementInfo.info(a.key), let image = i.image, Art.has(image) else { return nil }
            return ["key": a.key, "title": Lang.t(i.title), "icon": image, "at": ms(a.date)]
        }
        all["data"] = data
        all["places"] = settings.shelf.mapValues(\.json)
        if let gate { all["gate"] = gate }
        if open == LibraryBell.addBook { all["add"] = true; all["side"] = 1 } else if let open { all["open"] = open; if UUID(uuidString: open) != nil { all["side"] = 1 } }
        return (try? JSONSerialization.data(withJSONObject: all)) ?? Data("{}".utf8)
    }

    static func hex(_ c: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        c.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getRed(&r, green: &g, blue: &b, alpha: nil)
        return String(format: "#%02x%02x%02x", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    // MARK: Pictures

    /// Until a month has a cover of its own it borrows a world that suits it. The first that the app has.
    private static let borrowed: [Int: [String]] = [
        1: ["cabin", "expedition", "valley", "nord"], 2: ["jeddah", "village", "gate", "midnight-blue"], 3: ["sakura", "meadow", "rose-pine"], 4: ["meadow", "falls", "grove", "midnight-green"], 5: ["mills", "valley", "gold"],
        6: ["evening", "sunroom", "rays", "ember"], 7: ["reef", "voyage", "harbour", "tokyo-night"], 8: ["dusk", "dune", "earthrise", "ember"], 9: ["river", "fisher", "catppuccin"], 10: ["maple", "autumn", "gruvbox", "ember"],
        11: ["window", "harbour", "voyage", "dracula"], 12: ["cabin", "expedition", "nord", "midnight-blue"],
    ]
    static var coversFolder: URL { coversFolderURL }
    nonisolated static var coversFolderURL: URL { URL.applicationSupportDirectory.appendingPathComponent("Covers", isDirectory: true) }

    /// Your own picture for a month, the one that came with the app, or none.
    static func cover(_ b: MonthBook) -> URL? {
        let own = coversFolder.appendingPathComponent("\(b.id).jpg")
        if FileManager.default.fileExists(atPath: own.path) { return own }
        return Bundle.main.url(forResource: b.id, withExtension: "jpg", subdirectory: "Library/covers")
    }
    static func world(for b: MonthBook) -> String? {
        // two years running never look alike
        let l = (borrowed[b.month] ?? []).filter { worldFile($0) != nil }
        return l.isEmpty ? nil : l[max(0, b.year - 2026) % l.count]
    }
    static func worldFile(_ id: String) -> URL? {
        guard !id.isEmpty, !id.contains("/"), let f = WorldLibrary.folder else { return nil }
        return ["jpg", "png"].map { f.appendingPathComponent("\(id).\($0)") }.first { FileManager.default.fileExists(atPath: $0.path) }
    }
    /// Where the pages find the picture of each month that has begun.
    static func pictures(now: Date = Date()) -> [String: String] {
        var out: [String: String] = [:]
        for b in MonthBook.all(now: now) {
            if let c = cover(b) {
                let stamp = (try? c.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate?.timeIntervalSince1970 ?? 0
                out[b.id] = "covers/\(b.id).jpg?\(Int(stamp))"
            } else if let w = world(for: b), let f = worldFile(w) { out[b.id] = "worlds/\(f.lastPathComponent)" }
        }
        return out
    }
    /// Views for the newspaper and the chapters.
    static func scenes() -> [String] {
        ["maple", "jeddah", "village", "cabin", "mills", "meadow", "river", "harbour", "valley", "falls", "voyage", "expedition", "fisher", "gate"].compactMap { worldFile($0).map { "worlds/\($0.lastPathComponent)" } }
    }

    /// Keeps a picture you chose as the cover of a month, upright and no larger than it needs to be. nil: back to the one of the app.
    static func setCover(_ image: UIImage?, for b: MonthBook) throws {
        let file = coversFolder.appendingPathComponent("\(b.id).jpg")
        guard let image else { try? FileManager.default.removeItem(at: file); return }
        let most: CGFloat = 1700, k = min(1, most / max(image.size.width, image.size.height) / image.scale), size = CGSize(width: (image.size.width * image.scale * k).rounded(), height: (image.size.height * image.scale * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let data = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.9) { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        try FileManager.default.createDirectory(at: coversFolder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}

/// Rings when a chapter is written (Monday morning), and when a book is finished and the next one begins (the first of the month).
@MainActor
final class LibraryBell: ObservableObject {
    static let shared = LibraryBell()
    nonisolated static let prefix = "slidepace.library."

    /// The library is asked for: the book to take from the shelf (a month, or a book he reads), "" for the shelf itself, or the card of a new book.
    @Published var open: String?
    /// The same, as soon as the study screen is gone.
    var after: String?
    nonisolated static let addBook = "add"

    struct Ring: Equatable { var id: String; var date: Date; var title: String; var body: String; var book: String }

    /// The next ones, with real numbers in them. They are written anew each time you leave the app.
    static func rings(store: Store, settings: AppSettings, now: Date = Date()) -> [Ring] {
        guard settings.reviewOn else { return [] }
        let cal = MonthBook.calendar, on = MonthBook(containing: now), name = settings.ownerName.trimmed
        var out: [Ring] = []
        for b in [on.previous, on] where b.volume >= 1 {
            let parts = b.chapters
            for (i, c) in parts.enumerated() {
                let last = i == parts.count - 1, id = last ? b.id : "\(b.id)/\(i + 1)"
                // told in the morning after it ended; the one that ended today is still to be told
                guard !settings.readBooks.contains(id), let date = cal.date(bySettingHour: settings.reviewHour, minute: 0, second: 0, of: c.end.addingTimeInterval(60)), date > now, c.start <= now else { continue }
                let about = last ? b.interval : c, t = tale(store: store, about, now: now)
                guard t.seconds >= 600 else { continue }
                let title = last ? Lang.f("“%@” is finished", b.name) : Lang.f("%@ is written", MonthBook.chapterName(i + 1))
                let more = last ? Lang.f("“%@” begins today.", b.next.name) : Lang.f("Read it in “%@”.", b.name)
                out.append(Ring(id: prefix + id, date: date, title: name.isEmpty ? title : Lang.f("%@, %@", name, last ? title : Lang.lowered(title)), body: [t.line, more].joined(separator: " "), book: b.id))
            }
        }
        return out
    }

    /// "31h 40m, most of it Pathology. Tuesday was the best day."
    static func tale(store: Store, _ i: DateInterval, now: Date = Date()) -> (seconds: Double, line: String) {
        let cal = AppCalendar.current
        var days: [Date: Double] = [:], by: [UUID: Double] = [:], names: [UUID: String] = [:]
        for s in store.sessions(overlapping: i) {
            names[s.subjectID] = s.shownSubject
            s.spread(by: .hour, calendar: cal) { t, sec in
                guard t >= i.start, t < i.end else { return }
                days[cal.startOfDay(for: t), default: 0] += sec
                by[s.subjectID, default: 0] += sec
            }
        }
        let all = by.values.reduce(0, +)
        guard all >= 60, let top = by.max(by: { $0.value < $1.value }) else { return (all, "") }
        var t = [by.count > 1 ? Lang.f("%@, most of it %@.", Fmt.duration(all), names[top.key] ?? "") : Lang.f("%@ of study.", Fmt.duration(all))]
        if days.filter({ $0.value >= 60 }).count > 1, let b = days.max(by: { $0.value < $1.value }) { t.append(Lang.f("%@ was the best day.", i.duration > 8 * 86400 ? Lang.date("d MMMM", b.key) : Lang.date("EEEE", b.key))) }
        return (all, t.joined(separator: " "))
    }

    static func schedule(store: Store, settings: AppSettings, now: Date = Date()) {
        guard !LaunchOptions.isUnitTest, !LaunchOptions.isUITest else { return }
        let center = UNUserNotificationCenter.current(), on = MonthBook(containing: now)
        center.removePendingNotificationRequests(withIdentifiers: [on.previous, on, on.next].flatMap { b in [prefix + b.id] + (1...6).map { "\(prefix)\(b.id)/\($0)" } })
        guard settings.notices == .all else { return }
        for r in rings(store: store, settings: settings, now: now) {
            let n = UNMutableNotificationContent()
            n.title = r.title
            n.body = r.body
            n.sound = .default
            n.userInfo = ["book": r.book]
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: r.date)
            center.add(UNNotificationRequest(identifier: r.id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }

    static func opened(_ response: UNNotificationResponse) async {
        guard response.notification.request.identifier.hasPrefix(prefix), response.actionIdentifier == UNNotificationDefaultActionIdentifier, let id = response.notification.request.content.userInfo["book"] as? String, MonthBook(id: id) != nil else { return }
        shared.open = id
    }

    /// A chapter or a book that was finished in the last days and that you haven't opened: its book, and which chapter (nil: all of it).
    static func fresh(store: Store, settings: AppSettings, now: Date = Date()) -> (book: MonthBook, chapter: Int?, line: String)? {
        let on = MonthBook(containing: now)
        for b in [on.previous, on] where b.volume >= 1 {
            for (i, c) in b.chapters.enumerated().reversed() where c.end <= now && now.timeIntervalSince(c.end) < 5 * 86400 {
                let last = c.end == b.end, id = last ? b.id : "\(b.id)/\(i + 1)"
                guard !settings.readBooks.contains(id) else { continue }
                let t = tale(store: store, last ? b.interval : c, now: now)
                if t.seconds >= 600 { return (b, last ? nil : i + 1, t.line) }
            }
        }
        return nil
    }
    /// He has seen this chapter. The last one stands for the whole book.
    static func read(_ key: String, chapter: Int, settings: AppSettings, now: Date = Date()) {
        guard let b = MonthBook(id: key), chapter >= 1 else { return }
        let l = b.chapters
        for (i, c) in l.enumerated() where i < chapter && c.end <= now { settings.readBooks.insert(i == l.count - 1 ? b.id : "\(b.id)/\(i + 1)") }
    }
}

/// How the library is entered: through its doors, lamp by lamp, the first time in a day; after that they already stand ajar.
enum LibraryGate {
    private static let key = "libraryGateDay"
    @MainActor static func next(now: Date = Date(), defaults: UserDefaults = .standard) -> String {
        if LaunchOptions.isUITest && !LaunchOptions.arguments.contains("-libraryGate") { return "none" }
        let day = AppSettings.dayStamp(now), first = defaults.string(forKey: key) != day
        defaults.set(day, forKey: key)
        return first ? "gate" : "ajar"
    }
}

extension Lang {
    /// "Your week" → "your week", inside a sentence.
    static func lowered(_ s: String) -> String { isArabic ? s : s.prefix(1).lowercased() + s.dropFirst() }
    /// Dates in a fixed order, day first, as books write them.
    static func date(_ pattern: String, _ d: Date) -> String {
        let f = DateFormatter()
        f.calendar = AppCalendar.current
        f.timeZone = .current
        f.locale = locale
        f.dateFormat = isArabic ? pattern.replacingOccurrences(of: ", ", with: " ") : pattern
        return f.string(from: d)
    }
}
