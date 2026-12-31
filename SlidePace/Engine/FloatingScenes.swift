import UIKit

// How each thing of the floating window looks at one moment. The measures are those of the laptop (windows/src/ui/minifaces.jsx,
// minimore.jsx and mini.css): a thing is 100 wide, its body is a picture, and what moves in it is drawn here.

/// A full turn.
private let circle: CGFloat = 2 * .pi
private func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
/// 0 before the first, 1 after the second, and softly from one to the other.
private func step(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
    let t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}
/// What is left of a number when the whole ones are gone.
private func part(_ x: CGFloat) -> CGFloat { x - x.rounded(.down) }

extension Brush {
    /// The window: the thing on one side, the time and what he is studying on the other. Arabic has them the other way round.
    func whole(_ s: FaceState) {
        if s.face == .song { song(s); return }
        let shape = s.face.shape, k = min(500 / shape.width, 468 / shape.height), w = (shape.width * k).rounded(), h = (shape.height * k).rounded()
        let gap: CGFloat = 48, words = min(420, width - 88 - gap - w), left = ((width - w - gap - words) / 2).rounded(), top = ((height - h) / 2).rounded()
        let place = CGRect(x: s.arabic ? width - left - w : left, y: top, width: w, height: h)
        let beside = CGRect(x: s.arabic ? left : left + w + gap, y: 0, width: words, height: height)
        baked("words", "\(s.time)|\(s.subject)|\(s.lecture)|\(s.place)|\(s.foot)|\(s.isStill)", tight: true) {
            fill(box(0, 0, width, height), s.ground)
            details(s, in: beside)
        }
        stand(in: place) { thing(s) }
    }

    /// What stands beside the thing, one under the other and in the middle of the height.
    private func details(_ s: FaceState, in r: CGRect) {
        let side: NSTextAlignment = s.arabic ? .right : .left, state = s.isStill || s.isUp || s.isRest, tint = tone.mixed(0.72, with: s.ink)
        var rows: [(String, CGFloat, UIFont.Weight, UIColor, CGFloat, Int)] = []
        if !s.face.tellsTime { rows.append((s.time, 128, .semibold, s.isOver ? tint : s.isStill ? s.ink.faded(0.5) : s.ink, 134, 1)) }
        if !s.subject.isEmpty { rows.append((s.subject, 45, .semibold, s.isRest ? tint : s.ink, lines(s.subject, 45, .semibold, r.width) > 1 ? 116 : 60, 2)) }
        if !s.lecture.isEmpty { rows.append((s.lecture, 35, .regular, s.ink.faded(0.72), lines(s.lecture, 35, .regular, r.width) > 1 ? 96 : 48, 2)) }
        let above = rows.count
        if !s.place.isEmpty { rows.append((s.place, 34, .semibold, s.ink.faded(0.9), 46, 1)) }
        if !s.foot.isEmpty { rows.append((s.foot, 34, .regular, state ? tint : s.ink.faded(0.72), 46, 1)) }
        let rule: CGFloat = above > 0 && above < rows.count ? 33 : 0
        var y = r.midY - (rows.reduce(0) { $0 + $1.4 } + rule) / 2
        for (i, row) in rows.enumerated() {
            if i == above, rule > 0 {
                fill(box(r.minX, y + 15, r.width, 2), s.ink.faded(0.15))
                y += rule
            }
            say(row.0, row.1, row.2, row.3, in: CGRect(x: r.minX, y: y, width: r.width, height: row.4), side, time: i == 0 && !s.face.tellsTime, lines: row.5)
            y += row.4
        }
    }

    func thing(_ s: FaceState) {
        switch s.face {
        case .timer: timer(s)
        case .flip: flip(s)
        case .hourglass: hourglass(s)
        case .candle: candle(s)
        case .slate: slate(s)
        case .record: record(s)
        case .moon: moon(s)
        case .coffee: coffee(s)
        case .planets: planets(s)
        case .tree: tree(s)
        case .tape: tape(s)
        case .drip: drip(s)
        case .ship: ship(s)
        case .jar: jar(s)
        case .ring, .song: break
        }
    }

    /// The figures on a thing when the time is up: his colour, light enough for a dark ground.
    private var lit: UIColor { tone.mixed(0.35, with: .white) }

    // MARK: A kitchen timer

    /// The paper disc closes towards the zero at the top. A full turn is one hour, or two, four or eight; for a slide it is the slide.
    private func timer(_ s: FaceState) {
        let whole: Double = s.hasSlides ? max(60, s.full) : [3600, 7200, 14400, 28800].first { $0 >= min(28800, s.full) - 1 } ?? 28800
        let shown = s.isStopwatch ? Double(s.seconds).truncatingRemainder(dividingBy: whole) : Double(s.seconds)
        let k: CGFloat = s.isUp || s.isOver ? 0 : CGFloat(min(1, shown / whole))
        let dark = UIColor(0x26231e)
        baked("body", shadow: true) {
            picture("timer")
            tint("timer", tone, .color, alpha: 0.5, in: rings(50, 50, [40.5, 50]))
        }
        moved(50, 50, scale: 0.985) {
            if k > 0.0005 {
                let wedge = UIBezierPath()
                if k > 0.9995 {
                    wedge.append(disc(0, 0, 37))
                } else {
                    wedge.move(to: .zero)
                    wedge.addArc(withCenter: .zero, radius: 37, startAngle: -circle / 4, endAngle: -circle / 4 - circle * k, clockwise: false)
                    wedge.close()
                }
                fill(wedge, tone)
                glow(wedge, [(0, .white.faded(0.09)), (0.55, .white.faded(0.09)), (1, .black.faded(0.13))], at: .zero, 37)
            }
            for i in 0..<60 {
                let big = i % 5 == 0
                moved(0, 0, turn: CGFloat(-i * 6)) { stroke(line(0, -38.5, 0, big ? -34.5 : -36.5), dark.faded(big ? 1 : 0.72), big ? 0.8 : 0.34) }
            }
            if whole >= 3600 {
                let every = Int(whole / 720)
                for i in 0..<12 {
                    let q = CGFloat(-i) * circle / 12, covered = i > 0 ? CGFloat(i) / 12 < k - 0.004 : k > 0.93
                    let x = 29.4 * sin(q), y = -29.4 * cos(q)
                    say("\(i * every)", 5.1, .semibold, covered ? .white : dark, in: CGRect(x: x - 7, y: y - 4, width: 14, height: 8))
                }
            }
        }
        baked("hub", shadow: true) {
            fill(disc(50, 50, 20.5), UIColor(0xf3f0e9))
            glow(disc(50, 50, 20.5), [(0, UIColor(0xfffefb)), (0.7, UIColor(0xf3f0e9)), (1, UIColor(0xdcd8cf))], at: at(46.7, 43.4), 32.8)
            stroke(disc(50, 50, 20.2), .white.faded(0.8), 0.35)
        }
        moved(50, 50, turn: -360 * k) { stroke(line(0, -17.5, 0, -8.5), dark, 1.5, round: true) }
        stroke(disc(50, 50, 12.5), .black.faded(0.07), 0.4)
    }

    // MARK: A flip clock

    /// Hours, minutes and seconds. The upper half of a leaf falls, the lower half lands.
    private func flip(_ s: FaceState) {
        baked("body", shadow: true) {
            picture("flip")
            tint("flip", tone.mixed(0.3, with: .black), .screen)
        }
        let old = max(0, s.isStopwatch || s.isOver ? s.seconds - 1 : s.seconds + 1), now = leaves(s.seconds), before = leaves(s.turn < 1 ? old : s.seconds)
        let ink = s.isUp ? lit : s.isOver ? UIColor(0xff8a76) : s.isStill ? UIColor(0xa9a6a0) : UIColor(0xf2efe8), places: [CGFloat] = [5.6, 36.5, 67.5]
        for i in 0..<3 {
            stand(in: CGRect(x: places[i], y: height * 0.134, width: 26.4, height: height * 0.624), width: 26.4) {
                let mid = height / 2, turning = now[i] != before[i]
                half(now[i], ink, upper: true)
                half(turning ? before[i] : now[i], ink, upper: false)
                if turning {
                    // first the old upper half falls to the middle, then the new lower half comes down from it
                    let angle = s.turn * circle / 2
                    if s.turn < 0.5 {
                        moved(0, mid, flat: max(0.02, cos(angle))) { moved(0, -mid) { half(before[i], ink, upper: true) } }
                    } else {
                        moved(0, mid, flat: max(0.02, -cos(angle))) { moved(0, -mid) { half(now[i], ink, upper: false) } }
                    }
                }
                fill(box(0, mid - 0.25, 26.4, 0.5), UIColor(0x0b0b0d))
                for x in [CGFloat(-0.2), 25.5] { shade(box(x, mid - 1.6, 1.1, 3.2, 0.4), [(0, UIColor(0x55555b)), (0.45, UIColor(0x8b8b92)), (1, UIColor(0x3d3d42))], from: at(x, 0), to: at(x + 1.1, 0)) }
            }
        }
    }

    private func leaves(_ seconds: Int) -> [String] { [String(seconds / 3600), Self.two(seconds % 3600 / 60), Self.two(seconds % 60)] }
    private static func two(_ n: Int) -> String { n < 10 ? "0\(n)" : String(n) }

    private func half(_ number: String, _ ink: UIColor, upper: Bool) {
        let mid = height / 2
        clip(upper ? box(0, 0, width, mid) : box(0, mid, width, mid)) {
            let card = box(0, 0, width, height, 1.7)
            if upper { shade(card, [(0, UIColor(0x303036)), (1, UIColor(0x26262b))], from: .zero, to: at(0, mid)) } else { shade(card, [(0, UIColor(0x1f1f23)), (1, UIColor(0x2a2a2f))], from: at(0, mid), to: at(0, height)) }
            say(number, 21.5, .semibold, ink, in: CGRect(x: -4, y: 0, width: width + 8, height: height), time: true)
        }
    }

    // MARK: An hourglass

    /// Half the width of the glass from the inside, from the upper plate (0) to the neck (1). The lower half is the same, turned over.
    private static let sides: [CGFloat] = [0.312, 0.342, 0.360, 0.371, 0.376, 0.377, 0.376, 0.371, 0.362, 0.346, 0.324, 0.296, 0.267, 0.236, 0.202, 0.167, 0.133, 0.087, 0.045, 0.0165]
    private static func wall(at t: CGFloat) -> CGFloat {
        let last = CGFloat(sides.count - 1), x = min(last - 0.001, max(0, t * last)), i = Int(x)
        return (sides[i] + (sides[i + 1] - sides[i]) * (x - CGFloat(i))) * 96.5
    }
    /// How much room there is in the upper bulb below a height: sand sinks fast where the glass is narrow.
    private static let room: [CGFloat] = {
        var l = [CGFloat](repeating: 0, count: 241)
        for i in stride(from: 239, through: 0, by: -1) {
            let w = wall(at: (CGFloat(i) + 0.5) / 240)
            l[i] = l[i + 1] + w * w
        }
        let all = l[0]
        return l.map { $0 / all }
    }()
    /// The height in the upper bulb above which there is no more of this much sand, and in the lower one the height that leaves this much room.
    private static func surface(of v: CGFloat) -> CGFloat { CGFloat(room.firstIndex { $0 <= v } ?? 240) / 240 }
    private static func floor(of v: CGFloat) -> CGFloat { CGFloat(room.lastIndex { $0 >= v } ?? 0) / 240 }

    /// Real sand in a real glass: what is gone from above lies below, in a heap.
    private func hourglass(_ s: FaceState) {
        let top = height * 0.112, neck = height * 0.5, bottom = height * 0.906, mid: CGFloat = 49.95, bulb = neck - top, under = bottom - neck
        let full: CGFloat = 0.74, up = s.isStopwatch ? 1 - s.done : s.left, grain = UIColor(0xbb9369)
        func heap(_ p: UIBezierPath) { clip(p) { sand(grain, mid) } }
        if up > 0.002 {
            let t0 = Self.surface(of: up * full), y = top + bulb * t0, w = Self.wall(at: t0), dip = min((neck - y) * 0.55, w * 0.42) * (up < 0.995 ? 1 : 0.15)
            let p = UIBezierPath()
            p.move(to: at(mid - w, y))
            p.addCurve(to: at(mid, y + dip), controlPoint1: at(mid - w * 0.55, y + dip * 0.12), controlPoint2: at(mid - w * 0.22, y + dip * 0.8))
            p.addCurve(to: at(mid + w, y), controlPoint1: at(mid + w * 0.22, y + dip * 0.8), controlPoint2: at(mid + w * 0.55, y + dip * 0.12))
            for t in stride(from: t0, to: 1, by: 0.02) { p.addLine(to: at(mid + Self.wall(at: t), top + bulb * t)) }
            p.addLine(to: at(mid + Self.wall(at: 1), neck))
            p.addLine(to: at(mid - Self.wall(at: 1), neck))
            for t in stride(from: 1, to: t0, by: -0.02) { p.addLine(to: at(mid - Self.wall(at: t), top + bulb * t)) }
            p.close()
            heap(p)
        }
        let low = 1 - up
        var peak = bottom
        if low > 0.002 {
            // the lower bulb fills from its floor, and on that level stands a heap
            let level = Self.floor(of: 1 - low * full), rise = min(Self.wall(at: level) * 0.36, under * 0.3) * min(1, 0.45 + low)
            peak = bottom - under * level - rise
            let edge = max(0, level - rise / under * 0.12), w = Self.wall(at: edge), y = bottom - under * edge
            let p = UIBezierPath()
            p.move(to: at(mid - w, y))
            p.addQuadCurve(to: at(mid, peak), controlPoint: at(mid - w * 0.35, peak + rise * 0.18))
            p.addQuadCurve(to: at(mid + w, y), controlPoint: at(mid + w * 0.35, peak + rise * 0.18))
            for t in stride(from: edge, to: 0, by: -0.02) { p.addLine(to: at(mid + Self.wall(at: t), bottom - under * t)) }
            p.addLine(to: at(mid + Self.wall(at: 0), bottom))
            p.addLine(to: at(mid - Self.wall(at: 0), bottom))
            for t in stride(from: 0, to: edge, by: 0.02) { p.addLine(to: at(mid - Self.wall(at: t), bottom - under * t)) }
            p.close()
            heap(p)
        }
        if s.rate > 0, up > 0.002 { stream(from: neck, to: peak, mid, grain, CGFloat(s.moved)) }
        baked("body", shadow: true) {
            picture("hourglass")
            let wood = box(0, 0, 100, height * 0.106)
            wood.append(box(0, height * 0.904, 100, height * 0.096))
            tint("hourglass", tone, .color, alpha: 0.5, in: wood)
        }
    }

    /// The colour of the sand over the whole glass: grains, and darker at the sides.
    private func sand(_ grain: UIColor, _ mid: CGFloat) {
        baked("sand") {
            let all = box(0, 0, 100, height)
            fill(all, grain)
            speckle(all)
            let shadow = UIColor(0x140a00)
            shade(all, [(0, shadow.faded(0.42)), (0.25, shadow.faded(0.05)), (0.42, UIColor(0xfffaeb, 0.22)), (0.7, shadow.faded(0.06)), (1, shadow.faded(0.46))], from: at(mid - 38, 0), to: at(mid + 38, 0))
        }
    }

    /// Fine grains over a shape, always the same ones.
    private func speckle(_ p: UIBezierPath) {
        var noise = Points(width: 96, height: 96), q = 7
        for i in stride(from: 0, to: noise.bytes.count, by: 4) {
            q = (q * 16807) % 2147483647
            let v = UInt8(70 + q % 120)
            noise.bytes[i] = v
            noise.bytes[i + 1] = v
            noise.bytes[i + 2] = v
            noise.bytes[i + 3] = 255
        }
        guard let tile = noise.picture else { return }
        let side: CGFloat = 32
        clip(p) {
            for x in stride(from: 0, to: width, by: side) {
                for y in stride(from: 0, to: height, by: side) { tile.draw(in: CGRect(x: x, y: y, width: side, height: side), blendMode: .overlay, alpha: 0.55) }
            }
        }
    }

    /// The thread of sand between the two, and the few grains that jump off the heap.
    private func stream(from neck: CGFloat, to peak: CGFloat, _ mid: CGFloat, _ grain: UIColor, _ now: CGFloat) {
        fill(box(mid - 0.32, neck - 0.6, 0.64, peak - neck + 0.6), grain.faded(0.55))
        for i in 0..<46 {
            let n = CGFloat(i), f = part(n * 0.61803 + now * 1.45), size = 0.52 * (0.7 + CGFloat(i % 3) * 0.28)
            let x = mid + sin(n * 12.9898) * 0.75 * (0.55 + f * 0.9), y = neck + (peak - neck) * f * f
            fill(box(x - size / 2, y, size, size * 1.35), i % 5 == 0 ? UIColor(0xfff6de, 0.85) : grain)
        }
        for i in 0..<7 {
            let n = CGFloat(i), f = part(n * 0.37 + now * 2.1), side: CGFloat = i % 2 == 0 ? -1 : 1
            fill(box(mid + side * f * 5.5, peak + (f * f * 0.03 - f * 0.018) * height, 0.5, 0.5), grain.faded(1 - f))
        }
    }

    // MARK: A candle

    /// It burns down while he studies. Paused it is out, and smokes a little.
    private func candle(_ s: FaceState) {
        let k = s.isStopwatch ? 1 - s.done * 0.5 : s.left, burns = !s.isStill && !s.isUp, wax = tone.mixed(0.42, with: .white)
        stand(in: CGRect(x: 0, y: height * 0.204, width: 100, height: height * 0.796)) {
            let h = height / 100, down = (1 - k) * 0.6 * 72 * h
            baked("dish", shadow: true) { clip(box(-20, 76.6 * h, 140, 40 * h)) { picture("candle") } }
            clip(box(14.6, 15 * h + down, 70.8, 70.8 * h - down)) {
                baked("stem") {
                    picture("candle")
                    tint("candle", wax, .multiply)
                }
            }
            moved(0, down) {
                baked("rim") {
                    clip(box(14.6, 0, 70.8, 22 * h)) {
                        picture("candle")
                        tint("candle", wax, .multiply)
                    }
                    fade(from: 16 * h, to: 22 * h)
                }
            }
            if burns {
                // the wax is bright under the flame
                let y = 4 * h + down, warm = box(14, y + h, 71.4, 33 * h)
                glow(warm, [(0, UIColor(0xffc45c, 0.62)), (0.52, UIColor(0xffa032, 0.25)), (1, UIColor(0xffa032, 0))], at: at(49.7, y + 4.8 * h), 43, flat: 0.49 * h, .multiply)
                flame(at: down - 19.4 * h, CGFloat(s.moved), h)
            } else if s.isStill {
                moved(43.8, down - 23 * h, scale: 0.29) {
                    let smoke = Outline.path("M20 88C14 74 27 66 20 52S13 32 21 20 22 6 19 2")
                    let widths: [(CGFloat, CGFloat)] = [(7, 0.10), (4.5, 0.16), (2.4, 0.34)]
                    for (w, a) in widths { stroke(smoke, UIColor(0xaeb3bd, a), w, round: true) }
                }
            }
        }
    }

    private func flame(at y: CGFloat, _ now: CGFloat, _ h: CGFloat) {
        let tall = 23.6 * h, sway = sin(now * 2.33) * 1.3 + sin(now * 5.1) * 0.7, breath = 1 + sin(now * 3.7) * 0.025
        moved(49.8, y + tall * 0.92, turn: sway, scale: breath) {
            moved(-24.8, -tall * 0.92) {
                stand(in: CGRect(x: 0, y: 0, width: 49.6, height: 49.6), width: 160) {
                    baked("flame") {
                        glow(box(0, -30, 160, 190), [(0, UIColor(0xffc868, 0.5)), (0.35, UIColor(0xffb24a, 0.2)), (1, UIColor(0xffaa3c, 0))], at: at(80, 52), 62)
                        moved(60, 0) {
                            let outer = Outline.path("M20 2C23 20 35 37 35 57 35 72 28.5 81 20 81S5 72 5 57C5 37 17 20 20 2Z")
                            glow(outer, [(0, UIColor(0xfffbe6)), (0.34, UIColor(0xffe08a)), (0.68, UIColor(0xff9d2e)), (1, UIColor(0xf2590d, 0))], at: at(20, 60.5), 21.6, flat: 2.6)
                            fill(Outline.path("M20 30C22 41 27.5 50 27.5 61 27.5 71 24.5 77 20 77S12.5 71 12.5 61C12.5 50 18 41 20 30Z"), UIColor(0xfffdf2, 0.88))
                            glow(oval(20, 76, 9, 7), [(0, UIColor(0x5b8dff, 0.75)), (1, UIColor(0x5b8dff, 0))], at: at(20, 78), 10.8, flat: 0.78)
                        }
                    }
                }
            }
        }
    }

    // MARK: A slab of slate

    /// The time is cut into the stone, and the groove below is filled with the colour of his theme.
    private func slate(_ s: FaceState) {
        baked("body", shadow: true) {
            picture("slate")
            tint("slate", tone, .color, alpha: 0.42)
        }
        let h = height / 100, ink = s.isUp ? lit : s.isOver ? UIColor(0xffb3a3) : s.isStill ? UIColor(0xaebac5) : UIColor(0xe9eef2), r = CGRect(x: 7, y: 10 * h, width: 86, height: 66 * h)
        say(s.time, 60 * h, .semibold, UIColor(0x080e14, 0.75), in: r.offsetBy(dx: 0, dy: -0.35), time: true)
        say(s.time, 60 * h, .semibold, .white.faded(0.22), in: r.offsetBy(dx: 0, dy: 0.3), time: true)
        say(s.time, 60 * h, .semibold, ink, in: r, time: true)
        let y = 80 * h, tall = 5 * h, share = s.isUp ? 1 : s.left
        fill(box(7, y + 0.35, 86, tall, tall / 2), .white.faded(0.13))
        fill(box(7, y, 86, tall, tall / 2), UIColor(0x0a1017, 0.72))
        if share > 0.02 {
            fill(box(7, y, 86 * share, tall, tall / 2), tone)
            fill(box(7.6, y + 0.15, max(0, 86 * share - 1.2), 0.3, 0.15), .white.faded(0.35))
        }
    }

    // MARK: A record player

    /// The arm wanders from the first groove to the last. Paused or at the end it lies on its rest.
    private func record(_ s: FaceState) {
        let on = !s.isStill && !s.isUp, x: CGFloat = 42.27, y = height * 0.4988, r: CGFloat = 34.5
        baked("body", shadow: true) { picture("player") }
        baked("disc") {
            fill(disc(x, y + 0.6, r + 0.8), .black.faded(0.4))
            fill(disc(x, y, r + 0.25), UIColor(0x060607))
            glow(disc(x, y, r), [(0, UIColor(0x141416)), (0.6, UIColor(0x0d0d0f)), (1, UIColor(0x151517))], at: at(x, y), r)
            for q in stride(from: 0.47, to: 0.98, by: 0.017) { stroke(disc(x, y, r * CGFloat(q)), .white.faded(0.025), 0.12) }
            for q in [CGFloat(0.433), 0.614, 0.79] { stroke(disc(x, y, r * q), .white.faded(0.11), 0.22) }
            // the light lies on it in two fans, whatever turns under it
            let fans: [(CGFloat, CGFloat, CGFloat)] = [(58, 21, 0.17), (227, 27, 0.12)]
            for (middle, wide, strong) in fans {
                for i in 1...8 {
                    let half = wide * CGFloat(i) / 8 * .pi / 180, a = (middle - 90) * .pi / 180, fan = UIBezierPath()
                    fan.move(to: at(x, y))
                    fan.addArc(withCenter: at(x, y), radius: r, startAngle: a - half, endAngle: a + half, clockwise: true)
                    fan.close()
                    fill(fan, .white.faded(strong / 8))
                }
            }
        }
        moved(x, y, turn: CGFloat((s.moved * 100).truncatingRemainder(dividingBy: 360))) {
            stand(in: CGRect(x: -15, y: -15, width: 30, height: 30)) {
                baked("label") { moved(50, 50) { label() } }
            }
        }
        glow(disc(x, y, 0.85), [(0, .white), (0.55, UIColor(0xa9abb0)), (1, UIColor(0x5a5c61))], at: at(x - 0.2, y - 0.3), 1)
        moved(84.75, height * 0.19, turn: on ? 19.6 + 18.6 * s.done : 1.5) {
            stand(in: CGRect(x: -5.083, y: -14.18, width: 11.245, height: 62.64)) { baked("arm", shadow: true) { picture("arm") } }
        }
    }

    private func label() {
        let on: UIColor = tone.brightness > 0.55 ? UIColor(0x17151a) : .white
        fill(disc(0, 0, 50), .black.faded(0.6))
        fill(disc(0, 0, 49.3), tone)
        stroke(disc(0, 0, 45.5), on.faded(0.35), 0.8)
        stroke(disc(0, 0, 17), on.faded(0.28), 0.7)
        stroke(Outline.path("M-31-17h20M-31-12.5h13M11 14h20M11 18.5h14M11 23h17"), on.faded(0.55), 1.9)
        fill(Outline.path("M0-36l2.6 5.3 5.8.8-4.2 4.1 1 5.8L0-22.7-5.2-20l1-5.8-4.2-4.1 5.8-.8Z"), on.faded(0.5))
        glow(disc(0, 0, 49.3), [(0, .white.faded(0.3)), (0.55, .white.faded(0)), (1, .black.faded(0.28))], at: at(-14, -20), 90)
    }

    // MARK: The moon

    /// A thin crescent when he begins, and full when the time is up.
    private func moon(_ s: FaceState) {
        let f = s.isUp ? 1 : 0.03 + 0.97 * s.done, halo = 0.25 + 0.75 * f
        glow(disc(50, 50, 57), [(0, tone.faded(halo * 0.7)), (0.84, tone.faded(halo * 0.7)), (1, tone.faded(0))], at: at(50, 50), 57)
        baked("body") {
            picture("moon")
            tint("moon", tone, .color, alpha: 0.3)
            glow(disc(50, 50, 50), [(0, UIColor(0x05070d, 0)), (0.55, UIColor(0x05070d, 0)), (1, UIColor(0x05070d, 0.5))], at: at(44, 40), 62)
        }
        guard f < 0.999 else { return }
        // the edge of the shadow is soft: five shadows, each a little further than the one before
        clip(disc(50, 50, 50)) {
            for i in 0..<5 {
                let edge = (1 - 2 * f) * 50.6 + (CGFloat(i) - 2) * 0.75, p = UIBezierPath()
                p.move(to: at(50, -0.6))
                for q in 1...48 { let a = CGFloat(q) / 48 * .pi; p.addLine(to: at(50 - 50.6 * sin(a), 50 - 50.6 * cos(a))) }
                for q in 1...48 { let a = CGFloat(48 - q) / 48 * .pi; p.addLine(to: at(50 + edge * sin(a), 50 - 50.6 * cos(a))) }
                p.close()
                fill(p, UIColor(0x0b0c12, 0.4))
            }
        }
    }

    // MARK: A glass of coffee

    /// The inside of the glass in the picture, which is 1000 wide and 886 high: its left and its right side at a height.
    private static func cup(_ y: CGFloat) -> (CGFloat, CGFloat) { (176 + (y - 40) * 0.1, 777 - (y - 40) * 0.076) }

    /// Hot at the beginning, and the last sip comes with the last minute.
    private func coffee(_ s: FaceState) {
        let k = s.isStopwatch ? 1 - s.done : s.left, hot = !s.isStill && !s.isUp && k > 0.04
        stand(in: CGRect(x: 0, y: height - 88.6, width: 100, height: 88.6), width: 1000) {
            baked("body", shadow: true) {
                picture("cup")
                tint("cup", tone.mixed(0.62, with: .white), .multiply, in: box(0, height * 0.735, 1000, height * 0.265))
            }
            guard k > 0.004 else { return }
            let y = 690 - 548 * k, (a, b) = Self.cup(y), (l, r) = Self.cup(690), c = (a + b) / 2, rx = (b - a) / 2, ry = 17 + y * 0.016
            let p = UIBezierPath()
            p.move(to: at(a, y))
            p.addLine(to: at(l, 672))
            p.addQuadCurve(to: at((l + r) / 2, 714), controlPoint: at(l + 6, 712))
            p.addQuadCurve(to: at(r, 672), controlPoint: at(r - 6, 712))
            p.addLine(to: at(b, y))
            p.close()
            shade(p, [(0, UIColor(0x7a3d17)), (0.09, UIColor(0x3d1b0a)), (0.45, UIColor(0x241006)), (0.86, UIColor(0x351708)), (1, UIColor(0x8a4a1f))], from: at(a, 0), to: at(b, 0))
            shade(p, [(0, UIColor(0xa8672f, 0.85)), (0.07, UIColor(0x6d3917, 0.5)), (0.22, UIColor(0x6d3917, 0)), (0.9, UIColor(0xa55a22, 0)), (1, UIColor(0xa55a22, 0.6))], from: at(0, y), to: at(0, 714))
            glow(oval(c, y, rx, ry), [(0, UIColor(0xe2ba83)), (0.6, UIColor(0xc08a4f)), (1, UIColor(0x8b5728))], at: at(c - rx * 0.16, y - ry * 0.4), rx * 1.5, flat: ry / rx)
            stroke(oval(c, y, rx - 3, ry - 2), UIColor(0xf3d6a8, 0.55), 3)
            // the glass shines in front of it too
            let front = UIBezierPath()
            front.move(to: at(a, y))
            front.addLine(to: at(b, y))
            front.addLine(to: at(r, 700))
            front.addLine(to: at(l, 700))
            front.close()
            clip(front) { baked("shine") { picture("cup", alpha: 0.13) } }
            if hot { steam(y, CGFloat(s.moved)) }
        }
    }

    /// Three wisps that rise one after the other.
    private func steam(_ y: CGFloat, _ now: CGFloat) {
        let widths: [(CGFloat, CGFloat)] = [(78, 0.09), (50, 0.12), (24, 0.15)], times: [CGFloat] = [5.2, 6.4, 5.8]
        for (i, long) in times.enumerated() {
            let f = part(now / long + CGFloat(i) * 0.37), base = y - 20 - 170 * f, x = 330 + CGFloat(i) * 145, fades = step(0, 0.2, f) * (1 - step(0.45, 1, f)), p = UIBezierPath()
            for q in 0...14 {
                let t = CGFloat(q) / 14, bend = sin(t * 5.2 + f * 4 + CGFloat(i) * 2), spot = at(x + bend * (12 + 26 * f), base - t * 190)
                if q == 0 { p.move(to: spot) } else { p.addLine(to: spot) }
            }
            for (w, a) in widths { stroke(p, UIColor(0xdfe2e8, a * fades), w, round: true) }
        }
    }

    // MARK: A sky of brass

    /// The outer planet goes round once in the whole time, the middle one in an hour, the small one in a minute.
    private func planets(_ s: FaceState) {
        let go = s.isUp ? 0 : s.done, now = s.isUp ? 0 : CGFloat(s.moved)
        baked("body", shadow: true) {
            picture("orrery")
            tint("orrery", tone, .color, alpha: 0.9, in: rings(50, 50, [7.8, 18.1, 19.15, 27.4, 28.6, 37.25, 38.45, 42]))
        }
        if go > 0.002 || s.isUp {
            let way = UIBezierPath(arcCenter: at(50, 50), radius: 37.6, startAngle: -circle / 4, endAngle: -circle / 4 + circle * (s.isUp ? 1 : go), clockwise: true)
            stroke(way, tone.faded(0.35), 2.6, round: true)
            stroke(way, tone.mixed(0.78, with: .white), 1.5, round: true)
        }
        planet(go * 360, 37.6, 4.6, [(0, .white), (0.14, tone.mixed(0.45, with: .white)), (0.46, tone), (1, tone.mixed(0.45, with: .black))])
        planet(now / 10, 27.9, 3.3, [(0, .white), (0.22, UIColor(0xe9dfcd)), (0.62, UIColor(0xb39c7a)), (1, UIColor(0x5d4a33))])
        planet(now * 6, 18.5, 2.2, [(0, .white), (0.24, UIColor(0xf0b48c)), (0.62, UIColor(0xb5643a)), (1, UIColor(0x5a2a14))])
    }

    private func planet(_ degrees: CGFloat, _ away: CGFloat, _ r: CGFloat, _ stops: [Stop]) {
        let a = degrees * .pi / 180, x = 50 + away * sin(a), y = 50 - away * cos(a)
        glow(disc(x + 0.7, y + 1.1, r + 1), [(0, .black.faded(0.5)), (0.7, .black.faded(0.45)), (1, .black.faded(0))], at: at(x + 0.7, y + 1.1), r + 1)
        glow(disc(x, y, r), stops, at: at(x - r * 0.32, y - r * 0.44), r * 1.56)
    }

    // MARK: A cherry tree

    /// It stands there as a sprout, puts out leaves, and blossoms branch by branch until it is all in flower.
    private func tree(_ s: FaceState) {
        let k = s.isUp ? 1 : s.done, shown = (k * 300).rounded() / 300, young = k < 0.045, h = height / 100
        baked("pot", young ? "young" : "", shadow: true) {
            let name = young ? "pot" : "treefull", soil = box(-20, 73 * h, 140, 60 * h)
            clip(box(-20, (young ? 62 : 72.4) * h, 140, 80 * h)) { picture(name) }
            soil.append(oval(50, 76.5 * h, 24.6, 2.7 * h))
            soil.usesEvenOddFillRule = true
            tint(name, tone, .color, alpha: 0.86, in: soil)
        }
        if !young {
            let size = 0.34 + 0.66 * pow(k, 0.62), sway = s.rate > 0 ? sin(CGFloat(s.moved) * circle / 7.5) * 0.6 : 0
            moved(51.2, 73 * h, turn: sway, scale: size) {
                moved(-51.2, -73 * h) { baked("grown", "\(shown)") { Growth.shared.picture(shown, self)?.draw(in: CGRect(x: 0, y: 0, width: 100, height: height)) } }
            }
        }
        guard s.rate > 0, k > 0.72 else { return }
        for i in 0..<2 {
            // now and then a petal comes down
            let n = CGFloat(i), long = 6.5 + n * 1.7, f = part(CGFloat(s.moved) / long + n * 0.4), fades = step(0, 0.08, f) * (1 - step(0.8, 1, f))
            moved(22 + n * 37 - 9 * f, (16 + n * 23 + 62 * f) * h, turn: 420 * f) { fill(oval(0, 0, 1.5, 1), UIColor(0xf4cfda, 0.95 * fades)) }
        }
    }

    // MARK: Now playing

    /// The lecture as a song: the cover of the subject, the lecture as its title, the subject as its artist. It fills the window.
    private func song(_ s: FaceState) {
        let arabic = s.arabic, side: NSTextAlignment = arabic ? .right : .left, x: CGFloat = arabic ? 52 : 508, w: CGFloat = 400, white = UIColor.white, late = UIColor(0xffb4a4)
        let title = s.lecture.isEmpty ? s.subject : s.lecture, artist = s.lecture.isEmpty ? "" : s.subject
        baked("words", "\(s.time)|\(title)|\(artist)|\(s.place)|\(s.foot)|\(s.isStill)|\(s.done)|\(s.moved)", tight: true) {
            let all = box(0, 0, width, height)
            shade(all, [(0, tone.mixed(0.5, with: UIColor(0x1b1b1f))), (0.62, tone.mixed(0.26, with: UIColor(0x141417))), (1, tone.mixed(0.14, with: UIColor(0x101013)))], from: .zero, to: at(0, height))
            stand(in: CGRect(x: arabic ? 508 : 52, y: 70, width: 400, height: 400)) { cover(s.cover, small: s.isStill) }
            say(s.place, 28, .medium, white.faded(0.72), in: CGRect(x: x, y: 74, width: w, height: 40), side)
            let two = lines(title, 45, .bold, w) > 1, top: CGFloat = two ? 118 : 154
            say(title, 45, .bold, white, in: CGRect(x: x, y: top, width: w, height: two ? 124 : 62), side, lines: 2)
            say(artist, 32, .regular, white.faded(0.74), in: CGRect(x: x, y: top + (two ? 122 : 62), width: w, height: 44), side)
            let y: CGFloat = 322, part = s.isUp ? 1 : s.done
            fill(box(x, y, w, 9, 4.5), white.faded(0.24))
            fill(box(x, y, max(9, w * part), 9, 4.5), white)
            fill(disc(x + max(9, w * part) - 4, y + 4.5, 12), white)
            let counts = s.isStopwatch || s.isUp || s.isOver
            if !counts { say(Fmt.clock(s.moved), 31, .medium, white.faded(0.74), in: CGRect(x: x, y: y + 24, width: w * 0.42, height: 56), .left, time: true) }
            say((counts ? "" : "-") + s.time, 48, .semibold, s.isOver ? late : white.faded(s.isStill ? 0.6 : 1), in: CGRect(x: x + w * 0.44, y: y + 24, width: w * 0.56, height: 56), .right, time: true)
            say(s.foot, 30, .regular, white.faded(0.78), in: CGRect(x: x, y: 424, width: w, height: 44), side)
        }
    }

    private func cover(_ name: String, small: Bool) {
        moved(50, 50, scale: small ? 0.9 : 1) {
            moved(-50, -50) { baked("cover", shadow: true) { clip(box(0, 0, 100, 100, 4.4)) { picture("cover-" + name) } } }
        }
    }

    // MARK: A cassette

    /// The tape wanders from the left hub to the right one.
    private func tape(_ s: FaceState) {
        let k = s.isUp ? 1 : s.done, core: CGFloat = 11.1, wound: CGFloat = 24.9, y: CGFloat = 29.6, places: [CGFloat] = [29, 71.6]
        fill(box(4, 3.5, 92, 57, 2), UIColor(0x16130f))
        for (i, x) in places.enumerated() {
            let share = i == 0 ? 1 - k : k, r = sqrt(core * core + share * (wound * wound - core * core))
            glow(disc(x, y, r), [(0, UIColor(0x2a1a12)), (0.4, UIColor(0x2a1a12)), (0.97, UIColor(0x4c3022)), (1, UIColor(0x6b4632))], at: at(x, y), 25)
            for q in [CGFloat(0.25), 0.5, 0.75] { stroke(disc(x, y, core + (r - core) * q), .black.faded(0.16), 0.22) }
            fill(disc(x, y, core), UIColor(0xd9d5cc))
            fill(disc(x, y, 6.8), UIColor(0x15120e))
            moved(x, y, turn: -CGFloat((s.moved * 52).truncatingRemainder(dividingBy: 360))) {
                stand(in: CGRect(x: -5.47, y: -5.47, width: 10.94, height: 10.94)) { baked("hub") { picture("hub") } }
            }
        }
        baked("body", shadow: true) {
            picture("tape")
            // only its paper takes the colour, by a stencil of its own: three thin lines, and all that is below
            baked("paper", mode: .multiply) {
                let lines: [(CGFloat, CGFloat)] = [(21, 22.4), (25, 27.6), (30.2, 34.2), (36.8, 100)]
                picture("label")
                fill(box(0, 0, 100, height), .white, .sourceIn)
                for (a, b) in lines { fill(box(0, height * a / 100, 100, height * (b - a) / 100), tone, .sourceAtop) }
            }
        }
    }

    // MARK: An infusion

    private static let bag = Outline.path("M9 34H91C89 60 92 74 90 92 88 112 91 128 90 146 89 166 93 182 92 190 80 194 64 197 57 201H43C36 197 20 194 8 190 7 182 11 166 10 146 9 128 12 112 10 92 8 74 11 60 9 34Z")

    /// It drips once a second while he studies. The bag is empty when the time is up.
    private func drip(_ s: FaceState) {
        let k = s.isUp ? 0 : s.isStopwatch ? 1 - s.done : s.left, y = 197 - 119 * k, liquid = tone.faded(0.78)
        if k > 0.003 {
            clip(Self.bag) {
                let fluid = box(0, y, 100, 204 - y)
                fill(fluid, liquid)
                shade(fluid, [(0, .black.faded(0.3)), (0.16, .white.faded(0.1)), (0.55, .white.faded(0.2)), (0.86, .white.faded(0)), (1, .black.faded(0.32))], from: .zero, to: at(100, 0))
                fill(oval(50, y, 41, 1.7), .white.faded(0.55))
            }
        }
        fill(Outline.path("M44.8 247.5H55.2V258Q55.2 261 52.4 261H47.6Q44.8 261 44.8 258Z"), liquid)
        fill(oval(50, 247.5, 5.2, 0.8), .white.faded(0.6))
        shade(box(48.4, 261, 3.2, 28), [(0, tone.faded(0.66)), (1, tone.faded(0))], from: at(0, 261), to: at(0, 289))
        if s.rate > 0 {
            // it gathers, hangs, and falls
            let f = part(CGFloat(s.moved)), size = 0.3 + 0.7 * step(0, 0.38, f), away = max(0, f - 0.38) * 2, fall = 15 * away * away
            if f < 0.9 { moved(50, 229.5 + fall, scale: size) { fill(Outline.path("M0 0c1 1.9 1.7 2.9 1.7 4 0 2.27-3.4 2.27-3.4 0 0-1.1.7-2.1 1.7-4Z"), tone.mixed(0.85, with: .white)) } }
        }
        baked("body", shadow: true) { picture("drip") }
    }

    // MARK: A ship in a bottle

    private static let bottle = Outline.path("M106 40H1040C1168 40 1196 178 1300 232V426C1196 474 1168 604 1040 604H106C74 604 62 560 62 500V146C62 84 74 40 106 40Z")

    /// The water rises while he studies and lifts the ship, which has reached the neck when the time is up.
    private func ship(_ s: FaceState) {
        let k = s.isUp ? 1 : s.done, rise = 178 * k, now = CGFloat(s.moved), rock = cos(now * circle / 5.4), tide = part(now / 7) * 300 - 300, sea = tone.mixed(0.62, with: UIColor(0x0e4a66)), deep = tone.mixed(0.34, with: UIColor(0x071c2c))
        stand(in: CGRect(x: 0, y: 0, width: 100, height: height), width: 1673) {
            clip(Self.bottle) {
                shade(box(0, 0, 1400, 640), [(0, tone.faded(0.26)), (0.62, .white.faded(0.2)), (1, .white.faded(0.2))], from: .zero, to: at(0, 640))
                fill(wave(486 - rise, 16, -part(now / 11) * 300), deep.faded(0.85))
                moved(92 + 640 * k, 166 - rise, scale: 0.76) {
                    // it rocks around its keel
                    moved(310, 473.5 - 3.5 * rock, turn: -1.4 * rock) {
                        moved(-310, -470) {
                            stand(in: CGRect(x: 0, y: 84, width: 620, height: 424.5), width: 620) {
                                baked("sails") {
                                    picture("ship")
                                    let flags = Outline.path("M252 88Q226 82 196 97 226 99 252 105ZM125 131Q104 126 82 139 104 141 125 146ZM396 106Q374 101 350 115 374 116 396 122Z")
                                    moved(0, -84) { fill(flags, tone) }
                                }
                            }
                        }
                    }
                }
                shade(wave(508 - rise, 20, tide), [(0, sea), (1, deep)], from: at(0, 480 - rise), to: at(0, 640))
                stroke(wave(511 - rise, 20, tide), .white.faded(0.5), 5)
            }
        }
        baked("body", shadow: true) { picture("bottle") }
    }

    /// Water up to a height, with waves this high. A wave is 300 long, so moved by that much it is the same again.
    private func wave(_ y: CGFloat, _ h: CGFloat, _ from: CGFloat) -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: at(from, 1000))
        p.addLine(to: at(from, y))
        for i in 0..<12 {
            let x = from + CGFloat(i) * 150
            p.addQuadCurve(to: at(x + 150, y), controlPoint: at(x + 75, i % 2 == 0 ? y - h : y + h))
        }
        p.addLine(to: at(from + 1800, 1000))
        p.close()
        return p
    }

    // MARK: Fireflies in a jar

    private static let glass = Outline.path("M13 24V29C13 40 4 43 4 58V180Q4 196 22 197H78Q96 196 96 180V58C96 43 87 40 87 29V24Z")
    private static let flies: [(CGFloat, CGFloat)] = [(52, 118), (30, 92), (70, 78), (44, 62), (64, 134), (24, 128), (78, 108), (38, 146), (56, 88), (20, 70), (72, 54), (48, 104), (33, 112), (66, 100), (26, 50), (58, 48), (80, 142), (42, 80)]

    /// One is there when he begins. At the end the jar is full of light.
    private func jar(_ s: FaceState) {
        let k = s.isUp ? 1 : s.done, count = 1 + Int(k * 17 + 0.000001), light = tone.mixed(0.42, with: UIColor(0xffe98a)), now = CGFloat(s.moved)
        clip(Self.glass) {
            let all = box(0, 0, 100, height), air = s.isStill ? 0.12 : 0.18 + 0.82 * k
            shade(all, [(0, UIColor(0x1a2140, 0.66)), (0.6, UIColor(0x0d1530, 0.88)), (1, UIColor(0x07100f, 0.92))], from: .zero, to: at(0, height))
            glow(all, [(0, light.faded(0.62 * air)), (1, light.faded(0))], at: at(50, height * 0.62), 60, flat: height / 100)
        }
        for i in 0..<count {
            // each flies its own round, and glows up and down in its own time
            let n = CGFloat(i), way: CGFloat = i % 2 == 0 ? 7.5 : -7.5, long = 8 + CGFloat(i % 5) * 1.6, short = 2.6 + CGFloat(i % 4) * 0.7
            let a = (now / long + n * 0.21) * circle, b = (now / short + n * 0.35) * circle, wink = 0.675 + 0.325 * cos(b)
            let x = Self.flies[i].0 + way * sin(a), y = Self.flies[i].1 + 8 * sin(a * 2 + n)
            moved(x, y, scale: 0.72 + 0.28 * (wink - 0.35) / 0.65) {
                stand(in: CGRect(x: -11, y: -11, width: 22, height: 22), width: 22) {
                    baked("fly", s.isStill ? "asleep" : "") {
                        let shine: CGFloat = s.isStill ? 0.3 : 0.86
                        glow(disc(11, 11, 11), [(0, light.faded(shine)), (0.3, light.faded(0.5 * shine)), (1, light.faded(0))], at: at(11, 11), 11)
                        glow(disc(11, 11, 1.7), [(0, UIColor(0xfffdf0, shine)), (0.3, UIColor(0xfffdf0, shine)), (0.6, light.faded(shine)), (1, light.faded(0))], at: at(11, 11), 1.7)
                    }
                }
            }
        }
        baked("body", shadow: true) {
            picture("jar")
            tint("jar", tone, .color, alpha: 0.85, in: box(0, 0, 100, height * 0.113))
        }
    }
}

/// The picture of the tree, taken apart once: how far each point is from the root, whether it is blossom, and when it opens.
@MainActor
final class Growth {
    static let shared = Growth()
    private static let width = 360, height = 443
    private var whole: Points?
    private var far: [Float] = []
    private var bloom: [Float] = []
    private var opens: [Float] = []

    /// The tree as it stands when this much is done.
    func picture(_ done: CGFloat, _ brush: Brush) -> UIImage? {
        if whole == nil { takeApart(brush) }
        guard let whole else { return nil }
        let shown = Float(done), reach = 0.2 + 0.98 * powf(shown, 0.75), w = Self.width
        var out = Points(width: w, height: Self.height)
        // below this height stands the pot
        for i in 0..<(w * Int(Float(Self.height) * 0.728)) {
            let q = i * 4, alpha = whole.bytes[q + 3]
            if alpha == 0 { continue }
            let there = 1 - Self.step(reach - 0.07, reach, far[i])
            if there <= 0 { continue }
            var r = Float(whole.bytes[q]), g = Float(whole.bytes[q + 1]), b = Float(whole.bytes[q + 2])
            // what will be blossom is a leaf until then
            let leaf = bloom[i] > 0 ? bloom[i] * (1 - Self.step(opens[i], opens[i] + 0.07, shown)) : 0
            if leaf > 0 {
                let a = Float(alpha) / 255, l = max(0, min(1, ((r + g + b) / 3 / a - 96) / 150)), t = l * l
                r += ((58 + 96 * t) * a - r) * leaf
                g += ((82 + 98 * t) * a - g) * leaf
                b += ((30 + 46 * t) * a - b) * leaf
            }
            out.bytes[q] = UInt8(max(0, min(255, r * there)))
            out.bytes[q + 1] = UInt8(max(0, min(255, g * there)))
            out.bytes[q + 2] = UInt8(max(0, min(255, b * there)))
            out.bytes[q + 3] = UInt8(Float(alpha) * there)
        }
        return out.picture
    }

    private func takeApart(_ brush: Brush) {
        let w = Self.width, h = Self.height, cell: Float = 21
        guard let p = brush.points("treefull", width: w, height: h) else { return }
        let across = Int(Float(w) / cell) + 3, down = Int(Float(h + 49) / cell) + 3
        // soft noise, always the same: neighbours open at about the same time
        let dice: [Float] = (0..<(across * down)).map { i in
            let x = sin(Double(i) * 127.1 + 11.7) * 43758.5453
            return Float(x - x.rounded(.down))
        }
        func smooth(_ x: Int, _ y: Int) -> Float {
            let fx = Float(x) / cell, fy = Float(y) / cell, a = Int(fx), b = Int(fy), k = b * across + a
            let u = Self.step(0, 1, fx - Float(a)), v = Self.step(0, 1, fy - Float(b))
            let upper = dice[k] * (1 - u) + dice[k + 1] * u, lower = dice[k + across] * (1 - u) + dice[k + across + 1] * u
            return upper * (1 - v) + lower * v
        }
        far = [Float](repeating: 0, count: w * h)
        bloom = far
        opens = far
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x, q = i * 4, a = max(1, Float(p.bytes[q + 3])) / 255
                let r = Float(p.bytes[q]) / a, g = Float(p.bytes[q + 1]) / a, b = Float(p.bytes[q + 2]) / a
                let dx = Float(x) - 0.512 * Float(w), dy = Float(y) - 0.728 * Float(h)
                far[i] = (dx * dx + dy * dy).squareRoot() / (0.735 * Float(h)) + (smooth(x, y) - 0.5) * 0.12
                bloom[i] = Self.step(0.84, 0.95, b / max(1, g)) * Self.step(78, 122, (r + g + b) / 3)
                opens[i] = 0.42 + 0.5 * smooth(min(w - 1, x), y + 49)
            }
        }
        whole = p
    }

    private static func step(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = max(0, min(1, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}
