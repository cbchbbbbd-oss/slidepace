import Foundation

/// What the app and its Home Screen widgets share (through an App Group, when the signing allows one).
enum WidgetBridge {
    static let group = "group.io.github.mohammedalsaifm4.slidepace"
    static let scheme = "slidepace"

    struct Lesson: Codable, Equatable, Identifiable {
        var id: String
        var name: String
        var subject: String
        var colorHex: String
        var done: Bool
    }

    struct SubjectToday: Codable, Equatable, Identifiable {
        var id: String
        var name: String
        var colorHex: String
        var seconds: Double
    }

    /// One of the day's challenges: what it asks, how far he is, and its picture.
    struct Quest: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        /// "2 of 4", "1h 20m of 3h". Empty when there is nothing to count.
        var standing = ""
        var share: Double = 0
        var done = false
        var image = "target"
    }

    /// A call to prayer to come.
    struct Call: Codable, Equatable {
        var name: String
        var at: Date
    }

    /// The long journey he is on.
    struct Journey: Codable, Equatable {
        var name: String
        var stage: Int
        var of: Int
        /// Its picture among the roads.
        var picture: String
    }

    /// The session that is on now. Its clock moves by itself: only dates are handed over.
    struct Running: Codable, Equatable {
        var title: String
        var place = ""
        var colorHex = "#2F6FB2"
        /// "countdown", "slides", "stopwatch" or "rest"
        var mode = "countdown"
        var paused = false
        /// The clock counts down to the end, or up from the start when there is none.
        var start = Date()
        var end: Date? = nil
        /// What stands on the clock while it is stopped.
        var stands: Double = 0
        /// The break after this round, in seconds.
        var next: Double = 0
        /// At zero the clock goes on.
        var goesPast = false

        /// How it stands at that moment, also when the app has slept meanwhile. nil: it is over.
        func at(_ t: Date) -> Running? {
            guard !paused, let end, t >= end else { return self }
            var r = self
            if goesPast, next <= 0 { r.end = nil; return r }
            if next > 0, t < end.addingTimeInterval(next) {
                r.mode = mode == "rest" ? "countdown" : "rest"; r.start = end; r.end = end.addingTimeInterval(next); r.next = 0
                return r
            }
            // after a break nothing goes on by itself: the clock waits for him
            if mode == "rest" { r.paused = true; r.stands = 0; r.end = nil; return r }
            return nil
        }
    }

    struct Snapshot: Codable, Equatable {
        var updatedAt = Date()
        var todaySeconds: Double = 0
        var goalSeconds: Double = 6 * 3600
        var weekSeconds: Double = 0
        var weeklyGoalSeconds: Double = 30 * 3600
        var streak = 0
        var coffeeToday = 0
        var coffeeDay = ""          // yyyy-MM-dd the coffee count belongs to
        var heatHex = "#2EA043"
        var accentHex = "#5B6BF2"
        /// Levels 0…4 for the last weeks, oldest first, 7 per week (Sunday/Monday first, as the calendar does).
        var heat: [Int] = []
        var lessons: [Lesson] = []
        var subjects: [SubjectToday] = []
        var committee: String?
        var examInDays: Int?
        var achievementsToday: [String] = []
        /// Pixel pictures instead of painted ones.
        var pixel: Bool? = nil
        // since 5.6. All of it may be missing in a file written by an older version.
        var arabic: Bool? = nil
        var quests: [Quest]? = nil
        var calls: [Call]? = nil
        var journey: Journey? = nil
        var running: Running? = nil
        var examAt: Date? = nil
        /// The lectures of the committee: how many are done, and how many there are.
        var lecturesDone: Int? = nil
        var lecturesAll: Int? = nil
        /// Cups of the last seven days, today last.
        var cups: [Int]? = nil
        var lastCup: Date? = nil
    }

    /// Something done on a widget, waiting for the app to record it.
    struct Event: Codable, Equatable, Identifiable {
        var id = UUID()
        var kind: String            // "coffee", "uncoffee" or "lesson"
        var date = Date()
        var lessonID: String? = nil
        var done: Bool? = nil
    }

    /// The folder the app and its widgets share. Who signs the app may have given the group another name: then it stands in the profile beside the program.
    static let container: URL? = ([group] + signedGroups()).lazy.compactMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }.first

    private static func signedGroups() -> [String] {
        let here = Bundle.main.bundleURL, app = here.pathExtension == "appex" ? here.deletingLastPathComponent().deletingLastPathComponent() : here
        func groups(_ u: URL) -> [String] { (try? Data(contentsOf: u.appendingPathComponent("embedded.mobileprovision"))).map(groups(inProfile:)) ?? [] }
        let own = groups(here), theirs = Set(groups(app)), both = own.filter(theirs.contains)
        return both.filter { $0.contains("slidepace") } + both
    }

    /// The names of the groups in a signing profile: a property list in the middle of a signed file.
    static func groups(inProfile d: Data) -> [String] {
        guard let a = d.range(of: Data("<?xml".utf8)), let b = d.range(of: Data("</plist>".utf8), in: a.lowerBound..<d.endIndex),
              let p = try? PropertyListSerialization.propertyList(from: d.subdata(in: a.lowerBound..<b.upperBound), format: nil) as? [String: Any],
              let e = p["Entitlements"] as? [String: Any] else { return [] }
        return (e["com.apple.security.application-groups"] as? [String] ?? []).filter { !$0.contains("*") }
    }
    static var isAvailable: Bool { container != nil }

    static func snapshotURL(in dir: URL) -> URL { dir.appendingPathComponent("widget-snapshot.json") }
    static func inboxURL(in dir: URL) -> URL { dir.appendingPathComponent("widget-inbox.json") }

    static func readSnapshot(in dir: URL? = container) -> Snapshot? {
        guard let dir, let d = try? Data(contentsOf: snapshotURL(in: dir)) else { return nil }
        return try? decoder.decode(Snapshot.self, from: d)
    }

    static func write(_ s: Snapshot, in dir: URL? = container) {
        guard let dir, let d = try? encoder.encode(s) else { return }
        coordinate(write: snapshotURL(in: dir)) { try? d.write(to: $0, options: .atomic) }
    }

    static func readEvents(in dir: URL? = container) -> [Event] {
        guard let dir else { return [] }
        var out: [Event] = []
        coordinate(read: inboxURL(in: dir)) { url in
            if let d = try? Data(contentsOf: url), let e = try? decoder.decode([Event].self, from: d) { out = e }
        }
        return out
    }

    static func append(_ e: Event, in dir: URL? = container) {
        guard let dir else { return }
        coordinate(write: inboxURL(in: dir)) { url in
            var list = (try? Data(contentsOf: url)).flatMap { try? decoder.decode([Event].self, from: $0) } ?? []
            list.append(e)
            if let d = try? encoder.encode(list) { try? d.write(to: url, options: .atomic) }
        }
    }

    /// Removes events the app has recorded (anything added meanwhile stays).
    static func remove(_ ids: Set<UUID>, in dir: URL? = container) {
        guard let dir, !ids.isEmpty else { return }
        coordinate(write: inboxURL(in: dir)) { url in
            let list = (try? Data(contentsOf: url)).flatMap { try? decoder.decode([Event].self, from: $0) } ?? []
            if let d = try? encoder.encode(list.filter { !ids.contains($0.id) }) { try? d.write(to: url, options: .atomic) }
        }
    }

    static func dayStamp(_ d: Date = Date()) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private static var encoder: JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e }
    private static var decoder: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }

    private static func coordinate(read url: URL, _ body: (URL) -> Void) {
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err, byAccessor: body)
    }
    private static func coordinate(write url: URL, _ body: (URL) -> Void) {
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: [], error: &err, byAccessor: body)
    }
}
