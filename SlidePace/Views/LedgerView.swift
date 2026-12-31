import SwiftUI

// Three quiet views, each a card of its own: the day in cells of ten minutes, the year on one line, and what is coming.
// The rules are in Ledger.swift; the laptop shows the same (windows/src/ui/ledger.jsx).

/// A round or square corner, as the theme has it.
private func corner(_ r: CGFloat, _ theme: Theme) -> RoundedRectangle { RoundedRectangle(cornerRadius: theme.pixel ? 0 : min(r, theme.radius), style: .continuous) }

/// A card of its own in a list: no row behind it, and it is told how wide it may be.
struct CardRow<Content: View>: View {
    @ViewBuilder let content: (CGFloat) -> Content
    @State private var width: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0)
                .background(GeometryReader { g in Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { _, w in width = w } })
            if width > 0 { content(width) }
        }
        .frame(maxWidth: .infinity)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

private struct Dot: View {
    let color: Color
    var body: some View { Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true) }
}

// MARK: A day in cells

/// The plan on one side, what you really studied on the other, an hour to a row.
struct DayLedger: View {
    /// Any moment of the day that is shown.
    var day = Date()
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .caption) private var middle: CGFloat = 42

    var body: some View {
        let cal = AppCalendar.current, start = cal.startOfDay(for: day)
        let had = Ledger.studied(on: start, sessions: store.sessions)
        let plan = Ledger.planned(on: start, challenges: store.dailyChallenges, lessons: store.lessons, sessions: store.sessions) {
            store.estimate(for: $0, defaultHours: settings.defaultLessonHours).total
        }
        let now = cal.isDateInToday(start) ? cal.component(.hour, from: Date()) : -1
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("Planned and studied").font(theme.titleFont(21))
                HStack(alignment: .top, spacing: 0) {
                    head("Planned", plan.side.seconds, sub: plan.source == nil ? Lang.t("No plan for this day") : plan.source == .timetable ? Lang.t("from the timetable") : nil)
                    Color.clear.frame(width: middle, height: 1)
                    head("Studied", had.seconds, sub: nil)
                }
                VStack(spacing: 3) {
                    ForEach(Ledger.hours(plan.side, had), id: \.self) { h in
                        HStack(spacing: 0) {
                            row(plan.side, h, planned: true)
                            Text(verbatim: String(format: "%02d", h))
                                .font(.caption.weight(h == now ? .semibold : .regular).monospacedDigit())
                                .foregroundStyle(h == now ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.secondary))
                                .lineLimit(1).frame(width: middle)
                            row(had, h, planned: false)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: Lang.line([Lang.f("%@ planned", Fmt.duration(plan.side.seconds)), Lang.f("%@ studied", Fmt.duration(had.seconds))])))
                .accessibilityIdentifier("ledgerCells")
                subjects(plan.side, had)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ledgerDay")
    }

    private func color(_ id: UUID?) -> Color { id.map { Palette.color(store.colorIndex(for: $0)) } ?? .secondary }

    private func head(_ title: LocalizedStringKey, _ seconds: Double, sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: seconds >= 60 ? Fmt.duration(seconds) : "–").font(.title3.weight(.semibold).monospacedDigit())
            if let sub { Text(verbatim: sub).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func row(_ side: Ledger.Side, _ hour: Int, planned: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<6, id: \.self) { k in
                corner(3.5, theme).fill(paint(side.cells[hour * 6 + k], planned: planned)).frame(height: 18)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// A plan is pale; what was studied is stronger the more of the ten minutes it took.
    private func paint(_ c: Ledger.Cell?, planned: Bool) -> Color {
        guard let c else { return Color.primary.opacity(0.06) }
        return color(c.subject).opacity(planned ? 0.48 : 0.46 + 0.54 * min(1, c.seconds / 600))
    }

    private struct Row: Identifiable {
        let id: String
        let subject: UUID?
        let had: Double
        let of: Double
    }

    private func seconds(_ subject: UUID?, _ side: Ledger.Side) -> Double { side.subjects.first { $0.subject == subject }?.seconds ?? 0 }

    /// Subject by subject, what was studied of what was planned.
    @ViewBuilder private func subjects(_ plan: Ledger.Side, _ had: Ledger.Side) -> some View {
        let more = plan.subjects.filter { x in !had.subjects.contains { $0.subject == x.subject } }
        let all = (had.subjects + more).map { Row(id: $0.subject?.uuidString ?? "", subject: $0.subject, had: seconds($0.subject, had), of: seconds($0.subject, plan)) }
        let rows = all.filter { $0.had >= 60 || $0.of >= 60 }
        if !rows.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 28, alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(rows) { r in
                    HStack(spacing: 8) {
                        Dot(color: color(r.subject))
                        Text(verbatim: r.subject.map { store.displayName($0, fallback: "?") } ?? Lang.t("Any subject")).lineLimit(1)
                        Spacer(minLength: 6)
                        Text(verbatim: r.of >= 60 ? Lang.f("%@ of %@", Fmt.duration(r.had), Fmt.duration(r.of)) : Fmt.duration(r.had))
                            .monospacedDigit().foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: The year on one line

/// Every committee of this year as a bar: what is done of its lectures, what is left, its exam, and today.
struct YearLedger: View {
    /// The width of the whole card.
    let width: CGFloat
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var pick: UUID?
    @ScaledMetric(relativeTo: .caption) private var lane: CGFloat = 48
    @ScaledMetric(relativeTo: .caption) private var words: CGFloat = 20

    var body: some View {
        let y = Ledger.yearLine(now: Date(), committees: store.committees, lessons: store.lessons, sessions: store.sessions, current: store.currentCommitteeID)
        let shown = y.bars.first { $0.id == pick } ?? y.bars.first { $0.id == store.currentCommitteeID } ?? y.bars.last
        let cal = AppCalendar.current, first = cal.component(.year, from: y.start)
        Card {
            VStack(alignment: .leading, spacing: 14) {
                PanelTitle(title: "Committees of the year") {
                    Text(verbatim: "\(first) – \(first + 1)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                line(y, shown: shown?.id)
                if let shown, let c = store.committee(shown.id) { say(shown, c) } else {
                    Text("No committee in this year yet.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ledgerYear")
    }

    private func line(_ y: Ledger.Year, shown: UUID?) -> some View {
        let day = (width - 40) / CGFloat(y.days), names = Ledger.brief(y.bars.map { store.committee($0.id)?.name ?? "" })
        let tall = words + CGFloat(max(1, y.lanes)) * lane
        return ZStack(alignment: .topLeading) {
            months(y, day: day).padding(.top, tall)
            ForEach(Array(y.bars.enumerated()), id: \.element.id) { i, b in
                bar(b, name: names[i], on: b.id == shown, day: day, room: room(b, y))
                    .padding(.leading, CGFloat(b.from) * day)
                    .padding(.top, words + CGFloat(b.lane) * lane)
            }
            Rectangle().fill(Color.primary.opacity(0.45)).frame(width: 1.5, height: tall - words + 2)
                .padding(.leading, (CGFloat(y.today) + 0.5) * day).padding(.top, words - 2)
                .allowsHitTesting(false).accessibilityHidden(true)
            Text("Today").font(.caption.weight(.semibold)).fixedSize()
                .frame(width: 2 * reach(y)).padding(.leading, max(0, (CGFloat(y.today) + 0.5) * day - reach(y)))
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .frame(width: width - 40, height: tall + words + 4, alignment: .topLeading)
    }

    /// How far the word "Today" may reach to both sides of its line.
    private func reach(_ y: Ledger.Year) -> CGFloat {
        let day = (width - 40) / CGFloat(y.days), at = (CGFloat(y.today) + 0.5) * day
        return min(60, max(24, min(at, width - 40 - at)))
    }

    /// The days until the next bar on the same line: so far its name may reach.
    private func room(_ b: Ledger.Bar, _ y: Ledger.Year) -> Int { (y.bars.filter { $0.lane == b.lane && $0.from > b.from }.map(\.from).min() ?? y.days) - b.from }

    private func months(_ y: Ledger.Year, day: CGFloat) -> some View {
        let cal = AppCalendar.current, starts = (0..<12).map { cal.date(byAdding: .month, value: $0, to: y.start)! }
        let narrow = day * 30 < 34
        return HStack(spacing: 0) {
            ForEach(starts, id: \.self) { m in
                HStack(spacing: 5) {
                    Rectangle().fill(Color.primary.opacity(0.12)).frame(width: 1)
                    Text(verbatim: Heat.formatter(narrow ? "MMMMM" : "MMM").string(from: m)).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                }
                .frame(width: CGFloat(cal.range(of: .day, in: .month, for: m)!.count) * day, height: words)
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 1) }
        .accessibilityHidden(true)
    }

    private func bar(_ b: Ledger.Bar, name: String, on: Bool, day: CGFloat, room: Int) -> some View {
        let long = max(8, CGFloat(b.to - b.from) * day - (b.exam == nil ? 0 : 5)), c = store.committee(b.id)
        return Button { withAnimation(.snappy(duration: 0.2)) { pick = b.id } } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 2) {
                    ZStack(alignment: .leading) {
                        Rectangle().fill(theme.accent.opacity(0.24))
                        if b.total > 0 { Rectangle().fill(theme.accent).frame(width: long * CGFloat(b.done) / CGFloat(b.total)) }
                    }
                    .frame(width: long, height: 12).clipShape(corner(4, theme))
                    if b.exam != nil { Capsule().fill(theme.accent).frame(width: 3, height: 18) }
                }
                .frame(height: 18)
                Text(verbatim: name).font(.caption.weight(on ? .semibold : .regular)).foregroundStyle(on ? .primary : .secondary).lineLimit(1)
            }
            .frame(width: max(long, min(180, CGFloat(room) * day - 6)), height: lane - 4, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Lang.line([c?.name ?? "", Lang.f("%@ of %@ lectures done", Fmt.num(b.done), Fmt.num(b.total))])))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("ledger-\(c?.name ?? "")")
    }

    /// The one he touched, in words.
    private func say(_ b: Ledger.Bar, _ c: Committee) -> some View {
        FlowLayout(spacing: 14) {
            Text(verbatim: c.name).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(verbatim: b.total == 0 ? Lang.t("No lectures yet") : Lang.f("%@ of %@ lectures done", Fmt.num(b.done), Fmt.num(b.total))).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            Text(verbatim: exam(c)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ledgerSay")
    }

    private func exam(_ c: Committee) -> String {
        guard let date = c.examDate, let left = c.daysToExam() else { return Lang.t("No exam date yet") }
        return Lang.line([left > 1 ? Lang.f("Exam in %@ days", Fmt.num(left)) : left == 1 ? Lang.t("Exam tomorrow") : left == 0 ? Lang.t("Exam today") : Lang.t("The exam is over"), Heat.formatter("dMMM").string(from: date)])
    }
}

// MARK: What is coming

/// The days after today, darker the more work stands on them.
struct AheadLedger: View {
    /// The width of the whole card.
    let width: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        let coming = Ledger.ahead(now: Date(), lessons: store.lessons, committees: store.committees) {
            store.estimate(for: $0, defaultHours: settings.defaultLessonHours).remaining
        }
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("What is coming").font(theme.titleFont(21))
                AheadDays(coming: coming, full: settings.dailyGoalSeconds, width: width - 40)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ledgerAhead")
    }
}

/// The weeks, and beside them in words what they hold, or what stands on the day he touched. It keeps the choice, so that a touch works nothing out again.
private struct AheadDays: View {
    let coming: Ledger.Coming
    let full: Double
    let width: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @State private var pick: Date?
    @ScaledMetric(relativeTo: .caption) private var tall: CGFloat = 46

    var body: some View {
        if width >= 640 {
            HStack(alignment: .top, spacing: 30) {
                weeks.frame(width: (width - 30) * 0.62)
                words.padding(.top, 24)
            }
        } else {
            VStack(alignment: .leading, spacing: 18) { weeks; words }
        }
    }

    private var weeks: some View {
        let cal = AppCalendar.current, first = coming.days[0].date, monday = cal.dateInterval(of: .weekOfYear, for: first)!.start
        let lead = cal.dateComponents([.day], from: monday, to: first).day ?? 0
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                Text(verbatim: Heat.formatter("EEE").string(from: cal.date(byAdding: .day, value: i, to: monday)!)).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
            }
            ForEach(0..<lead, id: \.self) { i in
                Text(verbatim: String(cal.component(.day, from: cal.date(byAdding: .day, value: i, to: monday)!))).font(.caption.monospacedDigit()).foregroundStyle(.tertiary).frame(height: tall)
            }
            ForEach(coming.days, id: \.date) { cell($0) }
        }
    }

    private func cell(_ d: Ledger.Coming.Day) -> some View {
        let v = Ledger.shade(d.work.seconds, full: full), on = pick == d.date, n = AppCalendar.current.component(.day, from: d.date)
        let strong = v > (scheme == .dark ? 0.45 : 0.75)
        return Button { withAnimation(.snappy(duration: 0.2)) { pick = on ? nil : d.date } } label: {
            VStack(spacing: 0) {
                Text(verbatim: n == 1 ? Heat.formatter("dMMM").string(from: d.date) : String(n)).font(.subheadline.weight(.semibold).monospacedDigit())
                if !d.exams.isEmpty { Text("Exam").font(.caption2) } else if d.work.seconds >= 60 { Text(verbatim: Fmt.duration(d.work.seconds)).font(.caption2.monospacedDigit()).opacity(0.85) }
            }
            .lineLimit(1).minimumScaleFactor(0.55).padding(.horizontal, 3)
            .frame(maxWidth: .infinity, minHeight: tall, maxHeight: tall)
            .foregroundStyle(strong ? theme.onAccent : Color.primary)
            .background(corner(10, theme).fill(v > 0 ? theme.accent.opacity(0.16 + 0.84 * v) : Color.primary.opacity(0.06)))
            .overlay(corner(10, theme).stroke(on ? Color.primary : d.exams.isEmpty ? Color.clear : theme.accent, lineWidth: on ? 2 : 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Lang.line([long(d.date)] + (d.exams.isEmpty ? [] : [exam(d)]) + (d.work.lessons.isEmpty ? [] : [text(d.work)]))))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("ahead-\(AppSettings.dayStamp(d.date))")
    }

    @ViewBuilder private var words: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let d = coming.days.first(where: { $0.date == pick }) {
                Text(verbatim: long(d.date)).font(.headline)
                if !d.exams.isEmpty { Text(verbatim: exam(d)).font(.subheadline).foregroundStyle(theme.accent) }
                ForEach(d.work.lessons) { p in
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Dot(color: Palette.color(store.colorIndex(for: p.subjectID)))
                        Text(verbatim: p.name).lineLimit(2)
                        Spacer(minLength: 6)
                        Text(verbatim: Fmt.duration(store.estimate(for: p, defaultHours: settings.defaultLessonHours).remaining)).monospacedDigit().foregroundStyle(.secondary).layoutPriority(1)
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
                if d.work.lessons.isEmpty { Text("Nothing stands on this day.").font(.subheadline).foregroundStyle(.secondary) }
            } else {
                let facts = facts
                ForEach(facts, id: \.name) { x in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: x.name).font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: x.value).font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                }
                if facts.isEmpty { Text("Nothing is coming yet.").font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var facts: [(name: String, value: String)] {
        var out: [(name: String, value: String)] = []
        if !coming.all.lessons.isEmpty { out.append((Lang.t("In all"), text(coming.all))) }
        if let d = coming.days.first(where: { $0.date == coming.heaviest }) { out.append((Lang.t("The heaviest day"), Lang.line([long(d.date), Fmt.duration(d.work.seconds)]))) }
        if let i = coming.days.firstIndex(where: { !$0.exams.isEmpty }) { out.append((exam(coming.days[i]), Lang.line([long(coming.days[i].date), Lang.f("in %@ {day|days}", Fmt.num(i + 1))]))) }
        if !coming.waiting.lessons.isEmpty { out.append((Lang.t("Left over, on no day yet"), text(coming.waiting))) }
        return out
    }

    private func long(_ d: Date) -> String { Heat.formatter("EEEEdMMMM").string(from: d) }
    private func exam(_ d: Ledger.Coming.Day) -> String { Lang.f("Exam of %@", Lang.line(d.exams.compactMap { store.committee($0)?.name })) }
    private func text(_ w: Ledger.Work) -> String { Lang.line((w.seconds >= 60 ? [Fmt.duration(w.seconds)] : []) + [Lang.f("%@ lectures", Fmt.num(w.lessons.count))]) }
}
