import Foundation
import Combine

protocol TimeSource { func now() -> Date }
struct SystemTime: TimeSource { func now() -> Date { Date() } }

/// The pure timing logic of one study session. Time comes from `TimeSource`, so tests can drive it.
@MainActor
final class SessionEngine: ObservableObject {
    let subject: Subject
    let fileName: String
    let startedAt: Date
    let mode: StudyMode
    let pagesPlanned: Int?
    /// Expected length of a stopwatch session (from planned pages and your pace), if known.
    var estimate: Double?
    /// Committee this session counts toward.
    var committeeID: UUID?

    @Published private(set) var target: Double
    @Published private(set) var isPaused = false
    /// Active (non-paused) seconds at which each slide was finished.
    @Published private(set) var lapMarks: [Double] = []
    @Published private(set) var alertCount = 0
    @Published private(set) var frame = 0
    private(set) var isFinished = false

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
         estimate: Double? = nil, time: TimeSource = SystemTime()) {
        self.subject = subject
        self.fileName = fileName
        self.mode = mode
        self.pagesPlanned = pagesPlanned
        self.estimate = estimate
        self.time = time
        let now = time.now()
        startedAt = now
        resumedAt = now
        target = Double(subject.secondsPerSlide)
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
    var currentLapElapsed: Double { max(0, activeSeconds - (lapMarks.last ?? 0)) }
    var remaining: Double { isStopwatch ? .infinity : target - currentLapElapsed }
    var isOver: Bool { !isStopwatch && currentLapElapsed >= target }
    var overtime: Double { isStopwatch ? 0 : max(0, currentLapElapsed - target) }
    var progress: Double {
        if isStopwatch {
            if let estimate, estimate > 0 { return min(1, activeSeconds / estimate) }
            return activeSeconds.truncatingRemainder(dividingBy: 3600) / 3600
        }
        return target > 0 ? min(1, currentLapElapsed / target) : 1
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
        return isOver ? "+" + Fmt.clock(overtime) : Fmt.countdown(remaining)
    }

    private var currentStep: Int { repeatInterval > 0 ? Int(overtime / repeatInterval) : 0 }

    // MARK: Actions

    /// Tap on the dial. Returns true when a slide was recorded.
    @discardableResult
    func nextSlide() -> Bool {
        guard !isFinished else { return false }
        if isPaused { resume(); return false }
        guard !isStopwatch else { return false }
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

    func pause() {
        guard !isFinished, !isPaused, let r = resumedAt else { return }
        accumulated += max(0, time.now().timeIntervalSince(r))
        resumedAt = nil
        isPaused = true
        changed()
    }

    func resume() {
        guard !isFinished, isPaused else { return }
        resumedAt = time.now()
        isPaused = false
        changed()
    }

    func togglePause() { isPaused ? resume() : pause() }

    func setTarget(_ seconds: Int) {
        target = Double(Store.clampTarget(seconds))
        syncAlertState()
        changed()
    }

    /// Called several times a second. Fires the alert when a slide runs over its time.
    func tick() {
        frame &+= 1
        guard !isPaused, !isFinished, isOver else { return }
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
        if !isPaused { pause() }
        var laps = completedLaps
        let tail = currentLapElapsed
        if !isStopwatch && tail >= 5 { laps.append(tail) }
        isFinished = true
        var s = StudySession(subjectID: subject.id, subjectName: subject.name, fileName: fileName,
                             startedAt: startedAt, endedAt: now ?? time.now(), activeSeconds: activeSeconds,
                             laps: isStopwatch ? [] : laps, targetSeconds: Int(target), mode: mode, pagesPlanned: pagesPlanned)
        s.committeeID = committeeID
        return s
    }

    func snapshot() -> LiveSnapshot {
        LiveSnapshot(subjectID: subject.id, subjectName: subject.name, fileName: fileName, startedAt: startedAt,
                     targetSeconds: Int(target), activeSeconds: activeSeconds, lapMarks: lapMarks, savedAt: time.now(),
                     mode: mode, pagesPlanned: pagesPlanned, committeeID: committeeID)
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
