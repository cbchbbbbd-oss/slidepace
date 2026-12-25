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
    }

    /// Something done on a widget, waiting for the app to record it.
    struct Event: Codable, Equatable, Identifiable {
        var id = UUID()
        var kind: String            // "coffee" or "lesson"
        var date = Date()
        var lessonID: String? = nil
        var done: Bool? = nil
    }

    static var container: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) }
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
