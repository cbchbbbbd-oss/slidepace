import Foundation

/// Where a session stands at this moment, for everything that shows it outside the study screen.
@MainActor
struct SessionStage {
    let engine: SessionEngine
    /// The break that is on.
    var rest: Rest? = nil
    var restLeft: Double = 0
    var round = 1
    /// Rounds in all (0: until you stop).
    var rounds = 0
    var plan: Pomodoro? = nil
    /// What he wants to get done, in his own words.
    var intent = ""

    var subject: String { engine.subject.isGeneral ? Lang.t(Subject.generalName) : engine.subject.name }
    /// The files, or else how you study.
    var lesson: String { !engine.fileName.isEmpty ? engine.fileName : engine.ways.isEmpty ? "" : Lang.line(engine.ways.map(\.title)) }

    static func round(_ n: Int, of rounds: Int) -> String {
        rounds > 0 ? Lang.f("Round %@ of %@", Fmt.num(n), Fmt.num(rounds)) : Lang.f("Round %@", Fmt.num(n))
    }

    /// "Round 2 of 4", "Slide 12", "Countdown", "Stopwatch".
    var place: String {
        if plan != nil { return Self.round(rest == nil ? round : round + 1, of: rounds) }
        if engine.hasSlides { return Lang.f("Slide %@", Fmt.num(engine.slideNumber)) }
        if engine.subject.isBook && engine.isStopwatch { return Lang.t("Reading") }
        if engine.aim != nil { return Lang.t("Until adhan") }
        return Lang.t(engine.isStopwatch ? "Stopwatch" : engine.expected != nil ? "My pace" : "Countdown")
    }
    /// The same for the floating window: his own words stand there in place of "Countdown" or "Stopwatch", as on the laptop.
    var placeInWindow: String {
        guard !intent.isEmpty, plan == nil, !engine.hasSlides, engine.expected == nil, engine.aim == nil, !engine.subject.isBook else { return place }
        return intent
    }
    /// "Rings at 14:30", "Break at 14:30", "Until Asr · 14:26" (nil: no bell ahead).
    var ringLine: String? {
        guard let at = engine.ringsAt else { return nil }
        if engine.isWaiting, let a = engine.aim { return Lang.line([Lang.f("Until %@", a.call.name), Fmt.time(at)]) }
        return Lang.f(breakFollows ? "Break at %@" : "Rings at %@", Fmt.time(at))
    }
    /// A break follows this round.
    var breakFollows: Bool { plan.map { !$0.isLast(round) } ?? false }
}
