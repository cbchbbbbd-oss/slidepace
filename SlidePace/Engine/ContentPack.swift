import SwiftUI
import UIKit

/// Extra achievements, timed challenges, quotes and artwork that arrive without a new version of the app.
/// They come from a folder named SlidePace-content inside your backup folder (or from a link set in Settings):
/// a content.json file plus the pictures it names.
struct ContentPack: Codable, Equatable {
    var version = 1
    var quotes: [String]? = nil
    var achievements: [Goal]? = nil
    var challenges: [Goal]? = nil
    /// Pictures inside the file itself: file name → base64 PNG/JPEG. One file carries everything.
    var images: [String: String]? = nil

    init(version: Int = 1, quotes: [String]? = nil, achievements: [Goal]? = nil, challenges: [Goal]? = nil, images: [String: String]? = nil) {
        self.version = version; self.quotes = quotes; self.achievements = achievements; self.challenges = challenges; self.images = images
    }

    /// Every field is optional, so a hand-written file with only some of them still works.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        quotes = try c.decodeIfPresent([String].self, forKey: .quotes)
        achievements = try c.decodeIfPresent([Goal].self, forKey: .achievements)
        challenges = try c.decodeIfPresent([Goal].self, forKey: .challenges)
        images = try c.decodeIfPresent([String: String].self, forKey: .images)
    }

    /// One achievement or challenge: reach `target` on `metric`, optionally for one subject and between two dates.
    struct Goal: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var detail: String? = nil
        var title_ar: String? = nil
        var detail_ar: String? = nil
        /// A picture in the content folder (e.g. "rocket.png"), or one of the app's own (e.g. "PixelFlame").
        var image: String? = nil
        var metric: String
        var target: Double
        var subject: String? = nil
        /// yyyy-MM-dd. Only study inside these dates counts; a challenge shows on Home while it's running.
        var from: String? = nil
        var to: String? = nil

        var localizedTitle: String { Lang.code == "ar" ? (title_ar ?? title) : title }
        var localizedDetail: String { Lang.code == "ar" ? (detail_ar ?? detail ?? "") : (detail ?? "") }
    }

    static let fileName = "content.json"
    static let folderName = "SlidePace-content"
}

/// What can be measured, for content achievements and challenges.
enum GoalMetric: String, CaseIterable {
    case totalHours, dayHours, weekHours, sessionHours, streakDays, daysStudied, slides, pages
    case coffeeTotal, coffeeDay, lessonsDone, committeesDone, challengesDone
    /// Any session of 10+ minutes that started before this hour (e.g. 6 → before 06:00).
    case startedBeforeHour
    /// Any session of 10+ minutes that started at or after this hour (e.g. 23).
    case startedAfterHour

    static func named(_ s: String) -> GoalMetric? { GoalMetric(rawValue: s) }
}

@MainActor
final class ContentStore: ObservableObject {
    static let shared = ContentStore()

    @Published private(set) var pack = ContentPack()
    @Published private(set) var lastUpdate: Date?
    @Published var status: String?

    nonisolated static var directory: URL {
        Store.defaultDirectory.appendingPathComponent("Content", isDirectory: true)
    }
    private var packURL: URL { ContentStore.directory.appendingPathComponent(ContentPack.fileName) }

    init(load: Bool = true) {
        try? FileManager.default.createDirectory(at: ContentStore.directory, withIntermediateDirectories: true)
        if load, let d = try? Data(contentsOf: packURL), let p = try? JSONDecoder().decode(ContentPack.self, from: d) { pack = p }
    }

    // MARK: Reading a pack

    /// Checks a pack, keeps only what the app understands, and stores it with its pictures.
    @discardableResult
    func install(json: Data, images: [String: Data]) -> Bool {
        guard var p = try? JSONDecoder().decode(ContentPack.self, from: json) else {
            status = Lang.t("The content file could not be read.")
            return false
        }
        func valid(_ g: ContentPack.Goal) -> Bool {
            GoalMetric.named(g.metric) != nil && g.target > 0 && !g.id.trimmed.isEmpty && !g.title.trimmed.isEmpty
        }
        p.achievements = p.achievements?.filter(valid)
        p.challenges = p.challenges?.filter(valid)
        p.quotes = p.quotes?.map(\.trimmed).filter { !$0.isEmpty }
        var images = images
        for (name, b64) in p.images ?? [:] {
            if let d = Data(base64Encoded: b64, options: .ignoreUnknownCharacters) { images[name] = d }
        }
        p.images = nil   // pictures are kept as files, not in the stored pack
        for (name, data) in images where ContentStore.isSafeName(name) && UIImage(data: data) != nil {
            try? data.write(to: ContentStore.directory.appendingPathComponent(name), options: .atomic)
        }
        if let d = try? JSONEncoder().encode(p) { try? d.write(to: packURL, options: .atomic) }
        ContentStore.imageCache.removeAllObjects()
        let changed = p != pack
        pack = p
        lastUpdate = Date()
        let n = (p.achievements?.count ?? 0) + (p.challenges?.count ?? 0)
        status = Lang.f("Content up to date: %@ extra achievements and challenges, %@ quotes", Fmt.num(n), Fmt.num(p.quotes?.count ?? 0))
        return changed
    }

    /// The pack with its pictures inside, for the backup file.
    func packWithImages() -> ContentPack? {
        guard pack != ContentPack() else { return nil }
        var p = pack
        var imgs: [String: String] = [:]
        for name in imageNames {
            if let d = try? Data(contentsOf: ContentStore.directory.appendingPathComponent(name)) { imgs[name] = d.base64EncodedString() }
        }
        p.images = imgs.isEmpty ? nil : imgs
        return p
    }

    /// Installs a content file chosen in Files or opened with SlidePace.
    @discardableResult
    func install(fileAt url: URL) -> Bool {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else {
            status = Lang.t("The content file could not be read.")
            return false
        }
        // pictures named in the file can also sit next to it
        var images: [String: Data] = [:]
        for name in ContentStore.imageNames(in: d) {
            if let img = try? Data(contentsOf: url.deletingLastPathComponent().appendingPathComponent(name)) { images[name] = img }
        }
        install(json: d, images: images)
        return true
    }

    /// Picture names the pack asks for.
    var imageNames: [String] {
        let goals = (pack.achievements ?? []) + (pack.challenges ?? [])
        return goals.compactMap(\.image).filter { UIImage(named: $0) == nil }
    }

    nonisolated static func imageNames(in json: Data) -> [String] {
        guard let p = try? JSONDecoder().decode(ContentPack.self, from: json) else { return [] }
        return ((p.achievements ?? []) + (p.challenges ?? [])).compactMap(\.image).filter(isSafeName)
    }

    /// Only plain file names inside the content folder.
    nonisolated static func isSafeName(_ n: String) -> Bool {
        !n.isEmpty && !n.contains("/") && !n.contains("\\") && !n.hasPrefix(".") && n.count < 120
    }

    /// Reads SlidePace-content/content.json (and its pictures) from the backup folder.
    func update(fromFolder folder: URL) async {
        let dir = folder.appendingPathComponent(ContentPack.folderName, isDirectory: true)
        let result = await Task.detached { () -> (Data, [String: Data])? in
            let ok = folder.startAccessingSecurityScopedResource()
            defer { if ok { folder.stopAccessingSecurityScopedResource() } }
            var json: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: dir.appendingPathComponent(ContentPack.fileName), options: [], error: &err) {
                json = try? Data(contentsOf: $0)
            }
            guard let json else { return nil }
            var images: [String: Data] = [:]
            for name in ContentStore.imageNames(in: json) {
                NSFileCoordinator().coordinate(readingItemAt: dir.appendingPathComponent(name), options: [], error: &err) {
                    if let d = try? Data(contentsOf: $0) { images[name] = d }
                }
            }
            return (json, images)
        }.value
        if let r = result { install(json: r.0, images: r.1) }
    }

    /// Downloads a content.json from a link (pictures are looked up next to it).
    func update(from url: URL, session: URLSession = .shared) async {
        guard url.scheme == "https" || (LaunchOptions.isUITest && url.scheme == "http") else {
            status = Lang.t("Use an https link.")
            return
        }
        do {
            let (json, resp) = try await session.data(from: url)
            guard (resp as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true else {
                status = Lang.t("The content file could not be read.")
                return
            }
            var images: [String: Data] = [:]
            for name in ContentStore.imageNames(in: json) {
                if let (d, _) = try? await session.data(from: url.deletingLastPathComponent().appendingPathComponent(name)) { images[name] = d }
            }
            install(json: json, images: images)
        } catch {
            status = error.localizedDescription
        }
    }

    // MARK: Pictures

    nonisolated(unsafe) static let imageCache = NSCache<NSString, UIImage>()

    /// The app's own artwork, or a picture that came with a content pack.
    nonisolated static func image(named name: String) -> UIImage? {
        if let ui = UIImage(named: name) { return ui }
        if let c = imageCache.object(forKey: name as NSString) { return c }
        guard isSafeName(name), let ui = UIImage(contentsOfFile: directory.appendingPathComponent(name).path) else { return nil }
        imageCache.setObject(ui, forKey: name as NSString)
        return ui
    }

    // MARK: What the app shows

    /// Content achievements, then content challenges (a finished challenge stays as an achievement).
    var extraAchievements: [AchievementInfo] {
        ((pack.achievements ?? []) + (pack.challenges ?? [])).map {
            AchievementInfo(key: "pack:" + $0.id, title: $0.localizedTitle, detail: $0.localizedDetail, symbol: "sparkles", image: $0.image)
        }
    }

    var quotes: [String] { pack.quotes ?? [] }

    func activeChallenges(now: Date = Date()) -> [ContentPack.Goal] {
        (pack.challenges ?? []).filter { g in
            let day = AppSettings.dayStamp(now)
            return (g.from.map { $0 <= day } ?? true) && (g.to.map { day <= $0 } ?? true)
        }
    }
}

extension Store {
    private func window(_ g: ContentPack.Goal) -> (Date, Date) {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = AppCalendar.current; f.dateFormat = "yyyy-MM-dd"
        let start = g.from.flatMap { f.date(from: $0) } ?? .distantPast
        let end = g.to.flatMap { f.date(from: $0) }.map { AppCalendar.current.date(byAdding: .day, value: 1, to: $0)! } ?? .distantFuture
        return (start, end)
    }

    /// Where you stand on a content goal (same unit as its target).
    func progress(_ g: ContentPack.Goal) -> Double {
        guard let m = GoalMetric.named(g.metric) else { return 0 }
        let (start, end) = window(g)
        let cal = AppCalendar.current
        let subjectID = g.subject.flatMap { name in subjects.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.id }
        if g.subject != nil && subjectID == nil { return 0 }
        let list = awardSessions.filter { $0.startedAt >= start && $0.startedAt < end && (subjectID == nil || $0.subjectID == subjectID) }
        func dayTotals() -> [Date: Double] {
            var d: [Date: Double] = [:]
            for s in list { d[cal.startOfDay(for: s.startedAt), default: 0] += s.activeSeconds }
            return d
        }
        let cups = coffee.filter { $0.date >= start && $0.date < end }
        switch m {
        case .totalHours: return list.reduce(0) { $0 + $1.activeSeconds } / 3600
        case .dayHours: return (dayTotals().values.max() ?? 0) / 3600
        case .weekHours:
            var w: [Date: Double] = [:]
            for s in list { if let k = cal.dateInterval(of: .weekOfYear, for: s.startedAt)?.start { w[k, default: 0] += s.activeSeconds } }
            return (w.values.max() ?? 0) / 3600
        case .sessionHours: return (list.map(\.activeSeconds).max() ?? 0) / 3600
        case .streakDays: return Double(longestStreak(days: dayTotals()))
        case .daysStudied: return Double(dayTotals().values.filter { $0 >= 15 * 60 }.count)
        case .slides: return Double(list.reduce(0) { $0 + $1.slides })
        case .pages: return Double(list.reduce(0) { $0 + ($1.pagesDone ?? 0) })
        case .coffeeTotal: return Double(max(0, cups.reduce(0) { $0 + $1.delta }))
        case .coffeeDay:
            var d: [Date: Int] = [:]
            for c in cups { d[cal.startOfDay(for: c.date), default: 0] += c.delta }
            return Double(d.values.max() ?? 0)
        case .lessonsDone:
            return Double(lessons.filter { p in p.doneAt.map { $0 >= start && $0 < end } ?? false && (subjectID == nil || p.subjectID == subjectID) }.count)
        case .committeesDone: return Double(achievements.filter { $0.key == "committee-done" && $0.date >= start && $0.date < end }.count)
        case .challengesDone: return Double(achievements.filter { $0.key == "daily-challenge" && $0.date >= start && $0.date < end }.count)
        case .startedBeforeHour:
            return list.contains { $0.activeSeconds >= 600 && cal.component(.hour, from: $0.startedAt) < Int(g.target) } ? g.target : 0
        case .startedAfterHour:
            return list.contains { $0.activeSeconds >= 600 && cal.component(.hour, from: $0.startedAt) >= Int(g.target) } ? g.target : 0
        }
    }

    /// Content achievements and challenges that are now reached.
    func reachedContentGoals(_ content: ContentStore) -> [String] {
        let goals = (content.pack.achievements ?? []) + (content.pack.challenges ?? [])
        return goals.filter { progress($0) >= $0.target }.map { "pack:" + $0.id }
    }
}
