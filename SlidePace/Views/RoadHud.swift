import SwiftUI

/// The time, thin and in the corner; under it the way in its pieces, where he is, and what comes next.
struct RoadHud: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    let road: Road
    let way: RoadStage
    /// There is only the picture and the time.
    let calm: Bool
    @ObservedObject private var settings = AppSettings.shared

    private var over: Bool { controller.rest == nil && !engine.isComplete && (engine.isOver || engine.isPast) }
    private var time: String {
        if let rest = controller.rest { return rest.over ? "0:00" : Fmt.countdown(controller.restLeft) }
        return engine.isComplete ? Fmt.clock(engine.activeSeconds) : engine.displayTime
    }
    private var place: Int { road.place(at: way.share) ?? -1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: time).font(.system(size: 78, weight: .ultraLight).monospacedDigit()).kerning(-3)
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(over ? RoadInk(hex: "#ff9c8c").color(1) : .white)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityIdentifier("hudTime")
            RoadBar(road: road, share: way.share).padding(.top, 6).padding(.bottom, 9)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(verbatim: here)
                Spacer(minLength: 0)
                if let next { Text(verbatim: next).opacity(0.74).multilineTextAlignment(.trailing) }
            }
            .font(.system(size: 14, weight: .medium).monospacedDigit())
            Text(verbatim: more).font(.system(size: 13).monospacedDigit()).opacity(calm ? 0 : 0.7).padding(.top, 7)
        }
        .foregroundStyle(.white)
        .shadow(color: RoadInk(r: 4, g: 6, b: 16).color(0.75), radius: 6, y: 1)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hud")
    }

    /// Where he is, in the measure of this road.
    private var here: String {
        if let rest = controller.rest {
            if rest.over { return Lang.t("Ready when you are") }
            guard let camp = road.camp else { return Lang.t("Break") }
            return settings.roadNames ? Lang.f("Rest at %@", camp.name) : Lang.t("Rest")
        }
        if engine.isPaused, !engine.isComplete { return Lang.t("Paused") }
        if road.isSky { return Lang.f("%@ of %@ stars", Fmt.num(place + 1), Fmt.num(road.places.count)) }
        return Self.measure(road, way.share)
    }

    private var next: String? {
        guard settings.roadNames, !engine.isComplete, road.places.indices.contains(place + 1) else { return nil }
        let p = road.places[place + 1]
        guard let ly = p.ly else { return Lang.f("next %@", p.name) }
        return Lang.f("next %@, %@", p.name, ly > 1e6 ? Lang.t("2.5 million light years") : Lang.f("%@ light years", Fmt.num(Int(ly))))
    }

    /// What is studied, and which road it is.
    private var more: String {
        var l = [controller.book?.title ?? (engine.subject.isGeneral ? Lang.t("General study") : engine.subject.name)]
        if engine.hasSlides, !engine.isComplete { l.append(Lang.f("Slide %@", Fmt.num(engine.slideNumber))) }
        if engine.isWaiting, let a = engine.aim { l.append(Lang.f("until %@", a.call.name)) }
        l.append(road.name)
        if road.long != nil { l.append(Lang.f("stage %@ of %@", Fmt.num(road.n), Fmt.num(road.stages))) } else if let n = way.n, n > 1 { l.append(Lang.f("%@ of %@", Fmt.num(way.i + 1), Fmt.num(n))) }
        return Lang.line(l)
    }

    static func measure(_ r: Road, _ share: Double) -> String {
        let v = r.from + (r.to - r.from) * share
        let n = r.to - r.from < 100 ? String(format: "%.1f", v) : thousands(Int(v.rounded()))
        let unit = r.unit == "m" ? Lang.t("m") : r.unit == "km" ? Lang.t("km") : r.unit == "cm" ? Lang.t("cm") : Lang.t("million km")
        return r.way == "up" ? Lang.f("%@ %@ high", n, unit) : r.way == "down" ? Lang.f("%@ %@ deep", n, unit) : "\(n) \(unit)"
    }

    /// 1,180, always with western digits.
    private static func thousands(_ n: Int) -> String {
        var out = "", left = String(n)
        while left.count > 3 { out = "," + left.suffix(3) + out; left = String(left.dropLast(3)) }
        return left + out
    }
}

/// The corner the time stands in: the one he put it in, or the one where a line begins in his language.
enum RoadCorner: String, CaseIterable {
    case tl, tr, bl, br
    @MainActor static func of(_ s: AppSettings) -> RoadCorner { RoadCorner(rawValue: s.roadCorner) ?? (Lang.isArabic ? .tr : .tl) }
    var top: Bool { self == .tl || self == .tr }
    var left: Bool { self == .tl || self == .bl }
    var title: String { self == .tl ? Lang.t("Top left") : self == .tr ? Lang.t("Top right") : self == .bl ? Lang.t("Bottom left") : Lang.t("Bottom right") }
    /// Left and right are the sides of the glass, whichever way he reads.
    var alignment: Alignment {
        let lead = left != Lang.isArabic
        return top ? (lead ? .topLeading : .topTrailing) : (lead ? .bottomLeading : .bottomTrailing)
    }
}

/// The timer on every road and under every sky: there or not, and in which corner. A small screen to point at.
struct TimerPlace: View {
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.theme) private var theme

    var body: some View {
        let now = RoadCorner.of(settings)
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("The timer").font(.system(size: 16, weight: .semibold))
                Text(verbatim: settings.roadClock ? Lang.t("Pull it into any corner, or hide it.") : Lang.t("Hidden. The time counts on; touch the picture and it is back for a moment.")).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                HStack(spacing: 0) { corner(.tl, now); corner(.tr, now) }
                HStack(spacing: 0) { corner(.bl, now); corner(.br, now) }
            }
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.tertiary, lineWidth: 1.5))
            .opacity(settings.roadClock ? 1 : 0.45)
            .environment(\.layoutDirection, .leftToRight)
            Toggle(isOn: $settings.roadClock) { Text("Show the timer") }.labelsHidden().accessibilityIdentifier("roadClock")
        }
    }

    private func corner(_ c: RoadCorner, _ now: RoadCorner) -> some View {
        let on = settings.roadClock && c == now
        return Button { settings.roadCorner = c.rawValue; settings.roadClock = true } label: {
            Capsule().fill(on ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.tertiary)).frame(width: on ? 24 : 16, height: 5)
                .padding(9)
                .frame(width: 54, height: 34, alignment: Alignment(horizontal: c.left ? .leading : .trailing, vertical: c.top ? .top : .bottom))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: c.title)).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("corner-\(c.rawValue)")
    }
}

/// The way in its pieces, from place to place.
private struct RoadBar: View {
    let road: Road
    let share: Double

    private var pieces: [(from: Double, to: Double)] {
        var cuts = road.places.map(\.at)
        if cuts.first != 0 { cuts.insert(0, at: 0) }
        cuts.append(1)
        return zip(cuts, cuts.dropFirst()).map { (from: $0, to: $1) }.filter { $0.to - $0.from > 0.004 }
    }

    var body: some View {
        let l = pieces, all = l.reduce(0.0) { $0 + $1.to - $1.from }
        GeometryReader { geo in
            let room = max(0, Double(geo.size.width) - 4 * Double(l.count - 1))
            HStack(spacing: 4) {
                ForEach(Array(l.enumerated()), id: \.offset) { _, p in
                    let wide = CGFloat(room * (p.to - p.from) / max(0.001, all)), done = CGFloat(min(1, max(0, (share - p.from) / (p.to - p.from))))
                    Capsule().fill(.white.opacity(0.26)).frame(width: wide)
                        .overlay(alignment: .leading) { Capsule().fill(.white).frame(width: wide * done) }
                }
            }
        }
        .frame(height: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: road.name))
        .accessibilityValue(Text(verbatim: "\(Int((share * 100).rounded()))%"))
    }
}

/// The name of the road, as at the beginning of a film.
struct RoadName: View {
    let road: Road
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.theme) private var theme
    @State private var shown = false

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: road.name).font(theme.titleFont(42)).multilineTextAlignment(.center)
            if let a = road.places.first, let b = road.places.last {
                HStack(spacing: 8) {
                    Text(verbatim: a.name)
                    Image(systemName: "arrow.forward")
                    Text(verbatim: b.name)
                }
                .font(.system(size: 15)).opacity(settings.roadNames ? 0.86 : 0)
            }
        }
        .foregroundStyle(.white)
        .shadow(color: RoadInk(r: 4, g: 6, b: 16).color(0.85), radius: 12, y: 2)
        .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 10)
        .accessibilityHidden(true)
        .task(id: road.id) {
            withAnimation(.easeInOut(duration: 1.2)) { shown = true }
            try? await Task.sleep(for: .seconds(5.2))
            if !Task.isCancelled { withAnimation(.easeInOut(duration: 1.2)) { shown = false } }
        }
    }
}

/// The end of the road, and what it was; or the camp at the end of a stage.
struct RoadEnd: View {
    @ObservedObject var controller: SessionController
    let road: Road
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    /// How often he has been to its end, this time with it.
    private var times: Int { (store.travels[road.id]?.whole ?? 0) + (controller.banked == nil ? 1 : 0) }
    private static var rests: [String] {
        [Lang.t("Stand up and walk a few steps."), Lang.t("Drink a glass of water."), Lang.t("Look at something far away for a while."),
         Lang.t("Open a window and breathe."), Lang.t("Stretch your neck and your shoulders."), Lang.t("Eat something small.")]
    }

    private var words: (above: String, name: String, below: String) {
        if controller.rest != nil, let camp = road.camp {
            let l = Self.rests
            return (above: Lang.f("Stage %@ of %@ is behind you", Fmt.num(road.n), Fmt.num(road.stages)), name: settings.roadNames ? camp.name : Lang.t("Rest"), below: l[(road.n + times) % l.count])
        }
        let above = road.isSky ? Lang.t("It is lit, and it stays in your sky") : Lang.t("You arrived")
        let below = road.say?.name ?? (times > 1 ? Lang.f("%@ {time|times} to the end of this road", Fmt.num(times)) : Lang.t("Your first time to the end of this road"))
        return (above: above, name: road.isSky ? road.name : road.places.last?.name ?? road.name, below: below)
    }

    var body: some View {
        let w = words
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: w.above).font(.system(size: 15)).opacity(0.86)
            Text(verbatim: w.name).font(theme.titleFont(42))
            Text(verbatim: w.below).font(.system(size: 16)).opacity(0.9)
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.white)
        .shadow(color: RoadInk(r: 4, g: 6, b: 16).color(0.85), radius: 12, y: 2)
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roadEnd")
    }
}
