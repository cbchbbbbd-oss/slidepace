import SwiftUI
import UIKit

/// The lettering and the colours of a printed page. Every page is set at 600 × 800 points and scaled as a whole, so it looks the same everywhere.
enum Print {
    static let size = CGSize(width: 600, height: 800)
    static let ink = Color(red: 0.165, green: 0.126, blue: 0.102)
    static let soft = ink.opacity(0.66)
    static let faint = ink.opacity(0.22)
    static let paper = Color(red: 0.972, green: 0.938, blue: 0.872)
    static let news = Color(red: 0.950, green: 0.926, blue: 0.884)
    static let lost = Color(red: 0.788, green: 0.330, blue: 0.235)
    static let needed = Color(red: 0.768, green: 0.560, blue: 0.180)

    private static var ar: Bool { Lang.isArabic }
    /// Running text. Arabic gets a book face of its own, a little larger because its letters are smaller.
    static func text(_ s: CGFloat) -> Font { .custom(ar ? "SPNaskh-Regular" : "SPBook-Regular", fixedSize: ar ? s * 1.14 : s) }
    static func bold(_ s: CGFloat) -> Font { .custom(ar ? "SPNaskh-Bold" : "SPBook-Bold", fixedSize: ar ? s * 1.14 : s) }
    /// Arabic has no italics.
    static func italic(_ s: CGFloat) -> Font { .custom(ar ? "SPNaskh-Regular" : "SPBook-Italic", fixedSize: ar ? s * 1.10 : s) }
    static func title(_ s: CGFloat) -> Font { .custom(ar ? "SPReemKufi-SemiBold" : "SPFraunces-SemiBold", fixedSize: ar ? s * 0.92 : s) }
    /// Numbers with their units.
    static func figure(_ s: CGFloat) -> Font { .custom(ar ? "SPNaskh-Bold" : "SPFraunces-SemiBold", fixedSize: s) }
    static func numeral(_ s: CGFloat) -> Font { .custom("SPFraunces-SemiBold", fixedSize: s) }
    static func caps(_ s: CGFloat) -> Font { .custom(ar ? "SPAlexandria-SemiBold" : "SPCinzel-Bold", fixedSize: ar ? s * 1.02 : s) }
    static func head(_ s: CGFloat) -> Font { .custom(ar ? "SPNaskh-Bold" : "SPHeadline-Black", fixedSize: ar ? s * 1.02 : s) }
    static func sub(_ s: CGFloat) -> Font { .custom(ar ? "SPNaskh-Bold" : "SPHeadline-BoldItalic", fixedSize: s) }
    static func mast(_ s: CGFloat) -> Font { .custom(ar ? "SPReemKufi-SemiBold" : "SPMasthead-Bold", fixedSize: ar ? s * 0.86 : s) }
    /// Letters spread apart are for Latin capitals only: Arabic letters hold hands.
    static func spread(_ t: CGFloat) -> CGFloat { ar ? 0 : t }

    // MARK: Paper and cloth

    private static var tiles: [String: UIImage] = [:]
    /// A small picture that repeats without a seam.
    static func tile(_ name: String, width: CGFloat) -> UIImage? {
        if let t = tiles[name] { return t }
        guard let url = ArtFiles.folder?.appendingPathComponent("\(name).jpg"), let i = UIImage(contentsOfFile: url.path), let cg = i.cgImage else { return nil }
        let t = UIImage(cgImage: cg, scale: CGFloat(cg.width) / width, orientation: .up)
        tiles[name] = t
        return t
    }

    // MARK: Colours that belong to a cover

    /// The cloth of the spine and the label, from the colours of the world on the cover.
    static func cloth(_ t: Theme) -> Color { tone(t.isDark ? t.card ?? t.accent : t.accent) { _, s in (min(0.82, max(0.46, s * 1.2)), 0.37) } }
    /// The one colour in the book beside black. Yellows would be too pale to read, so warm ones turn into brick.
    static func spot(_ t: Theme) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(t.accent).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        if h < 0.20 || h > 0.97 || s < 0.12 { return Color(red: 0.635, green: 0.243, blue: 0.122) }
        return Color(hue: Double(h), saturation: Double(min(0.85, max(0.55, s * 1.3))), brightness: 0.50)
    }
    private static func tone(_ c: Color, _ to: (CGFloat, CGFloat) -> (CGFloat, CGFloat)) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(c).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let (x, y) = to(h, s)
        return Color(hue: Double(h), saturation: Double(x), brightness: Double(y))
    }
    /// A subject's colour as ink: a little deeper, a little calmer.
    static func dye(_ index: Int) -> Color {
        let c = Palette.rgb[Palette.wrap(index)], grey = (c.0 + c.1 + c.2) / 3
        func f(_ v: Double) -> Double { (v * 0.82 + grey * 0.18) * 0.80 }
        return Color(red: f(c.0), green: f(c.1), blue: f(c.2))
    }

    static let gold = LinearGradient(stops: [.init(color: Color(red: 1, green: 0.953, blue: 0.812), location: 0), .init(color: Color(red: 0.914, green: 0.776, blue: 0.498), location: 0.40),
                                             .init(color: Color(red: 0.761, green: 0.580, blue: 0.290), location: 0.66), .init(color: Color(red: 0.973, green: 0.890, blue: 0.682), location: 1)],
                                     startPoint: .init(x: 0.42, y: 0), endPoint: .init(x: 0.58, y: 1))
    static let goldLine = Color(red: 0.890, green: 0.753, blue: 0.486)
}

/// The surface of paper over whatever lies under it.
struct Grain: View {
    var name = "paper"
    var width: CGFloat = 300
    var body: some View {
        if let t = Print.tile(name, width: width) { Image(uiImage: t).resizable(resizingMode: .tile).blendMode(.multiply).allowsHitTesting(false) }
    }
}

/// One page of the open book: paper, margins, the running head, the page number, and the shadow that falls into the fold.
struct PageSheet<Content: View>: View {
    enum Side { case left, right }
    let side: Side
    var number: Int? = nil
    var run = ""
    var colour = Print.paper
    var bare = false
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .topLeading) {
            colour
            if bare { content.frame(width: 600, height: 800).environment(\.layoutDirection, Lang.direction) } else {
                ZStack(alignment: .top) {
                    content.frame(width: 500, height: 714, alignment: .topLeading).environment(\.layoutDirection, Lang.direction)
                    if !run.isEmpty {
                        Text(verbatim: Lang.isArabic ? run : run.uppercased()).font(Print.caps(11)).tracking(Print.spread(2.2)).foregroundStyle(Print.soft)
                            .environment(\.layoutDirection, Lang.direction)
                    }
                    if let number {
                        Text(verbatim: Fmt.num(number)).font(Print.numeral(13)).foregroundStyle(Print.soft)
                            .frame(width: 500, height: 714, alignment: side == .left ? .bottomLeading : .bottomTrailing)
                    }
                }
                .frame(width: 500, height: 714)
                .offset(x: side == .left ? 46 : 54, y: 44)
            }
            Grain()
            fold
        }
        .frame(width: 600, height: 800)
        .foregroundStyle(Print.ink)
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.colorScheme, .light)
        .environment(\.locale, Lang.locale)
        .clipped()
    }

    private var fold: some View {
        let dark = Color(red: 0.235, green: 0.137, blue: 0.059)
        return LinearGradient(stops: [.init(color: dark.opacity(0.36), location: 0), .init(color: dark.opacity(0.11), location: 0.05), .init(color: dark.opacity(0), location: 0.16),
                                      .init(color: .white.opacity(0.08), location: 0.30), .init(color: .white.opacity(0), location: 0.62), .init(color: dark.opacity(0.07), location: 1)],
                              startPoint: side == .left ? .trailing : .leading, endPoint: side == .left ? .leading : .trailing)
            .allowsHitTesting(false)
    }
}

/// Text in justified columns with a large first letter, as newspapers set it. (SwiftUI can't do that by itself.)
struct Columns: View {
    let text: String
    let width: CGFloat
    var size: CGFloat = 15
    var columns = 1
    var dropCap = false
    /// No higher than this: what doesn't fit is left out at the end of a sentence.
    var most: CGFloat = .infinity

    var body: some View {
        let s = Setting(text, width: width, size: size, columns: columns, dropCap: dropCap, most: most)
        Image(uiImage: s.picture())
            .overlay {
                if columns > 1 {
                    ForEach(1..<columns, id: \.self) { i in
                        Rectangle().fill(Print.faint).frame(width: 1).position(x: (s.column + s.gap) * CGFloat(i) - s.gap / 2, y: s.height / 2)
                    }
                }
            }
            .frame(width: width, height: s.height)
            .accessibilityLabel(Text(verbatim: text))
    }

    final class Setting {
        let gap: CGFloat = 20
        let column: CGFloat
        private(set) var height: CGFloat = 0
        private let width: CGFloat
        private let layout = NSLayoutManager()
        private var storage = NSTextStorage()
        private var boxes: [NSTextContainer] = []
        private var letter: (text: NSAttributedString, box: CGRect)?

        init(_ full: String, width: CGFloat, size: CGFloat, columns: Int, dropCap: Bool, most: CGFloat) {
            self.width = width
            column = (width - gap * CGFloat(columns - 1)) / CGFloat(columns)
            let arabic = Lang.isArabic, line = (size * (arabic ? 1.62 : 1.40)).rounded()
            let font = UIFont(name: arabic ? "SPNaskh-Regular" : "SPBook-Regular", size: arabic ? size * 1.14 : size) ?? .systemFont(ofSize: size)
            let p = NSMutableParagraphStyle()
            p.alignment = .justified
            p.hyphenationFactor = arabic ? 0 : 1
            p.minimumLineHeight = line; p.maximumLineHeight = line
            p.baseWritingDirection = arabic ? .rightToLeft : .leftToRight
            let ink: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(Print.ink), .paragraphStyle: p, .languageIdentifier: arabic ? "ar" : "en"]
            layout.usesFontLeading = false

            var text = full
            while true {
                var body = text
                letter = nil
                if dropCap, !arabic, let first = text.first, first.isLetter {
                    body.removeFirst()
                    let big = NSAttributedString(string: String(first).uppercased(), attributes: [.font: UIFont(name: "SPHeadline-Black", size: line * 2.62) ?? font, .foregroundColor: UIColor(Print.ink)])
                    letter = (big, CGRect(x: 0, y: 0, width: ceil(big.size().width) + 7, height: line * 3 - 2))
                }
                set(NSAttributedString(string: body, attributes: ink), columns: columns, line: line)
                if height <= most { break }
                // the last sentence goes
                guard let cut = text.dropLast(2).lastIndex(of: ".") else { break }
                text = String(text[...cut])
            }
        }

        private func set(_ body: NSAttributedString, columns: Int, line: CGFloat) {
            if storage.layoutManagers.isEmpty { storage.addLayoutManager(layout) }
            storage.setAttributedString(body)
            func lay(_ h: CGFloat) -> Bool {
                while !layout.textContainers.isEmpty { layout.removeTextContainer(at: 0) }
                boxes = (0..<columns).map { i in
                    let b = NSTextContainer(size: CGSize(width: column, height: h))
                    b.lineFragmentPadding = 0
                    if i == 0, let l = letter { b.exclusionPaths = [UIBezierPath(rect: l.box)] }
                    layout.addTextContainer(b)
                    return b
                }
                layout.ensureLayout(for: boxes.last!)
                return NSMaxRange(layout.glyphRange(for: boxes.last!)) >= layout.numberOfGlyphs
            }
            _ = lay(100_000)
            var lines = max(letter == nil ? 1 : 3, Int((layout.usedRect(for: boxes[0]).maxY / line).rounded()))
            if columns > 1 {
                lines = max(letter == nil ? 1 : 3, lines / columns)
                while !lay(CGFloat(lines) * line + 1), lines < 400 { lines += 1 }
            } else { _ = lay(CGFloat(lines) * line + 2) }
            height = CGFloat(lines) * line + 2
        }

        func picture() -> UIImage {
            let f = UIGraphicsImageRendererFormat()
            f.scale = 3
            f.opaque = false
            return UIGraphicsImageRenderer(size: CGSize(width: width, height: max(1, height)), format: f).image { _ in
                for (i, b) in boxes.enumerated() {
                    // Arabic columns run from the right
                    let n = Lang.isArabic ? boxes.count - 1 - i : i
                    layout.drawGlyphs(forGlyphRange: layout.glyphRange(for: b), at: CGPoint(x: CGFloat(n) * (column + gap), y: 0))
                }
                if let l = letter {
                    let s = l.text.size()
                    l.text.draw(at: CGPoint(x: 0, y: l.box.height - s.height * 0.86))
                }
            }
        }
    }
}

/// A picture as an old press prints it.
struct Engraving: ViewModifier {
    var on = true
    func body(content: Content) -> some View { if on { content.grayscale(1).contrast(1.2).brightness(0.04).blendMode(.multiply) } else { content } }
}
