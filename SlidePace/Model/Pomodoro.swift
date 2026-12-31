import Foundation

/// Study and rest by turns. Only the study counts: every round is a session of its own, and a break is recorded nowhere.
struct Pomodoro: Codable, Equatable {
    /// Seconds of study in a round, and of rest after it.
    var focus: Double
    var rest: Double
    /// 0: until you stop.
    var rounds: Int
    /// The next round starts by itself when the break is over. Otherwise it waits for you.
    var goesOn = true
    /// Every so many rounds a longer break (nil: every break is the same).
    var longRest: Double? = nil
    var every: Int? = nil
    /// A day on a long journey: which one (see Roads), the seconds and stages of each round, and whether it begins from the first stage.
    var road: String? = nil
    var legs: [Double]? = nil
    var steps: [Int]? = nil
    var anew: Bool? = nil

    static let rests = [5, 10, 15, 20, 30]
    static let restRange = 1...60
    static let longs = [15, 20, 30, 45, 60]
    static let everys = [0, 2, 3, 4, 5, 6]
    static let mostRounds = 12
    static func clampRest(_ m: Int) -> Int { min(restRange.upperBound, max(restRange.lowerBound, m)) }
    static func clampRounds(_ n: Int) -> Int { min(mostRounds, max(0, n)) }

    func isLast(_ round: Int) -> Bool { rounds > 0 && round >= rounds }

    /// How long he studies in this round. Rounds of his own are all alike; on a long journey they follow the places where one can rest (`legs`).
    func focus(of round: Int) -> Double {
        guard let legs, legs.indices.contains(round - 1) else { return focus }
        return legs[round - 1]
    }

    /// How many stages of the journey this round goes over: one, unless the plan says more.
    func stages(of round: Int) -> Int {
        guard let steps, steps.indices.contains(round - 1) else { return 1 }
        return steps[round - 1]
    }

    /// Study time of all rounds together.
    var study: Double? { rounds > 0 ? (1...rounds).reduce(0) { $0 + focus(of: $1) } : nil }

    /// Everything from the first minute to the last bell.
    var whole: Double? { study.map { $0 + (1..<max(1, rounds)).reduce(0) { $0 + rest(after: $1) } } }

    func rest(after round: Int) -> Double {
        guard let every, let longRest, every > 1, longRest > 0, round % every == 0 else { return rest }
        return longRest
    }

    /// A bell still to come.
    struct Bell: Equatable {
        /// What begins with it: a break, a round, a round that waits for you, nothing more, or time beyond what was expected.
        enum Kind: Equatable { case rest, study, ready, end, past }
        var date: Date
        var kind: Kind
        /// The round that just ended (rest, end) or comes next (study, ready).
        var round: Int
    }

    /// How many bells are handed to the system in advance.
    static let mostBells = 24

    /// The bells ahead, from a round that ends at `studyEnds` or a break that ends at `restEnds`. After `alone` no round begins by itself.
    func bells(round: Int, studyEnds: Date? = nil, restEnds: Date? = nil, alone: Date = .distantFuture) -> [Bell] {
        var out: [Bell] = [], r = round, end = studyEnds, over = restEnds
        while out.count < Self.mostBells {
            if let e = end {
                end = nil
                if isLast(r) { out.append(Bell(date: e, kind: .end, round: r)); break }
                out.append(Bell(date: e, kind: .rest, round: r))
                over = e.addingTimeInterval(rest(after: r))
            } else if let o = over {
                over = nil
                r += 1
                let begins = goesOn && o < alone
                out.append(Bell(date: o, kind: begins ? .study : .ready, round: r))
                if !begins { break }
                end = o.addingTimeInterval(focus(of: r))
            } else { break }
        }
        return out
    }
}

/// The break after a round.
struct Rest: Codable, Equatable {
    var startedAt: Date
    var length: Double
    /// It is over, and the next round waits for you.
    var over = false
    var endsAt: Date { startedAt.addingTimeInterval(length) }
}
