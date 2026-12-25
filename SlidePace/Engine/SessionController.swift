import SwiftUI
import UIKit
import UserNotifications
import Combine

/// Runs one study session: drives the engine's clock, sounds, floating window, safety saves and the background reminder.
@MainActor
final class SessionController: ObservableObject, Identifiable {
    let id = UUID()
    let engine: SessionEngine
    let floating = FloatingTimer()
    @Published var muted = false

    private let store: Store
    private let settings: AppSettings
    private let sound: SoundPlayer
    private var timer: Timer?
    private var ticking = false
    private var lastLiveSave = Date.distantPast
    private var cancellables = Set<AnyCancellable>()
    static let reminderID = "slidepace.slide-reminder"
    static let reminderIDs = [reminderID] + (1...5).map { "\(reminderID).\($0)" }
    private var inBackground = false
    private var bellTask: Task<Void, Never>?
    private let card = SessionCardCenter.shared
    /// What today's counter showed before this session.
    let todayBefore: Double

    convenience init(subject: Subject, fileName: String, mode: StudyMode = .slides, pagesPlanned: Int? = nil,
                     countdown: Int? = nil, method: StudyMethod? = nil, store: Store, settings: AppSettings,
                     sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        let estimate = pagesPlanned.flatMap { store.estimate(pages: $0, subjectID: subject.id, file: fileName) }
        let e = SessionEngine(subject: subject, fileName: fileName, mode: mode, pagesPlanned: pagesPlanned,
                              estimate: estimate, countdown: countdown.map(Double.init), time: time)
        e.committeeID = store.currentCommitteeID
        e.method = method
        self.init(engine: e, store: store, settings: settings, sound: sound, startTimer: startTimer)
    }

    /// Goes on with a session that was running when the app was closed.
    convenience init(resuming snap: LiveSnapshot, store: Store, settings: AppSettings,
                     sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        let subject = store.subject(snap.subjectID) ?? Subject(id: snap.subjectID, name: snap.subjectName, colorIndex: 0, secondsPerSlide: 300)
        self.init(engine: SessionEngine(resuming: snap, subject: subject, time: time), store: store, settings: settings, sound: sound, startTimer: startTimer)
    }

    private init(engine: SessionEngine, store: Store, settings: AppSettings, sound: SoundPlayer, startTimer: Bool) {
        self.store = store
        self.settings = settings
        self.sound = sound
        self.engine = engine
        todayBefore = store.todaySeconds()
        engine.repeatInterval = Double(settings.repeatSeconds)
        SessionController.current = self
        engine.onAlert = { [weak self] in self?.playAlert() }
        engine.onChange = { [weak self] in self?.engineChanged() }
        floating.autoFloat = settings.autoFloat
        settings.$autoFloat.sink { [weak self] v in self?.floating.autoFloat = v; self?.floating.refresh(force: true) }.store(in: &cancellables)
        settings.$sessionCard.dropFirst().sink { [weak self] on in guard let self else { return }; self.card.begin(self, enabled: on) }.store(in: &cancellables)
        // the floating window came or went while the app is in the background
        floating.$isActive.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.tellOutside(); self?.tickLater() } }.store(in: &cancellables)
        settings.$repeatSeconds.sink { [weak self] v in self?.engine.repeatInterval = Double(v) }.store(in: &cancellables)

        AudioSessionManager.activate()
        floating.attach(engine)
        UIApplication.shared.isIdleTimerDisabled = settings.keepAwake
        saveLive()
        if startTimer { ticking = true; tickLater() }
        card.begin(self, enabled: settings.sessionCard)
        if !LaunchOptions.isUITest && !LaunchOptions.isUnitTest {
            let asksForAlarm = engine.isCountdown && settings.bellBreaksThrough
            Task {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                if asksForAlarm { await BellAlarm.ask() }
            }
        }
    }

    /// Wakes up when the second on screen changes, and not once more: nothing runs in between, and nothing at all while paused.
    /// Only the floating window wants a frame twice as often, paused or not.
    private func tickLater() {
        timer?.invalidate()
        timer = nil
        guard ticking, !engine.isFinished, let wait = floating.isActive ? min(0.5, engine.untilNextSecond ?? 0.5) : engine.untilNextSecond else { return }
        let t = Timer(timeInterval: wait + 0.004, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick(); self?.tickLater() }
        }
        t.tolerance = 0.015
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func tick() {
        engine.tick()
        // no frames are drawn for a window nobody sees
        if floating.autoFloat || floating.isActive { floating.refresh() }
        if !engine.isPaused, Date().timeIntervalSince(lastLiveSave) > 30 { saveLive() }
    }

    /// The session on screen (for the Shortcuts / AssistiveTouch actions).
    static weak var current: SessionController?

    // MARK: User actions

    func nextSlide() { engine.nextSlide() }
    func undo() { engine.undo() }
    func togglePause() { engine.togglePause() }
    func toggleFloating() { floating.toggle() }

    func extendCountdown(minutes: Int) { engine.extendCountdown(by: minutes * 60) }

    func setTarget(_ seconds: Int) {
        guard engine.hasSlides else { return }
        engine.setTarget(seconds)
        store.setTarget(Int(engine.target), for: engine.subject.id)
    }

    /// Stops the clock for the end-of-session sheet (studying can still go on).
    func holdForEnding() { if !engine.isPaused { engine.pause() } }

    /// Ends and saves the session. Every session is kept; it can only get notes later.
    /// A session started without a subject can be given one here, before it is saved.
    @discardableResult
    func end(pagesDone: Int? = nil, note: String = "", finishedLesson: Bool = false, subject: Subject? = nil,
             lesson: String? = nil, method: StudyMethod? = nil, syncAfter: Bool = true) -> StudySession {
        if let method { engine.method = method }
        var session = engine.finish()
        session.pagesDone = pagesDone
        session.note = note.trimmed
        if let subject {
            session.subjectID = subject.id
            session.subjectName = subject.name
        }
        if let lesson, !lesson.trimmed.isEmpty { session.fileName = lesson.trimmed }
        store.addSession(session)
        if finishedLesson { store.completeLesson(named: session.fileName, subjectID: session.subjectID) }
        shutDown()
        if syncAfter {
            let store = store, settings = settings
            Task {
                if settings.autoSend && settings.hasWebhook { await SanadSync.shared.sendPending(store: store, settings: settings) }
                await RelaySync.shared.send(store: store, settings: settings, force: true)
                await DriveSync.shared.sync(store: store)
                await ForestSync.shared.plantPending(store: store, settings: settings)
            }
        }
        return session
    }

    /// Started by mistake: leaves without a record. Only possible in the first minute.
    var canDiscard: Bool { engine.activeSeconds < 60 && !engine.isComplete }
    func discard() {
        guard canDiscard else { return }
        _ = engine.finish()
        shutDown()
    }

    private func shutDown() {
        ticking = false
        timer?.invalidate()
        timer = nil
        if SessionController.current === self { SessionController.current = nil }
        floating.detach()
        card.end()
        card.removeQuiet()
        sound.stopRinging()
        store.clearLive()
        UIApplication.shared.isIdleTimerDisabled = false
        cancelReminder()
        AudioSessionManager.deactivate()
    }

    // MARK: App going to the background

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            inBackground = true
            saveLive()
            tellOutside()
        case .active:
            inBackground = false
            cancelReminder()
            card.removeQuiet()
            engine.tick()
            tickLater()
            if card.isShowing { card.update(self) }
            floating.refresh(force: true)
        default:
            break
        }
    }

    /// Everything that speaks for the session while the app sleeps: the sound at the right moment, and where you stand.
    private func tellOutside() {
        guard inBackground else { return }
        cancelReminder()
        if engine.isCountdown { scheduleBell() } else { scheduleSlideReminder() }
        if settings.sessionCard && card.needsNotification { card.postQuietly(self) }
    }

    private func scheduleSlideReminder() {
        guard !floating.isActive, engine.hasSlides, !engine.isPaused, !engine.isFinished, engine.remaining > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = engine.subject.name
        content.body = Lang.t("Time's up for this slide — flip it.")
        if !muted, let file = settings.sound.fileName {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(file))
        }
        // and again as often as you asked for in Settings, five times at most
        let again = settings.repeatSeconds > 0 ? 5 : 0
        for i in 0...again {
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: engine.remaining + Double(i * settings.repeatSeconds), repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.reminderIDs[i], content: content, trigger: trigger))
        }
    }

    /// The bell of a countdown while the app is asleep: a real alarm where the iPad allows it, otherwise a notification.
    /// While the floating window keeps the app awake it rings by itself; the others then wait two seconds longer and are taken back.
    private func scheduleBell() {
        guard !engine.isPaused, !engine.isFinished, !engine.isComplete, engine.remaining > 1 else { return }
        let title = Lang.f("%@. Done.", Fmt.duration(engine.target)), delay = engine.remaining + (floating.isActive ? 2 : 0)
        let loud = !muted && settings.sound != .none
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = Lang.t("You studied to the bell. Come back and save it.")
        if loud { content.sound = UNNotificationSound(named: UNNotificationSoundName(SoundPlayer.bellFile)) }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.reminderID, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)))
        guard loud, settings.bellBreaksThrough, BellAlarm.isPossible else { return }
        // setting an alarm takes a moment; the iPad waits for it before the app goes to sleep
        var token = UIBackgroundTaskIdentifier.invalid
        token = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(token); token = .invalid }
        let date = Date().addingTimeInterval(delay), tint = engine.subject.color
        let earlier = bellTask
        bellTask = Task { [weak self] in
            await earlier?.value
            if Task.isCancelled {
                // paused or opened again meanwhile
            } else if await BellAlarm.set(at: date, title: title, tint: tint) {
                if let self, self.inBackground, !Task.isCancelled { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.reminderID]) } else { BellAlarm.cancel() }
            }
            if token != .invalid { UIApplication.shared.endBackgroundTask(token); token = .invalid }
        }
    }

    private func cancelReminder() {
        bellTask?.cancel()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: Self.reminderIDs)
        if engine.isCountdown { BellAlarm.cancel() }
    }

    // MARK: Buttons outside the app (the card, the notification)

    /// Does something to the running session, picking it up first if the iPad had closed the app.
    static func fromOutside(_ action: (SessionController) -> Void) async {
        guard let c = current ?? resume(store: .shared, settings: .shared) else {
            SessionCardCenter.shared.end()
            SessionCardCenter.shared.removeQuiet()
            await SessionCardCenter.shared.flush()
            return
        }
        if c.engine.gap != nil { c.engine.keepGap() }   // you are clearly still studying
        action(c)
        await SessionCardCenter.shared.flush()
    }

    static func connectOutside() {
        SessionActions.next = { await fromOutside { if $0.engine.hasSlides { $0.nextSlide() } else { $0.togglePause() } } }
        SessionActions.pause = { await fromOutside { $0.togglePause() } }
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
    }

    /// The session that was running when the app was closed, if there is one. Kept until a screen shows it.
    private static var waiting: SessionController?
    static func resume(store: Store, settings: AppSettings) -> SessionController? {
        if let w = waiting { return w }
        guard let snap = store.resumable else { return nil }
        store.resumable = nil
        let c = SessionController(resuming: snap, store: store, settings: settings)
        c.inBackground = UIApplication.shared.applicationState == .background
        waiting = c
        return c
    }
    static func takeWaiting(store: Store, settings: AppSettings) -> SessionController? {
        defer { waiting = nil }
        return resume(store: store, settings: settings)
    }

    // MARK: Private

    private func playAlert() {
        if engine.isCountdown {
            // noticed long after the moment (the app was asleep): it has already rung outside
            let late = (engine.sinceCompletion ?? 0) > 5
            if !late {
                cancelReminder()
                if !muted, settings.sound != .none { sound.ring() }
            }
            return
        }
        // woken for a moment by a button outside: that slide's reminder has already sounded
        guard !muted, !(inBackground && !floating.isActive) else { return }
        sound.play(settings.sound)
    }

    private func engineChanged() {
        saveLive()
        floating.refresh(force: true)
        card.update(self)
        tellOutside()   // changed from the card, the notification or the floating window
        tickLater()
    }

    private func saveLive() {
        guard !engine.isFinished else { return }
        lastLiveSave = Date()
        store.saveLive(engine.snapshot())
    }
}
