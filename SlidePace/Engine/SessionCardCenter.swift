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

    static func state(_ e: SessionEngine, today: Double, now: Date = Date()) -> SessionCardAttributes.ContentState { state(SessionStage(engine: e), today: today, now: now) }

    static func state(_ stage: SessionStage, today: Double, now: Date = Date(), settings: AppSettings = .shared) -> SessionCardAttributes.ContentState {
        let e = stage.engine
        var s = SessionCardAttributes.ContentState()
        s.subject = stage.subject
        s.lesson = String(stage.lesson.prefix(90))
        s.place = stage.place
        s.icon = Art.subject(e.subject)
        s.pixel = Art.pixel(settings.artStyle, theme: settings.theme)
        s.world = settings.worldOn ? settings.theme.worldID(UITraitCollection.current.userInterfaceStyle == .dark ? .dark : .light) : ""
        s.colorHex = e.subject.color.hexString
        s.mode = e.mode.rawValue
        // at zero the clock stands still too, but nobody has paused
        s.paused = e.isPaused && !e.isComplete
        s.pausedAt = e.isComplete ? nil : e.pausedAt
        s.pausedFor = PauseReason.read(e.pausedFor)?.title ?? ""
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
            s.goesPast = e.goesPast
            s.past = e.isPast
            if let plan = stage.plan, stage.breakFollows {
                s.next = plan.rest(after: stage.round)
                s.nextPlace = SessionStage.round(stage.round + 1, of: stage.rounds)
            }
        }
        if let r = stage.rest {
            s.mode = "rest"
            s.paused = false
            s.pausedAt = nil
            s.finished = r.over
            s.partStart = r.startedAt
            s.partEnd = r.endsAt
            s.partLength = r.length
            s.partLeft = stage.restLeft
            s.next = stage.plan.map { $0.goesOn ? $0.focus(of: stage.round + 1) : 0 } ?? 0
            s.nextPlace = ""
        }
        return s
    }

    private static func content(_ c: SessionController) -> ActivityContent<SessionCardAttributes.ContentState> {
        let s = state(c.stage, today: c.todaySoFar)
        // at this moment the system draws the card again: the slide has run over, the countdown is done, the break begins or ends
        let still = c.rest.map(\.over) ?? (c.engine.isStopwatch || c.engine.isPaused || c.engine.isPast)
        let stale: Date? = still ? nil : max(s.partEnd, Date().addingTimeInterval(1))
        return ActivityContent(state: s, staleDate: stale, relevanceScore: 100)
    }

    static var words: [String: String] { words(reading: false) }
    /// At the bell what was studied is written down by itself, so the button only opens it. How far a book was read still has to be said.
    static func words(reading: Bool) -> [String: String] {
        ["done": Lang.t("Complete"), "save": Lang.t(reading ? "Save it" : "Saved"), "more": Lang.t("15 more minutes"), "paused": Lang.t("Paused"), "flip": Lang.t("Flip the slide"), "h": Lang.t("unit.hours"), "m": Lang.t("unit.minutes"),
         "rest": Lang.t("Break"), "restOver": Lang.t("The break is over"), "restAt": Lang.t("Break at"), "backAt": Lang.t("Back at"), "goOn": Lang.t("Go on"), "start": Lang.t("Start"), "longer": Lang.t("5 more minutes"),
         "extra": Lang.t("Extra time"), "expected": Lang.t("Expected"), "studied": Lang.t(reading ? "Read so far" : "Studied"), "today": Lang.t("Today"), "slidesDone": Lang.t("Slides done"), "rings": Lang.t("Rings at"),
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
                activity = try Activity.request(attributes: SessionCardAttributes(words: Self.words(reading: c.book != nil), arabic: Lang.isArabic), content: Self.content(c), pushType: nil)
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

    static func quietText(_ e: SessionEngine, today: Double, now: Date = Date()) -> String { quietText(SessionStage(engine: e), today: today, now: now) }

    static func quietText(_ stage: SessionStage, today: Double, now: Date = Date()) -> String {
        let e = stage.engine
        var parts = [Lang.f(e.subject.isBook ? "Read for %@" : "Studied %@", Fmt.duration(e.activeSeconds))]
        if let r = stage.rest { parts.append(r.over ? Lang.t("The break is over") : Lang.f("Back at %@", Fmt.time(r.endsAt))) }
        if stage.rest == nil, let p = e.pausedAt { parts.append(Lang.f("Paused since %@", Fmt.time(p))) }
        if e.hasSlides { parts.append(Lang.f("%@ slides done", Fmt.num(e.lapMarks.count))) }
        if let r = e.isWaiting ? stage.ringLine : e.ringsAt.map({ Lang.f("Rings at %@", Fmt.time($0)) }) { parts.append(r) } else if let f = e.expectedFinish { parts.append(Lang.f("Done around %@", Fmt.time(f))) }
        parts.append(Lang.f("Today %@", Fmt.duration(today + e.activeSeconds)))
        return Lang.line(parts)
    }

    func postQuietly(_ c: SessionController) {
        let e = c.engine, stage = c.stage
        guard !e.isFinished, !LaunchOptions.isUnitTest else { return }
        let pause = UNNotificationAction(identifier: "pause", title: Lang.t(c.rest != nil ? "Go on" : e.isPaused ? "Resume" : "Pause"), options: [])
        let next = UNNotificationAction(identifier: "next", title: Lang.t("Next slide"), options: [])
        Notices.know(UNNotificationCategory(identifier: Self.category, actions: e.hasSlides ? [next, pause] : [pause], intentIdentifiers: []))
        let n = UNMutableNotificationContent()
        n.title = Lang.line([stage.subject, c.rest != nil ? Lang.t("Break") : stage.plan != nil ? stage.place : e.isComplete ? Lang.t("Complete") : e.isPaused ? Lang.t("Paused") : Lang.f("since %@", Fmt.time(e.startedAt))])
        n.body = Self.quietText(stage, today: c.todaySoFar)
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

/// Something of the system that is handed to the main thread and only used there.
private struct Handed<T>: @unchecked Sendable { let it: T }

/// Buttons on the notification, and showing nothing twice while the app is open.
/// Both answers are given on the main thread. With the async form of these two methods the system was told somewhere else that a tap had been dealt with, and closed the app for it.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()

    /// The time is up and it is written down: close it, half an hour more, or go on without an end.
    static let saved = BellNotice.category + ".saved"

    @MainActor static func know() {
        let done = UNNotificationAction(identifier: "done", title: Lang.t("Done"), options: [])
        let longer = UNNotificationAction(identifier: "longer", title: Lang.t("30 more minutes"), options: [])
        let on = UNNotificationAction(identifier: "on", title: Lang.t("Keep counting"), options: [])
        Notices.know(UNNotificationCategory(identifier: saved, actions: [done, longer, on], intentIdentifiers: []))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let tap = Handed(it: response), over = Handed(it: done)
        Task { @MainActor in
            await Self.answer(tap.it)
            over.it()
        }
    }

    @MainActor
    private static func answer(_ response: UNNotificationResponse) async {
        switch response.actionIdentifier {
        case "next": await SessionActions.next?()
        case "pause": await SessionActions.pause?()
        case "longer": await SessionController.fromOutside { if $0.ends { $0.more(minutes: 30) } else if $0.engine.canExtend { $0.extendCountdown(minutes: 15) } }
        case "on": await SessionController.fromOutside { if $0.ends { $0.more() } }
        case "done": await SessionController.fromOutside { if $0.ends { $0.leave() } }
        case let a where response.notification.request.content.categoryIdentifier.hasPrefix(BellNotice.category) && (a == "save" || a == UNNotificationDefaultActionIdentifier): SessionController.openToSave()
        case let a where a.hasPrefix(CallBack.answer): await CallBack.answered(String(a.dropFirst(CallBack.answer.count)))
        default: await LibraryBell.opened(response)
        }
    }

    /// The study screen says everything itself, as long as it is what you are looking at.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        let over = Handed(it: done)
        Task { @MainActor in over.it(UIApplication.shared.applicationState != .active ? [.banner, .list, .sound] : []) }
    }
}

// MARK: The bell as a real alarm

/// Opens the finished countdown from the alarm, with the saving sheet.
struct OpenSessionIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Open the session"
    static let openAppWhenRun = true
    static let isDiscoverable = false
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        SessionController.openToSave()
        return .result()
    }
}

/// On iPadOS 26 and later the end of a countdown can ring like the Clock app's timer: through silent mode and Focus,
/// until it is stopped. Before that (or if you don't allow it) the bell is the sound of a notification.
@MainActor
enum BellAlarm {
    /// The alarms that are set at this moment. Every bell gets a new name: one that was just taken back is not mixed up with the next.
    private static let key = "bellAlarms"
    private static var ringing: [UUID] {
        get { (UserDefaults.standard.stringArray(forKey: key) ?? []).compactMap(UUID.init(uuidString:)) }
        set { UserDefaults.standard.set(newValue.map(\.uuidString), forKey: key) }
    }
    private static var allowed: Bool { (!LaunchOptions.isUITest || (LaunchOptions.realNotices && !LaunchOptions.arguments.contains("-noAlarms"))) && !LaunchOptions.isUnitTest }

    static var isPossible: Bool { if #available(iOS 26.0, *) { return true } else { return false } }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    struct Info: AlarmMetadata {}
    #endif

    static func ask() async {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *), allowed else { return }
        if AlarmManager.shared.authorizationState == .notDetermined { _ = try? await AlarmManager.shared.requestAuthorization() }
        #endif
    }

    /// Sets one alarm after the other. Returns how many the system took.
    static func set(_ list: [(date: Date, title: String, tune: AlarmTune)], tint: Color) async -> Int {
        cancel()
        var n = 0
        for bell in list {
            let id = UUID()
            guard !Task.isCancelled, await set(id, at: bell.date, title: bell.title, tune: bell.tune, tint: tint) else { break }
            ringing.append(id)
            n += 1
        }
        return n
    }

    private static func set(_ id: UUID, at date: Date, title: String, tune: AlarmTune, tint: Color) async -> Bool {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *), allowed else { return false }
        guard AlarmManager.shared.authorizationState == .authorized, date > Date() else { return false }
        let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title),
                                            stopButton: AlarmButton(text: LocalizedStringResource(stringLiteral: Lang.t("Stop")), textColor: .white, systemImageName: "stop.fill"),
                                            secondaryButton: AlarmButton(text: LocalizedStringResource(stringLiteral: Lang.t("Open")), textColor: .white, systemImageName: "arrow.up.forward.app"),
                                            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes<Info>(presentation: AlarmPresentation(alert: alert), metadata: Info(), tintColor: tint)
        let config = AlarmManager.AlarmConfiguration<Info>.alarm(schedule: .fixed(date), attributes: attributes, secondaryIntent: OpenSessionIntent(), sound: .named(tune.resource + ".wav"))
        return (try? await AlarmManager.shared.schedule(id: id, configuration: config)) != nil
        #else
        return false
        #endif
    }

    static func cancel() {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *), allowed else { return }
        // SlidePace sets no other alarms than these
        for id in Set(((try? AlarmManager.shared.alarms) ?? []).map(\.id)).union(ringing) {
            try? AlarmManager.shared.stop(id: id)
            try? AlarmManager.shared.cancel(id: id)
        }
        if !ringing.isEmpty { ringing = [] }
        #endif
    }
}
