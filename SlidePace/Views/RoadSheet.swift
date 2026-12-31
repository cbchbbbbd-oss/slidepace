import SwiftUI

/// Where to? The three faces of the study page, and which way he wants to go.
struct RoadSheet: View {
    /// The session that is on (nil: it is opened from Settings).
    var controller: SessionController?
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    /// Without a session a long journey begins with its plan for the day.
    @State private var planning = false

    private var look: StudyLook { controller?.pomodoro?.road == nil ? settings.studyLook : .road }
    private var pick: String { controller?.pomodoro?.road ?? settings.roadPick }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("The study page", selection: Binding(get: { look }, set: { take("", $0) })) {
                        ForEach(StudyLook.allCases) { l in Text(verbatim: l.title).tag(l) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("studyLook")
                    if look == .dial {
                        Text("The round clock, with your files beside it.").foregroundStyle(.secondary)
                    } else {
                        TimerPlace()
                        said
                        anywhere
                        if look == .sky { sky } else { journeys }
                    }
                }
                .padding(24)
            }
            .navigationTitle(Text("Where to?"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("roadDone") } }
            .navigationDestination(isPresented: $planning) { JourneyStart { dismiss() } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roadSheet")
    }

    private func take(_ id: String, _ l: StudyLook) {
        settings.studyLook = l
        settings.roadPick = id
        controller?.pave(l, pick: id)
    }

    /// How often he was there, and for how long.
    private func told(_ id: String) -> String {
        guard let o = store.travels[id] else { return Lang.t("Not yet") }
        return o.whole > 0 ? Lang.f("%@ {time|times} to the end, %@", Fmt.num(o.whole), Fmt.duration(o.seconds)) : Lang.f("on the way, %@", Fmt.duration(o.seconds))
    }
    private func been(_ id: String) -> Bool { (store.travels[id]?.whole ?? 0) > 0 }

    private var said: some View {
        let l = look == .sky ? Roads.skies : Roads.roads
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(look == .sky ? "Your session lights a constellation, star by star. When the bell rings it stays in your sky." : "A thread of light walks the road with your time, and arrives when the bell rings.")
                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(verbatim: Lang.f("%@ of %@", Fmt.num(l.filter { been($0.id) }.count), Fmt.num(l.count))).font(.subheadline.weight(.semibold).monospacedDigit())
        }
    }

    private var anywhere: some View {
        Button { take("", look) } label: {
            HStack(spacing: 12) {
                Image(systemName: "shuffle")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Somewhere new each time").font(.headline)
                    Text("First where you have been the least").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if pick.isEmpty { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(theme.accent) }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(pick.isEmpty ? .isSelected : [])
        .accessibilityIdentifier("road-any")
    }

    @ViewBuilder private var sky: some View {
        SkyAtlas(picked: pick) { take($0, .sky) }
        if let r = Roads.road(pick), let say = r.say {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: r.name).font(.headline)
                Text(verbatim: say.name).foregroundStyle(.secondary)
                Text(verbatim: told(r.id)).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var journeys: some View {
        // in the middle of a sitting of another kind a long journey cannot begin
        if controller == nil || controller?.pomodoro?.road != nil {
        Text("Long journeys").font(.headline)
        LongOnes(picked: Roads.long(pick)?.id) { id in
            if controller != nil { take(id, .road); return }
            settings.longPick = id
            planning = true
        }
        Text("Six stages, one after the other, with a place to rest at the end of each. For days of five to ten hours.").font(.subheadline).foregroundStyle(.secondary)
        NavigationLink { TripsPage() } label: { Label("Your journeys", systemImage: "flag.checkered").font(.subheadline.weight(.semibold)) }.accessibilityIdentifier("tripsOpen")
        }
        Text("Short roads").font(.headline)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 14)], spacing: 16) {
            ForEach(Roads.roads) { r in card(r) }
        }
    }

    private func card(_ r: Road) -> some View {
        Button { take(r.id, .road) } label: {
            VStack(alignment: .leading, spacing: 2) {
                RoadThumb(name: r.pic).aspectRatio(16 / 9, contentMode: .fit).modifier(RoadPicked(on: pick == r.id, radius: 12)).padding(.bottom, 5)
                HStack(spacing: 6) {
                    Text(verbatim: r.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    if been(r.id) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.under) }
                }
                Text(verbatim: told(r.id)).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Lang.line([r.name, told(r.id)])))
        .accessibilityAddTraits(pick == r.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("road-\(r.id)")
    }
}

/// Round corners, and a ring around the one that is chosen.
struct RoadPicked: ViewModifier {
    let on: Bool
    let radius: CGFloat
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay { if on { RoundedRectangle(cornerRadius: radius + 4, style: .continuous).strokeBorder(theme.accent, lineWidth: 2.5).padding(-4.5) } }
    }
}

/// The five long journeys, each at the place where he left it.
struct LongOnes: View {
    let picked: String?
    let onPick: (String) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 12, alignment: .top)], spacing: 14) {
            ForEach(Roads.longs) { j in card(j, store.longAt(j.id)) }
        }
    }

    private func told(_ j: LongRoad, _ o: LongAt) -> String {
        o.stage > 0 ? Lang.f("At camp %@ of %@", Fmt.num(o.stage), Fmt.num(j.stages.count)) : o.whole > 0 ? Lang.f("%@ {time|times} to the end, %@", Fmt.num(o.whole), Fmt.duration(o.seconds)) : Lang.t("Not yet")
    }

    private func card(_ j: LongRoad, _ o: LongAt) -> some View {
        Button { onPick(j.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                RoadThumb(name: j.stages[o.stage].pic).aspectRatio(4 / 5, contentMode: .fit).modifier(RoadPicked(on: picked == j.id, radius: 14)).padding(.bottom, 4)
                Text(verbatim: j.name).font(.system(size: 14, weight: .semibold)).lineLimit(2).multilineTextAlignment(.leading)
                HStack(spacing: 3) {
                    ForEach(0..<j.stages.count, id: \.self) { i in Capsule().fill(i < o.stage ? theme.accent : Color.primary.opacity(0.14)).frame(height: 3) }
                }
                Text(verbatim: told(j, o)).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Lang.line([j.name, told(j, o)])))
        .accessibilityAddTraits(picked == j.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("long-\(j.id)")
    }
}

/// All constellations on one map of the sky; the ones he has lit shine.
struct SkyAtlas: View {
    let picked: String
    let onPick: (String) -> Void
    @EnvironmentObject private var store: Store
    private static let wide = 720.0
    private static let high = 372.0

    var body: some View {
        GeometryReader { geo in
            let k = Double(geo.size.width) / Self.wide
            ZStack(alignment: .topLeading) {
                Canvas { g, _ in grid(g, k) }.accessibilityHidden(true)
                ForEach(Roads.skies) { s in one(s, k) }
            }
        }
        .aspectRatio(CGFloat(Self.wide / Self.high), contentMode: .fit)
        .background(RoadInk(hex: "#0a1230").color(1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Your sky"))
    }

    private static func height(_ dec: Double) -> Double { high / 2 - dec / 90 * (high / 2 - 12) }
    private static func spot(_ c: SkyPaint.Heart) -> CGPoint {
        CGPoint(x: wide - (c.ra - 13 + 24).truncatingRemainder(dividingBy: 24) / 24 * wide, y: height(min(74, max(-62, c.dec))))
    }

    private func grid(_ g: GraphicsContext, _ k: Double) {
        for d in [-60.0, -30, 0, 30, 60] {
            var l = Path()
            l.move(to: CGPoint(x: 0, y: Self.height(d) * k))
            l.addLine(to: CGPoint(x: Self.wide * k, y: Self.height(d) * k))
            g.stroke(l, with: .color(.white.opacity(d == 0 ? 0.12 : 0.05)), lineWidth: 1)
        }
    }

    /// One constellation in its place, large enough to touch.
    private func one(_ s: Road, _ k: Double) -> some View {
        let lit = (store.travels[s.id]?.whole ?? 0) > 0, on = picked == s.id, at = Self.spot(SkyPaint.heart(s)), side = CGFloat(92 * k)
        return Button { onPick(s.id) } label: {
            Canvas { g, size in draw(g, size, s, lit: lit, on: on, k) }
                .frame(width: side, height: side)
                .overlay(alignment: .bottom) {
                    if lit || on { Text(verbatim: s.name).font(.system(size: CGFloat(max(10, 12 * k)), weight: .medium)).foregroundStyle(.white).fixedSize() }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .position(x: at.x * CGFloat(k), y: at.y * CGFloat(k))
        .accessibilityLabel(Text(verbatim: s.name))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("sky-\(s.id)")
    }

    private func draw(_ g: GraphicsContext, _ size: CGSize, _ s: Road, lit: Bool, on: Bool, _ k: Double) {
        let c = SkyPaint.heart(s), large = (s.id == "littlebear" ? 60.0 : 118.0) * k, x = Double(size.width) / 2, y = Double(size.height) / 2
        let q = s.stars.map { (star: Road.Star) -> CGPoint in
            let p = SkyPaint.stand(star, c)
            return CGPoint(x: x + p.x * large, y: y + p.y * large)
        }
        if on { g.fill(RoadPaint.circle(x, y, 34 * k), with: .color(.white.opacity(0.1))) }
        var l = Path()
        for e in s.steps {
            l.move(to: q[e.a])
            l.addLine(to: q[e.b])
        }
        g.stroke(l, with: .color(lit ? RoadInk(hex: "#cfdcff").color(0.9) : RoadInk(hex: "#8fa0cf").color(0.4)), lineWidth: (lit ? 1.3 : 0.6) * k)
        for p in q { g.fill(RoadPaint.circle(p.x, p.y, (lit ? 2.1 : 1.2) * k), with: .color(.white.opacity(lit ? 1 : 0.55))) }
    }
}

/// The row of Settings that opens it.
struct RoadRow: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @State private var choosing = false

    var body: some View {
        Button { choosing = true } label: {
            LabeledContent { Text(verbatim: settings.studyLook.title) } label: { Label("The study page", systemImage: "safari") }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("openRoads")
        .sheet(isPresented: $choosing) { RoadSheet().modifier(PageSized()).environmentObject(store).appEnvironment(settings) }
    }
}
