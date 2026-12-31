import Combine
import UIKit
import SwiftUI

/// The things the floating window can be: the ring it always was, and the fifteen of the laptop.
enum FloatingFace: String, CaseIterable, Identifiable {
    case ring, timer, flip, hourglass, candle, slate, record, moon, coffee, planets, tree, song, tape, drip, ship, jar
    var id: String { rawValue }

    var title: String {
        switch self {
        case .ring: return "Ring"
        case .timer: return "Timer"
        case .flip: return "Flip clock"
        case .hourglass: return "Hourglass"
        case .candle: return "Candle"
        case .slate: return "Slate"
        case .record: return "Record player"
        case .moon: return "Moon"
        case .coffee: return "Coffee"
        case .planets: return "Planets"
        case .tree: return "Cherry tree"
        case .song: return "Now playing"
        case .tape: return "Cassette"
        case .drip: return "Infusion"
        case .ship: return "Ship in a bottle"
        case .jar: return "Jar of fireflies"
        }
    }

    /// Width and height, as on the laptop. The ring and the player fill the whole window.
    var shape: CGSize {
        switch self {
        case .ring, .song: return CGSize(width: 320, height: 180)
        case .timer: return CGSize(width: 224, height: 224)
        case .flip: return CGSize(width: 316, height: 173)
        case .hourglass: return CGSize(width: 166, height: 270)
        case .candle: return CGSize(width: 190, height: 264)
        case .slate: return CGSize(width: 300, height: 100)
        case .record: return CGSize(width: 264, height: 233)
        case .moon: return CGSize(width: 210, height: 210)
        case .coffee: return CGSize(width: 232, height: 238)
        case .planets: return CGSize(width: 226, height: 226)
        case .tree: return CGSize(width: 212, height: 261)
        case .tape: return CGSize(width: 284, height: 181)
        case .drip: return CGSize(width: 100, height: 289)
        case .ship: return CGSize(width: 306, height: 146)
        case .jar: return CGSize(width: 135, height: 272)
        }
    }

    /// Frames a second while something moves in it, beside the one that comes with every second. Never more than ten in all.
    var rate: Double {
        switch self {
        case .hourglass, .record, .drip: return 8
        case .candle, .ship, .jar: return 6
        case .coffee, .tape: return 5
        case .tree: return 4
        case .planets: return 2
        case .ring, .timer, .flip, .slate, .moon, .song: return 0
        }
    }

    /// The time stands on the thing itself, so it is not said a second time beside it.
    var tellsTime: Bool { self == .flip || self == .slate }
}

/// What he chose for the floating window. Until he takes another thing it is what it always was.
@MainActor
final class FloatingLook: ObservableObject {
    static let shared = FloatingLook()
    static let key = "floatingFace"
    private let defaults: UserDefaults
    @Published var face: FloatingFace { didSet { defaults.set(face.rawValue, forKey: Self.key) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        face = defaults.string(forKey: Self.key).flatMap(FloatingFace.init(rawValue:)) ?? .ring
    }
}

/// What one of the things shows at one moment. Two that are equal look the same, so the second is not drawn.
struct FaceState: Equatable {
    var face = FloatingFace.timer
    /// The colours of his theme: the ground, the writing on it, and the one colour.
    var ground = UIColor.white
    var ink = UIColor(0x191a1f)
    var tone = UIColor(0x2f6fb2)
    var arabic = false

    var time = "0:00"
    var subject = ""
    var lecture = ""
    /// "Slide 12", "Round 2 of 4", "Countdown".
    var place = ""
    /// "Rings at 14:30", "Paused for 3:12", "Complete".
    var foot = ""
    /// The cover of the player.
    var cover = "stethoscope"

    /// The seconds the clock shows, and how many there were at the start.
    var seconds = 0
    var full: Double = 3600
    /// How much is done and how much is left, 0 to 1.
    var done: CGFloat = 0
    var left: CGFloat = 1
    /// Seconds studied (in a break: rested). Everything that moves, moves by this, so it stands still when the clock does.
    var moved: Double = 0
    /// A leaf of the flip clock on its way down: 1 when it lies.
    var turn: CGFloat = 1
    /// Frames a second now.
    var rate: Double = 0

    var isStopwatch = false
    var hasSlides = false
    var isOver = false
    var isUp = false
    var isStill = false
    var isRest = false

    /// Until there is another picture of it (nil: not before the next second).
    var next: Double? { turn < 1 ? 0.1 : rate > 0 ? 1 / rate : nil }
}

extension FaceState {
    /// `moving`: somebody sees the window. Without that, and with reduced motion, it changes once a second.
    @MainActor init(_ stage: SessionStage, face: FloatingFace, settings: AppSettings = .shared, moving: Bool = true) {
        let e = stage.engine, words = FrameState(stage, settings: settings), theme = settings.theme
        self.face = face
        isRest = stage.rest != nil
        isStopwatch = e.isStopwatch && !isRest
        hasSlides = e.hasSlides && !isRest
        isUp = e.isComplete && !isRest
        isOver = (e.isOver || e.isPast) && !isRest && !isUp
        isStill = isRest ? stage.rest?.over == true : e.isPaused && !isUp

        let dark = theme.scheme.map { $0 == .dark } ?? (UITraitCollection.current.userInterfaceStyle == .dark)
        let light = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        ground = UIColor(theme.cardColor).resolvedColor(with: light)
        ink = ground.brightness < 0.5 ? UIColor(0xf3f3f5) : UIColor(0x191a1f)
        tone = isOver ? UIColor(0xe0523f) : isRest ? UIColor(0x3fae97) : UIColor(theme.accent).resolvedColor(with: light)
        arabic = Lang.isArabic

        time = words.timeText
        subject = words.subjectName
        lecture = isRest ? Lang.f("Then: %@", stage.place) : stage.lesson
        place = isRest ? "" : stage.placeInWindow
        foot = words.statusText
        cover = Mini.cover([Art.subject(e.subject), Art.subject(e.subject.name)])

        let length = stage.rest?.length ?? 0, gone = isRest ? max(0, length - stage.restLeft) : e.activeSeconds
        full = isRest ? length : isStopwatch ? 3600 : e.isWaiting ? e.activeSeconds + e.remaining : e.target
        let shown = isRest ? stage.restLeft.rounded(.up) : isStopwatch || isUp ? e.activeSeconds.rounded(.down) : isOver ? e.overtime.rounded(.down) : max(0, e.remaining).rounded(.up)
        seconds = Int(shown)
        let part = isRest ? (length > 0 ? gone / length : 1) : isUp ? 1 : e.progress
        done = CGFloat((min(1, max(0, part)) * 2000).rounded() / 2000)
        left = isUp ? 0 : isStopwatch ? done : 1 - done

        let runs = moving && !isStill && !isUp && !UIAccessibility.isReduceMotionEnabled
        let saves = ProcessInfo.processInfo.isLowPowerModeEnabled
        rate = !runs ? 0 : saves ? min(2, face.rate) : face.rate
        moved = rate > 0 ? (gone * rate).rounded(.down) / rate : gone.rounded(.down)
        if face == .flip, runs, !saves {
            let since = isRest ? gone.truncatingRemainder(dividingBy: 1) : 1 - (e.untilNextSecond ?? 0)
            turn = since < 0.4 ? CGFloat((since * 10).rounded(.down) / 4) : 1
        }
    }
}

// MARK: Colours

extension UIColor {
    convenience init(_ hex: UInt32, _ alpha: CGFloat = 1) {
        self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }

    /// This much of it (0 to 1), and the rest of another one.
    func mixed(_ share: CGFloat, with other: UIColor) -> UIColor {
        let a = parts, b = other.parts, rest = 1 - share
        return UIColor(red: a.r * share + b.r * rest, green: a.g * share + b.g * rest, blue: a.b * share + b.b * rest, alpha: a.a * share + b.a * rest)
    }

    var brightness: CGFloat { let p = parts; return p.r * 0.299 + p.g * 0.587 + p.b * 0.114 }
    func faded(_ alpha: CGFloat) -> UIColor { withAlphaComponent(alpha) }

    private var parts: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }
}

// MARK: Pictures

/// The pictures of the things (Resources/Mini). Their names all begin with "mini-", because they lie loose in the app beside everything else.
@MainActor
enum Mini {
    /// How often a picture was opened. It must not grow while a thing only moves.
    private(set) static var opened = 0

    static func picture(_ name: String) -> UIImage? {
        guard let u = Bundle.main.url(forResource: "mini-" + name, withExtension: "webp") ?? Bundle.main.url(forResource: "mini-" + name, withExtension: "webp", subdirectory: "Mini") else { return nil }
        opened += 1
        return UIImage(contentsOfFile: u.path)
    }

    static let covers: Set<String> = ["skull", "heart", "microscope", "slide", "embryo", "flask", "atom", "lungs", "brain", "pills", "bacteria", "virus", "antibody", "blood", "dna", "stethoscope", "scalpel", "xray", "ribbon", "teddy", "stork", "kidneys"]
    private static let same = ["ribs": "skull", "shield": "antibody", "target": "ribbon", "bag": "stethoscope", "ambulance": "stethoscope", "syringe": "pills", "gloves": "scalpel"]
    /// The cover of a subject, by the pictures that fit it, the best first.
    static func cover(_ pictures: [String]) -> String { pictures.map { same[$0] ?? $0 }.first { covers.contains($0) } ?? "stethoscope" }
}

/// The points of a picture, to work on one by one: red, green, blue and alpha, the colours already multiplied by the alpha.
struct Points {
    let width: Int
    let height: Int
    var bytes: [UInt8]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        bytes = [UInt8](repeating: 0, count: width * height * 4)
    }

    init(_ picture: UIImage, width: Int, height: Int) {
        self.init(width: width, height: height)
        guard let i = picture.cgImage else { return }
        bytes.withUnsafeMutableBytes { b in
            guard let c = Self.context(b.baseAddress, width, height) else { return }
            c.interpolationQuality = .high
            c.draw(i, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    var picture: UIImage? {
        var copy = bytes
        return copy.withUnsafeMutableBytes { b in Self.context(b.baseAddress, width, height)?.makeImage() }.map { UIImage(cgImage: $0) }
    }

    private static func context(_ data: UnsafeMutableRawPointer?, _ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }
}

/// A shape written the way the laptop writes it (the path of an SVG): lines, curves and their relative forms, no arcs.
enum Outline {
    static func path(_ text: String) -> UIBezierPath {
        let p = UIBezierPath()
        var at = CGPoint.zero, start = CGPoint.zero, handle: CGPoint?
        for (command, all) in pieces(text) {
            let relative = command.isLowercase, kind = command.uppercased()
            let size = ["M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4][kind] ?? 0
            if kind == "Z" { p.close(); at = start; handle = nil; continue }
            guard size > 0 else { continue }
            var i = 0
            while i + size <= all.count {
                let n = Array(all[i..<(i + size)]), from = relative ? at : CGPoint.zero
                i += size
                func point(_ k: Int) -> CGPoint { CGPoint(x: from.x + n[k], y: from.y + n[k + 1]) }
                switch kind {
                case "M":
                    at = point(0)
                    // more pairs after the first are lines
                    if i == size { p.move(to: at); start = at } else { p.addLine(to: at) }
                    handle = nil
                case "L": at = point(0); p.addLine(to: at); handle = nil
                case "H": at = CGPoint(x: from.x + n[0], y: at.y); p.addLine(to: at); handle = nil
                case "V": at = CGPoint(x: at.x, y: from.y + n[0]); p.addLine(to: at); handle = nil
                case "C":
                    let b = point(2)
                    p.addCurve(to: point(4), controlPoint1: point(0), controlPoint2: b)
                    at = point(4); handle = b
                case "S":
                    let a = handle.map { CGPoint(x: 2 * at.x - $0.x, y: 2 * at.y - $0.y) } ?? at, b = point(0)
                    p.addCurve(to: point(2), controlPoint1: a, controlPoint2: b)
                    at = point(2); handle = b
                default:
                    p.addQuadCurve(to: point(2), controlPoint: point(0))
                    at = point(2); handle = nil
                }
            }
        }
        return p
    }

    /// Every command with its numbers. "5.8.8-4" is 5.8, .8 and -4.
    static func pieces(_ text: String) -> [(Character, [CGFloat])] {
        var out: [(Character, [CGFloat])] = [], word = ""
        func close() {
            if let n = Double(word), !out.isEmpty { out[out.count - 1].1.append(CGFloat(n)) }
            word = ""
        }
        for c in text {
            if c.isLetter {
                close()
                out.append((c, []))
            } else if c == "-" || (c == "." && word.contains(".")) {
                close()
                word = String(c)
            } else if c == "." || c.isNumber {
                word.append(c)
            } else {
                close()
            }
        }
        close()
        return out
    }
}

// MARK: The brush

/// Draws the things. A thing is 100 units wide, so every length in it is a share of its width. What does not change is made once and kept as a picture of the right size.
@MainActor
final class Brush {
    typealias Stop = (CGFloat, UIColor)
    /// The window in its own units.
    nonisolated static let window = CGSize(width: 960, height: 540)

    /// The colour of his theme.
    private(set) var tone = UIColor.gray
    /// Width and height of what is being drawn, in units, and the pixels of one unit.
    private(set) var width: CGFloat = 100
    private(set) var height: CGFloat = 100
    private var unit: CGFloat = 1
    /// How many layers were made, for the tests.
    private(set) var made = 0
    private var layers: [String: (key: String, picture: UIImage)] = [:]
    private var pictures: [String: UIImage] = [:]
    private var depth = 0
    private var dress = ""

    private var context: CGContext? { UIGraphicsGetCurrentContext() }

    // MARK: A frame

    /// The whole window: the thing, the time, and what he is studying.
    func draw(_ s: FaceState, size: CGSize = Brush.window) {
        wear(s, size)
        stand(in: CGRect(origin: .zero, size: size), width: Self.window.width) { whole(s) }
    }

    func image(_ s: FaceState, size: CGSize = Brush.window) -> UIImage {
        UIGraphicsImageRenderer(size: size, format: Self.format(opaque: true)).image { _ in draw(s, size: size) }
    }

    /// Only the thing, for the page where he chooses.
    func portrait(_ s: FaceState, size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size, format: Self.format(opaque: false)).image { _ in
            wear(s, size)
            if s.face == .song { stand(in: CGRect(origin: .zero, size: size), width: Self.window.width) { whole(s) }; return }
            let k = min(size.width * 0.86 / s.face.shape.width, size.height * 0.88 / s.face.shape.height), w = (s.face.shape.width * k).rounded(), h = (s.face.shape.height * k).rounded()
            stand(in: CGRect(x: ((size.width - w) / 2).rounded(), y: ((size.height - h) / 2).rounded(), width: w, height: h)) { thing(s) }
        }
    }

    /// Another thing, colour or size: what was kept for the last one goes.
    private func wear(_ s: FaceState, _ size: CGSize) {
        let now = "\(s.face)|\(s.tone)|\(s.ground)|\(size)"
        tone = s.tone
        if now != dress { layers = [:]; dress = now }
    }

    private static func format(opaque: Bool) -> UIGraphicsImageRendererFormat {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = opaque
        f.preferredRange = .standard
        return f
    }

    // MARK: Where

    /// Draws in a rectangle as if it were `width` units wide.
    func stand(in r: CGRect, width w: CGFloat = 100, _ work: () -> Void) {
        let old = (width, height, unit), k = r.width / w
        context?.saveGState()
        context?.translateBy(x: r.minX, y: r.minY)
        context?.scaleBy(x: k, y: k)
        width = w
        height = r.height / k
        unit *= k
        work()
        (width, height, unit) = old
        context?.restoreGState()
    }

    /// Moved, then turned (degrees), then made larger or smaller. `flat` presses it together from above.
    func moved(_ x: CGFloat, _ y: CGFloat, turn: CGFloat = 0, scale: CGFloat = 1, flat: CGFloat = 1, _ work: () -> Void) {
        context?.saveGState()
        context?.translateBy(x: x, y: y)
        if turn != 0 { context?.rotate(by: turn * .pi / 180) }
        if scale != 1 || flat != 1 { context?.scaleBy(x: scale, y: scale * flat) }
        work()
        context?.restoreGState()
    }

    func clip(_ p: UIBezierPath, _ work: () -> Void) {
        context?.saveGState()
        p.addClip()
        work()
        context?.restoreGState()
    }

    /// Something that stays the same while `key` does: drawn once, a little larger than its place (unless it is `tight`), and from then on only copied.
    func baked(_ name: String, _ key: String = "", mode: CGBlendMode = .normal, shadow: Bool = false, tight: Bool = false, _ work: () -> Void) {
        let edge = tight ? 0 : (min(width, height) * 0.14 * unit).rounded(.up)
        let size = CGSize(width: (width * unit).rounded() + 2 * edge, height: (height * unit).rounded() + 2 * edge)
        if layers[name]?.key != key {
            let r = UIGraphicsImageRenderer(size: size, format: Self.format(opaque: false)), old = unit
            depth += 1
            var picture = r.image { c in
                c.cgContext.translateBy(x: edge, y: edge)
                c.cgContext.scaleBy(x: old, y: old)
                work()
            }
            depth -= 1
            if shadow {
                let bare = picture
                picture = r.image { c in
                    c.cgContext.setShadow(offset: CGSize(width: 0, height: width * unit * 0.018), blur: width * unit * 0.045, color: UIColor(0, 0.36).cgColor)
                    bare.draw(at: .zero)
                }
            }
            layers[name] = (key, picture)
            made += 1
            if depth == 0 { pictures = [:] }
        }
        layers[name]?.picture.draw(in: CGRect(x: -edge / unit, y: -edge / unit, width: size.width / unit, height: size.height / unit), blendMode: mode, alpha: 1)
    }

    // MARK: Colour

    func fill(_ p: UIBezierPath, _ color: UIColor, _ mode: CGBlendMode = .normal) {
        color.setFill()
        p.fill(with: mode, alpha: 1)
    }

    func stroke(_ p: UIBezierPath, _ color: UIColor, _ width: CGFloat, round: Bool = false) {
        p.lineWidth = width
        p.lineCapStyle = round ? .round : .butt
        p.lineJoinStyle = round ? .round : .miter
        color.setStroke()
        p.stroke()
    }

    /// From one colour to the next along a line.
    func shade(_ p: UIBezierPath, _ stops: [Stop], from a: CGPoint, to b: CGPoint, _ mode: CGBlendMode = .normal) {
        guard let context, let g = Self.gradient(stops) else { return }
        clip(p) {
            context.setBlendMode(mode)
            context.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }

    /// From one colour to the next away from a point. `flat`: how high it is for its width.
    func glow(_ p: UIBezierPath, _ stops: [Stop], at a: CGPoint, _ radius: CGFloat, flat: CGFloat = 1, _ mode: CGBlendMode = .normal) {
        guard let context, let g = Self.gradient(stops) else { return }
        clip(p) {
            context.setBlendMode(mode)
            context.translateBy(x: a.x, y: a.y)
            context.scaleBy(x: 1, y: flat)
            context.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: radius, options: .drawsAfterEndLocation)
        }
    }

    private static func gradient(_ stops: [Stop]) -> CGGradient? {
        CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops.map { $0.1.cgColor } as CFArray, locations: stops.map { $0.0 })
    }

    // MARK: Pictures (only inside `baked`, so that each is opened once)

    private func load(_ name: String) -> UIImage? {
        if let i = pictures[name] { return i }
        let i = Mini.picture(name)
        pictures[name] = i
        return i
    }

    /// A picture over the whole place, or over a part of it.
    func picture(_ name: String, in r: CGRect? = nil, _ mode: CGBlendMode = .normal, alpha: CGFloat = 1) {
        context?.interpolationQuality = .high
        load(name)?.draw(in: r ?? CGRect(x: 0, y: 0, width: width, height: height), blendMode: mode, alpha: alpha)
    }

    /// Colours the picture that was just drawn (in a shape, or all of it), and never what is around it.
    func tint(_ name: String, _ color: UIColor, _ mode: CGBlendMode, alpha: CGFloat = 1, in p: UIBezierPath? = nil) {
        color.setFill()
        (p ?? box(0, 0, width, height)).fill(with: mode, alpha: alpha)
        picture(name, .destinationIn)
    }

    /// What was drawn so far gets thinner from the first height to the second, and is gone after it.
    func fade(from a: CGFloat, to b: CGFloat) {
        shade(box(-width, -height, width * 3, height * 3), [(0, .black), (1, .clear)], from: CGPoint(x: 0, y: a), to: CGPoint(x: 0, y: b), .destinationIn)
    }

    func points(_ name: String, width: Int, height: Int) -> Points? { Mini.picture(name).map { Points($0, width: width, height: height) } }

    // MARK: Shapes and words

    func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> UIBezierPath { UIBezierPath(ovalIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> UIBezierPath { UIBezierPath(ovalIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)) }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> UIBezierPath {
        r > 0 ? UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) : UIBezierPath(rect: CGRect(x: x, y: y, width: w, height: h))
    }
    /// Rings around one point: from the first radius to the second, from the third to the fourth.
    func rings(_ x: CGFloat, _ y: CGFloat, _ radii: [CGFloat]) -> UIBezierPath {
        let p = UIBezierPath()
        for r in radii { p.append(disc(x, y, r)) }
        p.usesEvenOddFillRule = true
        return p
    }
    func line(_ x: CGFloat, _ y: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: x2, y: y2))
        return p
    }

    /// How many lines words need in this width.
    func lines(_ text: String, _ size: CGFloat, _ weight: UIFont.Weight, _ width: CGFloat) -> Int {
        let font = UIFont.systemFont(ofSize: size, weight: weight), room = CGSize(width: width, height: 10000)
        let tall = NSAttributedString(string: text, attributes: [.font: font]).boundingRect(with: room, options: .usesLineFragmentOrigin, context: nil).height
        return Int((tall / font.lineHeight).rounded())
    }

    /// Words in a rectangle, in the middle of its height. A time gets smaller until it fits; anything else ends in three points. Gives the height they took.
    @discardableResult
    func say(_ text: String, _ size: CGFloat, _ weight: UIFont.Weight, _ color: UIColor, in r: CGRect, _ side: NSTextAlignment = .center, time: Bool = false, lines: Int = 1) -> CGFloat {
        let para = NSMutableParagraphStyle()
        para.alignment = side
        para.lineBreakMode = lines > 1 ? .byWordWrapping : .byTruncatingTail
        if time { para.baseWritingDirection = .leftToRight }
        func dressed(_ size: CGFloat) -> NSAttributedString {
            let font = time ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : UIFont.systemFont(ofSize: size, weight: weight)
            return NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: para])
        }
        var t = dressed(size)
        if time, t.size().width > r.width { t = dressed(size * r.width / t.size().width) }
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
        // one line is never cut in its height: it may stand out a little above and below
        let room = CGSize(width: r.width, height: lines > 1 ? r.height : 10000)
        let needed = t.boundingRect(with: room, options: options, context: nil).height.rounded(.up)
        t.draw(with: CGRect(x: r.minX, y: r.midY - needed / 2, width: r.width, height: needed), options: options, context: nil)
        return needed
    }
}
