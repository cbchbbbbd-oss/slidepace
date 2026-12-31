import SwiftUI

/// The pale line is what he had by that hour then. The strong one is now.
struct YearAgoCard: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var picked: QuestSpan?

    var body: some View {
        let now = Date(), all = store.yearAgo(now: now)
        if let first = all.first(where: { $0.then >= 10 }) {
            let x = all.first { $0.span == picked } ?? first
            let run = Race(x, now: now, hours: store.earnedHours())
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { title(x).fixedSize(); Spacer(minLength: 0); picker(x.span).frame(width: 212) }
                        VStack(alignment: .leading, spacing: 10) { title(x); picker(x.span) }
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .bottom, spacing: 20) { gap(x, run).fixedSize(); Spacer(minLength: 0); totals(x).fixedSize() }
                        VStack(alignment: .leading, spacing: 10) { gap(x, run); totals(x) }
                    }
                    if x.then >= 10 {
                        chart(run, span: x.span).accessibilityLabel(Text(words(x, run)))
                        Divider()
                        footer(x)
                    }
                }
            }
            .animation(.snappy, value: x.span)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("yearAgo")
        }
    }

    private func title(_ x: Store.YearAgo) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("You, a year ago").font(theme.titleFont(20))
            Text(verbatim: when(x)).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func when(_ x: Store.YearAgo) -> String {
        switch x.span {
        case .day: return Heat.formatter("EEEEdMMMMy").string(from: x.from)
        case .week:
            let end = AppCalendar.current.date(byAdding: .day, value: 6, to: x.from)!
            return Heat.formatter("dMMM").string(from: x.from) + " – " + Heat.formatter("dMMMy").string(from: end)
        case .month: return Heat.formatter("MMMMy").string(from: x.from)
        }
    }

    private func picker(_ span: QuestSpan) -> some View {
        Picker(selection: Binding(get: { span }, set: { picked = $0 })) {
            Text("Day").tag(QuestSpan.day)
            Text("Week").tag(QuestSpan.week)
            Text("Month").tag(QuestSpan.month)
        } label: { Text("You, a year ago") }
        .pickerStyle(.segmented).accessibilityIdentifier("agoSpan")
    }

    private func words(_ x: Store.YearAgo, _ run: Race) -> String {
        if x.then < 10 { return Lang.t("Nothing is written down for that time.") }
        if x.won { return Lang.t("You are past yourself of a year ago.") }
        if run.gap == 0 { return Lang.t("Side by side") }
        return Lang.f(run.gap > 0 ? "%@ ahead" : "%@ behind", Fmt.duration(abs(run.gap) * 60))
    }

    private func gap(_ x: Store.YearAgo, _ run: Race) -> some View {
        let color: Color = x.then < 10 ? .secondary : run.gap >= 0 || x.won ? Palette.under : .primary
        return VStack(alignment: .leading, spacing: 4) {
            Text(words(x, run)).font(theme.titleFont(x.then < 10 ? 17 : 27)).monospacedDigit()
                .foregroundStyle(color).accessibilityIdentifier("agoGap")
            if x.then >= 10, !x.won {
                Text(Lang.f("By this time you had %@.", Fmt.duration(run.by * 60)))
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
    }

    private func totals(_ x: Store.YearAgo) -> some View {
        HStack(spacing: 24) {
            total("Now", Fmt.duration(Double(x.now) * 60), theme.accent, "agoNow")
            total("Then", x.then < 10 ? "–" : Fmt.duration(Double(x.then) * 60), .secondary, "agoThen")
        }
    }

    private func total(_ label: LocalizedStringKey, _ time: String, _ color: Color, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 7) {
                Capsule().fill(color).frame(width: 14, height: 3)
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            Text(time).font(theme.numberFont(17)).accessibilityIdentifier(id)
        }
    }

    // MARK: The two lines

    private struct Race {
        let start: Date
        let n: Double
        let then: [Double]
        let now: [Double]
        let at: Double
        let by: Double
        let gap: Double
        let marks: [Int]

        init(_ x: Store.YearAgo, now date: Date, hours: [Date: Double]) {
            func climb(_ start: Date, _ end: Date) -> [Double] {
                var out = [0.0], sum = 0.0, h = start
                while h < end {
                    sum += (hours[h] ?? 0) / 60
                    out.append(sum)
                    h = h.addingTimeInterval(3600)
                }
                return out
            }
            let r = x.span.range(at: date)
            start = r.start
            let length = (r.duration / 3600).rounded()
            n = length
            then = climb(x.from, x.span.range(at: x.from).end)
            now = climb(start, min(x.over, date))
            at = min(length, date.timeIntervalSince(start) / 3600)
            let i = min(then.count - 1, Int(at))
            by = then[i] + (then[min(then.count - 1, i + 1)] - then[i]) * min(1, at - Double(i))
            gap = floor(Double(x.now) - by + 0.5)
            switch x.span {
            case .day: marks = [6, 12, 18]
            case .week: marks = (1...6).map { $0 * 24 }
            case .month: marks = [7, 14, 21, 28].map { $0 * 24 }.filter { Double($0) < length }
            }
        }

        func label(_ h: Int, span: QuestSpan) -> String {
            switch span {
            case .day: return String(format: "%02d", h)
            case .week: return Heat.formatter("EEE").string(from: AppCalendar.current.date(byAdding: .day, value: h / 24, to: start)!)
            case .month: return Fmt.num(h / 24)
            }
        }
    }

    private func chart(_ run: Race, span: QuestSpan) -> some View {
        let flip = Lang.isArabic, accent = theme.accent, sheet = theme.cardColor
        let top = max(60, run.then.last ?? 0, run.now.last ?? 0) * 1.06
        return Canvas { context, size in
            func point(_ hour: Double, _ value: Double) -> CGPoint {
                let fraction = hour / run.n
                return CGPoint(x: (flip ? 1 - fraction : fraction) * size.width, y: 146 - value / top * 136)
            }
            func line(_ values: [Double], last: Double? = nil) -> Path {
                var path = Path()
                path.move(to: point(0, 0))
                for i in values.indices.dropFirst() {
                    let h = i == values.count - 1 ? last ?? Double(i) : Double(i)
                    path.addLine(to: point(h, values[i]))
                }
                return path
            }
            for h in run.marks {
                let x = point(Double(h), 0).x
                context.fill(Path(CGRect(x: x, y: 0, width: 1, height: 150)), with: .color(.primary.opacity(0.10)))
                let text = Text(verbatim: run.label(h, span: span)).font(.caption2.monospacedDigit()).foregroundColor(.secondary)
                context.draw(text, at: CGPoint(x: x, y: 164))
            }
            let then = line(run.then)
            var shade = then
            shade.addLine(to: CGPoint(x: point(run.n, 0).x, y: 150))
            shade.addLine(to: CGPoint(x: point(0, 0).x, y: 150))
            shade.closeSubpath()
            context.fill(shade, with: .color(.secondary.opacity(0.08)))
            context.stroke(then, with: .color(.secondary), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            context.stroke(line(run.now, last: run.at), with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            for (value, color) in [(run.by, Color.secondary), (run.now.last ?? 0, accent)] {
                let p = point(run.at, value)
                let dot = Path(ellipseIn: CGRect(x: p.x - 5.5, y: p.y - 5.5, width: 11, height: 11))
                context.stroke(dot, with: .color(sheet), lineWidth: 6)
                context.fill(dot, with: .color(color))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: 173)
        .accessibilityElement(children: .ignore)
    }

    private func footer(_ x: Store.YearAgo) -> some View {
        let prize = Fmt.num(x.span == .day ? 5 : x.span == .week ? 25 : 60)
        let left = max(0, x.then + 1 - x.now), time = Fmt.duration(Double(left) * 60)
        return HStack(spacing: 12) {
            if x.won {
                Image(systemName: "checkmark").foregroundStyle(Palette.under)
                Text(Lang.f("Won. The kingdom has its %@ coins.", prize))
            } else if x.taken {
                Image(systemName: "flag.fill").foregroundStyle(theme.accent)
                Text(Lang.f(taken(x.span), time)).foregroundStyle(.secondary)
            } else {
                Text(left < 1 ? Lang.f("You are past it already. %@ coins wait for you.", prize) : Lang.f("%@ to beat it, and %@ coins for the kingdom", time, prize))
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button {
                    withAnimation(.snappy) { _ = store.takeOn(x.span) }
                } label: {
                    Label("Me against me", systemImage: "flag.fill")
                }
                .buttonStyle(.borderedProminent).tint(theme.accent).accessibilityIdentifier("agoTake")
            }
        }
        .font(.subheadline.monospacedDigit())
    }

    private func taken(_ span: QuestSpan) -> String {
        switch span {
        case .day: return "It is in today's challenges. %@ left."
        case .week: return "It is in this week's challenges. %@ left."
        case .month: return "It is in the challenges of the month. %@ left."
        }
    }
}
