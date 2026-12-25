import SwiftUI

/// The days as lines of time: when you studied, in the colours of your subjects, and where you stopped.
struct DayStrips: View {
    struct Piece: Hashable { var from: Double; var to: Double; var color: Color; var kind: Kind }
    enum Kind: Hashable { case study, lost, needed, unsaid }
    struct Day: Identifiable { var date: Date; var pieces: [Piece]; var id: Date { date } }

    let days: [Day]
    /// Hours of the day that are shown.
    let hours: ClosedRange<Int>
    var line: CGFloat = 20
    var ink: Color = .primary
    var showsStops = true

    static let lost = Color(red: 0.96, green: 0.42, blue: 0.36)
    static let needed = Color(red: 0.93, green: 0.71, blue: 0.29)

    /// Cuts the sessions of these days into pieces.
    @MainActor static func days(_ interval: DateInterval, sessions: [StudySession], store: Store) -> (days: [Day], hours: ClosedRange<Int>) {
        let cal = AppCalendar.current
        var out: [Date: [Piece]] = [:], first = 24.0, last = 0.0
        func add(_ span: DateInterval, _ color: Color, _ kind: Kind) {
            var t = max(span.start, interval.start)
            while t < min(span.end, interval.end), let day = cal.dateInterval(of: .day, for: t) {
                let end = min(day.end, span.end, interval.end)
                let a = t.timeIntervalSince(day.start) / 3600, b = end.timeIntervalSince(day.start) / 3600
                out[day.start, default: []].append(Piece(from: a, to: b, color: color, kind: kind))
                first = min(first, a); last = max(last, b)
                t = end
            }
        }
        for s in sessions where s.startedAt < interval.end && s.endedAt > interval.start {
            for span in s.spans { add(span, Palette.color(store.colorIndex(for: s.subjectID)), .study) }
            for p in s.pauses ?? [] where p.seconds >= 30 {
                let r = PauseReason.read(p.reason)
                add(DateInterval(start: p.start, end: p.end), r == nil ? .gray : r!.lost ? lost : needed, r == nil ? .unsaid : r!.lost ? .lost : .needed)
            }
        }
        var days: [Day] = [], d = cal.startOfDay(for: interval.start)
        while d < interval.end, days.count < 40 {
            days.append(Day(date: d, pieces: out[d] ?? []))
            d = cal.date(byAdding: .day, value: 1, to: d) ?? interval.end
        }
        guard first < last else { return (days, 8...20) }
        // whole hours, at least six of them
        var lo = Int(first), hi = min(24, Int(last.rounded(.up)))
        while hi - lo < 6 { if hi < 24 { hi += 1 } else { lo -= 1 } }
        return (days, lo...hi)
    }

    var body: some View {
        let label: CGFloat = days.count > 1 ? 58 : 0, step = hours.count > 13 ? 3 : hours.count > 7 ? 2 : 1
        VStack(spacing: 5) {
            ForEach(days) { d in
                HStack(spacing: 0) {
                    if days.count > 1 {
                        Text(verbatim: Heat.formatter(days.count > 8 ? "dMMM" : "EEE").string(from: d.date)).font(.system(size: min(13, line * 0.68), weight: .medium)).foregroundStyle(ink.opacity(0.62)).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(width: label, alignment: .leading)
                    }
                    Canvas { c, size in draw(d, &c, size, step: step) }.frame(height: line)
                }
            }
            HStack(spacing: 0) {
                Color.clear.frame(width: label, height: 1)
                GeometryReader { g in
                    ForEach(Array(stride(from: hours.lowerBound, through: hours.upperBound, by: step)), id: \.self) { h in
                        Text(verbatim: h == 24 ? "0" : "\(h)").font(.system(size: 12).monospacedDigit()).foregroundStyle(ink.opacity(0.55)).fixedSize()
                            .position(x: x(Double(h), g.size.width), y: 8)
                    }
                }
                .frame(height: 16)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
    }

    private func x(_ h: Double, _ width: CGFloat) -> CGFloat { CGFloat((h - Double(hours.lowerBound)) / Double(max(1, hours.upperBound - hours.lowerBound))) * width }

    private func draw(_ d: Day, _ c: inout GraphicsContext, _ size: CGSize, step: Int) {
        let r = min(5, size.height * 0.28)
        c.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r), with: .color(ink.opacity(0.06)))
        for h in stride(from: hours.lowerBound + step, to: hours.upperBound, by: step) {
            c.fill(Path(CGRect(x: x(Double(h), size.width) - 0.5, y: 0, width: 1, height: size.height)), with: .color(ink.opacity(0.08)))
        }
        for p in d.pieces {
            let a = x(p.from, size.width), b = x(p.to, size.width)
            if p.kind == .study {
                c.fill(Path(roundedRect: CGRect(x: a, y: 0, width: max(1.5, b - a), height: size.height), cornerRadius: min(r, (b - a) / 2)), with: .color(p.color))
            } else if showsStops {
                // a stop is a thin bridge between two blocks
                let w = max(2, b - a), box = CGRect(x: a, y: size.height * 0.34, width: w, height: size.height * 0.32)
                c.fill(Path(roundedRect: box, cornerRadius: min(3, w / 2)), with: .color(p.kind == .unsaid ? ink.opacity(0.34) : p.color))
            }
        }
    }
}

/// Where the time goes when the clock stands still.
struct StopsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @State private var range: StatsRange
    @State private var more = false

    init(range: StatsRange = .week) { _range = State(initialValue: range) }

    private func before(_ i: DateInterval?) -> DateInterval? {
        guard let i, range != .all else { return nil }
        let cal = AppCalendar.current
        guard let start = cal.date(byAdding: range == .today ? .day : range == .week ? .weekOfYear : .month, value: -1, to: i.start) else { return nil }
        // the same stretch of the period before: Monday to Wednesday against Monday to Wednesday
        return DateInterval(start: start, end: min(i.start, start.addingTimeInterval(max(3600, Date().timeIntervalSince(i.start)))))
    }

    var body: some View {
        let interval = range.interval(), sessions = store.sessions(in: interval), now = StopInsight(sessions: sessions)
        let last = before(interval).map { StopInsight(sessions: store.sessions(in: $0)) }
        GeometryReader { geo in
            let wide = geo.size.width >= 860
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Range", selection: $range) { ForEach(StatsRange.allCases) { r in Text(r.title).tag(r) } }
                        .pickerStyle(.segmented).frame(maxWidth: 520).accessibilityIdentifier("stopsRange")
                    headline(now, last)
                    if now.stops.isEmpty { empty(sessions) } else {
                        if range != .all, let interval { strips(interval, sessions) }
                        let columns = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 20)) : AnyLayout(VStackLayout(spacing: 20))
                        columns {
                            reasons(now)
                            VStack(spacing: 20) { hours(now); subjects(now) }
                        }
                        advice(now)
                        list(now)
                    }
                }
                .padding(.horizontal, wide ? 28 : 16).padding(.vertical, 16)
            }
        }
        .background(WorldBackdrop(style: .quiet).ignoresSafeArea())
        .navigationTitle(Text("Where the time goes"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: The numbers

    private func headline(_ n: StopInsight, _ last: StopInsight?) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 18) {
                    ArtIcon(name: "hourglass", size: 58)
                    VStack(alignment: .leading, spacing: 0) {
                        BigDuration(seconds: n.stopped, size: 46).accessibilityIdentifier("stopsTotal")
                        Text(n.count == 1 ? Lang.t("One stop, while you were studying") : Lang.f("%@ stops, while you were studying", Fmt.num(n.count))).font(.subheadline).foregroundStyle(.secondary)
                            .accessibilityIdentifier("stopsCount")
                    }
                    Spacer(minLength: 0)
                }
                HStack(alignment: .top, spacing: 14) {
                    Metric(title: "For each hour studied", value: Fmt.duration(n.perHour * 60), id: "stopsPerHour")
                    Metric(title: "One stop takes", value: n.count > 0 ? Fmt.duration(max(60, n.average)) : "–")
                    Metric(title: "Longest stop", value: n.longest.map { Fmt.duration($0.pause.seconds) } ?? "–")
                    Metric(title: "Longest without a stop", value: Fmt.duration(n.longestRun), id: "stopsLongestRun")
                }
                if let last, last.studied >= 3600, n.studied >= 1800 {
                    let gap = n.perHour - last.perHour
                    Label(abs(gap) < 0.75 ? Lang.t("The same as before.") : Lang.f(gap < 0 ? "%@ less for each hour than before. Good." : "%@ more for each hour than before.", Fmt.duration(max(1, abs(gap).rounded()) * 60)),
                          systemImage: abs(gap) < 0.75 ? "equal.circle.fill" : gap < 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(gap < 0.75 ? Palette.under : DayStrips.needed)
                        .accessibilityIdentifier("stopsChange")
                }
            }
        }
    }

    private func empty(_ sessions: [StudySession]) -> some View {
        Card {
            HStack(spacing: 16) {
                ArtIcon(name: sessions.isEmpty ? "sprout" : "medal", size: 50)
                VStack(alignment: .leading, spacing: 4) {
                    Text(sessions.contains { $0.knowsStops } ? "Not a single stop." : "Nothing here yet.").font(.headline)
                    Text("From now on every stop is counted: how long it was, when it came, and what it was for if you say it.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("stopsEmpty")
        }
    }

    // MARK: The days

    private func strips(_ interval: DateInterval, _ sessions: [StudySession]) -> some View {
        let cut = DateInterval(start: interval.start, end: min(interval.end, AppCalendar.current.dateInterval(of: .day, for: Date())!.end))
        let d = DayStrips.days(cut, sessions: sessions, store: store)
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                PanelTitle(title: range == .today ? "Your day" : "Your days") { EmptyView() }
                DayStrips(days: d.days, hours: d.hours, line: range == .today ? 46 : range == .week ? 26 : 15).accessibilityIdentifier("stopsDays")
                FlowLayout(spacing: 16) {
                    key(DayStrips.lost, "Slipped away"); key(DayStrips.needed, "Needed"); key(Color.primary.opacity(0.34), "Not said")
                }
            }
        }
    }
    private func key(_ c: Color, _ t: LocalizedStringKey) -> some View {
        HStack(spacing: 7) { Capsule().fill(c).frame(width: 18, height: 6); Text(t).font(.footnote).foregroundStyle(.secondary) }
    }

    // MARK: What for

    private func reasons(_ n: StopInsight) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(title: "What for") { EmptyView() }
                Balance(lost: n.lost, needed: n.needed, unsaid: n.unsaid)
                let top = n.groups.map(\.seconds).max() ?? 1
                ForEach(n.groups) { g in
                    let c = g.reason == nil ? Color.primary.opacity(0.34) : g.reason!.lost ? DayStrips.lost : DayStrips.needed
                    HStack(spacing: 13) {
                        Image(systemName: g.reason?.symbol ?? "questionmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(g.reason == nil ? Color.secondary : c).frame(width: 30)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(g.reason?.title ?? Lang.t("Not said")).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                                Spacer(minLength: 8)
                                Text(Fmt.duration(max(60, g.seconds))).font(.system(size: 16, weight: .semibold).monospacedDigit())
                            }
                            GeometryReader { r in Capsule().fill(c.opacity(0.18)).overlay(alignment: .leading) { Capsule().fill(c).frame(width: max(5, r.size.width * g.seconds / max(1, top))) } }.frame(height: 5)
                            Text(g.count == 1 ? Lang.t("once") : Lang.f("%@ times, %@ each", Fmt.num(g.count), Fmt.duration(max(60, g.seconds / Double(g.count))))).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("stopsReason-\(g.reason?.name ?? "none")")
                }
            }
        }
    }

    // MARK: When

    private func hours(_ n: StopInsight) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                PanelTitle(title: "When") { EmptyView() }
                HourBars(hours: n.hours, mark: n.worstHours?.from, tint: DayStrips.needed).frame(height: 96)
                Text(n.worstHours.map { Lang.f("Most of it falls between %@ and %@.", "\($0.from):00", "\(($0.from + 3) % 24):00") } ?? Lang.t("Spread over the day, without one weak hour.")).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func subjects(_ n: StopInsight) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                PanelTitle(title: "In which subject") { EmptyView() }
                ForEach(n.subjects.filter { $0.stopped >= 30 }.prefix(6)) { r in
                    let s = store.subject(r.id)
                    HStack(spacing: 12) {
                        ArtIcon(name: s.map { Art.subject($0) } ?? "books", size: 30)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: r.name).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                            Text(Lang.f("%@ for each hour studied", Fmt.duration(max(60, r.perHour * 60)))).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text(Fmt.duration(max(60, r.stopped))).font(.system(size: 16, weight: .semibold).monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: What to make of it

    private struct Tip: Identifiable { var picture: String; var text: String; var button: String?; var id: String; var action: (() -> Void)? }

    private func tips(_ n: StopInsight) -> [Tip] {
        var l: [Tip] = []
        if let usual = n.usualRun, let round = n.goodRound {
            let set = settings.pomodoroOn && settings.countdownMinutes == round
            l.append(Tip(picture: "alarm", text: Lang.f("You usually stop after %@. A round of %@ with a planned break ends just before that.", Fmt.duration(usual), Fmt.duration(Double(round) * 60)),
                         button: set ? nil : Lang.f("Make my rounds %@", Fmt.duration(Double(round) * 60)), id: "round") {
                settings.countdownMinutes = round
                settings.pomodoroOn = true
            })
        }
        if n.lost >= 600 {
            // what that time would have been worth
            let main = store.totals(in: range.interval()).first.flatMap { store.subject($0.id) }
            let per = main.map { exp(store.paceModel.pace(subject: $0.id, fallback: Double($0.secondsPerSlide)).log) } ?? 90
            let slides = Int(n.lost / max(10, per)), top = n.groups.first { $0.reason?.lost == true }
            l.append(Tip(picture: "magnifier", text: Lang.f("%@ slipped away, most of it on: %@. That is about %@ slides of %@ at your pace.", Fmt.duration(n.lost), top?.reason?.title ?? "", Fmt.num(slides), main?.name ?? ""), button: nil, id: "lost"))
        }
        if n.unsaid > n.stopped * 0.4, n.count >= 4 {
            l.append(Tip(picture: "quill", text: Lang.t("Most stops have no reason yet. One tap when you are back is enough, and this page becomes exact."), button: nil, id: "unsaid"))
        }
        return l
    }

    @ViewBuilder private func advice(_ n: StopInsight) -> some View {
        let l = tips(n)
        if !l.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 16) {
                    PanelTitle(title: "What to make of it") { EmptyView() }
                    ForEach(l) { t in
                        HStack(alignment: .center, spacing: 14) {
                            ArtIcon(name: t.picture, size: 40)
                            Text(verbatim: t.text).font(.system(size: 16)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                            if let b = t.button, let a = t.action {
                                Button { withAnimation(.snappy) { a() } } label: { Text(verbatim: b).font(.subheadline.weight(.semibold)) }.buttonStyle(.bordered).accessibilityIdentifier("stopsTip-\(t.id)")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: One by one

    private func list(_ n: StopInsight) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                PanelTitle(title: "One by one") {
                    if n.stops.count > 12 { Button { withAnimation(.snappy) { more.toggle() } } label: { Text(more ? Lang.t("Show less") : Lang.f("Show all %@", Fmt.num(n.stops.count))).font(.subheadline.weight(.semibold)) }.buttonStyle(.borderless).accessibilityIdentifier("stopsAll") }
                }
                .padding(.bottom, 6)
                ForEach(more ? Array(n.stops.prefix(200)) : Array(n.stops.prefix(12))) { s in
                    let r = PauseReason.read(s.pause.reason)
                    HStack(spacing: 12) {
                        Text(verbatim: range == .today ? Fmt.time(s.pause.start) : Heat.formatter("dMMM").string(from: s.pause.start) + "  " + Fmt.time(s.pause.start)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).frame(width: range == .today ? 48 : 116, alignment: .leading)
                        Image(systemName: r?.symbol ?? "questionmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(r == nil ? Color.secondary : r!.lost ? DayStrips.lost : DayStrips.needed).frame(width: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r?.title ?? Lang.t("Not said")).font(.system(size: 15, weight: .medium)).lineLimit(1)
                            Text(verbatim: Lang.line([s.subjectName, s.file].filter { !$0.isEmpty })).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text(s.pause.seconds < 60 ? Fmt.clock(s.pause.seconds) : Fmt.duration(s.pause.seconds)).font(.system(size: 15, weight: .semibold).monospacedDigit())
                    }
                    .padding(.vertical, 7)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("stopRow")
                    Divider().opacity(0.6)
                }
            }
        }
    }
}

/// Lost, needed and unsaid time as one line.
struct Balance: View {
    let lost: Double, needed: Double, unsaid: Double
    var body: some View {
        let all = max(1, lost + needed + unsaid)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                HStack(spacing: 3) {
                    part(lost, DayStrips.lost, all, g.size.width); part(needed, DayStrips.needed, all, g.size.width); part(unsaid, Color.primary.opacity(0.28), all, g.size.width)
                }
            }
            .frame(height: 14)
            .environment(\.layoutDirection, .leftToRight)
            FlowLayout(spacing: 16) {
                word(lost, "Slipped away", DayStrips.lost); word(needed, "Needed", DayStrips.needed); word(unsaid, "Not said", .secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("stopsBalance")
    }
    @ViewBuilder private func part(_ v: Double, _ c: Color, _ all: Double, _ w: CGFloat) -> some View {
        if v / all > 0.005 { RoundedRectangle(cornerRadius: 4, style: .continuous).fill(c).frame(width: max(4, (w - 6) * v / all)) }
    }
    @ViewBuilder private func word(_ v: Double, _ t: LocalizedStringKey, _ c: Color) -> some View {
        if v >= 1 { (Text(t).foregroundStyle(c) + Text(verbatim: "  " + Fmt.duration(max(60, v))).fontWeight(.semibold)).font(.subheadline.monospacedDigit()) }
    }
}

/// Twenty-four hours as bars; three of them can be marked.
struct HourBars: View {
    let hours: [Double]
    var mark: Int?
    var tint: Color
    var ink: Color = .primary
    var body: some View {
        Canvas { c, size in
            let top = max(1, hours.max() ?? 1), w = size.width / 24, floor = size.height - 18
            for h in 0..<24 {
                let on = mark.map { m in (0..<3).contains((h - m + 24) % 24) } ?? true, tall = max(2, CGFloat(hours[h] / top) * (floor - 2))
                let box = CGRect(x: CGFloat(h) * w + w * 0.16, y: floor - tall, width: w * 0.68, height: tall)
                c.fill(Path(roundedRect: box, cornerRadius: min(4, w * 0.2)), with: .color(hours[h] > 0 ? tint.opacity(on ? 1 : 0.42) : ink.opacity(0.10)))
                if h % 6 == 0 { c.draw(Text(verbatim: "\(h)").font(.system(size: 12).monospacedDigit()).foregroundStyle(ink.opacity(0.55)), at: CGPoint(x: CGFloat(h) * w + w / 2, y: size.height - 6)) }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}
