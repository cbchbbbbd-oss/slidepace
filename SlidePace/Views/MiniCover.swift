import UIKit

/// The cover of a month as the library prints it, for the small books on the home screen and in the settings.
/// Its rules are those of `library/src/covers.js`: the picture stays as it was painted, month and volume stand on labels of cloth,
/// and the name takes the quiet sky, in gold, or in dark letters where the sky is light.
enum MiniCover {
    /// What is printed on it, gathered before the drawing leaves the main thread.
    struct Words: Sendable {
        var name: String, month: String, volume: String, cloth: String
        private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

        /// What is printed on the months is English, whatever language the app speaks.
        init(_ b: MonthBook) {
            month = "\(Self.months[max(0, min(11, b.month - 1))]) \(b.year)".uppercased()
            name = b.entry?.en.uppercased() ?? month
            volume = "VOLUME \(Self.roman(b.volume))"
            cloth = b.entry?.cloth ?? "#1b2a50"
        }
        static func roman(_ n: Int) -> String {
            var n = max(1, n), out = ""
            for (v, s) in [(100, "C"), (90, "XC"), (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] { while n >= v { out += s; n -= v } }
            return out
        }
    }

    /// Red, green and blue from 0 to 255.
    struct Ink {
        var r: Double, g: Double, b: Double
        init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
        init(_ hex: String) { let n = Int(hex.dropFirst(), radix: 16) ?? 0; self.init(Double(n >> 16), Double(n >> 8 & 255), Double(n & 255)) }
        func mix(_ o: Ink, _ k: Double) -> Ink { Ink(r + (o.r - r) * k, g + (o.g - g) * k, b + (o.b - b) * k) }
        func color(_ a: Double = 1) -> CGColor { UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a).cgColor }
        var light: Double { (r * 0.30 + g * 0.59 + b * 0.11) / 255 }
        /// The same colour as a night sky.
        var night: Ink {
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            UIColor(cgColor: color()).getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            let c = UIColor(hue: h, saturation: min(0.84, s * 1.25 + 0.18), brightness: 0.20, alpha: 1)
            var x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0
            c.getRed(&x, green: &y, blue: &z, alpha: &a)
            return Ink(Double(x) * 255, Double(y) * 255, Double(z) * 255)
        }
    }

    /// What the top of a picture is like: where its quiet sky ends, how light it is there, and how busy.
    struct Sky {
        private static let w = 60, from = 7, to = 53
        private let h: Int
        private let px: [UInt8]
        private let rows: [Double]
        private let usual: Double
        /// A share of the height. 1: it is quiet all the way down.
        let end: Double

        init?(_ picture: CGImage) {
            let w = Self.w, h = max(20, Int((Double(w) * Double(picture.height) / Double(max(1, picture.width))).rounded()))
            var b = [UInt8](repeating: 0, count: w * h * 4)
            let drawn = b.withUnsafeMutableBytes { p -> Bool in
                guard let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                c.interpolationQuality = .high
                c.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
                return true
            }
            guard drawn else { return nil }
            func light(_ i: Int) -> Double { (Double(b[i * 4]) * 0.30 + Double(b[i * 4 + 1]) * 0.59 + Double(b[i * 4 + 2]) * 0.11) / 255 }
            var rows: [Double] = []
            for y in 0..<(h - 1) {
                var l: [Double] = []
                for x in Self.from..<Self.to { let i = y * w + x, a = light(i); l.append(hypot(light(i + 1) - a, light(i + w) - a)) }
                l.sort(by: >)
                rows.append(l.prefix(5).reduce(0, +) / 5)
            }
            let usual = max(0.05, rows.sorted()[rows.count / 2])
            var end = 1.0
            for y in Int((Double(h) * 0.05).rounded())..<max(1, rows.count - 2) where rows[y] > usual * 0.42 && rows[y + 1] > usual * 0.42 { end = Double(y) / Double(h); break }
            self.h = h; px = b; self.rows = rows; self.usual = usual; self.end = end
        }

        func part(_ a: Double, _ b: Double) -> (color: Ink, light: Double, busy: Double) {
            var c = Ink(0, 0, 0), n = 0.0, k = 0.0, lines = 0.0
            let last = min(rows.count, max(1, Int(ceil(b * Double(h))))), first = min(last - 1, max(0, Int(floor(a * Double(h)))))
            for y in first..<last {
                k += rows[y] / usual; lines += 1
                for x in Self.from..<Self.to { let i = (y * Self.w + x) * 4; c.r += Double(px[i]); c.g += Double(px[i + 1]); c.b += Double(px[i + 2]); n += 1 }
            }
            let m = max(1, n)
            c = Ink(c.r / m, c.g / m, c.b / m)
            return (c, c.light, min(1, k / max(1, lines)))
        }
    }

    private static let W = 900.0, H = 1212.0, F = 50.0
    private static let gold: [(CGFloat, Ink)] = [(0, Ink("#fff4d4")), (0.34, Ink("#f0d08c")), (0.67, Ink("#d6a856")), (1, Ink("#f8e4b0"))]

    /// Draws it `width` points wide.
    static func draw(_ t: Words, picture: CGImage?, width: CGFloat, scale: CGFloat = 3) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = scale
        f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: width * H / W), format: f).image { r in
            let g = r.cgContext, cloth = Ink(t.cloth), deep = cloth.mix(Ink(6, 5, 10), 0.62), fine = max(1, 130 / Double(width)), m = W / 2
            g.scaleBy(x: width / W, y: width / W)
            g.setFillColor(cloth.color())
            g.fill(CGRect(x: 0, y: 0, width: W, height: H))
            // the name, as large as it can be, in lines of nearly the same length
            let face = "SPCinzel-Bold", small = face
            func wide(_ s: String, _ font: String, _ z: Double) -> Double { Double((s as NSString).size(withAttributes: [.font: font_(font, z)]).width) }
            func wrap(_ max: Double, _ z: Double) -> [String] {
                var out: [String] = [], line = ""
                for w in t.name.split(separator: " ").map(String.init) { let next = line.isEmpty ? w : line + " " + w; if !line.isEmpty, wide(next, face, z) > max { out.append(line); line = w } else { line = next } }
                return line.isEmpty ? out : out + [line]
            }
            var s = 112.0, lines = wrap(690, s)
            while s >= 40, lines.count > 3 || Double(lines.count) * s * 1.06 >= 270 || lines.contains(where: { wide($0, face, s) > 694 }) { s -= 2; lines = wrap(690, s) }
            if lines.count > 1 { for q in stride(from: 669.0, to: 276, by: -20.7) { let l = wrap(q, s); guard l.count == lines.count, !l.contains(where: { wide($0, face, s) > 690 }) else { break }; lines = l } }
            let y0 = lines.count > 2 ? 102.0 : lines.count > 1 ? 114 : 132, y1 = y0 + s * (0.90 + Double(lines.count - 1) * 1.06), y2 = y1 + 40
            var bright = false, dark = deep
            if let picture, let sky = Sky(picture) {
                let k = max(W / Double(picture.width), H / Double(picture.height)), w = Double(picture.width) * k, h = Double(picture.height) * k
                let down = sky.end > 0.10 ? min(140, max(H - h, y2 + 34 - sky.end * h)) : 0, x = (W - w) / 2, image = UIImage(cgImage: picture)
                if down > 0 { g.saveGState(); g.clip(to: CGRect(x: 0, y: 0, width: W, height: down + 2)); g.translateBy(x: 0, y: down); g.scaleBy(x: 1, y: -1); image.draw(in: CGRect(x: x, y: 0, width: w, height: h)); g.restoreGState() }
                image.draw(in: CGRect(x: x, y: down, width: w, height: h))
                let z = sky.part((y0 - down) / h, (y2 - down) / h), e = y2 / H
                bright = z.light > 0.60
                if bright {
                    let a = 0.16 + z.busy * 0.62
                    haze(g, z.color.mix(Ink(255, 253, 247), 0.62), [(0, a * 0.8), (e * 0.45, a), (e * 0.85, a * 0.92), (e + 0.07, a * 0.35), (e + 0.16, 0), (1, 0)])
                    dark = cloth.mix(Ink(10, 8, 22), 0.50)
                    while dark.light * 255 > 52 { dark = dark.mix(Ink(8, 6, 16), 0.2) }
                } else {
                    let a = min(0.80, 0.12 + max(0, z.light - 0.14) * 0.95 + z.busy * 0.34)
                    haze(g, z.color.night.mix(deep, 0.22), [(0, a), (e * 0.6, a), (e, a * 0.86), (e + 0.07, a * 0.34), (e + 0.17, 0), (1, 0)])
                }
            }
            // labels of cloth on the frame
            let paint: [(CGFloat, Ink)] = Self.gold
            let monthWide: Double = wide(t.month, small, 25) + Double(t.month.count * 7) + 92
            let volumeWide: Double = wide(t.volume, small, 21) + Double(t.volume.count * 6) + 78
            typealias Label = (y: Double, w: Double, h: Double, says: String, size: Double, track: Double)
            let labels: [Label] = [(F, min(640, monthWide), 58, t.month, 25, 7), (H - F, min(520, volumeWide), 50, t.volume, 21, 6)]
            g.saveGState()
            for l in labels { let p = UIBezierPath(rect: CGRect(x: 0, y: 0, width: W, height: H)); p.append(label(m, l.y, l.w, l.h)); g.addPath(p.cgPath); g.clip(using: .evenOdd) }
            stroke(g, UIBezierPath(rect: CGRect(x: F - 6, y: F - 6, width: W - 2 * F + 12, height: H - 2 * F + 12)), 4.4 * fine, paint)
            if width > 60 { stroke(g, UIBezierPath(rect: CGRect(x: F + 7, y: F + 7, width: W - 2 * F - 14, height: H - 2 * F - 14)), 1.8 * fine, paint) }
            g.restoreGState()
            for l in labels {
                let p = label(m, l.y, l.w, l.h), y = l.y
                g.saveGState()
                g.addPath(p.cgPath)
                g.clip()
                fill(g, [(0, cloth.mix(Ink(255, 235, 200), 0.10)), (1, cloth.mix(Ink(0, 0, 0), 0.34))], from: y - l.h / 2, to: y + l.h / 2)
                g.restoreGState()
                stroke(g, p, 3.2 * fine, paint)
                if width >= 110 { write(g, l.says, small, l.size, at: y + l.size * 0.36, track: l.track, colors: paint, from: y - 20, to: y + 20, under: Ink(0, 0, 0).color(0.5), most: l.w - 40) }
            }
            // the name, and a thin rule below it
            let ink: [(CGFloat, Ink)] = bright ? [(0, dark.mix(Ink(255, 255, 255), 0.13)), (1, dark)] : [(0, Ink("#fff6e0")), (0.5, Ink("#ecc98a")), (1, Ink("#cfa455"))], edge = bright ? Ink(255, 252, 244).color(0.62) : Ink(8, 4, 2).color(0.75)
            for (i, l) in lines.enumerated() { write(g, l, face, s, at: y0 + s * (0.90 + Double(i) * 1.06), colors: ink, from: y0 - 20, to: y2 + 10, under: edge, most: 694) }
if width >= 80 {
                let y = y2 - 4, p = UIBezierPath(), t = fine * 1.4
                for q in [-1.0, 1.0] { p.move(to: CGPoint(x: m + q * 15, y: y - t)); p.addLine(to: CGPoint(x: m + q * 125, y: y)); p.addLine(to: CGPoint(x: m + q * 15, y: y + t)); p.close() }
                p.move(to: CGPoint(x: m, y: y - 7.1)); p.addLine(to: CGPoint(x: m + 7.1, y: y)); p.addLine(to: CGPoint(x: m, y: y + 7.1)); p.addLine(to: CGPoint(x: m - 7.1, y: y)); p.close()
                g.saveGState()
                g.addPath(p.cgPath)
                g.clip()
                fill(g, ink, from: y0 - 20, to: y2 + 10)
                g.restoreGState()
            }
        }
    }

    // MARK: Brushes

    private static func font_(_ name: String, _ size: Double) -> UIFont { UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: .semibold) }

    private static func gradient(_ l: [(CGFloat, CGColor)]) -> CGGradient? { CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: l.map(\.1) as CFArray, locations: l.map { min(1, max(0, $0.0)) }) }

    private static func fill(_ g: CGContext, _ l: [(CGFloat, Ink)], from: Double, to: Double) {
        guard let k = gradient(l.map { ($0.0, $0.1.color()) }) else { return }
        g.drawLinearGradient(k, start: CGPoint(x: 0, y: from), end: CGPoint(x: 0, y: to), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func haze(_ g: CGContext, _ c: Ink, _ l: [(Double, Double)]) {
        guard let k = gradient(l.map { (CGFloat($0.0), c.color($0.1)) }) else { return }
        g.drawLinearGradient(k, start: .zero, end: CGPoint(x: 0, y: H), options: [])
    }

    private static func stroke(_ g: CGContext, _ p: UIBezierPath, _ w: Double, _ l: [(CGFloat, Ink)]) {
        g.saveGState()
        g.addPath(p.cgPath)
        g.setLineWidth(w)
        g.replacePathWithStrokedPath()
        g.clip()
        fill(g, l, from: 0, to: H)
        g.restoreGState()
    }

    /// One line in the middle, `y` is where its letters stand.
    private static func write(_ g: CGContext, _ s: String, _ font: String, _ size: Double, at y: Double, track: Double = 0, colors: [(CGFloat, Ink)], from: Double, to: Double, under: CGColor, most: Double) {
        var f = font_(font, size), a: [NSAttributedString.Key: Any] = [.font: f, .kern: track], w = Double((s as NSString).size(withAttributes: a).width) - track
        if w > most { f = font_(font, size * most / w); a[.font] = f; w = Double((s as NSString).size(withAttributes: a).width) - track }
        let at = CGPoint(x: W / 2 - w / 2, y: y - Double(f.ascender))
        a[.foregroundColor] = UIColor(cgColor: under)
        (s as NSString).draw(at: CGPoint(x: at.x, y: at.y + 2.2), withAttributes: a)
        a[.foregroundColor] = UIColor.black
        g.saveGState()
        g.beginTransparencyLayer(auxiliaryInfo: nil)
        (s as NSString).draw(at: at, withAttributes: a)
        g.setBlendMode(.sourceIn)
        fill(g, colors, from: from, to: to)
        g.endTransparencyLayer()
        g.restoreGState()
    }

    /// Its corners are cut round.
    private static func label(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 11) -> UIBezierPath {
        let a = x - w / 2, b = x + w / 2, c = y - h / 2, d = y + h / 2, p = UIBezierPath()
        p.move(to: CGPoint(x: a + r, y: c))
        p.addLine(to: CGPoint(x: b - r, y: c))
        p.addArc(withCenter: CGPoint(x: b, y: c), radius: r, startAngle: .pi, endAngle: .pi / 2, clockwise: false)
        p.addLine(to: CGPoint(x: b, y: d - r))
        p.addArc(withCenter: CGPoint(x: b, y: d), radius: r, startAngle: -.pi / 2, endAngle: .pi, clockwise: false)
        p.addLine(to: CGPoint(x: a + r, y: d))
        p.addArc(withCenter: CGPoint(x: a, y: d), radius: r, startAngle: 0, endAngle: -.pi / 2, clockwise: false)
        p.addLine(to: CGPoint(x: a, y: c + r))
        p.addArc(withCenter: CGPoint(x: a, y: c), radius: r, startAngle: .pi / 2, endAngle: 0, clockwise: false)
        p.close()
        return p
    }
}
