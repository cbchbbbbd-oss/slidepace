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
    private var lastLiveSave = Date.distantPast
    private var cancellables = Set<AnyCancellable>()
    static let reminderID = "slidepace.slide-reminder"

    init(subject: Subject, fileName: String, mode: StudyMode = .slides, pagesPlanned: Int? = nil,
         store: Store, settings: AppSettings,
         sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        self.store = store
        self.settings = settings
        self.sound = sound
        let estimate = pagesPlanned.flatMap { store.estimate(pages: $0, subjectID: subject.id, file: fileName) }
        engine = SessionEngine(subject: subject, fileName: fileName, mode: mode, pagesPlanned: pagesPlanned,
                               estimate: estimate, time: time)
        engine.committeeID = store.currentCommitteeID
        engine.repeatInterval = Double(settings.repeatSeconds)
        SessionController.current = self
        engine.onAlert = { [weak self] in self?.playAlert() }
        engine.onChange = { [weak self] in self?.engineChanged() }
        floating.autoFloat = settings.autoFloat
        settings.$autoFloat.sink { [weak self] v in self?.floating.autoFloat = v }.store(in: &cancellables)
        settings.$repeatSeconds.sink { [weak self] v in self?.engine.repeatInterval = Double(v) }.store(in: &cancellables)

        AudioSessionManager.activate()
        floating.attach(engine)
        UIApplication.shared.isIdleTimerDisabled = settings.keepAwake
        saveLive()
        if startTimer { startTicking() }
        if !LaunchOptions.isUITest && !LaunchOptions.isUnitTest {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    private func startTicking() {
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func tick() {
        engine.tick()
        floating.refresh()
        if !engine.isPaused, Date().timeIntervalSince(lastLiveSave) > 10 { saveLive() }
    }

    /// The session on screen (for the Shortcuts / AssistiveTouch actions).
    static weak var current: SessionController?

    // MARK: User actions

    func nextSlide() { engine.nextSlide() }
    func undo() { engine.undo() }
    func togglePause() { engine.togglePause() }
    func toggleFloating() { floating.toggle() }

    func setTarget(_ seconds: Int) {
        engine.setTarget(seconds)
        store.setTarget(Int(engine.target), for: engine.subject.id)
    }

    /// Stops the clock for the end-of-session sheet (studying can still go on).
    func holdForEnding() { if !engine.isPaused { engine.pause() } }

    /// Ends and saves the session. Every session is kept; it can only get notes later.
    @discardableResult
    func end(pagesDone: Int? = nil, note: String = "", finishedLesson: Bool = false, syncAfter: Bool = true) -> StudySession {
        timer?.invalidate()
        timer = nil
        var session = engine.finish()
        if SessionController.current === self { SessionController.current = nil }
        session.pagesDone = pagesDone
        session.note = note.trimmed
        floating.detach()
        store.addSession(session)
        if finishedLesson { store.completeLesson(named: session.fileName, subjectID: session.subjectID) }
        store.clearLive()
        UIApplication.shared.isIdleTimerDisabled = false
        cancelReminder()
        AudioSessionManager.deactivate()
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

    // MARK: App going to the background

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            saveLive()
            scheduleReminderIfNeeded()
        case .active:
            cancelReminder()
            floating.refresh(force: true)
        default:
            break
        }
    }

    private func scheduleReminderIfNeeded() {
        guard !floating.isActive, !engine.isStopwatch, !engine.isPaused, !engine.isFinished, engine.remaining > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = engine.subject.name
        content.body = Lang.t("Time's up for this slide — flip it.")
        if !muted, let file = settings.sound.fileName {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(file))
        }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: engine.remaining, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.reminderID, content: content, trigger: trigger))
    }

    private func cancelReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.reminderID])
    }

    // MARK: Private

    private func playAlert() {
        guard !muted else { return }
        sound.play(settings.sound)
    }

    private func engineChanged() {
        saveLive()
        floating.refresh(force: true)
    }

    private func saveLive() {
        guard !engine.isFinished else { return }
        lastLiveSave = Date()
        store.saveLive(engine.snapshot())
    }
}
