import AVFoundation
import Combine

/// Calm sounds under the study, made here by rules, without a file and without the internet.
/// The laptop makes the same ones, sample for sample (windows/src/ui/calm.js): what changes here changes there too.
enum CalmNoise {
    enum Kind: String, CaseIterable, Identifiable, Sendable {
        case rain, brown, sea, cabin, wind
        var id: String { rawValue }

        var title: String {
            switch self {
            case .rain: return Lang.t("Rain")
            case .brown: return Lang.t("Brown noise")
            case .sea: return Lang.t("The sea")
            case .cabin: return Lang.t("Aeroplane cabin")
            case .wind: return Lang.t("Wind in trees")
            }
        }

        /// The highest peak at full volume. The ceiling is -14 dBFS (0.1995); rain stays further below it, because the ear takes it for louder.
        var peak: Double { self == .rain ? 0.11 : 0.18 }

        /// How often something comes, a wave or a gust, and rise, fall and delay of the tides it carries: one for all, or a second one for the high part.
        fileprivate var tides: (every: Double, first: Tide, second: Tide?) {
            switch self {
            case .rain: return (11, Tide(rise: 4, fall: 5), nil)
            case .brown: return (16, Tide(rise: 6, fall: 6), nil)
            case .sea: return (8.5, Tide(rise: 3, fall: 1.8), Tide(rise: 1.4, fall: 2.6, late: 2.2))
            case .cabin: return (16, Tide(rise: 6, fall: 6), nil)
            case .wind: return (7.5, Tide(rise: 2.4, fall: 2.6), Tide(rise: 2, fall: 1.8, late: 0.5))
            }
        }
    }

    /// Samples a second.
    static let rate = 32000
    /// The length of the loop in seconds: longer than a minute, so that nothing comes back within one.
    static let length: Double = 64
    /// The samples in which the end of the loop melts into its beginning.
    static let melt = 32000
    private static let hop = 64

    /// Numbers from 0 to 1 that only depend on the seed.
    private struct Dice {
        var seed: UInt32
        mutating func next() -> Double {
            seed = seed &+ 0x6D2B79F5
            var t: UInt32 = (seed ^ (seed >> 15)) &* (1 | seed)
            let u: UInt32 = (t ^ (t >> 7)) &* (61 | t)
            t = (t &+ u) ^ t
            return Double(t ^ (t >> 14)) / 4294967296
        }
    }

    /// Lets through what is slower than `hz`.
    private struct Low {
        let a: Double
        var y = 0.0
        init(_ hz: Double) { a = 1 - exp(-2 * Double.pi * hz / Double(CalmNoise.rate)) }
        mutating func next(_ x: Double) -> Double { y += a * (x - y); return y }
    }

    /// Rings at `hz` for about `time` seconds when it is struck.
    private struct Ring {
        let b: Double, c: Double
        var y = 0.0, z = 0.0
        init(_ hz: Double, _ time: Double) {
            let r = exp(-1 / (time * Double(CalmNoise.rate)))
            b = 2 * r * cos(2 * Double.pi * hz / Double(CalmNoise.rate))
            c = r * r
        }
        mutating func next(_ x: Double) -> Double {
            let v = x + b * y - c * z
            z = y
            y = v
            return v
        }
    }

    /// The height of what comes and goes: it rises for `rise` seconds and dies away over `fall`, `late` seconds behind its time.
    fileprivate struct Tide {
        let rise: Double, fall: Double
        var late = 0.0

        /// Every `hop` samples, all round the loop.
        func heights(_ list: [(at: Double, high: Double)], _ seconds: Double) -> [Double] {
            var out = [Double](repeating: 0, count: Int((seconds * Double(CalmNoise.rate) / Double(CalmNoise.hop)).rounded()))
            for one in list {
                for i in out.indices {
                    var d = (Double(i * CalmNoise.hop) / Double(CalmNoise.rate) - one.at - late).truncatingRemainder(dividingBy: seconds)
                    if d < 0 { d += seconds }
                    if d < rise {
                        let p = d / rise
                        out[i] += one.high * p * p * (3 - 2 * p)
                    } else {
                        out[i] += one.high * exp((rise - d) / fall) * (1 - (d - rise) / (seconds - rise))
                    }
                }
            }
            return out
        }
    }

    /// When each wave or gust begins and how high it is, all round the loop.
    private static func swells(_ dice: inout Dice, _ seconds: Double, _ every: Double) -> [(at: Double, high: Double)] {
        let n = max(1, Int((seconds / every).rounded()))
        var gaps: [Double] = []
        for _ in 0..<n { gaps.append(0.65 + 0.7 * dice.next()) }
        let sum = gaps.reduce(0, +)
        var out: [(at: Double, high: Double)] = []
        var at = 0.0
        for gap in gaps {
            out.append((at: at, high: 0.5 + 0.5 * dice.next()))
            at += gap / sum * seconds
        }
        return out
    }

    /// One ear of one kind: gives its next sample. `a` and `b` are the tides at that moment.
    private struct Ear {
        let kind: Kind
        var one: Low, two: Low, still: Low, top: Low, foot: Low, last: Low
        var rings: [Ring] = []

        init(_ kind: Kind) {
            self.kind = kind
            switch kind {
            case .rain:
                one = Low(260); two = Low(0); still = Low(0); top = Low(6000); foot = Low(700); last = Low(6000)
                rings = [Ring(1150, 0.006), Ring(1700, 0.005), Ring(2300, 0.004), Ring(3100, 0.003), Ring(4200, 0.0025)]
            case .brown:
                one = Low(28); two = Low(0); still = Low(14); top = Low(0); foot = Low(0); last = Low(0)
            case .sea:
                one = Low(320); two = Low(320); still = Low(25); top = Low(3800); foot = Low(700); last = Low(0)
            case .cabin:
                one = Low(210); two = Low(210); still = Low(30); top = Low(2400); foot = Low(500); last = Low(0)
                rings = [Ring(98, 0.05), Ring(196, 0.04)]
            case .wind:
                one = Low(520); two = Low(520); still = Low(170); top = Low(6500); foot = Low(2200); last = Low(5)
            }
        }

        private mutating func deep(_ x: Double) -> Double { let y = two.next(one.next(x)); return y - still.next(y) }
        private mutating func high(_ x: Double) -> Double { let y = top.next(x); return y - foot.next(x) }

        mutating func next(_ dice: inout Dice, _ a: Double, _ b: Double) -> Double {
            let x: Double = 2 * dice.next() - 1
            switch kind {
            case .rain:
                let fall = dice.next() < 70 / Double(CalmNoise.rate) ? Int(dice.next() * 5) : -1
                var hard = 0.0
                if fall >= 0 { let r = dice.next(); hard = 0.04 + 0.2 * r * r * r }
                let hiss: Double = last.next(top.next(x)) - foot.next(x)
                var y: Double = hiss * (0.85 + 0.25 * a)
                y += 1.4 * one.next(x)
                for i in rings.indices { y += rings[i].next(i == fall ? hard : 0) }
                return y
            case .brown:
                let y = one.next(x)
                return (y - still.next(y)) * (0.9 + 0.1 * a)
            case .sea:
                let body: Double = deep(x) * (1 + 2.4 * a)
                let foam: Double = high(x) * (0.1 + 0.32 * b)
                return body + foam
            case .cabin:
                let body: Double = deep(x) * (1.9 + 0.2 * a)
                let air: Double = 0.2 * high(x)
                let hum: Double = 0.0001 * rings[0].next(x) + 0.00008 * rings[1].next(x)
                return body + air + hum
            case .wind:
                let flutter: Double = max(0, 1 + 20 * last.next(2 * dice.next() - 1))
                let body: Double = deep(x) * (0.5 + 1.6 * a)
                let leaves: Double = high(x) * flutter * (0.08 + 0.26 * b)
                return body + leaves
            }
        }
    }

    /// The loop of a kind, left and right. The same seed gives the same loop.
    static func loop(_ kind: Kind, seed: UInt32 = 1, seconds: Double = length) -> [[Float]] {
        var dice = Dice(seed: seed)
        let tides = kind.tides
        let list = swells(&dice, seconds, tides.every)
        let a = tides.first.heights(list, seconds)
        let b = tides.second?.heights(list, seconds) ?? a
        let n = a.count * hop
        var sides: [[Float]] = []
        var peak = 0.0
        for side in 0..<2 {
            var ear = Ear(kind)
            var out = [Float](repeating: 0, count: n), tail = [Float](repeating: 0, count: melt)
            for i in 0..<(n + melt) {
                // the sea and the gusts reach the right ear a moment earlier
                let p = Double(i) / Double(hop) + Double(side * 90), k = Int(p), part = p - Double(k)
                let u = k % a.count, v = (k + 1) % a.count
                let y = ear.next(&dice, a[u] + (a[v] - a[u]) * part, b[u] + (b[v] - b[u]) * part)
                if i < n { out[i] = Float(y) } else { tail[i - n] = Float(y) }
            }
            for i in 0..<melt {
                let w = Double(i) / Double(melt) * Double.pi / 2
                out[i] = Float(Double(out[i]) * sin(w) + Double(tail[i]) * cos(w))
            }
            var sum = 0.0
            for y in out { sum += Double(y) }
            let mean = sum / Double(n)
            for i in 0..<n {
                out[i] = Float(Double(out[i]) - mean)
                peak = max(peak, abs(Double(out[i])))
            }
            sides.append(out)
        }
        let size = kind.peak / peak
        return sides.map { $0.map { Float(Double($0) * size) } }
    }

    /// The loop as a wave file in memory, 16 bits, both ears.
    static func wave(_ sides: [[Float]]) -> Data {
        let n = sides[0].count, bytes = n * 4
        var d = Data(capacity: 44 + bytes)
        func word(_ x: Int) { withUnsafeBytes(of: UInt32(x).littleEndian) { d.append(contentsOf: $0) } }
        func half(_ x: Int) { withUnsafeBytes(of: UInt16(x).littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); word(36 + bytes); d.append(contentsOf: Array("WAVEfmt ".utf8))
        word(16); half(1); half(2); word(rate); word(rate * 4); half(4); half(16)
        d.append(contentsOf: Array("data".utf8)); word(bytes)
        var both = [Int16](repeating: 0, count: n * 2)
        for i in 0..<n {
            both[2 * i] = Int16((sides[0][i] * 32767).rounded()).littleEndian
            both[2 * i + 1] = Int16((sides[1][i] * 32767).rounded()).littleEndian
        }
        both.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }
}

/// Plays one of them under the study. The lecture or the music of another app goes on beside it.
@MainActor
final class CalmSound: ObservableObject {
    static let shared = CalmSound()

    /// The one that is on. It is heard once it is made.
    @Published private(set) var kind: CalmNoise.Kind?

    /// Seconds: how long a sound takes to come, to become softer or louder, and to go. In a break it keeps `softer` of its strength.
    static let come = 4.0, bend = 2.0, go = 2.0, softer = 0.35

    private(set) var player: AVAudioPlayer?
    private var level = 0.0
    private var soft = false
    private var turn = 0
    /// Is over when the one before has let go.
    private var gone: Task<Void, Never>?
    private var tasting: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        let centre = NotificationCenter.default
        // after a call it goes on
        centre.publisher(for: AVAudioSession.interruptionNotification).receive(on: DispatchQueue.main).sink { [weak self] n in
            guard n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.ended.rawValue, let p = self?.player else { return }
            AudioSessionManager.activate()
            p.play()
        }.store(in: &cancellables)
        // the headphones are out: it does not go on aloud in the library
        centre.publisher(for: AVAudioSession.routeChangeNotification).receive(on: DispatchQueue.main).sink { [weak self] n in
            guard n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            self?.stop()
        }.store(in: &cancellables)
    }

    var strength: Float { Float(level * (soft ? Self.softer : 1)) }

    /// Starts a kind softly, volume 0 to 1. Said again for the kind that is on, it only takes the new volume; another kind comes when the first has gone.
    func play(_ new: CalmNoise.Kind, volume: Double = 1) {
        let v = min(1, max(0, volume))
        if kind == new {
            level = v * v
            player?.setVolume(strength, fadeDuration: 0.3)
            return
        }
        leave(0.6)
        level = v * v  // the ear hears half the slider as half as loud
        kind = new
        let mine = turn, before = gone
        Task {
            let seed = UInt32.random(in: 0...UInt32.max)
            let wave = await Task.detached(priority: .userInitiated) { CalmNoise.wave(CalmNoise.loop(new, seed: seed)) }.value
            await before?.value
            guard turn == mine else { return }
            begin(wave)
        }
    }

    /// Softer in a break, and back again. May be said at every tick.
    func soften(_ yes: Bool) {
        guard soft != yes else { return }
        soft = yes
        player?.setVolume(strength, fadeDuration: Self.bend)
    }

    /// A choice in the settings is heard for a few seconds. While a session is on, the session plays it.
    func taste(_ kind: CalmNoise.Kind?, volume: Double) {
        guard SessionController.current == nil else { return }
        guard let kind else { stop(); return }
        play(kind, volume: volume)
        tasting?.cancel()
        tasting = Task {
            try? await Task.sleep(for: .seconds(9))
            guard !Task.isCancelled, SessionController.current == nil else { return }
            await stop()?.value
            if SessionController.current == nil { AudioSessionManager.deactivate() }
        }
    }

    /// Ends softly and lets everything go. What comes back is over when nothing is left.
    @discardableResult
    func stop() -> Task<Void, Never>? {
        soft = false
        leave(Self.go)
        return gone
    }

    private func begin(_ wave: Data) {
        guard let p = try? AVAudioPlayer(data: wave) else { kind = nil; return }
        AudioSessionManager.activate()
        p.numberOfLoops = -1
        p.volume = 0
        p.play()
        p.setVolume(strength, fadeDuration: Self.come)
        player = p
    }

    /// Fades out what is on and lets everything go.
    private func leave(_ seconds: Double) {
        turn += 1
        kind = nil
        guard let p = player else { return }
        player = nil
        p.setVolume(0, fadeDuration: seconds)
        gone = Task {
            try? await Task.sleep(for: .seconds(seconds + 0.1))
            p.stop()
        }
    }
}
