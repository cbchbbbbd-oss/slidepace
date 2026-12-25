import SwiftUI
import UIKit
import UserNotifications
import Combine

/// Runs one study session: drives the engine's clock, sounds, floating window, safety saves and the background reminder.
/// With a Pomodoro it runs one engine after the other, with breaks in between: every round is saved as a session of its own.
@MainActor
final class SessionController: ObservableObject, Identifiable {
    let id = UUID()
    @Published private(set) var engine: SessionEngine
    let floating = FloatingTimer()
    @Published var muted = false

    /// The files of this round, with what you have said about them so far.
    @Published var parts: [StudyPart]
    /// Chosen in a break, for the round after it.
    @Published var coming: [StudyPart] = []
    /// Study and rest by turns (nil: just one session).
    let pomodoro: Pomodoro?
    @Published private(set) var round = 1
    /// The break that is on now. The round before it is not saved until the break ends, so you can still say how far you got.
    @Published private(set) var rest: Rest?
    /// Moves with every second of a break.
    @Published private(set) var beat = 0
    /// By your own pace: seconds a slide that were expected at the start (nil: another kind of session), and the slides done so far, as far as you said.
    private(set) var perSlide: Double?
    @Published private(set) var count = 0
    /// Study time of the rounds saved so far.
    private(set) var earlier = 0.0
    private(set) var savedRounds = 0
    /// This round began without you doing anything. If you weren't there, you may leave it out.
    private(set) var byItself = false
    /// The last time you were surely there. Rounds don't begin by themselves for ever after it.
    private var seen: Date
    static let alone: Double = 8 * 3600

    private let store: Store
    private let settings: AppSettings
    private let sound: SoundPlayer
    private let time: TimeSource
    private var timer: Timer?
    private var ticking = false
    /// The last step is open: no round begins behind it.
    private var ending = false
    private var lastLiveSave = Date.distantPast
    private var cancellables = Set<AnyCancellable>()
    static let reminderID = "slidepace.slide-reminder"
    static let reminderIDs = [reminderID] + (1..<Pomodoro.mostBells).map { "\(reminderID).\($0)" }
    private var inBackground = false
    private var bellTask: Task<Void, Never>?
    private let card = SessionCardCenter.shared
    /// What today's counter showed before this session.
    let todayBefore: Double
    /// Today's study before this round, and up to this second.
    var todaySoFar: Double { todayBefore + earlier }
    var today: Double { todaySoFar + engine.activeSeconds }

    convenience init(subject: Subject, fileName: String = "", mode: StudyMode = .slides, pagesPlanned: Int? = nil,
                     countdown: Int? = nil, method: StudyMethod? = nil, parts: [StudyPart] = [], ways: [StudyWay] = [], pomodoro: Pomodoro? = nil,
                     forecast: PaceModel.Forecast? = nil, goesPast: Bool = false,
                     store: Store, settings: AppSettings, sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        let files = parts.isEmpty && !fileName.isEmpty ? [StudyPart(name: fileName, pages: pagesPlanned)] : parts
        let pages = StudyPart.pages(files) ?? pagesPlanned
        let estimate = files.count > 1 ? store.estimate(parts: files, subjectID: subject.id) : pages.flatMap { store.estimate(pages: $0, subjectID: subject.id, file: files.first?.name) }
        let e = SessionEngine(subject: subject, fileName: StudyPart.title(files), mode: mode, pagesPlanned: pages,
                              estimate: estimate, countdown: pomodoro?.focus ?? countdown.map(Double.init), time: time)
        e.committeeID = store.currentCommitteeID
        e.ways = ways.isEmpty ? method.map { [StudyWay($0)] } ?? [] : ways
        if let forecast, mode == .countdown {
            e.expected = forecast.seconds
            e.goesPast = goesPast
        }
        self.init(engine: e, parts: files, pomodoro: mode == .countdown ? pomodoro : nil, store: store, settings: settings, sound: sound, time: time, startTimer: startTimer)
    }

    /// Goes on with a session that was running when the app was closed.
    convenience init(resuming snap: LiveSnapshot, store: Store, settings: AppSettings,
                     sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        let subject = store.subject(snap.subjectID) ?? Subject(id: snap.subjectID, name: snap.subjectName, colorIndex: 0, secondsPerSlide: 300)
        let files = snap.parts ?? (snap.fileName.isEmpty ? [] : [StudyPart(name: snap.fileName, pages: snap.pagesPlanned)])
        self.init(engine: SessionEngine(resuming: snap, subject: subject, time: time), parts: files, pomodoro: snap.pomodoro, round: snap.round ?? 1, rest: snap.rest,
                  seen: snap.savedAt, store: store, settings: settings, sound: sound, time: time, startTimer: startTimer)
        byItself = snap.byItself ?? false
        count = snap.count ?? 0
        advance()
        seen = time.now()
    }

    private init(engine: SessionEngine, parts: [StudyPart], pomodoro: Pomodoro?, round: Int = 1, rest: Rest? = nil, seen: Date? = nil,
                 store: Store, settings: AppSettings, sound: SoundPlayer, time: TimeSource, startTimer: Bool) {
        self.store = store
        self.settings = settings
        self.sound = sound
        self.time = time
        self.engine = engine
        self.parts = parts
        self.pomodoro = pomodoro
        self.seen = seen ?? time.now()
        savedRounds = round - 1
        perSlide = engine.expected.flatMap { e in (StudyPart.pages(parts) ?? engine.pagesPlanned).flatMap { $0 > 0 ? e / Double($0) : nil } }
        todayBefore = store.todaySeconds()
        self.round = round
        self.rest = rest
        SessionController.current = self
        hook(engine)
        floating.autoFloat = settings.autoFloat
        floating.stage = { [weak self] in self?.stage }
        floating.onPress = { [weak self] in self?.windowPressed() }
        settings.$autoFloat.sink { [weak self] v in self?.floating.autoFloat = v; self?.floating.refresh(force: true) }.store(in: &cancellables)
        settings.$sessionCard.dropFirst().sink { [weak self] on in guard let self else { return }; self.card.begin(self, enabled: on) }.store(in: &cancellables)
        // the floating window came or went while the app is in the background
        floating.$isActive.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.tellOutside(); self?.tickLater() } }.store(in: &cancellables)
        settings.$repeatSeconds.sink { [weak self] v in self?.engine.repeatInterval = Double(v) }.store(in: &cancellables)

        AudioSessionManager.activate()
        floating.attach()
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

    private func hook(_ e: SessionEngine) {
        e.repeatInterval = Double(settings.repeatSeconds)
        e.onAlert = { [weak self] in self?.playAlert() }
        e.onChange = { [weak self] in self?.changed() }
    }

    /// Until another second shows on screen (nil while nothing moves).
    private var untilNextSecond: Double? {
        guard let r = rest else { return engine.untilNextSecond }
        return r.over || ending ? nil : 1 - max(0, time.now().timeIntervalSince(r.startedAt)).truncatingRemainder(dividingBy: 1)
    }

    /// Wakes up when the second on screen changes, and not once more: nothing runs in between, and nothing at all while paused.
    /// Only the floating window wants a frame twice as often, paused or not.
    private func tickLater() {
        timer?.invalidate()
        timer = nil
        guard ticking, !engine.isFinished, let wait = floating.isActive ? min(0.5, untilNextSecond ?? 0.5) : untilNextSecond else { return }
        let t = Timer(timeInterval: wait + 0.004, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick(); self?.tickLater() }
        }
        t.tolerance = 0.015
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func tick() {
        if rest == nil { engine.tick() } else { beat &+= 1 }
        advance()
        // no frames are drawn for a window nobody sees
        if floating.autoFloat || floating.isActive { floating.refresh() }
        if !engine.isPaused, Date().timeIntervalSince(lastLiveSave) > 30 { saveLive() }
    }

    // MARK: By your own pace

    /// All the slides of this session.
    var slides: Int { StudyPart.pages(parts) ?? engine.pagesPlanned ?? 0 }

    /// Where you are now. The end of the clock moves with how it is really going, and with the last slide it is over.
    func count(to n: Int) {
        guard let perSlide, slides > 0, !engine.isFinished else { return }
        seen = time.now()
        let before = count
        count = min(slides, max(0, n))
        guard count != before else { return }
        // the files are done one after the other
        var left = count
        if parts.contains(where: { $0.pages != nil }) {
            for i in parts.indices {
                let has = parts[i].pages ?? 0, here = min(left, has)
                left -= here
                parts[i].done = here > 0 ? here : nil
                parts[i].finished = has > 0 && here == has
            }
        }
        let rest = PaceModel.left(expected: perSlide, done: count, of: slides, after: engine.activeSeconds)
        if count == slides {
            engine.completeNow()
            if !muted, settings.sound != .none { sound.ring() }
        } else if engine.isComplete {
            sound.stopRinging()
            engine.reopen(end: engine.activeSeconds + rest)
        } else {
            engine.move(end: count == 0 ? engine.expected ?? engine.target : engine.activeSeconds + rest)
        }
        changed()
    }

    // MARK: Study and rest by turns

    /// Goes on to the break or to the next round when its time has come. The iPad may have slept through several of them.
    func advance() {
        guard let plan = pomodoro else { return }
        for _ in 0..<50 {
            guard !ending, !engine.isFinished else { return }
            let now = time.now()
            if let r = rest {
                guard !r.over, now >= r.endsAt else { return }
                if plan.goesOn, r.endsAt.timeIntervalSince(seen) < Self.alone {
                    nextRound(at: r.endsAt, byItself: true)
                } else {
                    rest?.over = true
                    ring(for: r.endsAt)
                    changed()
                    return
                }
            } else {
                engine.tick()
                guard engine.isComplete, !plan.isLast(round), let bell = engine.completedAt else { return }
                rest = Rest(startedAt: bell, length: plan.rest)
                changed()
            }
        }
    }

    /// Saves the round with what you said about it, and starts the next one from `date`.
    private func nextRound(at date: Date, byItself: Bool) {
        guard let plan = pomodoro else { return }
        var s = engine.finish()
        s.fill(with: parts)
        store.addSession(s)
        for p in parts where p.finished { store.completeLesson(named: p.name, subjectID: s.subjectID, pages: p.pages) }
        savedRounds += 1
        earlier += s.activeSeconds
        // what is finished stays behind; the rest starts with a clean count
        parts = parts.filter { !$0.finished }.map { StudyPart(name: $0.name, pages: $0.pages) }
        parts += coming.filter { c in !parts.contains { $0.id == c.id } }
        coming = []
        let e = SessionEngine(subject: engine.subject, fileName: StudyPart.title(parts), mode: .countdown, pagesPlanned: StudyPart.pages(parts), countdown: plan.focus, time: time, from: date)
        e.committeeID = engine.committeeID
        e.ways = engine.ways
        round += 1
        rest = nil
        self.byItself = byItself
        engine = e
        hook(e)
        if byItself { ring(for: date) }
        changed()
        sendOff()
    }

    /// Seconds left of the break.
    var restLeft: Double { rest.map { $0.over ? 0 : max(0, $0.endsAt.timeIntervalSince(time.now())) } ?? 0 }
    /// The round that is on, or the one that comes after this break.
    var nextOne: Int { rest == nil ? round : round + 1 }
    var stage: SessionStage { SessionStage(engine: engine, rest: rest, restLeft: restLeft, round: round, rounds: pomodoro?.rounds ?? 0, plan: pomodoro) }

    /// Back to work before the break is over, or when it waits for you.
    func endRest() {
        guard rest != nil, !ending else { return }
        sound.stopRinging()
        seen = time.now()
        nextRound(at: time.now(), byItself: false)
    }

    func extendRest(minutes: Int) {
        guard var r = rest else { return }
        sound.stopRinging()
        seen = time.now()
        if r.over { r = Rest(startedAt: time.now(), length: Double(minutes) * 60) } else { r.length += Double(minutes) * 60 }
        rest = r
        changed()
    }

    /// The bell of a break. Not when its moment passed long ago: then it has already rung outside.
    private func ring(for date: Date) {
        guard !muted, settings.sound != .none, abs(time.now().timeIntervalSince(date)) < 5, !(inBackground && !floating.isActive) else { return }
        sound.ring()
    }

    /// Every bell still ahead.
    var bells: [Pomodoro.Bell] {
        let now = time.now()
        if let plan = pomodoro {
            let alone = seen.addingTimeInterval(Self.alone)
            if let r = rest { return r.over ? [] : plan.bells(round: round, restEnds: r.endsAt, alone: alone).filter { $0.date > now } }
            return engine.isPaused || engine.isComplete ? [] : plan.bells(round: round, studyEnds: now.addingTimeInterval(max(0, engine.remaining)), alone: alone)
        }
        return engine.ringsAt.map { [Pomodoro.Bell(date: $0, kind: engine.goesPast ? .past : .end, round: 1)] } ?? []
    }

    /// The session on screen (for the Shortcuts / AssistiveTouch actions).
    static weak var current: SessionController?

    // MARK: User actions

    func nextSlide() { engine.nextSlide() }
    func undo() { engine.undo() }
    func togglePause() { if rest != nil { endRest() } else { engine.togglePause() } }
    func toggleFloating() { floating.toggle() }

    /// The one button of the floating window: go on, the next slide, or pause.
    private func windowPressed() {
        seen = time.now()
        if rest != nil { endRest() } else if engine.isPaused { engine.resume() } else if engine.hasSlides { engine.nextSlide() } else { engine.pause() }
    }

    func extendCountdown(minutes: Int) { engine.extendCountdown(by: minutes * 60) }

    func setTarget(_ seconds: Int) {
        guard engine.hasSlides else { return }
        engine.setTarget(seconds)
        store.setTarget(Int(engine.target), for: engine.subject.id)
    }

    /// Stops the clock for the end-of-session sheet (studying can still go on).
    func holdForEnding() {
        ending = true
        if !engine.isPaused { engine.pause() }
    }

    /// Back from the last step without ending.
    func goOn(resume: Bool) {
        ending = false
        if resume && rest == nil { engine.resume() }
        advance()
        tickLater()
    }

    /// Ends and saves the session. Every session is kept; it can only get notes later.
    /// A session started without a subject can be given one here, before it is saved.
    @discardableResult
    func end(pagesDone: Int? = nil, note: String = "", finishedLesson: Bool = false, subject: Subject? = nil,
             lesson: String? = nil, method: StudyMethod? = nil, parts: [StudyPart]? = nil, ways: [StudyWay]? = nil,
             leaveOutPast: Bool = false, syncAfter: Bool = true) -> StudySession {
        if leaveOutPast { engine.leaveOutPast() }
        // by your own pace, being done is what counts, not the clock
        if perSlide != nil, slides > 0, (parts.map { !$0.isEmpty && $0.allSatisfy(\.finished) } ?? false) || (pagesDone ?? StudyPart.done(parts ?? []) ?? 0) >= slides { engine.completeNow() }
        if let ways = ways ?? method.map({ [StudyWay($0)] }) { engine.ways = ways }
        var session = engine.finish()
        session.pagesDone = pagesDone
        session.note = note.trimmed
        if let subject {
            session.subjectID = subject.id
            session.subjectName = subject.name
        }
        if let lesson, !lesson.trimmed.isEmpty { session.fileName = lesson.trimmed }
        let files = parts ?? (self.parts.count > 1 ? self.parts : [])
        session.fill(with: files)
        store.addSession(session)
        if finishedLesson && files.isEmpty { store.completeLesson(named: session.fileName, subjectID: session.subjectID) }
        for p in files where p.finished { store.completeLesson(named: p.name, subjectID: session.subjectID, pages: p.pages) }
        shutDown()
        if syncAfter { sendOff() }
        return session
    }

    /// Copies what was just saved to where you want it: Sanad, Google Drive, Forest.
    private func sendOff() {
        guard !LaunchOptions.isUnitTest else { return }
        let store = store, settings = settings
        Task {
            if settings.autoSend && settings.hasWebhook { await SanadSync.shared.sendPending(store: store, settings: settings) }
            await RelaySync.shared.send(store: store, settings: settings, force: true)
            await DriveSync.shared.sync(store: store)
            await ForestSync.shared.plantPending(store: store, settings: settings)
        }
    }

    /// Started by mistake, or a round that began without you: leaves without a record of it. Otherwise only possible in the first minute.
    var canDiscard: Bool { byItself || (engine.activeSeconds < 60 && !engine.isComplete) }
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
            if rest == nil { engine.tick() }
            advance()
            seen = time.now()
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

    /// The bells while the app is asleep: real alarms where the iPad allows them, otherwise notifications.
    /// While the floating window keeps the app awake it rings by itself; the others then wait two seconds longer and are taken back.
    private func scheduleBell() {
        let now = time.now(), late = floating.isActive ? 2.0 : 0
        let ahead = engine.isFinished ? [] : bells.map { (bell: $0, wait: $0.date.timeIntervalSince(now) + late) }.filter { $0.wait > 1 }
        guard !ahead.isEmpty else { return }
        let loud = !muted && settings.sound != .none
        for (id, b) in zip(Self.reminderIDs, ahead) {
            let content = UNMutableNotificationContent(), text = Self.words(for: b.bell, plan: pomodoro, length: engine.target)
            content.title = text.title
            content.body = text.body
            if loud { content.sound = UNNotificationSound(named: UNNotificationSoundName(SoundPlayer.bellFile)) }
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: b.wait, repeats: false)))
        }
        guard loud, settings.bellBreaksThrough, BellAlarm.isPossible else { return }
        // setting an alarm takes a moment; the iPad waits for it before the app goes to sleep
        var token = UIBackgroundTaskIdentifier.invalid
        token = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(token); token = .invalid }
        let list = ahead.map { (date: Date().addingTimeInterval($0.wait), title: Self.words(for: $0.bell, plan: pomodoro, length: engine.target).title) }, tint = engine.subject.color
        let earlier = bellTask
        bellTask = Task { [weak self] in
            await earlier?.value
            if Task.isCancelled {
                // paused or opened again meanwhile
            } else {
                let set = await BellAlarm.set(list, tint: tint)
                if let self, self.inBackground, !Task.isCancelled { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: Array(Self.reminderIDs.prefix(set))) } else { BellAlarm.cancel() }
            }
            if token != .invalid { UIApplication.shared.endBackgroundTask(token); token = .invalid }
        }
    }

    /// What a bell says.
    static func words(for b: Pomodoro.Bell, plan: Pomodoro?, length: Double) -> (title: String, body: String) {
        switch b.kind {
        case .end:
            return (Lang.f("%@. Done.", Fmt.duration(plan.map { $0.rounds > 1 ? $0.focus * Double($0.rounds) : length } ?? length)), Lang.t("You studied to the bell. Come back and save it."))
        case .past:
            return (Lang.f("%@ are over", Fmt.duration(length)), Lang.t("Finished? Save it. If not, the clock goes on until you stop."))
        case .rest:
            return (Lang.f("Round %@ is done", Fmt.num(b.round)), Lang.f("Rest for %@.", Fmt.duration(plan?.rest ?? 0)))
        case .study:
            return (Lang.t("The break is over"), Lang.f("Round %@ has begun.", Fmt.num(b.round)))
        case .ready:
            return (Lang.t("The break is over"), Lang.f("Round %@ is waiting for you.", Fmt.num(b.round)))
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
        c.advance()
        c.seen = c.time.now()
        action(c)
        await SessionCardCenter.shared.flush()
    }

    static func connectOutside() {
        SessionActions.next = { await fromOutside { if $0.engine.hasSlides { $0.nextSlide() } else { $0.togglePause() } } }
        SessionActions.pause = { await fromOutside { $0.togglePause() } }
        SessionActions.longer = { await fromOutside { if $0.rest != nil { $0.extendRest(minutes: 5) } else { $0.extendCountdown(minutes: 5) } } }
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

    private func changed() {
        saveLive()
        floating.refresh(force: true)
        card.update(self)
        tellOutside()   // changed from the card, the notification or the floating window
        tickLater()
    }

    private func saveLive() {
        guard !engine.isFinished else { return }
        lastLiveSave = Date()
        var s = engine.snapshot()
        s.parts = parts.isEmpty ? nil : parts
        if let pomodoro { s.pomodoro = pomodoro; s.round = round; s.rest = rest; s.byItself = byItself }
        if count > 0 { s.count = count }
        store.saveLive(s)
    }
}
