import AppIntents
import Foundation
import WidgetKit

// What a touch on a widget or in Control Center does. The app and the widgets both know these.

/// What a widget can begin.
enum BeginKind: String, AppEnum, CaseIterable {
    case pomodoro, countdown, lecture, prayer, journey, stopwatch

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "What begins"
    static let caseDisplayRepresentations: [BeginKind: DisplayRepresentation] = [
        .pomodoro: "Pomodoro", .countdown: "Countdown", .lecture: "Next lecture", .prayer: "Until the next prayer", .journey: "A long journey", .stopwatch: "Stopwatch"
    ]

    /// slidepace://start?what=pomodoro&minutes=90
    func url(minutes: Int = 90) -> URL { URL(string: "\(WidgetBridge.scheme)://start?what=\(rawValue)&minutes=\(minutes)") ?? URL(fileURLWithPath: "/") }
}

/// The way from a control into the app. While the app is still coming up, what was asked for waits here.
@MainActor
enum WidgetDoor {
    private static var waiting: URL?
    static var go: (@MainActor (URL) -> Void)? {
        didSet { if let go, let u = waiting { waiting = nil; go(u) } }
    }
    static func open(_ u: URL) { if let go { go(u) } else { waiting = u } }
}

/// The way it was signed gives the app and its widgets no folder in common.
struct NoSharedFolder: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "Open Trace to log a coffee." }
}

struct AddCoffeeIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a coffee"
    static let description = IntentDescription("Adds one cup of coffee to today in Trace.")
    static let isDiscoverable = false
    init() {}

    func perform() async throws -> some IntentResult {
        guard WidgetBridge.isAvailable else { throw NoSharedFolder() }
        WidgetBridge.cup(1)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// A cup too many: one less, and nothing is erased.
struct LessCoffeeIntent: AppIntent {
    static let title: LocalizedStringResource = "One coffee less"
    static let isDiscoverable = false
    init() {}

    func perform() async throws -> some IntentResult {
        WidgetBridge.cup(-1)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct ToggleLessonIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark a lesson done"
    static let isDiscoverable = false

    @Parameter(title: "Lesson") var lessonID: String

    init() {}
    init(lessonID: String) { self.lessonID = lessonID }

    func perform() async throws -> some IntentResult {
        var s = WidgetBridge.readSnapshot()
        let done = !(s?.lessons.first { $0.id == lessonID }?.done ?? false)
        WidgetBridge.append(.init(kind: "lesson", lessonID: lessonID, done: done))
        if let i = s?.lessons.firstIndex(where: { $0.id == lessonID }) {
            s?.lessons[i].done = done
            if let s { WidgetBridge.write(s) }
        }
        return .result()
    }
}

/// Opens the app and begins at once.
struct BeginStudyIntent: AppIntent {
    static let title: LocalizedStringResource = "Start studying"
    static let description = IntentDescription("Opens Trace and begins at once: a Pomodoro, a countdown, the next lecture, until the next prayer, a long journey or the stopwatch.")
    static let openAppWhenRun = true

    @Parameter(title: "What begins", default: .pomodoro) var kind: BeginKind
    @Parameter(title: "Minutes", default: 90) var minutes: Int

    init() {}
    init(_ kind: BeginKind, minutes: Int = 90) { self.kind = kind; self.minutes = minutes }

    @MainActor func perform() async throws -> some IntentResult {
        WidgetDoor.open(kind.url(minutes: minutes))
        return .result()
    }
}

extension WidgetBridge {
    /// Counts a cup at once on the widget, and leaves word for the app.
    static func cup(_ n: Int, in dir: URL? = container, now: Date = Date()) {
        var s = readSnapshot(in: dir)
        if var d = s {
            if d.coffeeDay != dayStamp(now) { d = d.nextDay(now) }
            guard n > 0 || d.coffeeToday > 0 else { return }
            d.coffeeToday = max(0, d.coffeeToday + n)
            if var l = d.cups, !l.isEmpty { l[l.count - 1] = d.coffeeToday; d.cups = l }
            if n > 0 { d.lastCup = now }
            s = d
        } else if n < 0 { return }
        append(.init(kind: n > 0 ? "coffee" : "uncoffee", date: now), in: dir)
        if let s { write(s, in: dir) }
    }
}

extension WidgetBridge.Snapshot {
    /// The day has turned while the app was closed: today begins with nothing.
    func nextDay(_ now: Date) -> Self {
        var d = self
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"
        let gone = f.date(from: d.coffeeDay).map { Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: $0), to: Calendar.current.startOfDay(for: now)).day ?? 1 } ?? 1
        d.coffeeToday = 0; d.coffeeDay = WidgetBridge.dayStamp(now); d.todaySeconds = 0; d.subjects = []; d.lessons = d.lessons.filter { !$0.done }; d.achievementsToday = []; d.quests = nil
        if let l = d.cups { d.cups = Array((l + Array(repeating: 0, count: min(7, max(1, gone)))).suffix(7)) }
        return d
    }
}
