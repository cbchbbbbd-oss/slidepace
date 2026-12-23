import ActivityKit
import AppIntents
import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
#endif

/// Keeps the session's card on the Lock Screen and in Notification Center in step with the session.
/// The card's clocks run on dates, so nothing has to stay awake for it.
@MainActor
final class SessionCardCenter: ObservableObject {
    static let shared = SessionCardCenter()

    /// Where the running session can be shown outside the app.
    enum Support { case card, switchedOff, notification }
    private var activity: Activity<SessionCardAttributes>?
    private var queue: Task<Void, Never>?
    @Published private(set) var shown = false
    /// Why there is no card, in the system's words.
    @Published private(set) var problem: String?

    /// Some signing tools leave out the app's extension; the card needs it, a notification doesn't.
    static let hasExtension: Bool = {
        guard let dir = Bundle.main.builtInPlugInsURL else { return false }
        return ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).contains { $0.hasSuffix(".appex") }
    }()

    var support: Support {
        !Self.hasExtension ? .notification : ActivityAuthorizationInfo().areActivitiesEnabled ? .card : .switchedOff
    }

    static func state(_ e: SessionEngine, today: Double, now: Date = Date()) -> SessionCardAttributes.ContentState {
        var s = SessionCardAttributes.ContentState()
        s.subject = e.subject.isGeneral ? Lang.t(Subject.generalName) : e.subject.name
        s.lesson = e.fileName.isEmpty ? e.method.map { Lang.t($0.title) } ?? "" : e.fileName
        s.colorHex = e.subject.color.hexString
        s.mode = e.mode.rawValue
        s.paused = e.isPaused
        s.finished = e.isComplete
        s.studied = e.activeSeconds
        s.studyStart = now.addingTimeInterval(-e.activeSeconds)
        s.slidesDone = e.lapMarks.count
        s.today = today
        switch e.mode {
        case .stopwatch:
            s.partStart = e.startedAt
            s.partEnd = e.startedAt
            s.expected = e.expectedFinish
        case .slides, .countdown:
            let gone = e.hasSlides ? e.currentLapElapsed : e.activeSeconds
            s.partLength = e.target
            s.partLeft = e.target - gone
            s.partStart = now.addingTimeInterval(-gone)
            s.partEnd = e.completedAt ?? s.partStart.addingTimeInterval(e.target)
        }
        return s
    }

    private static func content(_ c: SessionController) -> ActivityContent<SessionCardAttributes.ContentState> {
        let s = state(c.engine, today: c.todayBefore)
        // at this moment the system draws the card again: the slide has run over, or the countdown is done
        let stale: Date? = c.engine.isStopwatch || c.engine.isPaused ? nil : max(s.partEnd, Date().addingTimeInterval(1))
        return ActivityContent(state: s, staleDate: stale, relevanceScore: 100)
    }

    static var words: [String: String] {
        ["done": Lang.t("Done"), "paused": Lang.t("Paused"), "flip": Lang.t("Flip the slide"), "slide": Lang.t("Slide"), "countdown": Lang.t("Countdown"),
         "stopwatch": Lang.t("Stopwatch"), "studied": Lang.t("Studied"), "today": Lang.t("Today"), "slidesDone": Lang.t("Slides done"), "rings": Lang.t("Rings at"),
         "rang": Lang.t("Rang at"), "since": Lang.t("Since"), "doneAround": Lang.t("Done around"), "next": Lang.t("Next slide"), "pause": Lang.t("Pause"), "resume": Lang.t("Resume")]
    }

    /// Puts the card up when a session starts (only possible while the app is on screen).
    func begin(_ c: SessionController, enabled: Bool) {
        guard !LaunchOptions.isUnitTest else { return }
        let running = Activity<SessionCardAttributes>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
        guard enabled, support == .card else {
            problem = enabled ? "support: \(support)" : nil
            end()
            return
        }
        if let a = running.first, a.attributes.arabic == Lang.isArabic {
            activity = a
            update(c)
        } else {
            end()
            do {
                activity = try Activity.request(attributes: SessionCardAttributes(words: Self.words, arabic: Lang.isArabic), content: Self.content(c), pushType: nil)
                problem = nil
            } catch {
                problem = String(describing: error)
            }
        }
        shown = activity != nil
    }

    /// For the tests: what the system says about the card.
    var trace: String { "\(problem ?? "-") | \(activity.map { "\($0.activityState)" } ?? "no activity") | \(Activity<SessionCardAttributes>.activities.map { "\($0.activityState)" })" }

    var isShowing: Bool { activity.map { $0.activityState == .active || $0.activityState == .stale } ?? false }

    /// The card can't be put up on this iPad. (Swiped away or not allowed is your decision, and stays that way.)
    var needsNotification: Bool { support == .notification || (support == .card && activity == nil) }

    /// Updates are sent one after the other, so an old one can never land on a newer one.
    func update(_ c: SessionController) {
        guard let a = activity else { return }
        let content = Self.content(c), before = queue
        queue = Task { await before?.value; await a.update(content) }
    }

    func flush() async { await queue?.value }

    func end() {
        activity = nil
        shown = false
        guard !LaunchOptions.isUnitTest else { return }
        // the cards that are up now, not one that is put up a moment later
        let old = Activity<SessionCardAttributes>.activities, before = queue
        queue = Task {
            await before?.value
            for a in old { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    // MARK: The same facts as a quiet notification, when there can be no card

    static let quietID = "slidepace.session-now"
    static let category = "slidepace.session"

    static func quietText(_ e: SessionEngine, today: Double, now: Date = Date()) -> String {
        var parts = [Lang.f("Studied %@", Fmt.duration(e.activeSeconds))]
        if e.hasSlides { parts.append(Lang.f("%@ slides done", Fmt.num(e.lapMarks.count))) }
        if let r = e.ringsAt { parts.append(Lang.f("Rings at %@", Fmt.time(r))) } else if let f = e.expectedFinish { parts.append(Lang.f("Done around %@", Fmt.time(f))) }
        parts.append(Lang.f("Today %@", Fmt.duration(today + e.activeSeconds)))
        return Lang.line(parts)
    }

    func postQuietly(_ c: SessionController) {
        let e = c.engine
        guard !e.isFinished, !LaunchOptions.isUnitTest else { return }
        let pause = UNNotificationAction(identifier: "pause", title: Lang.t(e.isPaused ? "Resume" : "Pause"), options: [])
        let next = UNNotificationAction(identifier: "next", title: Lang.t("Next slide"), options: [])
        UNUserNotificationCenter.current().setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: e.hasSlides ? [next, pause] : [pause], intentIdentifiers: [])])
        let n = UNMutableNotificationContent()
        n.title = Lang.line([e.subject.isGeneral ? Lang.t(Subject.generalName) : e.subject.name, e.isPaused ? Lang.t("Paused") : Lang.f("since %@", Fmt.time(e.startedAt))])
        n.body = Self.quietText(e, today: c.todayBefore)
        n.categoryIdentifier = Self.category
        n.interruptionLevel = .passive
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.quietID, content: n, trigger: nil))
    }

    func removeQuiet() {
        guard !LaunchOptions.isUnitTest else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.quietID])
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.quietID])
    }
}

/// Buttons on the notification, and showing nothing twice while the app is open.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        switch response.actionIdentifier {
        case "next": await SessionActions.next?()
        case "pause": await SessionActions.pause?()
        default: break
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [] }
}

// MARK: The bell as a real alarm

/// Opens the finished countdown from the alarm.
struct OpenSessionIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Open the session"
    static let openAppWhenRun = true
    static let isDiscoverable = false
    init() {}
    func perform() async throws -> some IntentResult { .result() }
}

/// On iPadOS 26 and later the end of a countdown can ring like the Clock app's timer: through silent mode and Focus,
/// until it is stopped. Before that (or if you don't allow it) the bell is the sound of a notification.
@MainActor
enum BellAlarm {
    static let id = UUID(uuidString: "5C1DE9AC-0000-4000-8000-0000000000BE")!

    static var isPossible: Bool { if #available(iOS 26.0, *) { return true } else { return false } }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    struct Info: AlarmMetadata {}
    #endif

    static func ask() async {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *), !LaunchOptions.isUITest, !LaunchOptions.isUnitTest else { return }
        if AlarmManager.shared.authorizationState == .notDetermined { _ = try? await AlarmManager.shared.requestAuthorization() }
        #endif
    }

    /// true when the alarm is set (the notification is then not needed).
    static func set(at date: Date, title: String, tint: Color) async -> Bool {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *), !LaunchOptions.isUITest, !LaunchOptions.isUnitTest else { return false }
        guard AlarmManager.shared.authorizationState == .authorized, date > Date() else { return false }
        cancel()
        let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title),
                                            stopButton: AlarmButton(text: LocalizedStringResource(stringLiteral: Lang.t("Stop")), textColor: .white, systemImageName: "stop.fill"),
                                            secondaryButton: AlarmButton(text: LocalizedStringResource(stringLiteral: Lang.t("Open")), textColor: .white, systemImageName: "arrow.up.forward.app"),
                                            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes<Info>(presentation: AlarmPresentation(alert: alert), metadata: Info(), tintColor: tint)
        let config = AlarmManager.AlarmConfiguration<Info>.alarm(schedule: .fixed(date), attributes: attributes, secondaryIntent: OpenSessionIntent(), sound: .named(SoundPlayer.bellFile))
        return (try? await AlarmManager.shared.schedule(id: id, configuration: config)) != nil
        #else
        return false
        #endif
    }

    static func cancel() {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *), !LaunchOptions.isUITest, !LaunchOptions.isUnitTest else { return }
        try? AlarmManager.shared.stop(id: id)
        try? AlarmManager.shared.cancel(id: id)
        #endif
    }
}
