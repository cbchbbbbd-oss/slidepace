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
    private var calmSaid = ""

    /// The files of this round, with what you have said about them so far: the ones behind you, the one that is on, and the ones still to come.
    @Published var parts: [StudyPart]
    /// What was studied when. The last one is on now.
    @Published private(set) var legs: [StudyLeg]
    /// Chosen in a break, for the round after it.
    @Published var coming: [StudyPart] = []
    /// Study and rest by turns (nil: just one session).
    private(set) var pomodoro: Pomodoro?
    @Published private(set) var round = 1
    /// The break that is on now. The round before it is not saved until the break ends, so you can still say how far you got.
    @Published private(set) var rest: Rest?
    /// Moves with every second of a break.
    @Published private(set) var beat = 0
    /// By your own pace: seconds a slide that were expected at the start (nil: another kind of session).
    private(set) var perSlide: Double?
    /// What each file added later is expected to take for a slide.
    private var paces: [String: Double] = [:]
    /// The book that is being read (nil: you are studying), and the page it was opened at.
    let book: Book?
    let fromPage: Int?
    /// The last stop, while you haven't said yet what it was for.
    @Published private(set) var question: StudyPause?
    /// Thoughts you parked. They end up in the session's note.
    @Published private(set) var jots: [Jot] = []
    /// One line written before the start: what will be done when it rings. It is only shown, never put into a record.
    @Published var intent = "" { didSet { if intent != oldValue { changed() } } }
    /// Slides counted while no file was on.
    @Published private(set) var loose = 0
    /// What was written down when the time was up, until you go on or leave.
    @Published private(set) var banked: Banked?
    /// What you are saying about it on the page after the bell. It is written down when you go on, leave, or put the app away.
    @Published var remarks = Remarks()
    /// The page can go: everything is written down.
    @Published private(set) var isOver = false

    struct Banked {
        var seconds: Double
        var records: [StudySession]
        /// What was said about the files and the slides without one, up to now.
        var parts: [StudyPart]
        var loose: Int
    }
    struct Remarks: Equatable {
        var parts: [StudyPart] = []
        var loose: Int?
        var note = ""
    }
    /// Studying without a subject: so long he can still say what it was before it is written down as it is.
    static let askFirst: Double = 120
    /// Study time of the rounds saved so far.
    private(set) var earlier = 0.0
    private(set) var savedRounds = 0
    /// How the kingdom stood before the first round was written down: at the end it is told what all of them have brought it.
    private var realmBefore: RealmBrain.Stand?
    /// This round began without you doing anything. If you weren't there, you may leave it out.
    private(set) var byItself = false
    /// The last time you were surely there. Rounds don't begin by themselves for ever after it.
    private var seen: Date
    static let tooLongAlone: Double = 8 * 3600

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
                     forecast: PaceModel.Forecast? = nil, goesPast: Bool = false, aim: PrayerAim? = nil,
                     store: Store, settings: AppSettings, sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        var files = parts.isEmpty && !fileName.isEmpty ? [StudyPart(name: fileName, pages: pagesPlanned)] : parts
        // slides without a file still have to be counted
        if files.isEmpty, forecast != nil, let pagesPlanned { files = [StudyPart(name: "", pages: pagesPlanned)] }
        for i in files.indices { files[i].subject = files[i].subject ?? subject.id; files[i].subjectName = files[i].subjectName ?? subject.name }
        let pages = StudyPart.pages(files) ?? pagesPlanned
        let estimate = files.count > 1 || files.first?.again == true ? store.estimate(parts: files, subjectID: subject.id) : pages.flatMap { store.estimate(pages: $0, subjectID: subject.id, file: files.first?.name) }
        let e = SessionEngine(subject: subject, fileName: files.first?.name ?? "", mode: mode, pagesPlanned: pages,
                              estimate: estimate, countdown: pomodoro?.focus(of: 1) ?? countdown.map(Double.init), time: time)
        e.committeeID = store.currentCommitteeID
        e.ways = ways.isEmpty ? method.map { [StudyWay($0)] } ?? [] : ways
        if let forecast, mode == .countdown {
            e.expected = forecast.seconds
            e.goesPast = goesPast
        }
        if let aim, mode == .countdown { e.wait(for: aim) }
        self.init(engine: e, parts: files, pomodoro: mode == .countdown ? pomodoro : nil, store: store, settings: settings, sound: sound, time: time, startTimer: startTimer)
        if let perSlide { for p in files { paces[p.id] = perSlide } }
    }

    /// Sits down with a book. The clock is the same; what it counts goes to the book and to nothing else.
    convenience init(reading b: Book, from page: Int? = nil, countdown: Int? = nil, store: Store, settings: AppSettings,
                     sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        let e = SessionEngine(subject: b.subject, fileName: "", mode: countdown == nil ? .stopwatch : .countdown, pagesPlanned: nil, estimate: nil, countdown: countdown.map(Double.init), time: time)
        self.init(engine: e, parts: [], pomodoro: nil, book: b, fromPage: page, store: store, settings: settings, sound: sound, time: time, startTimer: startTimer)
    }

    /// Goes on with a session that was running when the app was closed.
    convenience init(resuming snap: LiveSnapshot, store: Store, settings: AppSettings,
                     sound: SoundPlayer = .shared, time: TimeSource = SystemTime(), startTimer: Bool = true) {
        let book = snap.book.map { id in store.book(id) ?? Book(id: id, title: snap.subjectName) }
        let subject = book?.subject ?? store.subject(snap.subjectID) ?? Subject(id: snap.subjectID, name: snap.subjectName, colorIndex: 0, secondsPerSlide: 300)
        let files = snap.parts ?? (snap.fileName.isEmpty ? [] : [StudyPart(name: snap.fileName, pages: snap.pagesPlanned, subject: subject.id, subjectName: subject.name)])
        self.init(engine: SessionEngine(resuming: snap, subject: subject, time: time), parts: files, legs: snap.legs, pomodoro: snap.pomodoro, round: snap.round ?? 1, rest: snap.rest,
                  seen: snap.savedAt, book: book, fromPage: snap.fromPage, store: store, settings: settings, sound: sound, time: time, startTimer: startTimer)
        byItself = snap.byItself ?? false
        jots = snap.jots ?? []
        intent = snap.intent ?? ""
        loose = snap.loose ?? 0
        catchUp()
        seen = time.now()
        saveLive()
    }

    private init(engine: SessionEngine, parts: [StudyPart], legs: [StudyLeg]? = nil, pomodoro: Pomodoro?, round: Int = 1, rest: Rest? = nil, seen: Date? = nil,
                 book: Book? = nil, fromPage: Int? = nil, store: Store, settings: AppSettings, sound: SoundPlayer, time: TimeSource, startTimer: Bool) {
        self.store = store
        self.settings = settings
        self.sound = sound
        self.time = time
        self.engine = engine
        self.parts = parts
        self.legs = legs ?? [Self.leg(engine.subject, parts.first, from: 0, at: engine.startedAt)]
        self.pomodoro = pomodoro
        self.book = book
        self.fromPage = fromPage
        self.seen = seen ?? time.now()
        savedRounds = round - 1
        perSlide = engine.expected.flatMap { e in (StudyPart.pages(parts) ?? engine.pagesPlanned).flatMap { $0 > 0 ? e / Double($0) : nil } }
        todayBefore = book == nil ? store.todaySeconds() : store.readingToday()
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
        // told before they change: look when they have
        settings.$calmSound.map { _ in }.merge(with: settings.$calmVolume.map { _ in }, $muted.map { _ in }, $rest.map { _ in })
            .receive(on: DispatchQueue.main).sink { [weak self] in self?.calm() }.store(in: &cancellables)
        floating.attach()
        stayAwake()
        saveLive()
        if startTimer { ticking = true; tickLater() }
        card.begin(self, enabled: settings.sessionCard)
        WidgetSync.soon()
        if (!LaunchOptions.isUITest || LaunchOptions.realNotices) && !LaunchOptions.isUnitTest {
            let asksForAlarm = engine.isCountdown && settings.bellBreaksThrough
            Task { [weak self] in
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                await NoticePermission.shared.look()
                self?.tellOutside()
                if asksForAlarm { await BellAlarm.ask() }
            }
        }
    }

    /// The screen stays on while you study. While the clock stands still it may go dark like everywhere else.
    private func stayAwake() { UIApplication.shared.isIdleTimerDisabled = settings.keepAwake && !engine.isFinished && (!engine.isPaused || engine.isComplete) }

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

    /// Until there is something to do again: the next second, or the moment at which what was studied is written down.
    private var untilNextLook: Double? {
        guard rangOut else { return untilNextSecond }
        return wantsSubject ? max(0, Self.askFirst - (engine.sinceCompletion ?? 0)) : 0
    }

    /// Wakes up when the second on screen changes, and not once more: nothing runs in between, and nothing at all while paused.
    /// Only the floating window wants a frame twice as often, paused or not.
    private func tickLater() {
        timer?.invalidate()
        timer = nil
        guard ticking, !engine.isFinished || banked != nil, let wait = floating.isActive ? min(0.5, untilNextLook ?? 0.5) : untilNextLook else { return }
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
        bank()
        // no frames are drawn for a window nobody sees
        if floating.autoFloat || floating.isActive { floating.refresh() }
        if !engine.isPaused, Date().timeIntervalSince(lastLiveSave) > 30 { saveLive(); calm() }
    }

    // MARK: The road

    /// The next sitting goes on to the next road.
    private static func onward(_ l: [String]?) -> [String]? {
        guard let l, let first = l.first else { return nil }
        return Array(l.dropFirst()) + [first]
    }

    /// Which way the light goes: the painted roads or the sky, beginning with the one he picked. Without a word from him it is as the settings have it.
    func pave(_ look: StudyLook? = nil, pick: String? = nil) {
        if look != nil, pomodoro != nil { pomodoro?.road = pick.flatMap { Roads.long($0) == nil ? nil : $0 } }
        let look = look ?? (pomodoro?.road == nil ? settings.studyLook : .road), pick = pick ?? pomodoro?.road ?? settings.roadPick
        let way = look == .dial ? nil : store.ways(look, startedAt: engine.startedAt, pick: pick, anew: pomodoro?.anew == true && round == 1)
        let stages = pomodoro.flatMap { $0.road == nil ? nil : $0.stages(of: round) } ?? 0
        guard way != engine.road || stages != engine.stages else { return }
        engine.road = way
        engine.stages = stages
        saveLive()
    }

    /// The study page opens: it gets its road, unless it has one or wants the round clock.
    func setOff() {
        guard engine.road == nil, banked == nil, settings.studyLook != .dial || pomodoro?.road != nil else { return }
        pave()
    }

    // MARK: The file that is on

    private func at(_ l: StudyLeg) -> Int? { parts.firstIndex { ($0.subject ?? l.subject) == l.subject && $0.again == l.isAgain && $0.name.caseInsensitiveCompare(l.file) == .orderedSame } }
    private static func leg(_ s: Subject, _ p: StudyPart?, from: Double, at: Date) -> StudyLeg { StudyLeg(subject: s.id, subjectName: s.name, file: p?.name ?? "", from: from, startedAt: at, again: p?.again == true ? true : nil) }
    private var here: Int? { legs.last.flatMap(at) }
    /// The file being studied now (nil: none).
    var current: StudyPart? { here.map { parts[$0] } }
    /// Files you chose and have not come to yet.
    var queue: [StudyPart] { parts.enumerated().filter { i, p in i != here && !p.finished && !legs.contains { at($0) == i } }.map(\.element) }

    /// Study time that went into a file so far.
    func seconds(on p: StudyPart) -> Double {
        var sum = 0.0
        for (i, l) in legs.enumerated() where at(l).map({ parts[$0].id }) == p.id { sum += max(0, (i + 1 < legs.count ? legs[i + 1].from : engine.activeSeconds) - l.from) }
        return sum
    }
    /// Study time of the file (or of the stretch without one) that is on now.
    var secondsHere: Double { current.map(seconds(on:)) ?? max(0, engine.activeSeconds - (legs.last?.from ?? 0)) }
    /// It went from one to the next, so the clock knows what each one took.
    var measured: Bool { legs.count > 1 }
    /// Study time that went into no file at all.
    var alone: Double {
        var sum = 0.0
        for (i, l) in legs.enumerated() where at(l) == nil { sum += max(0, (i + 1 < legs.count ? legs[i + 1].from : engine.activeSeconds) - l.from) }
        return sum
    }
    /// How many subjects this session has touched.
    var subjects: Int { Set(legs.map(\.subject)).count }
    /// The files to ask about at the end. Measured: the ones that were on. Otherwise you may have been in any of this subject.
    var asked: [StudyPart] {
        measured ? parts.enumerated().filter { i, p in p.finished || legs.contains { at($0) == i } }.map(\.element) : parts.filter { ($0.subject ?? engine.subject.id) == engine.subject.id }
    }

    /// Says how far the file that is on got: all of it, some slides, or nothing.
    func say(done: Int?, finished: Bool) {
        guard let i = here else { return }
        parts[i].done = finished ? parts[i].pages ?? done : done
        parts[i].finished = finished
        if finished, !parts[i].name.isEmpty { justFinished = parts[i] }
        if banked != nil {
            // written down already: then it is a word about it
            for j in remarks.parts.indices where remarks.parts[j].id == parts[i].id { remarks.parts[j] = parts[i] }
            settle(parts: [parts[i]])
        }
        changed()
    }
    /// The file that is on is done. With others waiting the next one begins at once; otherwise you are asked what comes next (true).
    func finishFile() -> Bool {
        guard let now = current else { return true }
        seen = time.now()
        if perSlide != nil, slides > 0 { count(to: slides); return false }
        say(done: now.done, finished: true)
        guard let next = queue.first else { return true }
        turn(to: next)
        if now.name == justFinished?.name { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        return false
    }

    /// All slides of the file that is on, also those done before today.
    var wholeSlides: Int? {
        guard let p = current, let n = p.pages else { return nil }
        if p.again { return n }
        let subject = p.subject ?? engine.subject.id, known = store.knownPages(p.name, subjectID: subject)
        return Store.left(known, before: store.pagesDone(of: p.name, subjectID: subject)) == n ? known : n
    }

    /// All slides of the file you just finished, if you write them down.
    func hadSlides(_ n: Int) {
        guard n > 0, let i = here else { return }
        let subject = parts[i].subject ?? engine.subject.id, left = parts[i].again ? n : Store.left(n, before: store.pagesDone(of: parts[i].name, subjectID: subject)) ?? n
        parts[i].pages = left
        if parts[i].finished { parts[i].done = left; justFinished = parts[i] }
        store.setPages(parts[i].name, subjectID: subject, n)
        changed()
    }

    /// The file finished last, for the line that says how it went.
    @Published private(set) var justFinished: StudyPart?

    /// Goes over to another file, of the same subject or another one, or to none. The clock never stops for it.
    func turn(to next: StudyPart?, of other: Subject? = nil) {
        guard !engine.isFinished else { return }
        seen = time.now()
        let s = other ?? next?.subject.flatMap { store.subject($0) } ?? engine.subject
        var file = "", again = false
        if var n = next, !n.name.trimmed.isEmpty {
            n.name = n.name.trimmed
            again = n.again
            n.subject = s.id
            n.subjectName = s.name
            if let i = parts.firstIndex(where: { $0.id == n.id }) {
                parts[i].finished = false          // back to it, so it isn't done after all
                if let p = n.pages { parts[i].pages = p }
                file = parts[i].name
            } else {
                parts.append(n)
                file = n.name
            }
        }
        func same(_ l: StudyLeg) -> Bool { l.subject == s.id && l.isAgain == again && l.file.caseInsensitiveCompare(file) == .orderedSame }
        guard let l = legs.last, !same(l) else { return }
        let active = engine.activeSeconds, on = StudyPart(name: file, again: again)
        // nothing was studied since the last change: this one takes its place
        if active - l.from < 1 {
            legs[legs.count - 1] = Self.leg(s, on, from: l.from, at: l.startedAt)
            // the same as before that? then it simply goes on
            if legs.count > 1, same(legs[legs.count - 2]) { legs.removeLast() }
        } else {
            legs.append(Self.leg(s, on, from: active, at: time.now()))
        }
        // a file you only opened by mistake leaves no trace
        parts.removeAll { p in !p.finished && p.done == nil && p.id != current?.id && !legs.contains { at($0).map { parts[$0].id } == p.id } && passed.contains(p.id) }
        if let c = current { passed.insert(c.id) }
        engine.change(subject: s, file: file, pages: StudyPart.pages(parts))
        if engine.isStopwatch { engine.estimate = left.map { active + $0 } }
        // by your own pace there is more to do now, so the clock goes on
        if perSlide != nil, engine.isComplete, let left, left > 0 { sound.stopRinging(); engine.reopen(end: active + left) } else { moveEnd() }
        changed()
    }
    /// Files that have been on.
    private var passed = Set<String>()

    /// Time the slides still to do will take, over all files that aren't finished (nil: no slides were given).
    var left: Double? {
        var sum = 0.0, any = false
        for (i, p) in parts.enumerated() where !p.finished {
            guard let n = p.pages, n > 0 else { continue }
            any = true
            let per = pace(of: p)
            sum += i == here ? PaceModel.left(expected: per, done: p.done ?? 0, of: n, after: seconds(on: p)) : Double(max(0, n - (p.done ?? 0))) * per
        }
        return any ? sum : nil
    }

    /// Seconds a slide of this file will take.
    func pace(of p: StudyPart) -> Double {
        if let known = paces[p.id] { return known }
        let subject = p.subject.flatMap { store.subject($0) } ?? engine.subject
        let per = exp(store.paceModel.pace(subject: subject.id, file: p.name, ways: Set(engine.ways.map(\.name)).union(p.again ? [StudySession.again] : []), fallback: Double(subject.secondsPerSlide)).log)
        paces[p.id] = per
        return per
    }

    // MARK: By your own pace

    /// The slides of the file that is on, and how many of them are done.
    var slides: Int { current?.pages ?? 0 }
    var count: Int { current?.done ?? 0 }

    private func moveEnd() {
        guard perSlide != nil, let left else { return }
        engine.move(end: count == 0 && legs.count == 1 && !parts.contains(where: \.finished) ? engine.expected ?? engine.target : engine.activeSeconds + left)
    }

    /// Where you are now. The end of the clock moves with how it is really going. With the last slide of a file the next one begins; with the last file it is over.
    func count(to n: Int) {
        guard perSlide != nil, let i = here, slides > 0, !engine.isFinished else { return }
        seen = time.now()
        let to = min(slides, max(0, n))
        guard to != count else { return }
        parts[i].done = to > 0 ? to : nil
        parts[i].finished = to == slides
        if parts[i].finished, !parts[i].name.isEmpty { justFinished = parts[i] }
        if to == slides, let next = queue.first {
            turn(to: next)
        } else if to == slides {
            engine.completeNow()
            if !muted, settings.sound != .none { sound.ring(tune(at: time.now())) }
        } else if engine.isComplete {
            sound.stopRinging()
            engine.reopen(end: engine.activeSeconds + (left ?? 0))
        } else {
            moveEnd()
        }
        changed()
    }

    // MARK: Slides on every clock

    /// The slide timer counts by itself; on every other clock you say how many are behind you, with a file or without one.
    var canTally: Bool { !engine.hasSlides && book == nil && !engine.isFinished }
    /// Slides done of the file that is on, or of what has no file.
    var counted: Int { engine.hasSlides ? engine.lapMarks.count : current.map { $0.done ?? 0 } ?? loose }

    /// So many slides are done. By your own pace the end of the clock moves with them; on the other clocks they are only counted.
    func tally(to n: Int) {
        guard perSlide == nil || slides == 0 else { count(to: n); return }
        guard canTally else { return }
        seen = time.now()
        let to = max(0, min(slides > 0 ? slides : 9999, n))
        if let i = here {
            parts[i].done = to > 0 ? to : nil
            if slides > 0 {
                let all = to == slides
                if all, !parts[i].finished, !parts[i].name.isEmpty { justFinished = parts[i] }
                parts[i].finished = all
            }
        } else {
            loose = to
        }
        changed()
    }

    // MARK: Stops

    /// What you are doing now, said before you leave or on the notification that calls you back. The same one again takes it back.
    func stopFor(_ name: String) {
        guard engine.pausedAt != nil else {
            // already back at work: then it was the last stop
            if let last = engine.pauses.last, last.reason == nil { question = nil; engine.say(name, for: last.start) }
            return
        }
        engine.say(engine.pausedFor == name ? nil : name)
    }

    /// What the last stop was for. nil: you'd rather not say.
    func answer(_ reason: PauseReason?) {
        guard let q = question else { return }
        question = nil
        if let reason { engine.say(reason.name, for: q.start) }
        changed()
    }

    /// Back at work. A longer stop is asked about, unless you said before you left what it was for.
    private func resumed(after stops: Int) {
        guard settings.askAfterMinutes > 0, engine.pauses.count > stops, let p = engine.pauses.last, p.reason == nil, p.seconds >= LaunchOptions.askAfterSeconds ?? Double(settings.askAfterMinutes) * 60 - 1 else { question = nil; return }
        question = p
    }

    // MARK: Thoughts

    func park(_ text: String) {
        guard !text.trimmed.isEmpty else { return }
        let j = Jot(text: text.trimmed, at: time.now())
        // the session is written down already: then it is a word about it
        if banked != nil { settle(note: j.line); return }
        jots.append(j)
        changed()
    }
    func drop(_ j: Jot) { jots.removeAll { $0.id == j.id }; changed() }

    // MARK: Study and rest by turns

    /// Goes on to the break or to the next round when its time has come. The iPad may have slept through several of them.
    func advance() {
        guard let plan = pomodoro else { return }
        for _ in 0..<50 {
            guard !ending, !engine.isFinished else { return }
            let now = time.now()
            if let r = rest {
                guard !r.over, now >= r.endsAt else { return }
                if plan.goesOn, r.endsAt.timeIntervalSince(seen) < Self.tooLongAlone {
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
                rest = Rest(startedAt: bell, length: plan.rest(after: round))
                changed()
            }
        }
    }

    /// Saves the round with what you said about it, and starts the next one from `date`.
    private func nextRound(at date: Date, byItself: Bool) {
        guard let plan = pomodoro else { return }
        let s = engine.finish()
        keep(s, parts: parts)
        loose = 0
        savedRounds += 1
        earlier += s.activeSeconds
        // the file that was on goes on, or the next one if it is finished; what is finished stays behind, and the rest starts with a clean count
        let on = current.flatMap { $0.finished ? nil : $0.id }
        parts = parts.filter { !$0.finished }.map { StudyPart(name: $0.name, pages: $0.pages, subject: $0.subject, subjectName: $0.subjectName, again: $0.again) }
        parts += coming.map { c in StudyPart(name: c.name, pages: c.pages, subject: c.subject ?? engine.subject.id, subjectName: c.subjectName ?? engine.subject.name) }.filter { c in !parts.contains { $0.id == c.id } }
        coming = []
        let next = parts.first { $0.id == on } ?? parts.first
        let subject = next?.subject.flatMap { store.subject($0) } ?? engine.subject
        let e = SessionEngine(subject: subject, fileName: next?.name ?? "", mode: .countdown, pagesPlanned: StudyPart.pages(parts), countdown: plan.focus(of: round + 1), time: time, from: date)
        e.road = plan.road.map { store.ways(.road, startedAt: date, pick: $0) } ?? Self.onward(engine.road)
        if plan.road != nil { e.stages = plan.stages(of: round + 1) }
        e.committeeID = engine.committeeID
        e.ways = engine.ways
        legs = [Self.leg(subject, next, from: 0, at: date)]
        passed = []
        question = nil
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
    var stage: SessionStage { SessionStage(engine: engine, rest: rest, restLeft: restLeft, round: round, rounds: pomodoro?.rounds ?? 0, plan: pomodoro, intent: intent) }

    /// Writes a finished session down: one record for each subject that was studied in it.
    @discardableResult
    private func keep(_ s: StudySession, parts said: [StudyPart]) -> [StudySession] {
        if realmBefore == nil, !LaunchOptions.isUnitTest { realmBefore = RealmBell.stand(store, now: time.now()) }
        // slides counted without a file belong to the stretch that had none
        var s = s, files = said
        if loose > 0, said.isEmpty, s.pagesDone == nil { s.pagesDone = loose }
        if loose > 0, legs.count > 1, let l = legs.last(where: { $0.file.isEmpty }) { files.append(StudyPart(name: "", done: loose, subject: l.subject, subjectName: l.subjectName)) }
        var records = s.split(legs: legs, parts: files)
        // each thought goes to what was being studied when it came
        for j in jots {
            let i = records.lastIndex { $0.startedAt <= j.at } ?? 0
            records[i].note = records[i].note.isEmpty ? j.line : records[i].note + "\n" + j.line
        }
        jots = []
        // finished, and he wrote how many slides it was: that is all of it from now on
        for p in said where p.finished && !p.again && !p.name.isEmpty && (p.pages ?? 0) == 0 {
            if let n = p.done, n > 0 { store.setPages(p.name, subjectID: p.subject ?? s.subjectID, store.pagesDone(of: p.name, subjectID: p.subject ?? s.subjectID) + n) }
        }
        for r in records { store.addSession(r) }
        for p in said where p.finished && !p.name.isEmpty { store.written(p, subjectID: p.subject ?? s.subjectID, at: time.now()) }
        return records
    }

    // MARK: The time is up

    /// A countdown that has run out, with nothing more to come by itself. Not while the last step is open: that one saves it.
    var rangOut: Bool { engine.isCountdown && engine.isComplete && !engine.isFinished && !ending && book == nil && rest == nil && (pomodoro?.isLast(round) ?? true) }
    /// It has run out, whether it is written down by now or not. Going on is only his word from here on.
    var ends: Bool { banked != nil || rangOut }
    /// Studying without a subject: for two minutes he can still say what it was.
    var wantsSubject: Bool { banked == nil && engine.subject.isGeneral && parts.isEmpty && (engine.sinceCompletion ?? 0) < Self.askFirst }

    /// What was studied is written down at once, sent to the other device and planted. Nothing has to be pressed for it, and nothing goes on by itself.
    /// `subject`: what it was, when it began without one. `now`: whatever it was, it waits no longer.
    @discardableResult
    func bank(_ subject: Subject? = nil, now: Bool = false) -> Bool {
        guard banked == nil, rangOut, subject != nil || now || !wantsSubject else { return false }
        if let subject {
            for i in legs.indices where legs[i].subject == Subject.generalID { legs[i].subject = subject.id; legs[i].subjectName = subject.name }
            engine.change(subject: subject, file: engine.fileName, pages: engine.pagesPlanned)
        }
        var s = engine.finish()
        s.id = StudySession.bellID(startedAt: s.startedAt)
        // the app was closed between writing it down and saying so, or the other device was first: it stands there already
        var records = store.sessions.filter { $0.id == s.id || $0.sitting?.id == s.id }.sorted { $0.startedAt < $1.startedAt }
        if records.isEmpty { records = keep(s, parts: parts) } else { jots = []; earlier -= s.activeSeconds }
        savedRounds += 1
        remarks = Remarks(parts: asked, loose: loose > 0 ? loose : nil)
        banked = Banked(seconds: s.activeSeconds, records: records, parts: parts, loose: loose)
        store.clearLive()
        changed()
        sendOff()
        return true
    }

    /// What he says about it afterwards. What was written down stays as it is: what is new stands beside it, as a word about that record.
    func settle(parts said: [StudyPart]? = nil, loose all: Int? = nil, note: String = "") {
        guard var b = banked, let first = b.records.first, let last = b.records.last else { return }
        var extra: [UUID: [StudyPart]] = [:], told = false
        for p in said ?? [] {
            let subject = p.subject ?? first.subjectID
            func isIt(_ q: StudyPart) -> Bool { (q.subject ?? first.subjectID) == subject && q.again == p.again && Store.same(q.name, p.name) }
            let was = b.parts.first(where: isIt), n = (p.done ?? 0) - (was?.done ?? 0), finished = p.finished && was?.finished != true
            guard n != 0 || finished else { continue }
            told = true
            if let i = b.parts.firstIndex(where: isIt) { b.parts[i].done = p.done; b.parts[i].finished = p.finished } else { b.parts.append(p) }
            if let i = parts.firstIndex(where: isIt) { parts[i].done = p.done; parts[i].finished = p.finished }
            // studied twice in one sitting: it is said where he left it
            let its = b.records.filter { r in r.subjectID == subject && (r.parts?.map(\.name) ?? [r.fileName]).contains { Store.same($0, p.name) } }, r = its.last { $0.isAgain == p.again } ?? its.last ?? last
            extra[r.id, default: []].append(StudyPart(name: p.name, done: n != 0 ? n : nil, finished: finished, seconds: 0))
            guard finished, !p.name.isEmpty else { continue }
            if !p.again, (p.pages ?? 0) == 0, let d = p.done, d > 0 { store.setPages(p.name, subjectID: subject, store.pagesDone(of: p.name, subjectID: subject) + n) }
            store.written(p, subjectID: subject, at: time.now())
        }
        if let all, all != b.loose {
            told = true
            let r = b.records.last { r in r.parts?.contains { $0.name.isEmpty } ?? r.fileName.isEmpty } ?? last
            extra[r.id, default: []].append(StudyPart(name: "", done: all - b.loose, seconds: 0))
            b.loose = all
        }
        store.addSessions(b.records.compactMap { r -> StudySession? in
            guard let l = extra[r.id] else { return nil }
            var s = StudySession(subjectID: r.subjectID, subjectName: r.subjectName, fileName: r.fileName, startedAt: r.endedAt, endedAt: r.endedAt, activeSeconds: 0, laps: [],
                                 targetSeconds: 0, mode: .stopwatch, pagesDone: StudyPart.done(l))
            s.about = r.id
            s.committeeID = r.committeeID
            // a record of a single file has no list of them, unless there is more to say than a number
            s.parts = r.parts != nil || l.contains(where: \.finished) ? l : nil
            return s
        })
        if !note.trimmed.isEmpty { store.addNote(note, to: last.id); told = true }
        banked = b
        if told { sendOff() }
    }

    /// What stands on the page after the bell is written down.
    private func settleRemarks() {
        settle(parts: remarks.parts, loose: remarks.loose ?? 0, note: remarks.note)
        remarks.note = ""
    }

    /// He goes on, because he said so: for so many minutes, or without an end. It is a sitting of its own; the one before stays as it is.
    func more(minutes: Int? = nil) {
        if banked == nil { bank(now: true) } else { settleRemarks() }
        guard let b = banked else { return }
        sound.stopRinging()
        seen = time.now()
        earlier += b.seconds
        // the file that was on goes on, or the next one if it is finished; what was done of each is behind him
        let was = engine, on = current.flatMap { $0.finished ? nil : $0.id }
        parts = parts.filter { !$0.finished }.map { p in StudyPart(name: p.name, pages: p.pages.map { $0 > 0 ? max(1, $0 - (p.done ?? 0)) : $0 }, subject: p.subject, subjectName: p.subjectName, again: p.again) }
        let next = parts.first { $0.id == on } ?? parts.first
        let subject = next?.subject.flatMap { store.subject($0) } ?? was.subject
        let e = SessionEngine(subject: subject, fileName: next?.name ?? "", mode: minutes == nil ? .stopwatch : .countdown, pagesPlanned: StudyPart.pages(parts),
                              countdown: minutes.map { Double(min(Countdown.range.upperBound, max(1, $0)) * 60) }, time: time)
        e.road = Self.onward(was.road)
        e.committeeID = was.committeeID
        e.ways = was.ways
        legs = [Self.leg(subject, next, from: 0, at: e.startedAt)]
        passed = []
        question = nil
        justFinished = nil
        pomodoro = nil
        perSlide = nil
        loose = 0
        byItself = false
        remarks = Remarks()
        banked = nil
        engine = e
        hook(e)
        changed()
    }

    /// Everything is written down already: the page is only closed.
    func leave() {
        if banked == nil { bank(now: true) } else { settleRemarks() }
        guard banked != nil, !isOver else { return }
        shutDown()
        NoticeDesk.shared.saved(banked?.seconds ?? 0, store: store, settings: settings, now: time.now())
        RealmBell.shared.tell(since: realmBefore, store: store, aloud: settings.realmNews, now: time.now())
        isOver = true
    }

    /// The moment may have passed while the iPad slept: the break, the next round, or the end of it all.
    private func catchUp() {
        if rest == nil { engine.tick() }
        advance()
        bank()
    }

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
        sound.ring(tune(at: date))
    }

    /// Every bell still ahead.
    var bells: [Pomodoro.Bell] {
        let now = time.now()
        if let plan = pomodoro {
            let alone = seen.addingTimeInterval(Self.tooLongAlone)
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
    func togglePause() {
        if rest != nil { endRest(); return }
        let stops = engine.pauses.count
        engine.togglePause()
        if engine.isPaused { question = nil } else { resumed(after: stops) }
    }
    func toggleFloating() { floating.toggle() }

    /// The one button of the floating window: go on, the next slide, or pause.
    private func windowPressed() {
        seen = time.now()
        if rest != nil || engine.isPaused || !engine.hasSlides { togglePause() } else { engine.nextSlide() }
    }

    /// Before the bell the countdown gets longer. After it, more minutes are a sitting of their own.
    func extendCountdown(minutes: Int) { if ends { more(minutes: minutes) } else { engine.extendCountdown(by: minutes * 60) } }

    func setTarget(_ seconds: Int) {
        guard engine.hasSlides else { return }
        engine.setTarget(seconds)
        store.setTarget(Int(engine.target), for: engine.subject.id)
    }

    /// Stops the clock for the end-of-session sheet (studying can still go on).
    func holdForEnding() {
        ending = true
        if !engine.isPaused { engine.pause(counted: false) }
    }

    /// Back from the last step without ending.
    func goOn(resume: Bool) {
        ending = false
        if resume && rest == nil { engine.resume() }
        advance()
        bank()
        tickLater()
    }

    /// Ends and saves the session. Every session is kept; it can only get notes later.
    /// A session started without a subject can be given one here, before it is saved.
    @discardableResult
    func end(pagesDone: Int? = nil, note: String = "", finishedLesson: Bool = false, subject: Subject? = nil,
             lesson: String? = nil, method: StudyMethod? = nil, parts: [StudyPart]? = nil, ways: [StudyWay]? = nil,
             leaveOutPast: Bool = false, reasons: [Date: String] = [:], syncAfter: Bool = true) -> StudySession {
        if banked == nil, leaveOutPast { engine.leaveOutPast() }
        for (stop, reason) in reasons { engine.say(reason, for: stop) }
        var said = parts ?? self.parts
        // the only file, without a word about it from the last step
        if said.count == 1, let pagesDone, said[0].done == nil { said[0].done = pagesDone }
        if said.count == 1, finishedLesson { said[0].finished = true }
        // the bell has rung and it is written down: what is said now stands beside it
        if let b = banked {
            settle(parts: said, loose: said.isEmpty ? pagesDone ?? loose : nil, note: note)
            shutDown()
            NoticeDesk.shared.saved(b.seconds, store: store, settings: settings, now: time.now())
            RealmBell.shared.tell(since: realmBefore, store: store, aloud: settings.realmNews, now: time.now())
            return b.records[0]
        }
        // by your own pace, being done is what counts, not the clock
        if perSlide != nil, !said.isEmpty, said.allSatisfy({ $0.finished || ($0.pages ?? 0) > 0 && ($0.done ?? 0) >= $0.pages! }) { engine.completeNow() }
        if let ways = ways ?? method.map({ [StudyWay($0)] }) { engine.ways = ways }
        var session = engine.finish()
        if engine.isCountdown, engine.isComplete { session.id = StudySession.bellID(startedAt: session.startedAt) }
        session.pagesDone = pagesDone
        session.note = note.trimmed
        if let subject {
            // started without a subject: the time before the first one goes to it
            let before = session.subjectID
            session.subjectID = subject.id
            session.subjectName = subject.name
            for i in legs.indices where legs[i].subject == Subject.generalID || legs[i].subject == before { legs[i].subject = subject.id; legs[i].subjectName = subject.name }
            for i in said.indices where said[i].subject == Subject.generalID || said[i].subject == before { said[i].subject = subject.id; said[i].subjectName = subject.name }
        }
        if let lesson, !lesson.trimmed.isEmpty {
            session.fileName = lesson.trimmed
            if said.isEmpty { said = [StudyPart(name: lesson.trimmed, pages: session.pagesPlanned, done: pagesDone, finished: finishedLesson, subject: session.subjectID, subjectName: session.subjectName)] }
        }
        let first = keep(session, parts: said)[0]
        shutDown()
        NoticeDesk.shared.saved(first.activeSeconds, store: store, settings: settings, now: time.now())
        RealmBell.shared.tell(since: realmBefore, store: store, aloud: settings.realmNews, now: time.now())
        if syncAfter { sendOff() }
        return first
    }

    /// Closes the book: writes down how long you read, from which page to which, and what you want to keep of it.
    /// Read to the end, its card says so, and it goes to the finished ones.
    @discardableResult
    func endReading(page: Int? = nil, note: String = "", finished: Bool = false, rating: Int = 0, words: String = "", reasons: [Date: String] = [:], syncAfter: Bool = true) -> Reading? {
        guard let book else { return nil }
        for (stop, reason) in reasons { engine.say(reason, for: stop) }
        let s = engine.finish(), text = ([note.trimmed] + jots.map(\.line)).filter { !$0.isEmpty }.joined(separator: "\n")
        jots = []
        let to = finished ? store.book(book.id)?.pages ?? page : page
        let r = Reading(book: book.id, title: book.title, startedAt: s.startedAt, endedAt: s.endedAt, seconds: s.activeSeconds, from: fromPage, to: to, note: text,
                        mode: s.mode, target: s.mode == .countdown ? s.targetSeconds : nil, pauses: s.pauses)
        store.addReading(r)
        if finished, var b = store.book(book.id) {
            if b.done == nil { b.done = s.endedAt }
            if rating > 0 { b.rating = rating }
            if !words.trimmed.isEmpty { b.words = words.trimmed }
            b.changed = time.now()
            store.save(b)
        }
        shutDown()
        if syncAfter { sendOff() }
        return r
    }

    /// Copies what was just saved to where you want it: Sanad, Google Drive, Forest.
    private func sendOff() {
        guard !LaunchOptions.isUnitTest else { return }
        let store = store, settings = settings
        // what you read is nobody's business but yours: it only goes into your own copy
        if book != nil {
            Task { await RelaySync.shared.send(store: store, settings: settings, force: true); await DriveSync.shared.sync(store: store) }
            return
        }
        Task {
            if settings.autoSend && settings.hasWebhook { await SanadSync.shared.sendPending(store: store, settings: settings) }
            await RelaySync.shared.send(store: store, settings: settings, force: true)
            await DriveSync.shared.sync(store: store)
            await ForestSync.shared.plantPending(store: store, settings: settings)
        }
    }

    /// Started by mistake, or a round that began without you: leaves without a record of it. Otherwise only possible in the first minute.
    var canDiscard: Bool { banked == nil && (byItself || (engine.activeSeconds < 60 && !engine.isComplete)) }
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
        if SessionController.waiting === self { SessionController.waiting = nil }
        floating.detach()
        card.end()
        card.removeQuiet()
        WidgetSync.soon()
        sound.stopRinging()
        store.clearLive()
        UIApplication.shared.isIdleTimerDisabled = false
        cancelReminder()
        // the calm sound ends softly, and only then may other apps have the speaker for themselves
        let quiet = CalmSound.shared.stop()
        Task { @MainActor in
            await quiet?.value
            if SessionController.current == nil { AudioSessionManager.deactivate() }
        }
    }

    // MARK: App going to the background

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            inBackground = true
            askedToEnd = false
            if banked != nil { settleRemarks() }
            saveLive()
            tellOutside()
        case .active:
            inBackground = false
            cancelReminder()
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: Self.reminderIDs)
            card.removeQuiet()
            catchUp()
            seen = time.now()
            tellOutside()
            tickLater()
            if card.isShowing { card.update(self) }
            floating.refresh(force: true)
        default:
            break
        }
    }

    /// Everything that speaks for the session while the app sleeps: the sound at the right moment, and where you stand.
    /// The word that your time is up waits in the system from the first second on, so that it comes whatever happens to the app.
    private func tellOutside() {
        guard !LaunchOptions.isUnitTest else { return }
        cancelReminder()
        if engine.isCountdown { scheduleBell() } else if inBackground { scheduleSlideReminder() }
        guard inBackground else { return }
        if settings.sessionCard && card.needsNotification { card.postQuietly(self) }
        CallBack.set(self, limit: settings.notices == .none ? 0 : settings.callBackMinutes, sessions: store.sessions, now: time.now())
    }

    private func scheduleSlideReminder() {
        guard !floating.isActive, engine.hasSlides, !engine.isPaused, !engine.isFinished, engine.remaining > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = engine.subject.name
        content.body = Lang.t("Time's up for this slide. Flip it.")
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

    /// What will have been studied when it rings.
    private var lengthAtBell: Double { engine.isWaiting && engine.isPaused ? engine.activeSeconds : engine.target }

    /// What drops down at a bell.
    private func notice(_ b: Pomodoro.Bell, sound: Bool) -> UNMutableNotificationContent {
        let text = Self.words(for: b, plan: pomodoro, length: lengthAtBell, reading: book != nil, aim: engine.aim)
        return BellNotice.content(title: text.title, body: text.body, stage: stage, category: b.kind == .end ? (book == nil ? NotificationHandler.saved : BellNotice.category) : b.kind == .past ? BellNotice.past : nil, sound: sound ? tune(at: b.date) : nil)
    }

    /// The hour of prayer: the clock stops for it, or it is called just then. No tune is played, only drops of water, and what sounds under the study is still.
    func atCall(_ date: Date) -> Bool {
        if let aim = engine.aim, engine.isComplete || date >= aim.until.addingTimeInterval(-1) { return true }
        return settings.prayerOn && PrayerBook.shared.calls(at: date)
    }
    private func tune(at date: Date) -> AlarmTune { atCall(date) ? .call : .chosen }

    /// The bells while you are not looking: a notification for each, and where the iPad allows it a real alarm that does the ringing.
    /// While the app is awake (in front, or in the floating window) it rings by itself; the others then wait two seconds longer and are taken back.
    private func scheduleBell() {
        let now = time.now(), late = floating.isActive || !inBackground ? 2.0 : 0
        let ahead = engine.isFinished ? [] : bells.map { (bell: $0, wait: $0.date.timeIntervalSince(now) + late) }.filter { $0.wait > 1 }
        guard !ahead.isEmpty else { return }
        BellNotice.know()
        NotificationHandler.know()
        let loud = !muted && settings.sound != .none
        for (id, b) in zip(Self.reminderIDs, ahead) {
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: notice(b.bell, sound: loud), trigger: UNTimeIntervalNotificationTrigger(timeInterval: b.wait, repeats: false)))
        }
        guard inBackground, loud, settings.bellBreaksThrough, BellAlarm.isPossible else { return }
        // setting an alarm takes a moment; the iPad waits for it before the app goes to sleep
        var token = UIBackgroundTaskIdentifier.invalid
        token = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(token); token = .invalid }
        let list = ahead.map { (date: Date().addingTimeInterval($0.wait), title: Self.words(for: $0.bell, plan: pomodoro, length: lengthAtBell, aim: engine.aim).title, tune: tune(at: $0.bell.date)) }, tint = engine.subject.color
        let earlier = bellTask
        bellTask = Task { [weak self] in
            await earlier?.value
            if Task.isCancelled {
                // paused or opened again meanwhile
            } else {
                let set = await BellAlarm.set(list, tint: tint)
                if let self, self.inBackground, !Task.isCancelled {
                    // the alarm does the ringing; the notification still drops down, only without a second bell
                    for (id, b) in zip(Self.reminderIDs, ahead).prefix(set) {
                        let wait = b.bell.date.timeIntervalSince(self.time.now()) + late
                        if wait > 1 { try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: self.notice(b.bell, sound: false), trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false))) }
                    }
                } else { BellAlarm.cancel() }
            }
            if token != .invalid { UIApplication.shared.endBackgroundTask(token); token = .invalid }
        }
    }

    /// What a bell says.
    static func words(for b: Pomodoro.Bell, plan: Pomodoro?, length: Double, reading: Bool = false, aim: PrayerAim? = nil) -> (title: String, body: String) {
        if let aim, b.kind == .end {
            return (aim.early > 0 ? Lang.f("%@ in %@ minutes", aim.call.name, Fmt.num(aim.early)) : Lang.f("The adhan of %@", aim.call.name), Lang.f("You studied %@. It is saved.", Fmt.duration(max(60, length))))
        }
        if reading { return (Lang.f("%@ complete", Fmt.duration(length)), Lang.t("Your reading time is over. Which page did you get to?")) }
        switch b.kind {
        case .end:
            return (Lang.f("%@ complete", Fmt.duration(plan.map { $0.rounds > 1 ? $0.study ?? length : length } ?? length)), Lang.t("Your time is up, and it is saved. Go on only if you want to."))
        case .past:
            return (Lang.f("%@ complete", Fmt.duration(length)), Lang.t("Finished? Save it. If not, the clock goes on until you stop."))
        case .rest:
            return (Lang.f("Round %@ is done", Fmt.num(b.round)), Lang.f("Rest for %@.", Fmt.duration(plan?.rest(after: b.round) ?? 0)))
        case .study:
            return (Lang.t("The break is over"), Lang.f("Round %@ has begun.", Fmt.num(b.round)))
        case .ready:
            return (Lang.t("The break is over"), Lang.f("Round %@ is waiting for you.", Fmt.num(b.round)))
        }
    }

    private func cancelReminder() {
        bellTask?.cancel()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: Self.reminderIDs)
        CallBack.cancel()
        if engine.isCountdown { BellAlarm.cancel() }
    }

    // MARK: Buttons outside the app (the card, the notification)

    /// Does something to the running session, picking it up first if the iPad had closed the app.
    static func fromOutside(_ action: @MainActor (SessionController) -> Void) async {
        guard let c = current ?? resume(store: .shared, settings: .shared) else {
            SessionCardCenter.shared.end()
            SessionCardCenter.shared.removeQuiet()
            await SessionCardCenter.shared.flush()
            return
        }
        if c.engine.gap != nil { c.engine.keepGap() }   // you are clearly still studying
        c.catchUp()
        c.seen = c.time.now()
        action(c)
        WidgetSync.publish(store: .shared, settings: .shared)   // the app may sleep again at once
        await SessionCardCenter.shared.flush()
    }

    static func connectOutside() {
        SessionActions.next = { await fromOutside { if $0.engine.hasSlides { $0.nextSlide() } else { $0.togglePause() } } }
        SessionActions.pause = { await fromOutside { $0.togglePause() } }
        SessionActions.more = { await fromOutside { if $0.ends || $0.engine.canExtend { $0.extendCountdown(minutes: 15) } } }
        SessionActions.longer = { await fromOutside { if $0.rest != nil { $0.extendRest(minutes: 5) } else { $0.extendCountdown(minutes: 5) } } }
        BellNotice.know()
        NotificationHandler.know()
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
    }

    /// The word that your time is up was tapped, or the card after it: the app opens with what was saved, or with the saving sheet where that is still to do.
    @Published var askedToEnd = false
    static func openToSave() {
        guard let c = current ?? resume(store: .shared, settings: .shared), c.engine.isComplete || c.engine.isPast || c.engine.ringsAt.map({ $0 <= c.time.now() }) ?? false else { return }
        c.askedToEnd = true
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
                // awake, but you are looking at something else (the floating window, another window in front): it drops down all the same
                if !LaunchOptions.isUnitTest, inBackground || UIApplication.shared.applicationState != .active {
                    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.reminderID, content: notice(Pomodoro.Bell(date: time.now(), kind: engine.isPast ? .past : .end, round: round), sound: false), trigger: nil))
                }
                if !muted, settings.sound != .none { sound.ring(tune(at: time.now())) }
            }
            return
        }
        // woken for a moment by a button outside: that slide's reminder has already sounded
        guard !muted, !(inBackground && !floating.isActive) else { return }
        sound.play(settings.sound)
    }

    /// The calm sound under the study, as it is chosen: softer in a break and while the clock stands still. Said again it does nothing, so it stays silent once the headphones were pulled out.
    private func calm() {
        guard SessionController.current === self else { return }
        let kind = muted || atCall(time.now()) ? nil : settings.calmSound, now = "\(kind?.rawValue ?? "") \(settings.calmVolume)"
        if now != calmSaid {
            calmSaid = now
            if let kind { CalmSound.shared.play(kind, volume: Double(settings.calmVolume) / 100) } else { CalmSound.shared.stop() }
        }
        CalmSound.shared.soften(rest != nil || engine.isPaused)
    }

    private func changed() {
        calm()
        saveLive()
        floating.refresh(force: true)
        card.update(self)
        WidgetSync.soon()
        stayAwake()
        tellOutside()   // changed from the card, the notification or the floating window
        tickLater()
    }

    private func saveLive() {
        guard !engine.isFinished else { return }
        lastLiveSave = Date()
        var s = engine.snapshot()
        s.parts = parts.isEmpty ? nil : parts
        if let pomodoro { s.pomodoro = pomodoro; s.round = round; s.rest = rest; s.byItself = byItself }
        s.legs = legs
        s.jots = jots.isEmpty ? nil : jots
        s.intent = intent.isEmpty ? nil : intent
        s.loose = loose > 0 ? loose : nil
        s.book = book?.id
        s.fromPage = fromPage
        store.saveLive(s)
    }
}
