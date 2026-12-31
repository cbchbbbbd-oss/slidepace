import SwiftUI

// The heatmap on the home page: the time he wants to see, one subject or all, in the colour of the world or each day in the colour of its subject.
// The laptop shows the same (windows/src/ui/heatcard.jsx), and what is chosen on one is chosen on the other.

extension HeatSpan {
    var title: String {
        switch self {
        case .day: return Lang.t("Day")
        case .week: return Lang.t("Week")
        case .month: return Lang.t("Month")
        case .quarter: return Lang.t("3 months")
        case .year: return Lang.t("Year")
        case .custom: return Lang.t("My dates")
        }
    }
}

/// What is shown, and how each day is coloured.
@MainActor
struct HomeHeat {
    let span: HeatSpan
    /// One subject, or all of them.
    let subject: Subject?
    let bySubject: Bool
    let days: [Date: Double]
    let range: DateInterval
    let goal: Double
    /// How many lectures wait on each day still to come.
    let load: [Date: Int]
    private let tops: [Date: Color]
    private let base: Color

    init(store: Store, settings: AppSettings, now: Date = Date()) {
        span = settings.heatSpan
        subject = UUID(uuidString: settings.heatSubject).flatMap { store.subject($0) }
        bySubject = settings.heatBySubject && subject == nil
        days = store.daySeconds(subjectID: subject?.id)
        load = store.comingLectures(after: now, subjectID: subject?.id)
        range = settings.heatSpan.range(now: now, from: settings.heatFrom, to: settings.heatTo)
        goal = subject == nil ? settings.dailyGoalSeconds : min(3 * 3600, settings.dailyGoalSeconds)
        base = subject?.color ?? settings.heatColor
        tops = bySubject ? store.dayTops().mapValues { Palette.color(store.colorIndex(for: $0)) } : [:]
    }

    func paint(_ day: Date, _ v: Double, full: Double? = nil, color: Color? = nil) -> Color {
        guard v >= 60 else { return Color.primary.opacity(0.07) }
        let low = bySubject ? 0.46 : 0.28
        return (color ?? tops[day] ?? base).opacity(low + (1 - low) * min(1, v / (full ?? goal)))
    }
    /// White is read better on it.
    func isStrong(_ v: Double) -> Bool { v / goal > (bySubject ? 0.3 : 0.55) }

    var dayCount: Int { Int((range.duration / 86400).rounded()) }
    /// The first day of every month in it.
    var months: [Date] {
        let cal = AppCalendar.current
        var out: [Date] = [], m = cal.dateInterval(of: .month, for: range.start)!.start
        while m < range.end { out.append(m); m = cal.date(byAdding: .month, value: 1, to: m)! }
        return out
    }
    var title: String {
        let cal = AppCalendar.current
        switch span {
        case .day: return Lang.t("Today")
        case .week: return Lang.t("This week")
        case .month: return Heat.formatter("MMMMyyyy").string(from: range.start)
        case .quarter: return Lang.t("The last 3 months")
        case .year: return Lang.t("Your year")
        case .custom:
            let f = Heat.formatter("dMMM")
            return "\(f.string(from: range.start)) – \(f.string(from: cal.date(byAdding: .day, value: -1, to: range.end)!))"
        }
    }

    enum Look { case hours, week, month, months, weeks }
    var look: Look {
        switch span {
        case .day: return .hours
        case .week: return .week
        case .month: return .month
        case .quarter: return .months
        case .year: return .weeks
        case .custom: return dayCount == 1 ? .hours : months.count == 1 ? .month : months.count <= 3 ? .months : .weeks
        }
    }
}

// MARK: The choices

/// Edit the home card only from the detail screen.
struct HeatTools: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    private var subject: Subject? { UUID(uuidString: settings.heatSubject).flatMap { store.subject($0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Show", selection: Binding(get: { settings.heatSpan }, set: choose)) {
                ForEach(HeatSpan.allCases) { s in Text(verbatim: s.title).tag(s) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("heatSpan")
            HStack(spacing: 10) {
                subjectMenu
                if subject == nil {
                    Picker("Colour", selection: $settings.heatBySubject) {
                        Text("Theme colour").tag(false)
                        Text("Subject colours").tag(true)
                    }
                    .pickerStyle(.segmented).frame(maxWidth: 280)
                    .accessibilityIdentifier("heatTint")
                }
                Spacer(minLength: 0)
            }
            if settings.heatSpan == .custom {
                HStack(spacing: 10) {
                    Text("From").font(.subheadline).foregroundStyle(.secondary)
                    DatePicker("From", selection: day(\.heatFrom, start: true), in: ...Date(), displayedComponents: .date).labelsHidden().accessibilityIdentifier("heatFrom")
                    Text("to").font(.subheadline).foregroundStyle(.secondary)
                    DatePicker("to", selection: day(\.heatTo, start: false), in: ...Date(), displayedComponents: .date).labelsHidden().accessibilityIdentifier("heatTo")
                    Spacer(minLength: 0)
                }
                .environment(\.calendar, AppCalendar.current)
            }
        }
    }

    private func choose(_ s: HeatSpan) {
        if s == .custom, settings.heatFrom.isEmpty {
            let r = HeatSpan.custom.range()
            settings.heatFrom = AppSettings.dayStamp(r.start)
            settings.heatTo = AppSettings.dayStamp(r.end.addingTimeInterval(-43200))
        }
        withAnimation(.snappy(duration: 0.25)) { settings.heatSpan = s }
    }

    private func day(_ key: ReferenceWritableKeyPath<AppSettings, String>, start: Bool) -> Binding<Date> {
        Binding(get: {
            let r = HeatSpan.custom.range(from: settings.heatFrom, to: settings.heatTo)
            return AppSettings.date(from: settings[keyPath: key]) ?? (start ? r.start : r.end.addingTimeInterval(-43200))
        }, set: { settings[keyPath: key] = AppSettings.dayStamp($0) })
    }

    private var subjectMenu: some View {
        Menu {
            Button { settings.heatSubject = "" } label: { Label("All subjects", systemImage: subject == nil ? "checkmark" : "circle") }.accessibilityIdentifier("heatOnly-all")
            ForEach(store.activeSubjects) { s in
                Button { settings.heatSubject = s.id.uuidString } label: { Label(s.name, systemImage: subject?.id == s.id ? "checkmark" : "circle.fill") }.accessibilityIdentifier("heatOnly-\(s.name)")
            }
        } label: {
            HStack(spacing: 8) {
                if let subject { Circle().fill(subject.color).frame(width: 10, height: 10) }
                Text(verbatim: subject?.name ?? Lang.t("All subjects")).font(.system(size: 15, weight: .medium)).foregroundStyle(.primary).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).frame(height: 38)
            .background(theme.pixel ? AnyShape(Rectangle()).fill(Color.primary.opacity(0.06)) : AnyShape(RoundedRectangle(cornerRadius: min(12, theme.radius), style: .continuous)).fill(Color.primary.opacity(0.06)))
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("Which subject"))
        .accessibilityIdentifier("heatOnly")
    }
}

// MARK: The card

struct HeatCard: View {
    /// The width of the whole card.
    let width: CGFloat
    /// As high as the place it is given: the days stand in the middle of what is left.
    var fills = false
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @State private var pick: Date?

    var body: some View {
        let heat = HomeHeat(store: store, settings: settings)
        let shown = pick.flatMap { $0 >= heat.range.start && $0 < heat.range.end ? $0 : nil }
        let inner = width - 40
        Card(fills: fills) {
            if heat.span == .year && heat.subject == nil && !heat.bySubject {
                NavigationLink { HeatmapScreen() } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        PanelTitle(title: "Heatmap") {
                            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        MiniYearHeatmap(days: heat.days, goal: heat.goal, color: settings.heatColor, weeks: 26)
                            .frame(height: 104)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("homeHeatmap")
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        NavigationLink { HeatmapScreen() } label: {
                            HStack(spacing: 8) {
                                Text("Heatmap").font(theme.titleFont(21)).foregroundStyle(.primary)
                                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("homeHeatmap")
                        Spacer(minLength: 8)
                        Text(verbatim: heat.subject.map { Lang.line([$0.name, heat.title]) } ?? heat.title).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            .accessibilityIdentifier("heatCardTitle")
                    }
                    switch heat.look {
                    case .month where inner >= 560:
                        HStack(alignment: .center, spacing: 26) {
                            grid(heat, inner: inner).frame(width: inner * 0.62)
                            HeatSum(heat: heat, tall: true)
                        }
                        .fixedSize(horizontal: false, vertical: true).frame(maxHeight: fills ? .infinity : nil)
                    default:
                        grid(heat, inner: inner).fixedSize(horizontal: false, vertical: true).frame(maxHeight: fills ? .infinity : nil)
                        if shown == nil { HeatSum(heat: heat, tall: false) }
                    }
                    if let shown { DayLine(day: shown, heat: heat) { withAnimation(.snappy(duration: 0.2)) { pick = nil } } }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("heatCard")
    }

    @ViewBuilder private func grid(_ heat: HomeHeat, inner: CGFloat) -> some View {
        switch heat.look {
        case .hours: DayHours(heat: heat, small: inner < 420)
        case .week: WeekRow(heat: heat, pick: $pick)
        case .month: MonthDays(heat: heat, month: heat.months[0], pick: $pick)
        case .months:
            let across = inner >= 420 ? heat.months.count : 1
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22, alignment: .top), count: across), alignment: .leading, spacing: 16) {
                ForEach(heat.months, id: \.self) { m in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(verbatim: Heat.formatter("MMMM").string(from: m)).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        MonthDays(heat: heat, month: m, small: true, pick: $pick)
                    }
                }
            }
        case .weeks: WeekColumns(heat: heat, width: inner, pick: $pick)
        }
    }
}

/// A day he can touch.
private struct DayCell<Face: View>: View {
    let day: Date
    let seconds: Double
    let heat: HomeHeat
    let height: CGFloat
    @Binding var pick: Date?
    @ViewBuilder var face: Face
    @Environment(\.theme) private var theme

    var body: some View {
        let on = pick == day, today = AppCalendar.current.isDateInToday(day), later = day > Date()
        let shape = theme.pixel ? AnyShape(Rectangle()) : AnyShape(RoundedRectangle(cornerRadius: min(height * 0.24, theme.radius), style: .continuous))
        Button { withAnimation(.snappy(duration: 0.2)) { pick = on ? nil : day } } label: {
            face
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
                .foregroundStyle(heat.isStrong(seconds) ? Color.white : Color.primary)
                .background(shape.fill(heat.paint(day, seconds)))
                .overlay(shape.stroke(on ? Color.primary : today ? Color.primary.opacity(0.45) : .clear, lineWidth: on ? 2 : 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(later ? heat.load[day] == nil ? 0.4 : 0.82 : 1)
        .accessibilityLabel(Text(verbatim: "\(Heat.formatter("EEEdMMM").string(from: day)): \(heat.load[day].map { Lang.f("%@ lectures", Fmt.num($0)) } ?? Fmt.duration(seconds))"))
        .accessibilityIdentifier("cell-\(AppSettings.dayStamp(day))")
    }
}

/// The lectures of a day to come: a dot for each, five at most.
private struct LectureDots: View {
    let count: Int
    @Environment(\.theme) private var theme
    var body: some View {
        HStack(spacing: 3) { ForEach(0..<min(count, 5), id: \.self) { _ in Circle().fill(theme.accent).frame(width: 5, height: 5) } }
    }
}

/// One month as a calendar.
private struct MonthDays: View {
    let heat: HomeHeat
    let month: Date
    var small = false
    @Binding var pick: Date?

    var body: some View {
        let cal = AppCalendar.current
        let whole = cal.dateInterval(of: .month, for: month)!
        let start = max(whole.start, heat.range.start), end = min(whole.end, heat.range.end)
        let monday = cal.dateInterval(of: .weekOfYear, for: start)!.start
        let lead = cal.dateComponents([.day], from: monday, to: start).day ?? 0
        let count = cal.dateComponents([.day], from: start, to: end).day ?? 0
        let gap: CGFloat = small ? 4 : 6
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: 7), spacing: gap) {
            if !small {
                ForEach(0..<7, id: \.self) { i in
                    Text(verbatim: Heat.formatter("EEE").string(from: cal.date(byAdding: .day, value: i, to: monday)!)).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: small ? 20 : 42) }
            ForEach(0..<count, id: \.self) { i in
                let d = cal.date(byAdding: .day, value: i, to: start)!, v = heat.days[d] ?? 0
                DayCell(day: d, seconds: v, heat: heat, height: small ? 20 : 42, pick: $pick) {
                    if small { Color.clear } else {
                        VStack(spacing: 0) {
                            Text(verbatim: String(cal.component(.day, from: d))).font(.system(size: 14, weight: .semibold).monospacedDigit())
                            if let n = heat.load[d] {
                                LectureDots(count: n).frame(height: 12)
                            } else {
                                Text(verbatim: v < 60 ? " " : v < 3600 ? "\(Int(v / 60))\(Lang.isArabic ? "د" : "m")" : "\(Int(v) / 3600):\(String(format: "%02d", Int(v) / 60 % 60))").font(.system(size: 10).monospacedDigit()).opacity(0.85)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct WeekRow: View {
    let heat: HomeHeat
    @Binding var pick: Date?
    var body: some View {
        let cal = AppCalendar.current
        HStack(spacing: 8) {
            ForEach(0..<7, id: \.self) { i in
                let d = cal.date(byAdding: .day, value: i, to: heat.range.start)!, v = heat.days[d] ?? 0
                DayCell(day: d, seconds: v, heat: heat, height: 86, pick: $pick) {
                    VStack(spacing: 3) {
                        Text(verbatim: Heat.formatter("EEE").string(from: d)).font(.caption).opacity(0.85)
                        Text(verbatim: String(cal.component(.day, from: d))).font(.system(size: 19, weight: .bold).monospacedDigit())
                        if let n = heat.load[d] {
                            LectureDots(count: n).frame(height: 15)
                        } else {
                            Text(verbatim: v >= 60 ? Fmt.duration(v) : "–").font(.system(size: 12, weight: .semibold).monospacedDigit())
                        }
                    }
                    .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 3)
                }
            }
        }
    }
}

/// Today, hour by hour.
private struct DayHours: View {
    let heat: HomeHeat
    let small: Bool
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        let cal = AppCalendar.current, all = store.hourBuckets(), now = Date()
        HStack(alignment: .top, spacing: small ? 2 : 4) {
            ForEach(0..<24, id: \.self) { h in
                let at = cal.date(byAdding: .hour, value: h, to: heat.range.start)!, by = all[at] ?? [:]
                let v = heat.subject.map { by[$0.id] ?? 0 } ?? by.values.reduce(0, +)
                let top = heat.bySubject ? by.max { $0.value < $1.value }.map { Palette.color(store.colorIndex(for: $0.key)) } : nil
                VStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: theme.pixel ? 0 : 5, style: .continuous).fill(heat.paint(heat.range.start, v, full: 3600, color: top)).frame(height: 40)
                        .overlay { if at <= now && now < at.addingTimeInterval(3600) { RoundedRectangle(cornerRadius: theme.pixel ? 0 : 5, style: .continuous).stroke(Color.primary.opacity(0.45), lineWidth: 1.5) } }
                    Text(verbatim: h % 3 == 0 ? String(format: "%02d", h) : " ").font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: "\(String(format: "%02d", h)):00 \(Fmt.duration(v))"))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Weeks as columns, for anything longer than a few months. One drawing, however many days there are.
private struct WeekColumns: View {
    let heat: HomeHeat
    let width: CGFloat
    @Binding var pick: Date?

    private let top: CGFloat = 17
    private var cal: Calendar { AppCalendar.current }
    private var last: Date { cal.dateInterval(of: .weekOfYear, for: heat.range.end.addingTimeInterval(-43200))!.start }
    private var weeks: Int {
        let first = cal.dateInterval(of: .weekOfYear, for: heat.range.start)!.start
        let n = Int((last.timeIntervalSince(first) / 604800).rounded()) + 1
        // where there is little room the newest weeks are shown, and not all of them too small to see
        return max(1, min(n, Int(width / 8.5)))
    }
    private var first: Date { cal.date(byAdding: .weekOfYear, value: 1 - weeks, to: last)! }
    private var pitch: CGFloat { min(21, width / CGFloat(weeks)) }

    var body: some View {
        let n = weeks, first = first, pitch = pitch, cell = pitch * 0.82, today = cal.startOfDay(for: Date())
        Canvas { g, size in
            let left = (size.width - CGFloat(n) * pitch) / 2, names = Heat.formatter("MMM")
            var labelled = -3
            for w in 0..<n {
                for k in 0..<7 {
                    let d = cal.date(byAdding: .day, value: w * 7 + k, to: first)!
                    guard d >= heat.range.start, d < heat.range.end else { continue }
                    if w - labelled > 2, cal.component(.day, from: d) == 1 || labelled < 0 {
                        labelled = w
                        g.draw(Text(verbatim: names.string(from: d)).font(.system(size: 10)).foregroundStyle(Color.secondary), at: CGPoint(x: left + CGFloat(w) * pitch, y: 6), anchor: .leading)
                    }
                    let box = CGRect(x: left + CGFloat(w) * pitch, y: top + CGFloat(k) * pitch, width: cell, height: cell)
                    let p = Path(roundedRect: box, cornerRadius: cell * 0.24)
                    g.fill(p, with: .color(heat.paint(d, heat.days[d] ?? 0).opacity(d > today ? 0.4 : 1)))
                    if d == pick || d == today { g.stroke(p, with: .color(.primary.opacity(d == pick ? 1 : 0.5)), lineWidth: d == pick ? 2 : 1.2) }
                }
            }
        }
        .frame(height: top + pitch * 7)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { e in
            let left = (width - CGFloat(n) * pitch) / 2, w = Int(((e.location.x - left) / pitch).rounded(.down)), k = Int(((e.location.y - top) / pitch).rounded(.down))
            guard (0..<n).contains(w), (0..<7).contains(k), let d = cal.date(byAdding: .day, value: w * 7 + k, to: first), d >= heat.range.start, d < heat.range.end else { return }
            withAnimation(.snappy(duration: 0.2)) { pick = pick == d ? nil : d }
        })
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel(Text("Heatmap"))
        .accessibilityIdentifier("heatWeeks")
    }
}

/// What the time that is shown comes to.
private struct HeatSum: View {
    let heat: HomeHeat
    let tall: Bool
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    private struct Share: Identifiable { let id: UUID, seconds: Double }

    var body: some View {
        let days = heat.days.filter { $0.key >= heat.range.start && $0.key < heat.range.end }
        let all = days.values.reduce(0, +), best = days.max { ($0.value, $1.key) < ($1.value, $0.key) }
        let one = heat.dayCount == 1
        let facts = sums(all, best, studied: days.values.filter { $0 >= 60 }.count, one: one)
        let subjects = shares(tall ? 5 : 4)
        if tall {
            VStack(alignment: .leading, spacing: 14) {
                FlowLayout(spacing: 16) {
                    ForEach(facts, id: \.1) { a, b in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: a).font(theme.numberFont(20))
                            Text(verbatim: b).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                ForEach(subjects) { x in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            dot(x.id)
                            Text(verbatim: store.displayName(x.id, fallback: "?")).font(.subheadline).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(verbatim: Fmt.duration(x.seconds)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.08))
                                Capsule().fill(Palette.color(store.colorIndex(for: x.id))).frame(width: max(4, g.size.width * x.seconds / (subjects.first?.seconds ?? 1)))
                            }
                        }
                        .frame(height: 5)
                    }
                }
                if subjects.isEmpty { Text("Nothing studied here.").font(.subheadline).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            FlowLayout(spacing: 14) {
                ForEach(facts, id: \.1) { a, b in
                    (Text(verbatim: a).font(.subheadline.weight(.semibold).monospacedDigit()) + Text(verbatim: " " + b).font(.subheadline).foregroundColor(.secondary)).lineLimit(1)
                }
                if heat.bySubject || one {
                    ForEach(subjects) { x in
                        HStack(spacing: 6) {
                            dot(x.id)
                            Text(verbatim: store.displayName(x.id, fallback: "?")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            if one { Text(verbatim: Fmt.duration(x.seconds)).font(.subheadline.weight(.semibold).monospacedDigit()) }
                        }
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("heatSum")
        }
    }

    private func sums(_ all: Double, _ best: (key: Date, value: Double)?, studied: Int, one: Bool) -> [(String, String)] {
        var out = [(Fmt.duration(all), Lang.t("Total"))]
        if one { out.append((Fmt.num(store.slides(on: heat.range.start)), Lang.t("Slides"))); return out }
        out.append((Fmt.num(studied), Lang.t("Days studied")))
        if let best { out.append((Fmt.duration(best.value), Lang.f("Best day, %@", Heat.formatter("dMMM").string(from: best.key)))) } else { out.append(("–", Lang.t("Best day"))) }
        return out
    }

    private func dot(_ id: UUID) -> some View { Circle().fill(Palette.color(store.colorIndex(for: id))).frame(width: 9, height: 9) }

    private func shares(_ n: Int) -> [Share] {
        var m: [UUID: Double] = [:]
        for (h, by) in store.hourBuckets() where h >= heat.range.start && h < heat.range.end { for (id, v) in by where heat.subject == nil || heat.subject?.id == id { m[id, default: 0] += v } }
        return Array(m.filter { $0.value >= 60 }.map { Share(id: $0.key, seconds: $0.value) }.sorted { ($0.seconds, $1.id.uuidString) > ($1.seconds, $0.id.uuidString) }.prefix(n))
    }
}

/// What he did on a day he touched.
private struct DayLine: View {
    let day: Date
    let heat: HomeHeat
    let onClose: () -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        let cal = AppCalendar.current, end = cal.date(byAdding: .day, value: 1, to: day)!
        let by: [UUID: Double] = store.hourBuckets().filter { $0.key >= day && $0.key < end }.reduce(into: [:]) { m, x in for (id, v) in x.value { m[id, default: 0] += v } }
        let list = by.filter { $0.value >= 60 && (heat.subject == nil || heat.subject?.id == $0.key) }.sorted { $0.value > $1.value }
        let slides = store.slides(on: day)
        HStack(alignment: .top, spacing: 10) {
            FlowLayout(spacing: 12) {
                Text(verbatim: Heat.formatter("EEEEdMMMM").string(from: day)).font(.subheadline.weight(.semibold))
                ForEach(list, id: \.key) { id, v in
                    HStack(spacing: 6) {
                        Circle().fill(Palette.color(store.colorIndex(for: id))).frame(width: 9, height: 9)
                        Text(verbatim: store.displayName(id, fallback: "?")).font(.subheadline)
                        Text(verbatim: Fmt.duration(v)).font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                }
                if let n = heat.load[day] {
                    Text(verbatim: Lang.f("%@ lectures", Fmt.num(n))).font(.subheadline).foregroundStyle(.secondary)
                } else if list.isEmpty, day <= Date() {
                    Text("Nothing studied here.").font(.subheadline).foregroundStyle(.secondary)
                }
                if slides > 0, heat.subject == nil { Text(verbatim: Lang.f("%@ slides", Fmt.num(slides))).font(.subheadline).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).frame(width: 28, height: 28).contentShape(Rectangle()) }
                .buttonStyle(.plain).accessibilityLabel(Text("Close"))
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 14, style: .continuous).fill(Color.primary.opacity(0.06)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dayLine")
    }
}
