import SwiftUI
import ImageIO

/// A colour with parts from 0 to 255, as the laptop writes them.
struct RoadInk {
    var r: Double
    var g: Double
    var b: Double
    static let white = RoadInk(r: 255, g: 255, b: 255)
    static let warm = RoadInk(r: 255, g: 233, b: 196)
    static let blue = RoadInk(r: 196, g: 214, b: 255)

    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    init(hex: String) {
        let n = UInt32(hex.dropFirst(), radix: 16) ?? 0xffffff
        self.init(r: Double(n >> 16 & 255), g: Double(n >> 8 & 255), b: Double(n & 255))
    }
    func color(_ a: Double) -> Color { Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a) }
    func cg(_ a: Double) -> CGColor { CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }
}

private func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }
private func clamp(_ v: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, v)) }
private func soft(_ x: Double) -> Double { x * x * (3 - 2 * x) }

/// Chance that falls the same way every time, and the same way as on the laptop.
private struct RoadDice {
    var n: UInt32
    mutating func roll() -> Double {
        n = n &+ 0x6d2b79f5
        var x = (n ^ (n >> 15)) &* (1 | n)
        x = (x &+ ((x ^ (x >> 7)) &* (61 | x))) ^ x
        return Double(x ^ (x >> 14)) / 4294967296
    }
}

// MARK: Pictures

/// The rest of the night: thousands of small stars, the Milky Way, and the ridges below. Painted once for a size.
struct RoadNight {
    var key: String
    var field: CGImage
    var land: CGImage
    /// The field is a square, large enough to turn.
    var side: Double
    /// The land begins at this share of the height.
    static let top = 0.8

    static func paint(width w: Double, height h: Double, id: String, scale: Double, key: String) -> RoadNight? {
        let side = hypot(w, h).rounded(.up) + 8, u = h / 900
        var dice = RoadDice(n: id.utf16.reduce(UInt32(7)) { $0 &* 31 &+ UInt32($1) })
        let tilt = dice.roll() * 2 * Double.pi
        let form = UIGraphicsImageRendererFormat()
        // the stars are small and soft: half as many points again are enough for them
        form.scale = min(1.5, scale)
        form.opaque = false
        let field = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: form).image { c in
            let g = c.cgContext
            g.translateBy(x: side / 2, y: side / 2)
            g.rotate(by: tilt)
            g.setBlendMode(.plusLighter)
            for _ in 0..<90 {
                let x = (dice.roll() - 0.5) * side, arch = sin(x / side * 5) * side * 0.03
                let off: Double = dice.roll() + dice.roll() + dice.roll() - 1.5
                let y = off * side * 0.13 + arch
                let r = (60 + dice.roll() * 150) * u, ink = dice.roll() < 0.28 ? RoadInk(r: 196, g: 150, b: 190) : RoadInk(r: 120, g: 146, b: 214)
                glow(g, x, y, r, ink, 0.035 + dice.roll() * 0.035)
            }
            for _ in 0..<2600 {
                let band = dice.roll() < 0.55, x = (dice.roll() - 0.5) * side
                var y = dice.roll()
                if band {
                    y += dice.roll() + dice.roll() - 1.5
                    y = y * side * 0.15 + sin(x / side * 5) * side * 0.03
                } else {
                    y = (y - 0.5) * side
                }
                let m = pow(dice.roll(), 5), r = (0.35 + 1.05 * m) * u
                let ink = dice.roll() < 0.16 ? RoadInk(r: 255, g: 214, b: 176) : dice.roll() < 0.3 ? RoadInk(r: 186, g: 208, b: 255) : RoadInk(r: 240, g: 244, b: 255)
                g.setFillColor(ink.cg(0.22 + 0.6 * m + dice.roll() * 0.18))
                g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
            }
        }
        form.scale = scale
        let land = UIGraphicsImageRenderer(size: CGSize(width: w, height: h * (1 - top)), format: form).image { c in
            let g = c.cgContext, seed = UInt32(id.utf16.count * 13)
            g.translateBy(x: 0, y: -h * top)
            ridge(g, w, h, base: 0.86, high: 0.012, n: 2, ink: RoadInk(hex: "#141b38"), seed: seed + 1)
            ridge(g, w, h, base: 0.905, high: 0.014, n: 1.6, ink: RoadInk(hex: "#0d1329"), seed: seed + 2)
            // a tent with a lamp in it
            let x = w * 0.17, y = h * 0.922, q = 26 * u
            glow(g, x, y - q * 0.3, q * 4.2, RoadInk(r: 255, g: 176, b: 92), 0.3)
            shape(g, [(x - q, y + 3 * u), (x, y - q * 0.95), (x + q, y + 3 * u)], RoadInk(hex: "#f0a95a").cg(1))
            shape(g, [(x, y - q * 0.95), (x + q, y + 3 * u), (x + q * 0.22, y + 3 * u)], RoadInk(r: 80, g: 36, b: 14).cg(0.55))
            ridge(g, w, h, base: 0.956, high: 0.012, n: 1.2, ink: RoadInk(hex: "#070b1a"), seed: seed + 3)
        }
        guard let a = field.cgImage, let b = land.cgImage else { return nil }
        return RoadNight(key: key, field: a, land: b, side: side)
    }

    private static func shape(_ g: CGContext, _ l: [(Double, Double)], _ c: CGColor) {
        g.beginPath()
        for (i, p) in l.enumerated() { if i == 0 { g.move(to: CGPoint(x: p.0, y: p.1)) } else { g.addLine(to: CGPoint(x: p.0, y: p.1)) } }
        g.closePath()
        g.setFillColor(c)
        g.fillPath()
    }

    private static func ridge(_ g: CGContext, _ w: Double, _ h: Double, base: Double, high: Double, n: Double, ink: RoadInk, seed: UInt32) {
        var dice = RoadDice(n: seed), waves: [(p: Double, q: Double, m: Double)] = []
        for _ in 0..<5 {
            let p = dice.roll() * 2 * Double.pi, q = 1 + dice.roll() * n, m = dice.roll()
            waves.append((p: p, q: q, m: m))
        }
        var l: [(Double, Double)] = [(0, h)]
        for x in stride(from: 0.0, through: w + 4, by: 4) {
            var y = 0.0
            for v in waves { y += sin(x / w * v.q * 3 + v.p) * v.m }
            l.append((x, h * base - y * high * h))
        }
        l.append((w + 4, h))
        shape(g, l, ink.cg(1))
    }

    private static func glow(_ g: CGContext, _ x: Double, _ y: Double, _ r: Double, _ c: RoadInk, _ a: Double) {
        guard let q = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [c.cg(a), c.cg(a * 0.36), c.cg(0)] as CFArray, locations: [0, 0.35, 1]) else { return }
        let at = CGPoint(x: x, y: y)
        g.drawRadialGradient(q, startCenter: at, startRadius: 0, endCenter: at, endRadius: r, options: [])
    }
}

/// The pictures of the study page: read in the background, no larger than the screen needs, and never more than three of them at once.
@MainActor
final class RoadPictures: ObservableObject {
    static let shared = RoadPictures()
    private static let most = 3

    @Published private var there: [String: CGImage] = [:]
    @Published private var dark: RoadNight?
    /// The one used last stands at the end.
    private var order: [String] = []
    private var asked = Set<String>()
    private var painting = false

    /// nil while it is being read.
    func picture(_ name: String) -> CGImage? {
        if let p = there[name] {
            if order.last != name { order.removeAll { $0 == name }; order.append(name) }
            return p
        }
        guard asked.insert(name).inserted else { return nil }
        let b = UIScreen.main.nativeBounds, side = max(b.width, b.height) * 1.13
        Task {
            let p = await Task.detached(priority: .userInitiated) { Self.read(name, side: side) }.value
            // one that is not there is not asked for again
            guard let p else { return }
            asked.remove(name)
            order.append(name)
            var l = there
            l[name] = p
            while order.count > Self.most { l[order.removeFirst()] = nil }
            there = l
        }
        return nil
    }

    /// The night for this size. While it is being painted anew the one before stays.
    func night(_ size: CGSize, id: String, scale: Double) -> RoadNight? {
        let key = "\(Int(size.width))x\(Int(size.height)) \(id)"
        guard dark?.key != key, !painting, size.width > 0, size.height > 0 else { return dark }
        painting = true
        Task {
            let n = await Task.detached(priority: .userInitiated) { RoadNight.paint(width: size.width, height: size.height, id: id, scale: scale, key: key) }.value
            painting = false
            if let n { dark = n }
        }
        return dark
    }

    /// The page is closed: nothing of it has to be kept.
    func forget() {
        there = [:]
        order = []
        asked = []
        dark = nil
    }

    nonisolated static func read(_ name: String, side: Double) -> CGImage? {
        guard let u = Roads.url(name, "webp"), let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
        let how: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: side]
        return CGImageSourceCreateThumbnailAtIndex(s, 0, how as CFDictionary)
    }
}

/// The small picture of a road, for a card.
struct RoadThumb: View {
    let name: String
    @State private var picture: CGImage?

    var body: some View {
        RoadInk(hex: "#0a1230").color(1)
            .overlay { if let picture { Image(decorative: picture, scale: 1).resizable().scaledToFill() } }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityHidden(true)
            .task(id: name) {
                let file = name + "-small"
                picture = await Task.detached { RoadPictures.read(file, side: 720) }.value
            }
    }
}

// MARK: What moves

/// What is to be seen now: where he is and how the page stands.
struct RoadGoal {
    var share: Double
    var live: Bool
    /// The names of all places, not only of the next one.
    var told: Bool
    var dim: Double
    var near: Double
    var names: Bool
    var camp: Bool
    /// Nothing drifts.
    var still: Bool
    /// No picture follows by itself: everything stands at once where it belongs.
    var jumps: Bool
    /// The constellations he has lit.
    var lit: Set<String>
}

/// One picture of it.
struct RoadFrame {
    var share = 0.0
    var live = false
    var told = 0.0
    var dim = 0.0
    var near = 0.0
    var names = 0.0
    var camp = 0.0
    var time = 0.0
    var fresh = 0.0
    var place = -1
    var eye = RoadSpot(x: 0.5, y: 0.5, at: 0)
    /// Where the one who walks there looks: 1 to the right, -1 to the left, and on the way from one to the other in between.
    var turn = 1.0
    var lit = Set<String>()
}

/// Glides from one picture to the next.
@MainActor
private final class RoadMotion {
    private var road = ""
    private var began = false
    private var now = RoadFrame()
    private var facing = 0.0
    private var last: Date?

    func step(_ r: Road, _ o: RoadGoal, at date: Date) -> RoadFrame {
        let d = clamp(last.map { date.timeIntervalSince($0) } ?? 0, 0, 0.2)
        last = date
        if o.live || o.camp, !o.still { now.time += d }
        if road != r.id {
            road = r.id
            now.place = -1
            now.fresh = 0
            began = false
        }
        func glide(_ a: Double, _ b: Double, _ speed: Double) -> Double { o.jumps ? b : mix(a, b, 1 - exp(-d * speed)) }
        let first = !began
        now.share = first || o.share < now.share || o.share - now.share < 0.002 ? o.share : glide(now.share, o.share, 2.4)
        now.live = o.live
        now.lit = o.lit
        now.told = glide(now.told, o.told ? 1 : 0, 3.4)
        now.dim = glide(now.dim, o.dim, 3.4)
        now.near = glide(now.near, o.near, 3.4)
        now.names = glide(now.names, o.names ? 1 : 0, 3.4)
        now.camp = glide(now.camp, o.camp ? 1 : 0, 3.4)
        let place = r.place(at: now.share) ?? -1
        if place != now.place {
            now.fresh = now.place == -1 ? 0 : 1
            now.place = place
        } else {
            now.fresh = max(0, now.fresh - d / 7)
        }
        if !r.isSky {
            let l = RoadLine.of(r), p = l.point(now.share)
            now.eye = first ? p : RoadSpot(x: glide(now.eye.x, p.x, 0.7), y: glide(now.eye.y, p.y, 0.7), at: p.at)
            if r.walk {
                let way = l.point(now.share + 0.012).x - l.point(now.share - 0.012).x
                if abs(way) > 0.003 { facing = way > 0 ? 1 : -1 } else if facing == 0 { facing = 1 }
                now.turn = first || o.jumps ? facing : mix(now.turn, facing, 0.12)
            }
        }
        began = true
        return now
    }
}

// MARK: The scene

/// The painted road or the night sky, edge to edge. Thirty pictures a second while he studies, a few when it stands still, and none when nobody can see it.
struct RoadScene: View {
    let road: Road
    /// The picture that follows. It is read before its time comes, so that no stage begins in the dark.
    var next: String?
    let goal: RoadGoal
    @Environment(\.scenePhase) private var phase
    @Environment(\.displayScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ObservedObject private var pictures = RoadPictures.shared
    @State private var motion = RoadMotion()

    var body: some View {
        let asleep = phase != .active || reduced || WorldEngine.frozen
        let moves = (goal.live || goal.camp) && !goal.still
        TimelineView(.animation(minimumInterval: moves ? (goal.camp ? 1.0 / 20 : 1.0 / 30) : 1.0 / 8, paused: asleep)) { t in
            let f = motion.step(road, wanted(asleep), at: asleep ? Date() : t.date)
            Canvas(opaque: true) { g, size in draw(&g, size, f) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .onDisappear { pictures.forget() }
    }

    private func wanted(_ asleep: Bool) -> RoadGoal {
        var o = goal
        o.jumps = asleep
        return o
    }

    private func draw(_ g: inout GraphicsContext, _ size: CGSize, _ f: RoadFrame) {
        if road.isSky {
            SkyPaint.draw(&g, size, road, f, night: pictures.night(size, id: road.id, scale: scale))
            return
        }
        if let next, next != road.pic, f.camp > 0.99 || f.camp < 0.01 && f.share > 0.93 { _ = pictures.picture(next) }
        let near = road.long != nil && f.camp > 0.01 ? pictures.picture(road.painted ? road.pic + "-camp" : road.pic) : nil
        if near == nil || f.camp < 0.99 { RoadPaint.draw(&g, size, road, f, picture: pictures.picture(road.pic), walker: road.walk ? pictures.picture("walk-" + (road.long ?? "")) : nil) }
        if let p = near {
            var c = g
            c.opacity = soft(clamp(f.camp, 0, 1))
            RoadPaint.camp(&c, size, road, f, picture: p)
        }
    }
}

// MARK: The road

struct RoadSpot {
    var x: Double
    var y: Double
    /// How far along the road.
    var at: Double
}

/// The road as points close together, each with how far along it lies.
@MainActor
struct RoadLine {
    let spots: [RoadSpot]
    private static var made: [String: RoadLine] = [:]

    static func of(_ r: Road) -> RoadLine {
        if let l = made[r.id] { return l }
        let l = RoadLine(r)
        made[r.id] = l
        return l
    }

    private init(_ r: Road) {
        let p = r.path, n = 7
        var l: [RoadSpot] = []
        for i in 0..<max(0, p.count - 1) {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
            func through(_ j: Int, _ x: Double) -> Double {
                let one = (c[j] - a[j]) * x
                let bend: Double = 2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]
                let twist: Double = 3 * (b[j] - c[j]) - a[j] + d[j]
                return 0.5 * (2 * b[j] + one + bend * x * x + twist * x * x * x)
            }
            for k in 0..<n {
                let x = Double(k) / Double(n)
                l.append(RoadSpot(x: through(0, x), y: through(1, x), at: 0))
            }
        }
        if let e = p.last { l.append(RoadSpot(x: e[0], y: e[1], at: 0)) }
        var far = 0.0
        for i in l.indices.dropFirst() {
            far += hypot((l[i].x - l[i - 1].x) * r.ratio, l[i].y - l[i - 1].y)
            l[i].at = far
        }
        if far > 0 { for i in l.indices { l[i].at /= far } }
        spots = l
    }

    /// The last point that lies behind.
    func index(_ x: Double) -> Int {
        var a = 0, b = max(0, spots.count - 1)
        while b - a > 1 {
            let m = (a + b) / 2
            if spots[m].at <= x { a = m } else { b = m }
        }
        return a
    }

    func point(_ x: Double) -> RoadSpot {
        guard spots.count > 1 else { return spots.first ?? RoadSpot(x: 0.5, y: 0.5, at: 0) }
        let i = index(x), a = spots[i], b = spots[i + 1], k = clamp((x - a.at) / max(1e-9, b.at - a.at), 0, 1)
        return RoadSpot(x: mix(a.x, b.x, k), y: mix(a.y, b.y, k), at: clamp(x, 0, 1))
    }
}

@MainActor
enum RoadPaint {
    static func glow(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ c: RoadInk, _ a: Double) {
        let q = Gradient(stops: [.init(color: c.color(a), location: 0), .init(color: c.color(a * 0.36), location: 0.35), .init(color: c.color(0), location: 1)])
        g.fill(circle(x, y, r), with: .radialGradient(q, center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
    }
    static func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }

    /// A name above a place, kept inside the picture.
    static func label(_ g: GraphicsContext, _ text: String, _ x: Double, _ y: Double, _ size: Double, _ a: Double, _ s: CGSize, strong: Bool) {
        let t = g.resolve(Text(verbatim: text).font(.system(size: size, weight: strong ? .semibold : .medium)).foregroundColor(RoadInk(r: 255, g: 250, b: 240).color(a)))
        let wide = Double(t.measure(in: s).width), room = Double(s.width)
        let left = clamp(x - wide / 2, 14, max(14, room - wide - 14))
        let base = y - size * 1.25 < size * 2.2 ? y + size * 2.1 : y - size * 1.25
        var c = g
        c.addFilter(.shadow(color: RoadInk(r: 4, g: 6, b: 16).color(0.9 * a), radius: size * 0.4))
        c.draw(t, at: CGPoint(x: left, y: base), anchor: UnitPoint(x: 0, y: 0.8))
    }

    /// Where the picture lies: it fills the screen and follows the light.
    private struct Place {
        var x: Double
        var y: Double
        var w: Double
        var h: Double
        var u: Double
        func at(_ p: RoadSpot) -> CGPoint { CGPoint(x: x + p.x * w, y: y + p.y * h) }
        var rect: CGRect { CGRect(x: x, y: y, width: w, height: h) }
    }

    static func draw(_ g: inout GraphicsContext, _ size: CGSize, _ r: Road, _ o: RoadFrame, picture: CGImage?, walker: CGImage?) {
        let w = Double(size.width), h = Double(size.height), wide = max(w, h * r.ratio) * mix(1, 1.13, o.near), high = wide / r.ratio
        let m = Place(x: clamp(w / 2 - o.eye.x * wide, w - wide, 0), y: clamp(h / 2 - o.eye.y * high, h - high, 0), w: wide, h: high, u: high / 941)
        let l = RoadLine.of(r), light = RoadInk(hex: r.light), all = Path(CGRect(origin: .zero, size: size))
        g.fill(all, with: .color(RoadInk(hex: "#0a0d1a").color(1)))
        if let picture { g.draw(Image(decorative: picture, scale: 1), in: m.rect) }
        var shine = g
        shine.blendMode = .plusLighter
        thread(g, shine, l, r, o, m, light)
        air(g, size, r.air, o.time, o.live ? 1 : 0.55)
        if o.dim > 0.005 { g.fill(all, with: .color(RoadInk(r: 6, g: 9, b: 20).color(0.5 * o.dim))) }
        lamps(g, shine, l, r, o, m, size)
        let head = l.point(o.share), at = m.at(head), s = mix(r.near, r.far, o.share) * m.u, beat = o.live ? 0.5 + 0.5 * sin(o.time * 1.7) : 0.2
        if let walker { carry(g, shine, walker, at, s, m.u, light, o); return }
        glow(shine, at.x, at.y, s * (9 + 2.5 * beat), light, 0.6)
        glow(shine, at.x, at.y, s * 3.6, .white, 0.95)
        g.fill(circle(at.x, at.y, s * 1.02), with: .color(.white))
    }

    /// The thread: one shape from near to far, laid down three times for its shine, and sparks that run along it.
    private static func thread(_ g: GraphicsContext, _ shine: GraphicsContext, _ l: RoadLine, _ r: Road, _ o: RoadFrame, _ m: Place, _ light: RoadInk) {
        let spots = Array(l.spots.prefix(l.index(o.share) + 1)) + [l.point(o.share)]
        guard spots.count > 1, o.share > 0 else { return }
        let on = spots.map { m.at($0) }
        // the direction across the road at each point, and half its width there
        var across: [CGPoint] = []
        for i in on.indices {
            let p = on[max(0, i - 1)], q = on[min(on.count - 1, i + 1)], dx = Double(q.x - p.x), dy = Double(q.y - p.y)
            let long = max(1e-6, hypot(dx, dy)), s = mix(r.near, r.far, spots[i].at) * m.u / 2
            across.append(CGPoint(x: -dy / long * s, y: dx / long * s))
        }
        func ribbon(_ k: CGFloat) -> Path {
            var p = Path()
            for i in on.indices {
                let to = CGPoint(x: on[i].x + across[i].x * k, y: on[i].y + across[i].y * k)
                if i == 0 { p.move(to: to) } else { p.addLine(to: to) }
            }
            for i in on.indices.reversed() { p.addLine(to: CGPoint(x: on[i].x - across[i].x * k, y: on[i].y - across[i].y * k)) }
            p.closeSubpath()
            return p
        }
        shine.fill(ribbon(7), with: .color(light.color(0.07)))
        shine.fill(ribbon(3.4), with: .color(light.color(0.13)))
        g.fill(ribbon(1), with: .color(light.color(0.92)))
        g.fill(ribbon(0.36), with: .color(.white.opacity(0.72)))
        guard o.live else { return }
        for i in 0..<6 {
            let x = (Double(i) / 6 + o.time * 0.02).truncatingRemainder(dividingBy: 1) * o.share, p = m.at(l.point(x))
            glow(shine, p.x, p.y, mix(r.near, r.far, x) * m.u * 2.6, .white, 0.5 * sin(Double.pi * clamp(x / max(0.001, o.share), 0, 1)))
        }
    }

    /// How plainly the name of a place stands there: the one he has just reached, the next one, and all of them when the page is awake.
    static func shown(_ o: RoadFrame, last: Bool, next: Bool) -> Double {
        if last && o.fresh > 0 { return o.names * (0.55 + 0.45 * o.fresh) }
        return o.names * (next ? 0.72 : 0.72 * o.told)
    }

    /// The places: a lamp that is lit when he comes by.
    private static func lamps(_ g: GraphicsContext, _ shine: GraphicsContext, _ l: RoadLine, _ r: Road, _ o: RoadFrame, _ m: Place, _ size: CGSize) {
        let letters = clamp(size.height * 0.0165, 12, 19)
        for (i, q) in r.places.enumerated() {
            let p = m.at(l.point(q.at)), lit = o.share >= q.at - 1e-6, last = o.place == i, next = o.place + 1 == i, rests = r.long != nil && i == r.places.count - 1
            let s = mix(r.near, r.far, q.at) * m.u * (rests ? 1.5 : 1)
            if lit {
                glow(shine, p.x, p.y, s * (last ? 6.5 + 3 * o.fresh : 5), .warm, 0.55)
                g.fill(circle(p.x, p.y, s * 0.72), with: .color(.white))
            } else {
                g.stroke(circle(p.x, p.y, s * 0.78), with: .color(RoadInk(r: 255, g: 250, b: 235).color(next ? 0.85 : 0.5)), lineWidth: max(1, 1.3 * m.u))
            }
            let a = shown(o, last: last, next: next), large = last ? letters * (1 + 0.35 * soft(o.fresh)) : letters
            if a > 0.02 { label(g, q.name, p.x, Double(p.y) - s * 1.4, large, a, size, strong: last && o.fresh > 0) }
        }
    }

    /// On a long journey somebody carries the light: a caravan, a boat, a train. It looks where the road goes, and sways while he studies.
    private static func carry(_ g: GraphicsContext, _ shine: GraphicsContext, _ picture: CGImage, _ at: CGPoint, _ s: Double, _ u: Double, _ light: RoadInk, _ o: RoadFrame) {
        let h = max(20 * u, s * 11), w = h * Double(picture.width) / Double(max(1, picture.height)), x = Double(at.x), y = Double(at.y)
        glow(shine, x, y - h * 0.3, h * 1.7, light, 0.34)
        glow(shine, x, y, s * 4, .white, 0.7)
        var c = g
        c.addFilter(.shadow(color: light.color(0.75), radius: h * 0.08))
        c.translateBy(x: x, y: y + s * 0.6 + (o.live ? sin(o.time * 3.1) * h * 0.012 : 0))
        c.rotate(by: .radians(o.live ? sin(o.time * 1.55) * 0.012 : 0))
        c.scaleBy(x: (o.turn < 0 ? -1 : 1) * max(0.12, abs(o.turn)), y: 1)
        c.draw(Image(decorative: picture, scale: 1), in: CGRect(x: -w / 2, y: -h, width: w, height: h))
    }

    /// The resting place from close by. The picture breathes a little.
    static func camp(_ g: inout GraphicsContext, _ size: CGSize, _ r: Road, _ o: RoadFrame, picture: CGImage) {
        let w = Double(size.width), h = Double(size.height), ratio = Double(picture.width) / Double(max(1, picture.height))
        let wide = max(w, h * ratio) * (1.05 + 0.02 * sin(o.time * 0.05)), high = wide / ratio
        g.draw(Image(decorative: picture, scale: 1), in: CGRect(x: (w - wide) / 2, y: (h - high) / 2, width: wide, height: high))
        air(g, size, r.air, o.time * 0.6, 0.8)
    }

    // MARK: The air

    /// What hangs in the air: snow, leaves, bubbles. Few of them, and never in the way.
    private struct Air {
        enum Form { case dot, leaf, ring, rain }
        var n: Int
        var vx: Double
        var vy: Double
        var small: Double
        var large: Double
        var ink: RoadInk
        var a: Double
        var sway: Double
        var form = Form.dot
        var blinks = false
        var glows = false
    }
    private struct Flake { var x: Double; var y: Double; var z: Double; var p: Double }

    private static let kinds: [String: Air] = [
        "snow": Air(n: 70, vx: -0.006, vy: 0.028, small: 0.8, large: 2.3, ink: .white, a: 0.62, sway: 0.012),
        "leaves": Air(n: 16, vx: -0.018, vy: 0.022, small: 1.8, large: 3.4, ink: RoadInk(r: 224, g: 150, b: 62), a: 0.6, sway: 0.03, form: .leaf),
        "petals": Air(n: 22, vx: -0.016, vy: 0.018, small: 1.8, large: 3.2, ink: RoadInk(r: 255, g: 204, b: 218), a: 0.7, sway: 0.026, form: .leaf),
        "bubbles": Air(n: 34, vx: 0, vy: -0.024, small: 1, large: 3.2, ink: RoadInk(r: 176, g: 246, b: 240), a: 0.34, sway: 0.008, form: .ring),
        "dust": Air(n: 46, vx: 0.011, vy: -0.002, small: 0.6, large: 1.5, ink: RoadInk(r: 255, g: 222, b: 170), a: 0.34, sway: 0.006),
        "rain": Air(n: 90, vx: -0.03, vy: 0.62, small: 0.5, large: 0.9, ink: RoadInk(r: 196, g: 216, b: 240), a: 0.2, sway: 0, form: .rain),
        "cells": Air(n: 26, vx: 0.009, vy: -0.007, small: 1.4, large: 3.6, ink: RoadInk(r: 255, g: 140, b: 130), a: 0.26, sway: 0.01),
        "stars": Air(n: 80, vx: 0, vy: 0, small: 0.5, large: 1.4, ink: .white, a: 0.75, sway: 0, blinks: true),
        "fireflies": Air(n: 30, vx: 0.004, vy: -0.003, small: 1, large: 2, ink: RoadInk(r: 255, g: 222, b: 140), a: 0.8, sway: 0.014, blinks: true, glows: true),
    ]
    private static var fallen: [String: [Flake]] = [:]

    private static func flakes(_ kind: String, _ n: Int) -> [Flake] {
        if let l = fallen[kind] { return l }
        var dice = RoadDice(n: UInt32(kind.utf16.count * 97 + 5)), l: [Flake] = []
        for _ in 0..<n {
            let x = dice.roll(), y = dice.roll(), z = dice.roll(), p = dice.roll() * 2 * Double.pi
            l.append(Flake(x: x, y: y, z: z, p: p))
        }
        fallen[kind] = l
        return l
    }

    /// A share of the picture that comes in again on the other side.
    private static func again(_ x: Double) -> Double {
        let r = x.truncatingRemainder(dividingBy: 1.06)
        return (r < 0 ? r + 1.06 : r) - 0.03
    }

    static func air(_ g: GraphicsContext, _ size: CGSize, _ kind: String, _ time: Double, _ k: Double) {
        guard let o = kinds[kind] else { return }
        let w = Double(size.width), h = Double(size.height), u = h / 900
        for p in flakes(kind, o.n) {
            let v = 0.55 + p.z * 0.75, sway = sin(time * 0.5 * v + p.p) * o.sway
            let x = again(p.x + o.vx * v * time + sway) * w, y = again(p.y + o.vy * v * time) * h
            let s = mix(o.small, o.large, p.z) * u, blink = 0.5 + 0.5 * sin(time * (0.5 + p.z) + p.p)
            let shown = o.blinks ? 0.25 + 0.75 * blink : 0.5 + 0.5 * p.z
            let a = o.a * k * shown
            switch o.form {
            case .rain:
                var l = Path()
                l.move(to: CGPoint(x: x, y: y))
                l.addLine(to: CGPoint(x: x + 1.2 * u, y: y - 20 * u * v))
                g.stroke(l, with: .color(o.ink.color(a)), lineWidth: s)
            case .leaf:
                let q = time * v + p.p, flat = s * (0.3 + 0.35 * abs(sin(q)))
                let turn = CGAffineTransform(translationX: x, y: y).rotated(by: q * 0.7)
                g.fill(Path(ellipseIn: CGRect(x: -s, y: -flat, width: 2 * s, height: 2 * flat)).applying(turn), with: .color(o.ink.color(a)))
            case .ring:
                g.stroke(circle(x, y, s), with: .color(o.ink.color(a * 1.5)), lineWidth: 0.8 * u)
            case .dot:
                g.fill(circle(x, y, s), with: .color(o.ink.color(a)))
                if o.glows { glow(g, x, y, s * 6, o.ink, a * 0.4) }
            }
        }
    }
}

// MARK: The sky

/// How the stars stand: the true projection, seen looking up, so that east is to the left.
@MainActor
enum SkyPaint {
    struct Heart { var ra: Double; var dec: Double }
    struct Spot { var x: Double; var y: Double; var near: Double }
    private static let turn = Double.pi / 180

    static func heart(_ s: Road) -> Heart {
        var x = 0.0, y = 0.0, z = 0.0
        for p in s.stars {
            let a = p.ra * 15 * turn, d = p.dec * turn
            x += cos(d) * cos(a)
            y += cos(d) * sin(a)
            z += sin(d)
        }
        return Heart(ra: (atan2(y, x) / turn / 15 + 24).truncatingRemainder(dividingBy: 24), dec: atan2(z, hypot(x, y)) / turn)
    }

    /// Where a star stands in the picture when `c` is in the middle.
    static func stand(_ s: Road.Star, _ c: Heart) -> Spot {
        let a = (s.ra - c.ra) * 15 * turn, d = s.dec * turn, e = c.dec * turn
        let sd = sin(d), cd = cos(d), se = sin(e), ce = cos(e), ca = cos(a)
        let k = 2 / (1 + se * sd + ce * cd * ca)
        return Spot(x: -k * cd * sin(a), y: -k * (ce * sd - se * cd * ca), near: 1 / k)
    }

    /// A constellation as it stands, and the others around it.
    private struct Map {
        var id: String
        var spots: [Spot]
        var others: [(road: Road, spots: [Spot])]
        var left: Double
        var right: Double
        var top: Double
        var bottom: Double
    }
    private static var kept: Map?

    private static func map(_ s: Road) -> Map {
        if let m = kept, m.id == s.id { return m }
        let c = heart(s), spots = s.stars.map { stand($0, c) }
        var others: [(road: Road, spots: [Spot])] = []
        for n in Roads.skies where n.id != s.id {
            let l = n.stars.map { stand($0, c) }
            if !l.contains(where: { $0.near < 0.55 }) { others.append((road: n, spots: l)) }
        }
        let xs = spots.map(\.x), ys = spots.map(\.y)
        let m = Map(id: s.id, spots: spots, others: others, left: xs.min() ?? 0, right: xs.max() ?? 0, top: ys.min() ?? 0, bottom: ys.max() ?? 0)
        kept = m
        return m
    }

    static func draw(_ g: inout GraphicsContext, _ size: CGSize, _ s: Road, _ o: RoadFrame, night: RoadNight?) {
        let w = Double(size.width), h = Double(size.height), u = h / 900, m = map(s), roll = (o.share - 0.5) * 0.3
        let fits = min(w * 0.46 / max(0.05, m.right - m.left), h * 0.52 / max(0.05, m.bottom - m.top), h * 1.9)
        let k = fits * mix(0.96, 1.03, o.near), mx = (m.left + m.right) / 2, my = (m.top + m.bottom) / 2, cx = w * (Lang.isArabic ? 0.46 : 0.54), cy = h * 0.47
        func put(_ p: Spot) -> CGPoint {
            let x = (p.x - mx) * k, y = (p.y - my) * k
            return CGPoint(x: cx + x * cos(roll) - y * sin(roll), y: cy + x * sin(roll) + y * cos(roll))
        }
        let all = CGRect(origin: .zero, size: size)
        let dusk = Gradient(stops: [.init(color: RoadInk(hex: "#050818").color(1), location: 0), .init(color: RoadInk(hex: "#0c1636").color(1), location: 0.55),
                                    .init(color: RoadInk(hex: "#27305c").color(1), location: 0.86), .init(color: RoadInk(hex: "#5a4668").color(1), location: 1)])
        g.fill(Path(all), with: .linearGradient(dusk, startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        if let night {
            var f = g
            f.translateBy(x: w / 2, y: h / 2)
            f.rotate(by: .radians(roll))
            f.draw(Image(decorative: night.field, scale: 1), in: CGRect(x: -night.side / 2, y: -night.side / 2, width: night.side, height: night.side))
        }
        for n in m.others { neighbour(g, n.road, n.spots.map { put($0) }, lit: o.lit.contains(n.road.id), all, u) }
        let q = m.spots.map { put($0) }
        lines(g, s, q, o, u)
        if let night { g.draw(Image(decorative: night.land, scale: 1), in: CGRect(x: 0, y: h * RoadNight.top, width: w, height: h * (1 - RoadNight.top))) }
        if o.dim > 0.005 { g.fill(Path(all), with: .color(RoadInk(r: 4, g: 7, b: 18).color(0.42 * o.dim))) }
        let letters = clamp(h * 0.0165, 12, 19)
        for (i, p) in s.places.enumerated() {
            let last = o.place == i, next = o.place + 1 == i, at = q[p.star ?? 0]
            let a = RoadPaint.shown(o, last: last, next: next), large = last ? letters * (1 + 0.35 * soft(o.fresh)) : letters
            if a > 0.02 { RoadPaint.label(g, p.name, at.x, Double(at.y) - 7 * u, large, a, size, strong: last && o.fresh > 0) }
        }
    }

    /// The neighbours stand there too, those he has already lit with their lines.
    private static func neighbour(_ g: GraphicsContext, _ s: Road, _ q: [CGPoint], lit: Bool, _ all: CGRect, _ u: Double) {
        guard q.contains(where: { all.contains($0) }) else { return }
        if lit {
            var l = Path()
            for e in s.steps { l.move(to: q[e.a]); l.addLine(to: q[e.b]) }
            g.stroke(l, with: .color(RoadInk(r: 190, g: 206, b: 255).color(0.17)), lineWidth: u)
        }
        for (i, p) in q.enumerated() { g.fill(RoadPaint.circle(p.x, p.y, (s.stars[i].ly < 100 ? 1.8 : 1.3) * u), with: .color(RoadInk(r: 232, g: 238, b: 255).color(0.72))) }
    }

    /// His constellation: the lines the light has walked, the stars it has lit, and the light itself.
    private static func lines(_ g: GraphicsContext, _ s: Road, _ q: [CGPoint], _ o: RoadFrame, _ u: Double) {
        guard let first = s.places.first?.star else { return }
        var shine = g
        shine.blendMode = .plusLighter
        var tip = q[first]
        for e in s.steps {
            let x = clamp((o.share - e.from) / (e.to - e.from), 0, 1), a = q[e.a], b = q[e.b]
            var l = Path()
            l.move(to: a)
            l.addLine(to: b)
            shine.stroke(l, with: .color(RoadInk(r: 180, g: 198, b: 240).color(0.1 + 0.16 * o.told)), style: StrokeStyle(lineWidth: 1.1 * u, lineCap: .round, dash: [CGFloat(1.5 * u), CGFloat(7 * u)]))
            guard x > 0 else { continue }
            tip = CGPoint(x: mix(a.x, b.x, x), y: mix(a.y, b.y, x))
            var t = Path()
            t.move(to: a)
            t.addLine(to: tip)
            for (wide, ink) in [(9.0, 0.07), (4.0, 0.16), (1.5, 0.85)] { shine.stroke(t, with: .color(RoadInk.blue.color(ink)), style: StrokeStyle(lineWidth: wide * u, lineCap: .round)) }
        }
        var lit: [Int: Double] = [:]
        for p in s.places { if let i = p.star { lit[i] = p.at } }
        for (i, x) in s.stars.enumerated() {
            let p = q[i], on = o.share >= (lit[i] ?? 2) - 1e-6, blink = 0.85 + 0.15 * sin(o.time * 1.3 + Double(i) * 2.1), z = (x.ly < 60 ? 3.6 : x.ly < 300 ? 3 : 2.6) * u
            if on {
                RoadPaint.glow(shine, p.x, p.y, z * 8 * blink, .blue, 0.55)
                let r = CGFloat(z * 4.4 * blink)
                var rays = Path()
                rays.move(to: CGPoint(x: p.x - r, y: p.y)); rays.addLine(to: CGPoint(x: p.x + r, y: p.y))
                rays.move(to: CGPoint(x: p.x, y: p.y - r)); rays.addLine(to: CGPoint(x: p.x, y: p.y + r))
                shine.stroke(rays, with: .color(.white.opacity(0.4)), lineWidth: 0.9 * u)
            }
            shine.fill(RoadPaint.circle(p.x, p.y, on ? z : z * 0.55), with: .color(on ? .white : RoadInk(r: 214, g: 224, b: 255).color(0.75)))
        }
        guard o.share < 1 else { return }
        let beat = o.live ? 0.5 + 0.5 * sin(o.time * 1.7) : 0.2
        RoadPaint.glow(shine, tip.x, tip.y, (17 + 6 * beat) * u, .warm, 0.75)
        shine.fill(RoadPaint.circle(tip.x, tip.y, 2.3 * u), with: .color(.white))
    }
}
