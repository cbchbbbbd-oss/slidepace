import SwiftUI

struct MiniYearHeatmap: View {
    let days: [Date: Double]
    let goal: Double
    let color: Color
    var weeks = 26

    var body: some View {
        Canvas { ctx, size in
            let cal = Heat.calendar
            let today = cal.startOfDay(for: Date())
            let weekStart = cal.dateInterval(of: .weekOfYear, for: today)!.start
            let gap: CGFloat = 3
            let cell = max(6, (size.height - gap * 6) / 7)
            let weeks = max(self.weeks, Int((size.width + gap) / (cell + gap)))
            let first = cal.date(byAdding: .weekOfYear, value: -(weeks - 1), to: weekStart)!
            for w in 0..<weeks {
                for d in 0..<7 {
                    let day = cal.date(byAdding: .day, value: w * 7 + d, to: first)!
                    guard day <= today else { continue }
                    let rect = CGRect(x: CGFloat(w) * (cell + gap), y: CGFloat(d) * (cell + gap), width: cell, height: cell)
                    let lvl = Heat.level(days[day] ?? 0, full: goal)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: cell * 0.22), with: .color(Heat.color(lvl, base: color)))
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(Text("Heatmap"))
    }
}

enum HeatScale: String, CaseIterable, Identifiable {
    case day, week, month, year
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        }
    }
    var component: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }
}

enum HeatMetric: String, CaseIterable, Identifiable {
    case study, coffee
    var id: String { rawValue }
}

enum Heat {
    /// 0 = nothing, 1…4 = more and more study, relative to `full` (the daily goal, or a full hour).
    static func level(_ seconds: Double, full: Double) -> Int {
        guard seconds > 0, full > 0 else { return 0 }
        let r = seconds / full
        if r < 0.25 { return 1 }
        if r < 0.5 { return 2 }
        if r < 0.85 { return 3 }
        return 4
    }

    static let opacities: [Double] = [0, 0.28, 0.5, 0.75, 1]

    static func color(_ level: Int, base: Color) -> Color {
        level == 0 ? Color.primary.opacity(0.07) : base.opacity(opacities[min(4, level)])
    }

    static var calendar: Calendar { AppCalendar.current }

    static func formatter(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = AppCalendar.current
        f.locale = Lang.locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }

    /// "Monday" (1 is Sunday).
    static func weekday(_ n: Int) -> String {
        let f = formatter("EEEE"), s = f.weekdaySymbols ?? []
        return s.indices.contains(n - 1) ? s[n - 1] : ""
    }
    /// 24 Dec 2026, 10:24, always in the Gregorian calendar.
    static func dateTime(_ d: Date) -> String { formatter("dMMMyyyyjmm").string(from: d) }
}

/// Everything studied in a tapped day or hour: when, what, which committee and how.
struct DayDetail: View {
    @EnvironmentObject private var store: Store
    let range: DateInterval
    let subjectID: UUID?

    var body: some View {
        let list = store.sessions(overlapping: range).filter { subjectID == nil || $0.subjectID == subjectID }
        let cups = store.coffeeCount(on: range.start)
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("What you studied").font(.headline)
                    Spacer()
                    if cups > 0 {
                        HStack(spacing: 4) {
                            ArtIcon(name: "coffee", size: 20)
                            Text(Lang.f("%@ cups", Fmt.num(cups))).font(.subheadline.weight(.semibold))
                        }
                    }
                }
                if list.isEmpty {
                    Text("Nothing studied here.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(list) { s in row(s) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dayDetail")
    }

    private func row(_ s: StudySession) -> some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2).fill(Palette.color(store.colorIndex(for: s.subjectID))).frame(width: 4)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(store.displayName(s.subjectID, fallback: s.subjectName)).font(.subheadline.weight(.semibold))
                    if let c = store.committee(s.committeeID) {
                        Text(c.name).font(.caption.weight(.medium))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(Color.primary.opacity(0.07)))
                    }
                    Spacer()
                    Text(Fmt.duration(s.activeSeconds)).font(.subheadline.weight(.semibold).monospacedDigit())
                }
                if !s.fileName.isEmpty { Text(s.fileName).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                HStack(spacing: 10) {
                    Label("\(Fmt.time(s.startedAt))–\(Fmt.time(s.endedAt))", systemImage: "clock")
                    Label(s.mode == .stopwatch ? Lang.t("Stopwatch") : s.mode == .countdown ? Lang.f("Countdown %@", Fmt.duration(Double(s.targetSeconds))) : Lang.f("%@ slides", Fmt.num(s.slides)),
                          systemImage: s.mode.symbol)
                    if s.finishedCountdown { Image(systemName: "bell.fill").foregroundStyle(Palette.under).accessibilityLabel(Text("Finished")) }
                    let ways = StudyWay.read(s.method)
                    if let first = ways.first { Label(Lang.line(ways.map(\.title)), systemImage: first.symbol).lineLimit(1) }
                    if let p = s.pagesDone { Label(Lang.f("%@ pages", Fmt.num(p)), systemImage: "doc.text") }
                    if s.source == .forest { Label("Forest", systemImage: "tree") }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct HeatmapScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @State private var scale: HeatScale = .month
    @State private var anchor = Date()
    @State private var subjectID: UUID? = nil
    /// nil = every committee; `noCommittee` = studied before committees.
    @State private var committeeFilter: UUID? = nil
    @State private var metric: HeatMetric = .study
    @State private var selection: String? = nil
    @State private var selectedRange: DateInterval? = nil
    @Environment(\.theme) private var theme

    static let noCommittee = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    static let coffeeColor = Color(hex: "#B5703F")!

    private var cal: Calendar { Heat.calendar }
    private var period: DateInterval { cal.dateInterval(of: scale.component, for: anchor)! }
    private var isCoffee: Bool { metric == .coffee }
    private var days: [Date: Double] {
        if isCoffee { return store.coffeeByDay(calendar: cal).mapValues(Double.init) }
        if let committeeFilter { return store.daySeconds(matching: keep(committeeFilter), calendar: cal) }
        return store.daySeconds(subjectID: subjectID, calendar: cal)
    }
    private var hours: [Date: Double] {
        if isCoffee { return store.coffeeByHour(calendar: cal).mapValues(Double.init) }
        if let committeeFilter { return store.hourSeconds(matching: keep(committeeFilter), calendar: cal) }
        return store.hourSeconds(subjectID: subjectID, calendar: cal)
    }
    private func keep(_ committee: UUID) -> (StudySession) -> Bool {
        let subject = subjectID
        let want: UUID? = committee == Self.noCommittee ? nil : committee
        return { s in s.committeeID == want && (subject == nil || s.subjectID == subject) }
    }
    private var base: Color { isCoffee ? Self.coffeeColor : settings.heatColor }
    /// What a full square means: the daily goal (or an hour), or four cups of coffee (two in an hour).
    private var dayFull: Double { isCoffee ? 4 : settings.dailyGoalSeconds }
    private var hourFull: Double { isCoffee ? 2 : 3600 }
    private func amount(_ v: Double) -> String {
        isCoffee ? Lang.f("%@ cups", Fmt.num(Int(v))) : Fmt.duration(v)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Picker("Scale", selection: $scale) {
                        ForEach(HeatScale.allCases) { s in Text(s.title).tag(s) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("heatScale")
                    Picker("Show", selection: $metric) {
                        Text("Study").tag(HeatMetric.study)
                        Text("Coffee").tag(HeatMetric.coffee)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 220)
                    .accessibilityIdentifier("heatMetric")
                }
                .onChange(of: scale) { _, _ in clearSelection() }
                .onChange(of: metric) { _, _ in clearSelection() }

                HStack(spacing: 12) {
                    Button { move(-1) } label: { Image(systemName: "chevron.backward").font(.headline) }
                        .accessibilityLabel(Text("Previous")).accessibilityIdentifier("heatPrev")
                    Text(title).font(.title2.weight(.bold)).accessibilityIdentifier("heatTitle")
                    Button { move(1) } label: { Image(systemName: "chevron.forward").font(.headline) }
                        .accessibilityLabel(Text("Next")).accessibilityIdentifier("heatNext")
                        .disabled(period.end > Date())
                    Spacer()
                    Button("Today") { anchor = Date(); clearSelection() }
                        .buttonStyle(.bordered).buttonBorderShape(.capsule)
                        .accessibilityIdentifier("heatToday")
                    Menu {
                        Button { subjectID = nil } label: { Label("All subjects", systemImage: subjectID == nil ? "checkmark" : "circle") }
                        ForEach(store.subjects) { s in
                            Button { subjectID = s.id } label: { Label(s.name, systemImage: subjectID == s.id ? "checkmark" : "circle.fill") }
                        }
                    } label: {
                        Label(subjectID.map { store.displayName($0) } ?? Lang.t("All subjects"), systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityIdentifier("heatSubject")
                    .disabled(isCoffee)
                    if !store.committees.isEmpty {
                        Menu {
                            Button { committeeFilter = nil } label: { Label("All committees", systemImage: committeeFilter == nil ? "checkmark" : "circle") }
                            ForEach(store.committees) { c in
                                Button { committeeFilter = c.id } label: { Label(c.name, systemImage: committeeFilter == c.id ? "checkmark" : "graduationcap") }
                            }
                            Button { committeeFilter = Self.noCommittee } label: {
                                Label("Before committees", systemImage: committeeFilter == Self.noCommittee ? "checkmark" : "clock.arrow.circlepath")
                            }
                        } label: {
                            Label(committeeLabel, systemImage: "graduationcap")
                        }
                        .accessibilityIdentifier("heatCommittee")
                        .disabled(isCoffee)
                    }
                }

                // These settings affect the home card, independently of the detail view.
                if !isCoffee {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("On the home page").font(.headline)
                            HeatTools()
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("heatHome")
                }

                Card {
                    VStack(alignment: .leading, spacing: 14) {
                        if isCoffee {
                            HStack(spacing: 10) {
                                ArtIcon(name: "coffee", size: 34)
                                Text("Coffee").font(.headline)
                                Spacer()
                                Text(Lang.f("%@ cups in total", Fmt.num(store.coffeeTotal))).font(.subheadline).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("coffeeTotal")
                            }
                        }
                        switch scale {
                        case .year: yearGrid
                        case .month: monthGrid
                        case .week: weekGrid
                        case .day: dayGrid
                        }
                        legend
                        Text(selection ?? Lang.t("Tap a square to see its time"))
                            .font(.subheadline)
                            .foregroundStyle(selection == nil ? .secondary : .primary)
                            .accessibilityIdentifier("heatSelection")
                    }
                }

                if let selectedRange, !isCoffee { DayDetail(range: selectedRange, subjectID: subjectID) }
                if isCoffee { CoffeeInsightCard() }

                summary
            }
            .padding(20)
        }
        .background(WorldBackdrop(style: .quiet))
        .navigationTitle(Text("Heatmap"))
        .overlay(alignment: .bottomLeading) {
            if LaunchOptions.isUITest {
                TestProbe(id: "heatFilled", value: Fmt.num(filledCount))
            }
        }
    }

    // MARK: Header

    private var title: String {
        switch scale {
        case .day: return Heat.formatter("EEEEdMMMMyyyy").string(from: anchor)
        case .week:
            let f = Heat.formatter("dMMM")
            return "\(f.string(from: period.start)) – \(f.string(from: period.end.addingTimeInterval(-1)))"
        case .month: return Heat.formatter("MMMMyyyy").string(from: anchor)
        case .year: return Heat.formatter("yyyy").string(from: anchor)
        }
    }

    private func move(_ step: Int) {
        anchor = cal.date(byAdding: scale.component, value: step, to: anchor) ?? anchor
        clearSelection()
    }

    private func clearSelection() { selection = nil; selectedRange = nil }

    private var committeeLabel: String {
        guard let committeeFilter else { return Lang.t("All committees") }
        if committeeFilter == Self.noCommittee { return Lang.t("Before committees") }
        return store.committee(committeeFilter)?.name ?? Lang.t("All committees")
    }

    private var filledCount: Int {
        switch scale {
        case .day, .week: return hours.filter { period.contains($0.key) }.count
        case .month, .year: return days.filter { period.contains($0.key) }.count
        }
    }

    private func select(_ date: Date, seconds: Double, hour: Bool) {
        let f = Heat.formatter(hour ? "EEEdMMMjm" : "EEEEdMMMMyyyy")
        selection = "\(f.string(from: date))\(Lang.comma)\(amount(seconds))"
        selectedRange = cal.dateInterval(of: hour ? .hour : .day, for: date)
    }

    // MARK: Grids

    private var yearGrid: some View {
        let start = cal.dateInterval(of: .weekOfYear, for: period.start)!.start
        let weeks = (cal.dateComponents([.weekOfYear], from: start, to: period.end).weekOfYear ?? 52) + 1
        let goal = dayFull
        let data = days
        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let gap: CGFloat = 3
                let cell = max(4, (geo.size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks))
                Canvas { ctx, _ in
                    for w in 0..<weeks {
                        for d in 0..<7 {
                            let day = cal.date(byAdding: .day, value: w * 7 + d, to: start)!
                            guard period.contains(day) else { continue }
                            let rect = CGRect(x: CGFloat(w) * (cell + gap), y: CGFloat(d) * (cell + gap), width: cell, height: cell)
                            let lvl = Heat.level(data[day] ?? 0, full: goal)
                            ctx.fill(Path(roundedRect: rect, cornerRadius: cell * 0.22), with: .color(Heat.color(lvl, base: base)))
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { v in
                    let w = Int(v.location.x / (cell + gap)), d = Int(v.location.y / (cell + gap))
                    guard (0..<weeks).contains(w), (0..<7).contains(d) else { return }
                    let day = cal.date(byAdding: .day, value: w * 7 + d, to: start)!
                    if period.contains(day) { select(day, seconds: data[day] ?? 0, hour: false) }
                })
            }
            .aspectRatio(CGFloat(weeks) / 7, contentMode: .fit)
            monthLabels(start: start, weeks: weeks)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("heatYearGrid")
    }

    private func monthLabels(start: Date, weeks: Int) -> some View {
        GeometryReader { geo in
            let colW = geo.size.width / CGFloat(weeks)
            ForEach(0..<12, id: \.self) { m in
                if let first = cal.date(byAdding: .month, value: m, to: period.start), period.contains(first) {
                    let w = cal.dateComponents([.weekOfYear], from: start, to: first).weekOfYear ?? 0
                    Text(Heat.formatter("MMM").string(from: first))
                        .font(.caption2).foregroundStyle(.secondary)
                        .position(x: CGFloat(w) * colW + 14, y: 8)
                }
            }
        }
        .frame(height: 16)
    }

    private var monthGrid: some View {
        let first = period.start
        let offset = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let count = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        let goal = dayFull
        let data = days
        let symbols = Heat.formatter("EEE").shortWeekdaySymbols ?? []
        let ordered = (0..<7).map { symbols.isEmpty ? "" : symbols[(cal.firstWeekday - 1 + $0) % 7] }
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
            ForEach(0..<7, id: \.self) { i in
                Text(ordered[i]).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            ForEach(0..<(offset + count), id: \.self) { i in
                if i < offset {
                    Color.clear.frame(height: 54)
                } else {
                    let day = cal.date(byAdding: .day, value: i - offset, to: first)!
                    let secs = data[day] ?? 0
                    let lvl = Heat.level(secs, full: goal)
                    Button { select(day, seconds: secs, hour: false) } label: {
                        VStack(spacing: 2) {
                            Text(Fmt.num(i - offset + 1)).font(.subheadline.weight(.semibold))
                            if isCoffee && secs > 0 {
                                HStack(spacing: 2) {
                                    ArtIcon(name: "coffee", size: 16)
                                    Text(Fmt.num(Int(secs))).font(.caption2.weight(.bold))
                                }
                            } else {
                                Text(secs > 0 ? Fmt.duration(secs) : " ").font(.caption2)
                            }
                        }
                        .foregroundStyle(lvl >= 3 ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Heat.color(lvl, base: base)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(cal.isDateInToday(day) ? base : .clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("heatDay-\(i - offset + 1)")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("heatMonthGrid")
    }

    private var weekGrid: some View {
        let data = hours
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Color.clear.frame(width: 44)
                ForEach([0, 6, 12, 18], id: \.self) { h in
                    Text(String(format: "%02d", h)).font(.caption2).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ForEach(0..<7, id: \.self) { d in
                let day = cal.date(byAdding: .day, value: d, to: period.start)!
                HStack(spacing: 3) {
                    Text(Heat.formatter("EEE").string(from: day)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        .frame(width: 41, alignment: .leading)
                    ForEach(0..<24, id: \.self) { h in
                        let hour = cal.date(byAdding: .hour, value: h, to: day)!
                        let secs = data[hour] ?? 0
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Heat.color(Heat.level(secs, full: hourFull), base: base))
                            .aspectRatio(1, contentMode: .fit)
                            .onTapGesture { select(hour, seconds: secs, hour: true) }
                    }
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("heatWeekGrid")
    }

    private var dayGrid: some View {
        let data = hours
        let day = period.start
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
            ForEach(0..<24, id: \.self) { h in
                let hour = cal.date(byAdding: .hour, value: h, to: day)!
                let secs = data[hour] ?? 0
                let lvl = Heat.level(secs, full: hourFull)
                Button { select(hour, seconds: secs, hour: true) } label: {
                    VStack(spacing: 2) {
                        Text(String(format: "%02d:00", h)).font(.caption.weight(.semibold))
                        Text(secs > 0 ? amount(secs) : "–").font(.caption2)
                    }
                    .foregroundStyle(lvl >= 3 ? Color.white : Color.primary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Heat.color(lvl, base: base)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("heatHour-\(h)")
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("heatDayGrid")
    }

    private var legend: some View {
        HStack(spacing: 6) {
            Text("Less").font(.caption).foregroundStyle(.secondary)
            ForEach(0..<5, id: \.self) { l in
                RoundedRectangle(cornerRadius: 3).fill(Heat.color(l, base: base)).frame(width: 14, height: 14)
            }
            Text("More").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Group {
                if isCoffee {
                    Text(scale == .day || scale == .week ? "Full square = 2 cups in an hour" : "Full square = 4 cups in a day")
                } else {
                    Text(scale == .day || scale == .week ? "Full square = a whole hour" : "Full square = your daily goal")
                }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Summary

    private var summary: some View {
        let inPeriod = days.filter { period.contains($0.key) }
        let total = inPeriod.values.reduce(0, +)
        let studied = inPeriod.values.filter { $0 > 0 }.count
        let best = inPeriod.max { $0.value < $1.value }
        let elapsedDays = max(1, cal.dateComponents([.day], from: period.start, to: min(Date(), period.end)).day ?? 1)
        let perDay = total / Double(scale == .day ? 1 : elapsedDays)
        return Card {
            HStack(alignment: .top, spacing: 12) {
                Metric(title: "Total", value: amount(total), id: "heatTotal", big: true)
                Metric(title: isCoffee ? "Coffee days" : "Days studied", value: Fmt.num(studied), id: "heatDays")
                Metric(title: "Best day", value: best.map { amount($0.value) } ?? "–")
                Metric(title: "Daily average", value: isCoffee ? String(format: "%.1f", perDay) : Fmt.duration(perDay))
            }
        }
    }
}
