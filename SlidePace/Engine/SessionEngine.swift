import Foundation
import Combine

protocol TimeSource { func now() -> Date }
struct SystemTime: TimeSource { func now() -> Date { Date() } }

/// The pure timing logic of one study session. Time comes from `TimeSource`, so tests can drive it.
@MainActor
final class SessionEngine: ObservableObject {
    /// What is being studied now. Both can change while the clock goes on.
    @Published private(set) var subject: Subject
    @Published private(set) var fileName: String
    let startedAt: Date
    let mode: StudyMode
    private(set) var pagesPlanned: Int?
    /// Expected length of a stopwatch session (from planned pages and your pace), if known.
    var estimate: Double?
    /// Committee this session counts toward.
    var committeeID: UUID?
    /// How you study: one way or several.
    var ways: [StudyWay] = []
    /// A countdown by your own pace: how long the app expected it to take.
    var expected: Double?
    /// At zero the bell rings once and the clock goes on, counting what you need beyond it.
    var goesPast = false

    /// The roads the light goes along on the study page, or the constellations it lights, in their order (nil: the round clock).
    @Published var road: [String]?
    /// How many stages of a long journey this round walks (0: by its length).
    @Published var stages = 0

    /// It runs until an hour of the day and not for a length: the call to prayer. A stop does not move it.
    private(set) var aim: PrayerAim?
    /// That hour has not come yet.
    var isWaiting: Bool { aim != nil && !isComplete && !isFinished }

    @Published private(set) var target: Double
    @Published private(set) var isPaused = false
    /// Active (non-paused) seconds at which each slide was finished.
    @Published private(set) var lapMarks: [Double] = []
    @Published private(set) var alertCount = 0
    @Published private(set) var frame = 0
    /// Countdown only: it reached zero. The clock stands still there until you save or make it longer.
    @Published private(set) var isComplete = false
    /// It has gone past its end.
    @Published private(set) var isPast = false
    /// When the countdown reached zero (even if the app was asleep at that moment).
    private(set) var completedAt: Date?
    /// When it went past its end.
    private(set) var pastSince: Date?
    var sinceCompletion: Double? { (completedAt ?? pastSince).map { time.now().timeIntervalSince($0) } }
    /// The longest length already reached, when a finished countdown was made longer.
    private(set) var reachedTarget: Double?
    private(set) var isFinished = false
    /// After the app was closed with the clock running: the time in between. You decide whether you were studying.
    @Published private(set) var gap: Double?

    /// The stops so far, and the one that is on.
    @Published private(set) var pauses: [StudyPause] = []
    @Published private(set) var pausedAt: Date?
    /// What the stop that is on is for, if you said so before you left.
    @Published var pausedFor: String?
    var pausedSeconds: Double { pauses.reduce(0) { $0 + $1.seconds } }
    /// How long it has been standing still.
    var standing: Double { pausedAt.map { max(0, time.now().timeIntervalSince($0)) } ?? 0 }

    var repeatInterval: Double = 0
    var onAlert: (() -> Void)?
    var onChange: (() -> Void)?

    /// Taps closer together than this are ignored (protects against accidental double taps).
    static let minimumLap: Double = 1.0

    private let time: TimeSource
    private var accumulated: Double = 0
    private var resumedAt: Date?
    private var alertedLap = -1
    private var alertedStep = -1
    /// Slides (by number) that already beeped, so Undo does not beep again for them but still beeps for one that never did.
    private var beepedSlides = Set<Int>()

    init(subject: Subject, fileName: String, mode: StudyMode = .slides, pagesPlanned: Int? = nil,
         estimate: Double? = nil, countdown: Double? = nil, time: TimeSource = SystemTime(), from start: Date? = nil) {
        self.subject = subject
        self.fileName = fileName
        self.mode = mode
        self.pagesPlanned = pagesPlanned
        self.estimate = estimate
        self.time = time
        // a round can have begun while the iPad was asleep
        let now = start ?? time.now()
        startedAt = now
        resumedAt = now
        target = mode == .countdown ? countdown ?? 3600 : Double(subject.secondsPerSlide)
    }

    /// Picks a session up again after the app was closed: the clock never stopped for it, unless it was paused.
    init(resuming s: LiveSnapshot, subject: Subject, time: TimeSource = SystemTime()) {
        self.subject = subject
        fileName = s.fileName
        mode = s.mode ?? .countdown
        pagesPlanned = s.pagesPlanned
        committeeID = s.committeeID
        ways = StudyWay.read(s.method)
        self.time = time
        startedAt = s.startedAt
        target = Double(s.targetSeconds)
        reachedTarget = s.reachedTarget.map(Double.init)
        accumulated = s.activeSeconds
        lapMarks = s.lapMarks
        pauses = s.pauses ?? []
        if s.paused == true { pausedAt = s.pausedAt; pausedFor = s.pausedFor }
        aim = s.aim
        road = s.road
        stages = s.stages ?? 0
        expected = s.expected.map(Double.init)
        goesPast = s.goesPast ?? false
        if goesPast && s.activeSeconds >= Double(s.targetSeconds) {
            isPast = true
            if s.paused == true { isPaused = true } else { resumedAt = s.savedAt }
        } else if mode == .countdown && s.activeSeconds >= Double(s.targetSeconds) {
            isPaused = true
            isComplete = true
            completedAt = s.completedAt ?? s.savedAt
        } else if s.paused == true {
            isPaused = true
        } else {
            resumedAt = s.savedAt
            // a countdown has an end, so it simply goes on; the others could have been left running for hours
            let away = time.now().timeIntervalSince(s.savedAt)
            if mode != .countdown && away > 60 { gap = away }
        }
    }

    /// Until this hour.
    func wait(for a: PrayerAim) {
        aim = a
        target = max(1, accumulated + a.until.timeIntervalSince(resumedAt ?? time.now()))
    }

    /// The time the app was closed was study time.
    func keepGap() { gap = nil }

    /// It wasn't: the clock goes on from where it was when the app closed.
    /// `keep`: the seconds of it that were study, the first ones.
    func dropGap(keep: Double = 0) {
        guard let all = gap, resumedAt != nil else { gap = nil; return }
        accumulated += min(all, max(0, keep))
        gap = nil
        resumedAt = time.now()
        syncAlertState()
        changed()
    }

    // MARK: Derived values

    var activeSeconds: Double { accumulated + (resumedAt.map { max(0, time.now().timeIntervalSince($0)) } ?? 0) }
    var slideNumber: Int { lapMarks.count + 1 }
    var completedLaps: [Double] {
        var out: [Double] = [], prev = 0.0
        for m in lapMarks { out.append(m - prev); prev = m }
        return out
    }
    var isStopwatch: Bool { mode == .stopwatch }
    var isCountdown: Bool { mode == .countdown }
    /// Only the slide timer has slides, a limit per slide and Undo.
    var hasSlides: Bool { mode == .slides }
    var currentLapElapsed: Double { max(0, activeSeconds - (lapMarks.last ?? 0)) }
    var remaining: Double {
        if isStopwatch { return .infinity }
        if isWaiting, let aim { return max(0, aim.until.timeIntervalSince(time.now())) }
        return target - currentLapElapsed
    }
    /// The slide has had its time. (A countdown never runs over: it completes.)
    var isOver: Bool { hasSlides && currentLapElapsed >= target }
    var overtime: Double { hasSlides || isPast ? max(0, currentLapElapsed - target) : 0 }
    /// Seconds still missing before this countdown earns its awards (0 once a length was reached).
    var missing: Double { isWaiting ? remaining : isCountdown && !isComplete && reachedTarget == nil ? max(0, target - activeSeconds) : 0 }
    /// Clock time the countdown will ring.
    var ringsAt: Date? { isWaiting ? aim?.until : isCountdown && !isPaused && !isComplete && !isPast ? time.now().addingTimeInterval(max(0, remaining)) : nil }
    var progress: Double {
        if isStopwatch {
            if let estimate, estimate > 0 { return min(1, activeSeconds / estimate) }
            return activeSeconds.truncatingRemainder(dividingBy: 3600) / 3600
        }
        let all = isWaiting ? activeSeconds + remaining : target
        return all > 0 ? min(1, currentLapElapsed / all) : 1
    }
    /// Clock time the planned pages should be done, at your usual pace.
    var expectedFinish: Date? {
        guard isStopwatch, let estimate, !isPaused else { return nil }
        return time.now().addingTimeInterval(max(0, estimate - activeSeconds))
    }
    var lastLap: Double? { completedLaps.last }
    var averageLap: Double? { lapMarks.isEmpty ? nil : (lapMarks.last ?? 0) / Double(lapMarks.count) }

    /// Big label in the dial: "4:12" while counting down, "+0:32" once over.
    var displayTime: String {
        if isStopwatch { return Fmt.clock(activeSeconds) }
        if isComplete { return Fmt.clock(activeSeconds) }
        return isOver || isPast ? "+" + Fmt.clock(overtime) : Fmt.countdown(remaining)
    }

    /// How long until the big clock shows another second (nil while it stands still).
    var untilNextSecond: Double? {
        guard resumedAt != nil || isWaiting, !isFinished else { return nil }
        if isWaiting { let r = remaining.truncatingRemainder(dividingBy: 1); return r > 0.02 ? r : 1 }
        return 1 - (hasSlides ? currentLapElapsed : activeSeconds).truncatingRemainder(dividingBy: 1)
    }

    private var currentStep: Int { repeatInterval > 0 ? Int(overtime / repeatInterval) : 0 }

    // MARK: Actions

    /// Tap on the dial. Returns true when a slide was recorded.
    @discardableResult
    func nextSlide() -> Bool {
        guard !isFinished, !isComplete else { return false }
        if isPaused { resume(); return false }
        guard hasSlides else { return false }
        let a = activeSeconds
        guard a - (lapMarks.last ?? 0) >= SessionEngine.minimumLap else { return false }
        lapMarks.append(a)
        alertedLap = -1
        alertedStep = -1
        beepedSlides = beepedSlides.filter { $0 < lapMarks.count }
        changed()
        return true
    }

    func undo() {
        guard !isFinished, !lapMarks.isEmpty else { return }
        lapMarks.removeLast()
        syncAlertState()
        // a slide that ran over while it was not the current one (for example you went on before the limit, came back late) still beeps once
        if isOver && !beepedSlides.contains(lapMarks.count) { alertedLap = -1; alertedStep = -1 }
        changed()
    }

    /// `counted`: it is a stop of yours, not the clock waiting for the last step.
    func pause(counted: Bool = true) {
        completeIfDue()
        guard !isFinished, !isPaused, let r = resumedAt else { return }
        accumulated += max(0, time.now().timeIntervalSince(r))
        resumedAt = nil
        isPaused = true
        pausedAt = counted ? time.now() : nil
        pausedFor = nil
        changed()
    }

    /// Writes the stop down, when it was one.
    private func closePause() {
        if let p = pausedAt {
            let s = time.now().timeIntervalSince(p)
            if s >= StudyPause.shortest { pauses.append(StudyPause(start: p, seconds: s, after: accumulated, reason: pausedFor)) }
        }
        pausedAt = nil
        pausedFor = nil
    }

    /// What the stop that is on is for.
    func say(_ reason: String?) {
        guard pausedAt != nil else { return }
        pausedFor = reason
        changed()
    }

    /// What a stop was for, said when you are back.
    func say(_ reason: String?, for pause: Date) {
        guard let i = pauses.firstIndex(where: { $0.start == pause }) else { return }
        pauses[i].reason = reason
        changed()
    }

    /// Something else is studied from here on.
    func change(subject s: Subject, file: String, pages: Int?) {
        // every subject has its own time per slide
        if hasSlides, s.id != subject.id { target = Double(s.secondsPerSlide); syncAlertState() }
        subject = s
        fileName = file
        pagesPlanned = pages
        changed()
    }

    func resume() {
        guard !isFinished, isPaused, !isComplete else { return }
        closePause()
        resumedAt = time.now()
        isPaused = false
        if isWaiting, let aim { target = max(1, accumulated + aim.until.timeIntervalSince(time.now())) }
        changed()
    }

    func togglePause() { isPaused ? resume() : pause() }

    func setTarget(_ seconds: Int) {
        target = Double(Store.clampTarget(seconds))
        syncAlertState()
        changed()
    }

    /// Makes the countdown longer. It can't be made shorter, so the length you chose means something.
    /// After the bell this carries on studying; what was already reached stays reached.
    func extendCountdown(by seconds: Int) {
        let longer = min(max(target, Double(Countdown.range.upperBound * 60)), target + Double(seconds))
        guard isCountdown, !isWaiting, !isFinished, longer > target else { return }
        aim = nil
        if isComplete {
            reachedTarget = target
            isComplete = false
            completedAt = nil
            isPaused = false
            resumedAt = time.now()
        }
        target = longer
        changed()
    }

    var canExtend: Bool { isCountdown && !isWaiting && !isPast && target < Double(Countdown.range.upperBound * 60) }

    /// By your own pace: the end moves with how it is really going.
    func move(end seconds: Double) {
        guard goesPast || expected != nil, isCountdown, !isComplete, !isFinished else { return }
        if isPast {
            // already past it: only a real stretch of work ahead brings the countdown back
            guard seconds > activeSeconds + 30 else { return }
            isPast = false
            pastSince = nil
        }
        target = max(activeSeconds.rounded(.up) + 1, seconds)
        changed()
    }

    /// All of it is done: that is the end, sooner or later than expected.
    func completeNow() {
        guard isCountdown, !isComplete, !isFinished else { return }
        if let r = resumedAt { accumulated += max(0, time.now().timeIntervalSince(r)) }
        resumedAt = nil
        pausedAt = nil
        if !isPast { target = max(1, accumulated) }
        isPaused = true
        isComplete = true
        completedAt = time.now()
        changed()
    }

    /// Not done after all: the clock goes on.
    func reopen(end seconds: Double) {
        guard isComplete, !isFinished else { return }
        isComplete = false
        completedAt = nil
        isPaused = false
        resumedAt = time.now()
        if !isPast { target = max(accumulated + 1, seconds) }
        changed()
    }

    /// Nobody studied beyond the end: the session stops where the bell rang.
    func leaveOutPast() {
        guard isPast, !isFinished else { return }
        let extra = overtime
        completedAt = pastSince ?? time.now().addingTimeInterval(-extra)
        accumulated = target
        resumedAt = nil
        isPast = false
        isPaused = true
        isComplete = true
    }

    /// Zero: the time studied is exactly the length you chose, however late the app notices.
    private func completeIfDue() {
        // the hour came while the clock stood still: what was studied until then is what it is
        if isWaiting, let aim, resumedAt == nil {
            guard time.now() >= aim.until else { return }
            let last = pausedAt
            closePause()
            if let last, let i = pauses.indices.last, pauses[i].start == last { pauses[i].seconds = max(1, aim.until.timeIntervalSince(last)) }
            target = max(1, accumulated)
            completedAt = aim.until
            isPaused = true
            isComplete = true
            fire()
            changed()
            return
        }
        guard isCountdown, !isComplete, !isPast, !isFinished, let r = resumedAt, activeSeconds >= target else { return }
        if goesPast {
            reachedTarget = target
            isPast = true
            pastSince = r.addingTimeInterval(max(0, target - accumulated))
            fire()
            changed()
            return
        }
        completedAt = r.addingTimeInterval(max(0, target - accumulated))
        accumulated = target
        resumedAt = nil
        isPaused = true
        isComplete = true
        fire()
        changed()
    }

    /// Called whenever the second on screen changes. Fires the alert when a slide runs over its time, or the countdown reaches zero.
    func tick() {
        frame &+= 1
        completeIfDue()
        guard !isPaused, !isFinished, gap == nil, isOver else { return }
        let lap = lapMarks.count, step = currentStep
        if alertedLap != lap {
            alertedLap = lap
            alertedStep = step
            fire()
        } else if repeatInterval > 0 && step > alertedStep {
            alertedStep = step
            fire()
        }
    }

    func finish(now: Date? = nil) -> StudySession {
        let meant = isWaiting ? activeSeconds + remaining : nil
        if !isPaused { pause(counted: false) }
        // stopped, and never came back: the session ended there
        let left = pausedAt
        var laps = completedLaps
        let tail = currentLapElapsed
        if hasSlides && tail >= 5 { laps.append(tail) }
        isFinished = true
        // made longer after the bell but stopped before the new end: the length already reached is what counts
        let length = meant ?? (isCountdown && !isComplete ? reachedTarget ?? target : target)
        var s = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: fileName,
                             startedAt: startedAt, endedAt: completedAt ?? now ?? left ?? time.now(), activeSeconds: activeSeconds,
                             laps: hasSlides ? laps : [], targetSeconds: Int(length), mode: mode, pagesPlanned: pagesPlanned)
        s.committeeID = committeeID
        s.method = StudyWay.text(ways)
        s.expectedSeconds = expected.map { Int($0) }
        // written down even when there was none: then it is known that you didn't stop
        s.pauses = pauses
        s.road = Roads.travelled(road ?? [], way)
        return s
    }

    func snapshot() -> LiveSnapshot {
        LiveSnapshot(subjectID: subject.id, subjectName: subject.name, fileName: fileName, startedAt: startedAt,
                     targetSeconds: Int(target), activeSeconds: activeSeconds, lapMarks: lapMarks, savedAt: time.now(),
                     mode: mode, pagesPlanned: pagesPlanned, committeeID: committeeID,
                     reachedTarget: reachedTarget.map { Int($0) }, paused: isPaused, method: StudyWay.text(ways), completedAt: completedAt,
                     expected: expected.map { Int($0) }, goesPast: goesPast ? true : nil, pauses: pauses.isEmpty ? nil : pauses, pausedAt: pausedAt, pausedFor: pausedFor, aim: aim, road: road, stages: stages > 0 ? stages : nil)
    }

    // MARK: Private

    private func syncAlertState() {
        if isOver { alertedLap = lapMarks.count; alertedStep = currentStep } else { alertedLap = -1; alertedStep = -1 }
    }

    private func fire() {
        beepedSlides.insert(lapMarks.count)
        alertCount += 1
        onAlert?()
    }

    private func changed() { onChange?() }
}
