import SwiftUI

/// The time these slides will take you, how sure that is, and what it comes from.
struct PaceCard: View {
    let subject: Subject
    let model: PaceModel
    let forecast: PaceModel.Forecast?
    /// Minutes you added or took away yourself.
    @Binding var nudge: Int
    @ObservedObject var settings: AppSettings
    /// Splits a very long time into rounds with breaks.
    let split: (Int) -> Void
    @EnvironmentObject private var store: Store
    @ObservedObject private var clock = MinuteClock.shared
    @Environment(\.theme) private var theme

    static func minutes(_ f: PaceModel.Forecast, nudge: Int) -> Int { max(1, f.minutes + nudge) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let f = forecast {
                let m = Self.minutes(f, nudge: nudge)
                HStack(alignment: .center, spacing: 12) {
                    step("minus", -5, "Less time", id: "paceMinus").disabled(m <= 5)
                    VStack(spacing: 2) {
                        BigDuration(seconds: Double(m) * 60, size: 46).contentTransition(.numericText()).accessibilityIdentifier("paceTime")
                        Text(Lang.f("Done around %@", Fmt.time(clock.now.addingTimeInterval(Double(m) * 60)))).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    step("plus", 5, "More time", id: "pacePlus")
                }
                .environment(\.layoutDirection, .leftToRight)
                PaceRange(low: f.low, high: f.high, at: Double(m) * 60, tint: subject.color)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Lang.f("%@ slides, about %@ each", Fmt.num(f.slides), Fmt.clock(f.perSlide))).font(.system(size: 16, weight: .semibold))
                    Text(source(f)).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("paceSource")
                }
                if m > 180 {
                    let rounds = max(2, Int((Double(m) / Double(max(5, settings.countdownMinutes))).rounded(.up)))
                    HStack(spacing: 12) {
                        Text(Lang.f("That is long for one sitting. %@ rounds of %@ with breaks would do it too.", Fmt.num(rounds), Fmt.duration(Double(settings.countdownMinutes) * 60)))
                            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Button { split(rounds) } label: { Text("Use rounds").font(.subheadline.weight(.semibold)) }.buttonStyle(.bordered).tint(subject.color).accessibilityIdentifier("paceSplit")
                    }
                }
            } else {
                HStack(spacing: 14) {
                    Image(systemName: "number").font(.system(size: 20, weight: .bold)).foregroundStyle(subject.color)
                        .frame(width: 46, height: 46).background(Circle().fill(subject.color.opacity(0.16)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("How many slides?").font(.system(size: 17, weight: .semibold))
                        Text("Write the number beside the file above, and your time appears here.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("paceAsks")
            }
            let history = model.history(subject: subject.id)
            if history.count >= 3 {
                PaceChart(points: history, expected: forecast?.perSlide, tint: subject.color).frame(height: 116)
            }
            let learned = model.learned(subject: subject.id)
            if PaceModel.Level(learned) != .sharp { Learning(seconds: learned, tint: subject.color, subject: subject.name) }
            Toggle(isOn: $settings.paceGoesPast) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Go on if I'm not finished").font(.system(size: 16, weight: .medium))
                    Text(settings.paceGoesPast ? "The bell rings once, and the clock counts whatever you need beyond it." : "The clock stops at the bell.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .tint(subject.color)
            .accessibilityIdentifier("paceGoesPast")
        }
    }

    private func source(_ f: PaceModel.Forecast) -> String {
        guard f.seen > 0 else { return Lang.f("Nothing is written down for %@ yet, so this comes from your other subjects.", subject.name) }
        var t = Lang.f("From %@ and %@ slides of %@.", Fmt.duration(f.learned), Fmt.num(f.seen), subject.name)
        if let miss = store.forecastMiss(subjectID: subject.id) { t += " " + Lang.f("The last %@ times it was off by %@ on average.", Fmt.num(miss.count), "\(Int((miss.share * 100).rounded()))%") }
        return t
    }

    private func step(_ symbol: String, _ by: Int, _ label: LocalizedStringKey, id: String) -> some View {
        Button { withAnimation(.snappy(duration: 0.2)) { nudge += by } } label: { RoundIcon(symbol: symbol, size: 42, fill: subject.color.opacity(0.15), ink: subject.color) }
            .buttonStyle(.borderless).accessibilityLabel(Text(label)).accessibilityIdentifier(id)
    }
}

/// Where the time will most likely fall, and where the clock is set.
private struct PaceRange: View {
    let low: Double, high: Double, at: Double
    var tint: Color

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let span = max(1, high - low), from = min(low, at) - span * 0.35, to = max(high, at) + span * 0.35
                let x = { (s: Double) in CGFloat((s - from) / (to - from)) * g.size.width }
                Canvas { c, size in
                    // a scale of fine marks, denser in colour where the time will most likely be
                    let n = Int(size.width / 6)
                    for i in 0...max(1, n) {
                        let px = CGFloat(i) / CGFloat(max(1, n)) * size.width, s = from + Double(px / size.width) * (to - from)
                        let inside = s >= low && s <= high, tall = inside ? 16.0 : 9.0
                        var p = Path()
                        p.move(to: CGPoint(x: px, y: size.height - 2)); p.addLine(to: CGPoint(x: px, y: size.height - 2 - tall))
                        c.stroke(p, with: .color(inside ? tint : Color.primary.opacity(0.22)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    }
                    var needle = Path()
                    needle.move(to: CGPoint(x: x(at), y: size.height)); needle.addLine(to: CGPoint(x: x(at), y: 0))
                    c.stroke(needle, with: .color(.primary), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
            }
            .frame(height: 30)
            Text(Lang.f("Most likely between %@ and %@", Fmt.duration(low), Fmt.duration(high))).font(.subheadline).foregroundStyle(.secondary)
                .accessibilityIdentifier("paceRange")
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Minutes a slide, day after day. Lower is faster.
struct PaceChart: View {
    let points: [(date: Date, perSlide: Double)]
    var expected: Double? = nil
    var tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        let values = points.map(\.perSlide) + (expected.map { [$0] } ?? [])
        let top = (values.max() ?? 1) * 1.12, bottom = max(0, (values.min() ?? 0) * 0.80)
        VStack(alignment: .leading, spacing: 6) {
            Canvas { c, size in
                let y = { (v: Double) in CGFloat(1 - (v - bottom) / max(1, top - bottom)) * (size.height - 8) + 4 }
                let x = { (i: Int) in points.count > 1 ? 6 + CGFloat(i) / CGFloat(points.count - 1) * (size.width - 58) : size.width / 2 }
                if let e = expected {
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y(e))); line.addLine(to: CGPoint(x: size.width - 44, y: y(e)))
                    c.stroke(line, with: .color(.primary.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    c.draw(Text(verbatim: Fmt.clock(e)).font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(.primary), at: CGPoint(x: size.width - 2, y: y(e)), anchor: .trailing)
                }
                var way = Path()
                for i in points.indices {
                    let p = CGPoint(x: x(i), y: y(points[i].perSlide))
                    if i == 0 { way.move(to: p) } else {
                        let q = CGPoint(x: x(i - 1), y: y(points[i - 1].perSlide)), mid = (p.x + q.x) / 2
                        way.addCurve(to: p, control1: CGPoint(x: mid, y: q.y), control2: CGPoint(x: mid, y: p.y))
                    }
                }
                c.stroke(way, with: .color(tint.opacity(0.55)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                for i in points.indices {
                    let r: CGFloat = i == points.count - 1 ? 5 : 3.4
                    c.fill(Path(ellipseIn: CGRect(x: x(i) - r, y: y(points[i].perSlide) - r, width: r * 2, height: r * 2)), with: .color(tint))
                }
            }
            HStack {
                Text(points.first.map { Heat.formatter("dMMM").string(from: $0.date) } ?? "")
                Spacer()
                Text("Time per slide, day by day")
                Spacer()
                Text(points.last.map { Heat.formatter("dMMM").string(from: $0.date) } ?? "").padding(.trailing, 44)
            }
            .font(.footnote).foregroundStyle(.secondary)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Time per slide, day by day"))
        .accessibilityIdentifier("paceChart")
    }
}

/// How well it knows you in this subject: rough before 10 hours, exact from 20.
private struct Learning: View {
    let seconds: Double
    var tint: Color
    let subject: String

    var body: some View {
        let level = PaceModel.Level(seconds), goal = (level == .rough ? PaceModel.Level.hours.good : PaceModel.Level.hours.sharp) * 3600
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(0..<20, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Double(i) < seconds / 3600 ? tint : Color.primary.opacity(0.12)).frame(height: i == 9 || i == 19 ? 14 : 9)
                }
            }
            .frame(height: 14, alignment: .bottom)
            .environment(\.layoutDirection, .leftToRight)
            Text(level == .rough
                 ? Lang.f("It is still learning your pace in %@. After %@ more with the slides written down it becomes reliable; until then take it as a rough guess.", subject, Fmt.duration(max(60, goal - seconds)))
                 : Lang.f("Reliable. After %@ more it becomes exact.", Fmt.duration(max(60, goal - seconds))))
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("paceLearning")
        }
    }
}

/// On the study screen: where you are, one press after each slide. Leave it alone if you like; it only makes the end more exact.
struct SlideCounter: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    var tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 10) {
            if controller.slides > 0 {
                HStack(spacing: 14) {
                    Button { controller.count(to: controller.count - 1) } label: { RoundIcon(symbol: "minus", size: 44, fill: tint.opacity(0.15), ink: tint) }
                        .buttonStyle(.plain).disabled(controller.count == 0).opacity(controller.count == 0 ? 0.4 : 1)
                        .accessibilityLabel(Text("One slide back")).accessibilityIdentifier("countMinus")
                    VStack(spacing: 0) {
                        (Text(verbatim: Fmt.num(controller.count)).font(theme.numberFont(30)) + Text(verbatim: " / \(Fmt.num(controller.slides))").font(theme.numberFont(19)).foregroundStyle(.secondary))
                            .contentTransition(.numericText()).lineLimit(1)
                            .accessibilityIdentifier("countLabel")
                        Text("slides done").font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minWidth: 116)
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.snappy(duration: 0.2)) { controller.count(to: controller.count + 1) }
                    } label: { RoundIcon(symbol: "plus", size: 54, fill: tint, ink: .white) }
                        .buttonStyle(PressScaleStyle()).disabled(controller.count >= controller.slides).opacity(controller.count >= controller.slides ? 0.4 : 1)
                        .accessibilityLabel(Text("One slide done")).accessibilityIdentifier("countPlus")
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(CardBackground(radius: min(36, theme.radius * 2)))
                .environment(\.layoutDirection, .leftToRight)
            }
            Text(line).font(.subheadline.weight(.medium)).foregroundStyle(engine.isPast ? ChallengesPanel.gold : .secondary).multilineTextAlignment(.center)
                .accessibilityIdentifier("paceLine")
        }
    }

    private var line: String {
        if engine.isComplete { return Self.verdict(engine) }
        if engine.isPast { return Lang.f("%@ were expected. The clock goes on until you stop.", Fmt.duration(engine.target)) }
        guard let at = engine.ringsAt else { return Lang.t("The bell waits while you pause") }
        return Lang.f(controller.count > 0 ? "At today's pace you are done around %@" : "Done around %@", Fmt.time(at))
    }

    /// How it went, against what was expected.
    @MainActor static func verdict(_ engine: SessionEngine) -> String {
        let gap = (engine.expected ?? engine.target) - engine.activeSeconds
        if abs(gap) < 60 { return Lang.t("Right on time.") }
        return gap > 0 ? Lang.f("%@ faster than expected.", Fmt.duration(gap)) : Lang.f("%@ longer than expected. Next time it will know better.", Fmt.duration(-gap))
    }
}

/// On every other clock: how many slides are behind you, if you want to say it. With a file, without one, or with several: the one that is on.
struct SlideStepper: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    var tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        let n = controller.counted, all = controller.slides
        HStack(spacing: 9) {
            Button { controller.tally(to: n - 1) } label: { RoundIcon(symbol: "minus", size: 36, fill: tint.opacity(0.15), ink: tint) }
                .buttonStyle(.plain).disabled(n == 0).opacity(n == 0 ? 0.4 : 1)
                .accessibilityLabel(Text("One slide back")).accessibilityIdentifier("countMinus")
            VStack(spacing: 0) {
                (Text(verbatim: Fmt.num(n)).font(theme.numberFont(21)) + Text(verbatim: all > 0 ? " / \(Fmt.num(all))" : "").font(theme.numberFont(14)).foregroundStyle(.secondary))
                    .contentTransition(.numericText()).lineLimit(1)
                    .accessibilityIdentifier("countLabel")
                Text(hint(n, of: all)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .accessibilityIdentifier("countHint")
            }
            .frame(minWidth: 76)
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.snappy(duration: 0.2)) { controller.tally(to: n + 1) }
            } label: { RoundIcon(symbol: "plus", size: 40, fill: tint, ink: .white) }
                .buttonStyle(PressScaleStyle()).disabled(all > 0 && n >= all).opacity(all > 0 && n >= all ? 0.4 : 1)
                .accessibilityLabel(Text("One slide done")).accessibilityIdentifier("countPlus")
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// What one of them takes, as soon as there is something to go by.
    private func hint(_ n: Int, of all: Int) -> String {
        n > 0 && controller.secondsHere >= 60 ? Lang.f("about %@ each", Fmt.clock(controller.secondsHere / Double(n))) : Lang.t(all > 0 ? "slides done" : "slides")
    }
}

/// The picture of a subject: the one that suits its name, or one you choose.
struct SubjectPicturePicker: View {
    let name: String
    @Binding var icon: String?
    var tint: Color

    var body: some View {
        let all = Art.forSubjects.filter(Art.has)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 8)], spacing: 8) {
            tile(nil, Art.subject(name))
            ForEach(all, id: \.self) { n in tile(n, n) }
        }
        .padding(.vertical, 6)
    }

    private func tile(_ value: String?, _ picture: String) -> some View {
        let on = icon == value
        return Button { icon = value } label: {
            ArtIcon(name: picture, size: 40).frame(maxWidth: .infinity, minHeight: 58)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? tint.opacity(0.24) : Color.primary.opacity(0.05)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? tint : .clear, lineWidth: 2))
                .overlay(alignment: .bottomTrailing) { if value == nil { Text("Auto").font(.system(size: 10, weight: .bold)).padding(.horizontal, 5).padding(.vertical, 2).background(Capsule().fill(tint)).foregroundStyle(.white).padding(3) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: value ?? Lang.t("Automatic")))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("subjectPicture-\(value ?? "auto")")
    }
}
