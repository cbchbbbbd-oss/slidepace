import SwiftUI

/// The two sides of the home page: the wide one, the narrow one, and two small cards (the week, the coffee) that go to the side that is shorter.
/// When lectures or subjects are folded away the small cards change places, and the last one grows a little, so that both sides end on the same line.
struct EvenColumns: Layout {
    let main: CGFloat
    let side: CGFloat
    var gap: CGFloat = 20
    /// More empty room than this is not filled by stretching a card.
    var most: CGFloat = EvenColumns.room
    static let room: CGFloat = 460

    /// The wide side ends with the heatmap, which can take this much more.
    static let ease: CGFloat = 110
    /// The narrow side ends with the subjects, which can take this much.
    static let easeSide: CGFloat = 44

    /// Where the two cards stand.
    enum Place: CaseIterable { case bothSide, bothMain, weekMain, coffeeMain }
    struct Plan: Equatable { var place: Place, left: CGFloat, right: CGFloat, week: CGFloat, coffee: CGFloat, height: CGFloat }

    /// The arrangement with the least to fill.
    static func plan(left: CGFloat, right: CGFloat, week: CGFloat, coffee: CGFloat, weekMain: CGFloat, coffeeMain: CGFloat, gap: CGFloat, most: CGFloat) -> Plan {
        func heights(_ p: Place) -> (CGFloat, CGFloat) {
            switch p {
            case .bothSide: return (left, right + gap + week + gap + coffee)
            case .bothMain: return (left + gap + max(weekMain, coffeeMain), right)
            case .weekMain: return (left + gap + weekMain, right + gap + coffee)
            case .coffeeMain: return (left + gap + coffeeMain, right + gap + week)
            }
        }
        func cost(_ p: Place) -> CGFloat {
            let (l, r) = heights(p), d = l - r
            // a side without a small card has little or nothing that could grow
            let stuck = (d > easeSide && p == .bothMain) || (d < -ease && p == .bothSide)
            return abs(d) * (stuck ? 3 : 1) + (p == .bothSide ? 0 : p == .bothMain ? 6 : 26)
        }
        let best = Place.allCases.min { cost($0) < cost($1) }!, (l, r) = heights(best), h = max(l, r)
        let growLeft = min(most, h - l), growRight = min(most, h - r)
        switch best {
        case .bothSide: return Plan(place: best, left: left + min(ease, growLeft), right: right, week: week + growRight, coffee: coffee, height: h)
        case .bothMain: let x = max(weekMain, coffeeMain) + growLeft; return Plan(place: best, left: left, right: right + min(easeSide, growRight), week: x, coffee: x, height: h)
        case .weekMain: return Plan(place: best, left: left, right: right, week: weekMain + growLeft, coffee: coffee + growRight, height: h)
        case .coffeeMain: return Plan(place: best, left: left, right: right, week: week + growRight, coffee: coffeeMain + growLeft, height: h)
        }
    }

    private var half: CGFloat { (main - gap) / 2 }

    private func plan(_ s: Subviews) -> Plan {
        func tall(_ i: Int, _ w: CGFloat) -> CGFloat { s[i].sizeThatFits(.init(width: w, height: nil)).height }
        // beside each other in the wide column, or one of them alone across all of it
        let both = (tall(2, half), tall(3, half)), alone = (tall(2, main), tall(3, main))
        let left = tall(0, main), right = tall(1, side)
        let a = Self.plan(left: left, right: right, week: tall(2, side), coffee: tall(3, side), weekMain: alone.0, coffeeMain: alone.1, gap: gap, most: most)
        guard a.place == .bothMain, half >= 280 else { return a }
        return Self.plan(left: left, right: right, week: tall(2, side), coffee: tall(3, side), weekMain: both.0, coffeeMain: both.1, gap: gap, most: most)
    }

    func makeCache(subviews: Subviews) -> Plan? { nil }
    func updateCache(_ cache: inout Plan?, subviews: Subviews) { cache = nil }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Plan?) -> CGSize {
        let p = plan(subviews)
        cache = p
        return CGSize(width: main + gap + side, height: p.height)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Plan?) {
        let p = cache ?? plan(subviews), x = b.minX + main + gap
        func put(_ i: Int, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat?) { subviews[i].place(at: CGPoint(x: x, y: b.minY + y), proposal: .init(width: w, height: h)) }
        put(0, b.minX, 0, main, p.place == .bothSide ? p.left : nil)
        put(1, x, 0, side, p.place == .bothMain ? p.right : nil)
        switch p.place {
        case .bothSide:
            put(2, x, p.right + gap, side, p.week)
            put(3, x, p.right + gap + p.week + gap, side, p.coffee)
        case .bothMain:
            put(2, b.minX, p.left + gap, half, p.week)
            put(3, b.minX + half + gap, p.left + gap, half, p.coffee)
        case .weekMain:
            put(2, b.minX, p.left + gap, main, p.week)
            put(3, x, p.right + gap, side, p.coffee)
        case .coffeeMain:
            put(2, x, p.right + gap, side, p.week)
            put(3, b.minX, p.left + gap, main, p.coffee)
        }
    }
}
