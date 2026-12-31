import SwiftUI
import Charts

/// The numbers of a day, a week, a month or a committee, turned like the leaves of a calendar, as on the laptop.
struct StatsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.horizontalSizeClass) private var width
    @State private var kind: StatsKind = .week
    @State private var k = 0
    /// Days whose fold he turned the other way from how it starts (today open, the others shut).
    @State private var flipped: Set<Date> = []

    private struct Page {
        var range: DateInterval?
        var committee: Committee?
        var sessions: [StudySession]
        var figures: StatsFigures
        var against: [StatsAgainst]
        var name: String
        var back: Bool
        var on: Bool
    }

    private func page(now: Date) -> Page {
        let cal = AppCalendar.current
        let order = kind == .committee ? StatsMath.inOrder(store.committees, sessions: store.sittings) : []
        let at = StatsMath.committeeAt(order, current: store.currentCommitteeID, k: k)
        let committee = at.map { order[$0] }
        let range = StatsMath.leaf(kind, now: now, k: k, calendar: cal)
        let l = StatsMath.sessions(store.sittings, kind: kind, range: range, committee: committee?.id)
        let days = kind == .committee ? StatsMath.days(of: l, calendar: cal) : store.daySeconds(subjectID: nil, calendar: cal)
        let figures = StatsMath.figures(l, days: days, range: range)
        let first = store.sittings.map(\.startedAt).min() ?? now
        let back = kind == .committee ? (at ?? 0) > 0 : kind != .all && (range.map { $0.start > first } ?? false)
        let on = kind == .committee ? (at.map { $0 < order.count - 1 } ?? false) : kind != .all && k < 0
        return Page(range: range, committee: committee, sessions: l, figures: figures,
                    against: StatsMath.against(store.sittings, kind: kind, now: now, k: k, seconds: figures.seconds, calendar: cal),
                    name: StatsMath.name(kind, range: range, committee: committee, first: first, calendar: cal), back: back, on: on)
    }

    var body: some View {
        let p = page(now: Date())
        Group {
            if width == .regular {
                HStack(alignment: .top, spacing: 0) {
                    List { leafSections(p) }
                    List { sideSections(p) }.frame(width: 380)
                }
            } else {
                List { leafSections(p); sideSections(p) }
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle(Text("Statistics"))
        .onChange(of: kind) { _, _ in k = 0 }
    }

    @ViewBuilder private func leafSections(_ p: Page) -> some View {
        Section {
            Picker("Range", selection: $kind) {
                ForEach(StatsKind.allCases) { r in Text(r.title).tag(r) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("statsRange")
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }

        Section {
            StatsTurn(name: p.name, turns: kind != .all, back: p.back, on: p.on, away: k != 0,
                      move: { d in
                          let can = d < 0 ? p.back : p.on
                          if can { withAnimation(.snappy) { k += d } }
                      },
                      home: { withAnimation(.snappy) { k = 0 } })
            let f = p.figures
            HStack(alignment: .top, spacing: 12) {
                Metric(title: "Study time", value: Fmt.duration(f.seconds), id: "statsTotal", big: true)
                if kind == .day {
                    Metric(title: "Sessions", value: Fmt.num(f.sessions), id: "statsSessions")
                } else {
                    Metric(title: LocalizedStringKey(Lang.f("On a day of study, %@ of them", Fmt.num(f.studyDays))),
                           value: f.perStudyDay.map { Fmt.duration($0) } ?? "–", id: "statsPerDay")
                }
                Metric(title: "Slides", value: f.slides > 0 ? Fmt.num(f.slides) : "–", id: "statsSlides")
                if kind == .day {
                    Metric(title: "The longest session", value: f.sessions > 0 ? Fmt.duration(f.longest) : "–", id: "statsLongest")
                } else {
                    Metric(title: LocalizedStringKey(f.best.map { Lang.f("Best day, %@", Heat.formatter("dMMM").string(from: $0)) } ?? Lang.t("Best day")),
                           value: f.best != nil ? Fmt.duration(f.bestSeconds) : "–", id: "statsBest")
                }
            }
            .padding(.vertical, 6)
            .contentTransition(.numericText())
            .animation(.snappy, value: f)
            if !p.against.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(p.against.enumerated()), id: \.offset) { _, a in
                        Label { Text(verbatim: a.text(kind)) } icon: {
                            Image(systemName: a.difference >= 60 ? "arrow.up" : a.difference <= -60 ? "arrow.down" : "equal")
                        }
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("against")
            }
        } footer: {
            if k == 0, !p.against.isEmpty { Text("Counted up to this hour in both.") }
        }

        if kind != .day, !p.sessions.isEmpty, let span = chartSpan(p) {
            Section {
                DayChart(bars: bars(p.sessions), interval: span)
                    .frame(height: 210)
                    .padding(.vertical, 8)
            } header: { Text("Day by day") }
        }

        if kind == .day, let r = p.range {
            Section { CardRow { _ in DayLedger(day: r.start) } }
        }
        if kind == .committee {
            Section { CardRow { w in YearLedger(width: w) } }
        }

        if !p.sessions.isEmpty {
            Section {
                let today = AppCalendar.current.startOfDay(for: Date())
                ForEach(Array(StatsMath.byDay(p.sessions, calendar: AppCalendar.current).prefix(40))) { d in
                    StatsDayFold(day: d.day, sessions: d.sessions, open: Binding(
                        get: { (d.day == today || kind == .day) != flipped.contains(d.day) },
                        set: { _ in if flipped.contains(d.day) { flipped.remove(d.day) } else { flipped.insert(d.day) } }))
                }
            } header: { Text("Sessions") }
        }
    }

    @ViewBuilder private func sideSections(_ p: Page) -> some View {
        Section {
            let totals = StatsMath.totals(p.sessions, name: { store.displayName($0.subjectID, fallback: $0.subjectName) }, colorIndex: { store.colorIndex(for: $0) })
            if totals.isEmpty {
                Text("Nothing studied in this period yet.").foregroundStyle(.secondary)
            }
            let maxSeconds = totals.first?.seconds ?? 1
            ForEach(totals) { t in
                NavigationLink {
                    SubjectStatsView(subjectID: t.id, fallbackName: t.name)
                } label: {
                    SubjectBarRow(total: t, maxSeconds: maxSeconds)
                }
                .accessibilityIdentifier("statsRow-\(t.name)")
            }
        } header: { Text("By subject") }

        Section {
            let stops = StopInsight(sessions: p.sessions)
            NavigationLink { StopsScreen(range: kind.stopsRange) } label: {
                HStack(spacing: 14) {
                    ArtIcon(name: "hourglass", size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Where the time goes").font(.body.weight(.semibold))
                        Text(stops.count == 0 ? Lang.t("No stops in this period.") : Lang.f("%@ stops, %@ for each hour studied", Fmt.num(stops.count), Fmt.duration(max(60, stops.perHour * 60)))).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if stops.count > 0 { Text(Fmt.duration(max(60, stops.stopped))).font(.body.weight(.semibold).monospacedDigit()) }
                }
            }
            .accessibilityIdentifier("statsStops")
        }
    }

    /// The days the chart covers: the leaf itself, or a committee from its first day to its last.
    private func chartSpan(_ p: Page) -> DateInterval? {
        if let r = p.range { return r }
        let cal = AppCalendar.current
        guard let a = p.sessions.map(\.startedAt).min(), let b = p.sessions.map(\.startedAt).max(),
              let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: b)) else { return nil }
        return DateInterval(start: cal.startOfDay(for: a), end: end)
    }

    /// The minutes of each subject on each day, from the sessions of the leaf alone.
    private func bars(_ l: [StudySession]) -> [DayBar] {
        let cal = AppCalendar.current
        var map: [Date: [UUID: Double]] = [:]
        for s in l { map[cal.startOfDay(for: s.startedAt), default: [:]][s.subjectID, default: 0] += s.activeSeconds / 60 }
        let names = Dictionary(l.map { ($0.subjectID, $0.subjectName) }, uniquingKeysWith: { a, _ in a })
        return map.flatMap { day, subjects in
            subjects.map { id, minutes in DayBar(day: day, subject: store.displayName(id, fallback: names[id] ?? "?"), colorIndex: store.colorIndex(for: id), minutes: minutes) }
        }
        .sorted { ($0.day, $0.subject) < ($1.day, $1.subject) }
    }
}

struct DayChart: View {
    let bars: [DayBar]
    let interval: DateInterval

    var body: some View {
        let names = Array(Set(bars.map(\.subject))).sorted()
        let colors = names.map { n in Palette.color(bars.first { $0.subject == n }?.colorIndex ?? 0) }
        Chart(bars) { b in
            BarMark(x: .value("Day", b.day, unit: .day), y: .value("Minutes", b.minutes))
                .foregroundStyle(by: .value("Subject", b.subject))
                .cornerRadius(3)
        }
        .chartForegroundStyleScale(domain: names, range: colors)
        .chartXScale(domain: interval.start...interval.end)
        .chartYAxisLabel("min")
        .chartXAxis {
            AxisMarks { v in
                AxisGridLine(); AxisTick()
                // our own dates: an Arabic region would otherwise write them in Hijri
                AxisValueLabel { if let d = v.as(Date.self) { Text(verbatim: Heat.formatter("dMMM").string(from: d)) } }
            }
        }
        .chartLegend(position: .bottom, alignment: .leading)
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct SubjectBarRow: View {
    let total: SubjectTotal
    let maxSeconds: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(Palette.color(total.colorIndex)).frame(width: 10, height: 10)
                Text(total.name).font(.body.weight(.semibold))
                Spacer()
                Text(Fmt.duration(total.seconds)).font(.body.weight(.semibold).monospacedDigit())
            }
            GeometryReader { geo in
                Capsule().fill(Palette.color(total.colorIndex).opacity(0.15))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Palette.color(total.colorIndex))
                            .frame(width: max(6, geo.size.width * total.seconds / max(1, maxSeconds)))
                    }
            }
            .frame(height: 6)
            Text(Lang.f("%@ sessions · %@ slides", Fmt.num(total.sessions), Fmt.num(total.slides)))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct SessionRow: View {
    let session: StudySession
    let colorIndex: Int
    var noteCount = 0

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3).fill(Palette.color(colorIndex)).frame(width: 4, height: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.shownSubject).font(.subheadline.weight(.semibold))
                Text(session.fileName.isEmpty ? Lang.t("Untitled") : session.fileName)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 6) {
                    Text(Heat.dateTime(session.startedAt))
                    if session.source == .forest { Image(systemName: "tree.fill").foregroundStyle(Palette.under) }
                    if session.mode != .slides { Image(systemName: session.mode.symbol) }
                    if session.finishedCountdown { Image(systemName: "bell.fill").foregroundStyle(Palette.under) }
                    if noteCount > 0 { Image(systemName: "note.text") }
                }
                .font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(Fmt.duration(session.activeSeconds)).font(.subheadline.weight(.semibold).monospacedDigit())
                if let p = session.pagesDone {
                    Text(Lang.f("%@ pages", Fmt.num(p))).font(.caption).foregroundStyle(.secondary)
                } else if session.slides > 0 {
                    Text(Lang.f("%@ slides", Fmt.num(session.slides))).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("sessionRow-\(session.subjectName)")
    }
}

struct SubjectStatsView: View {
    @EnvironmentObject private var store: Store
    let subjectID: UUID
    let fallbackName: String
    @State private var applied = false

    var body: some View {
        let subject = store.subject(subjectID)
        let all = store.sittings.filter { $0.subjectID == subjectID }
        let total = all.reduce(0) { $0 + $1.activeSeconds }
        let slides = all.reduce(0) { $0 + $1.slides }
        let lapSum = all.reduce(0.0) { $0 + $1.laps.reduce(0, +) }
        List {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    Metric(title: "Study time", value: Fmt.duration(total), id: "subjectTotal", big: true)
                    Metric(title: "Slides", value: Fmt.num(slides))
                    Metric(title: "Per slide", value: slides > 0 ? Fmt.clock(lapSum / Double(slides)) : "–", id: "subjectAvg")
                }
                .padding(.vertical, 6)
            }

            if let subject {
                let model = store.paceModel, history = model.history(subject: subjectID)
                if history.count >= 2 {
                    Section {
                        PaceChart(points: history, tint: subject.color).frame(height: 128).padding(.vertical, 6)
                        LabeledContent("Slides written down", value: Fmt.num(Int(model.seen.filter { $0.subject == subjectID }.reduce(0) { $0 + $1.pages })))
                        if let miss = store.forecastMiss(subjectID: subjectID) {
                            LabeledContent("Forecasts off by", value: "\(Int((miss.share * 100).rounded()))%")
                        }
                    } header: { Text("Your pace") }
                }
            }

            Section {
                if let subject {
                    LabeledContent("Current limit") {
                        Text(Fmt.clock(subject.secondsPerSlide)).monospacedDigit().accessibilityIdentifier("currentLimit")
                    }
                }
                if let c = store.calibration(for: subjectID) {
                    LabeledContent("Your typical slide") {
                        Text(Fmt.clock(c.median)).monospacedDigit().accessibilityIdentifier("typicalLap")
                    }
                    LabeledContent("Suggested limit") {
                        Text(Fmt.clock(c.suggested)).monospacedDigit().fontWeight(.semibold).accessibilityIdentifier("suggestedLimit")
                    }
                    if let subject, subject.secondsPerSlide != c.suggested {
                        Button {
                            store.setTarget(c.suggested, for: subjectID)
                            applied = true
                        } label: {
                            Label("Use \(Fmt.clock(c.suggested)) as the limit", systemImage: "checkmark.circle")
                        }
                        .accessibilityIdentifier("applySuggestion")
                    } else if applied {
                        Label("Limit updated", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.under)
                            .accessibilityIdentifier("suggestionApplied")
                    }
                } else {
                    Text("Study at least 8 slides in this subject to get a suggested limit.")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("calibrationHint")
                }
            } header: {
                Text("Pace")
            } footer: {
                Text("The suggested limit covers 3 out of 4 of your recent slides. Use it once it feels right, then stick to it.")
            }

            Section {
                let files = store.files(for: subjectID)
                if files.isEmpty { Text("No files yet.").foregroundStyle(.secondary) }
                ForEach(files) { f in
                    HStack {
                        Image(systemName: "doc.text").foregroundStyle(Palette.color(subject?.colorIndex ?? 0))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.name).lineLimit(2)
                            if let spp = f.secondsPerPage {
                                Text(Lang.f("%@ pages · %@ per page · %@ sessions", Fmt.num(f.pages), Fmt.clock(spp), Fmt.num(f.sessions)))
                                    .font(.caption).foregroundStyle(.secondary)
                            } else {
                                Text(Lang.f("%@ slides · avg %@", Fmt.num(f.slides), f.averageLap.map { Fmt.clock($0) } ?? "–"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(Fmt.duration(f.seconds)).font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("fileRow-\(f.name)")
                }
            } header: { Text("Files") }

            Section {
                ForEach(all.prefix(60)) { s in
                    NavigationLink { SessionDetailView(sessionID: s.id) } label: {
                        SessionRow(session: s, colorIndex: subject?.colorIndex ?? 0, noteCount: store.notes(for: s.id).count)
                    }
                }
            } header: { Text("Sessions") }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle(Text(subject?.name ?? fallbackName))
    }
}

/// One saved session. It cannot be edited or deleted; notes can be added.
struct SessionDetailView: View {
    @EnvironmentObject private var store: Store
    let sessionID: UUID
    @State private var draft = ""

    var body: some View {
        let s = store.sessions.first { $0.id == sessionID }
        List {
            if let s {
                Section {
                    LabeledContent("Subject", value: s.shownSubject)
                    if let parts = s.parts {
                        ForEach(Array(zip(parts, s.shares).enumerated()), id: \.offset) { _, x in
                            LabeledContent {
                                Text(Lang.line([x.0.done.map { d in x.0.pages.map { "\(d)/\($0)" } ?? Fmt.num(d) }, Fmt.duration(x.1.seconds)].compactMap { $0 }))
                            } label: {
                                Label(x.0.name, systemImage: x.0.finished ? "checkmark.seal.fill" : "doc.text").foregroundStyle(.primary)
                            }
                        }
                    } else if !s.fileName.isEmpty { LabeledContent("Lesson", value: s.fileName) }
                    LabeledContent("Started") { Text(Heat.dateTime(s.startedAt)) }
                    LabeledContent("Ended") { Text(Heat.formatter("jmm").string(from: s.endedAt)) }
                    LabeledContent("Studied", value: Fmt.clock(s.activeSeconds))
                    LabeledContent("Mode") { Text(s.mode.title) }
                    let ways = StudyWay.read(s.method)
                    if !ways.isEmpty { LabeledContent("Study method", value: Lang.line(ways.map(\.title))) }
                    if let e = s.expectedSeconds { LabeledContent("Expected", value: Fmt.duration(Double(e))) }
                    if s.mode == .countdown {
                        LabeledContent("Countdown", value: Fmt.duration(Double(s.targetSeconds)))
                        Label(s.finishedCountdown ? Lang.t("Reached the bell") : Lang.t("Stopped before the bell: the time counts, the awards don't"),
                              systemImage: s.finishedCountdown ? "bell.fill" : "bell.slash")
                            .foregroundStyle(s.finishedCountdown ? Palette.under : .secondary)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("countdownResult")
                    }
                    if let p = s.pagesPlanned { LabeledContent("Pages planned", value: Fmt.num(p)) }
                    if let p = s.pagesDone { LabeledContent("Pages done", value: Fmt.num(p)) }
                    if s.slides > 0 { LabeledContent("Slides", value: Fmt.num(s.slides)) }
                    if let p = s.pagesForPace, p > 0 { LabeledContent("Per page", value: Fmt.clock(s.activeSeconds / Double(p))) }
                    if let sitting = s.sitting { LabeledContent("Part of one sitting of", value: Fmt.duration(sitting.seconds)) }
                    if let stops = s.pauses, !stops.isEmpty {
                        LabeledContent("Stops", value: Lang.line([Fmt.num(stops.count), Fmt.duration(max(60, s.pausedSeconds))]))
                        ForEach(stops) { p in
                            let r = PauseReason.read(p.reason)
                            Label { HStack { Text(r?.title ?? Lang.t("Not said")); Spacer(); Text(verbatim: "\(Fmt.time(p.start))   \(p.seconds < 60 ? Fmt.clock(p.seconds) : Fmt.duration(p.seconds))").monospacedDigit().foregroundStyle(.secondary) }.font(.subheadline) } icon: { Image(systemName: r?.symbol ?? "questionmark").foregroundStyle(.secondary) }
                        }
                    }
                    if s.source == .forest { Label(s.withered ? "From Forest (tree withered)" : "From Forest", systemImage: "tree") }
                    if s.recovered { Label("Recovered after the app closed", systemImage: "arrow.counterclockwise") }
                    if !s.note.isEmpty { Text(s.note).foregroundStyle(.secondary) }
                } footer: {
                    Text("This record is permanent and cannot be changed or deleted.")
                }
                Section {
                    ForEach(store.notes(for: s.id)) { n in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(n.text)
                            Text(Heat.dateTime(n.createdAt))
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                        .accessibilityIdentifier("noteRow")
                    }
                    HStack {
                        TextField("Add a note or correction", text: $draft, axis: .vertical)
                            .accessibilityIdentifier("noteField")
                        Button("Add") {
                            store.addNote(draft, to: s.id)
                            draft = ""
                        }
                        .disabled(draft.trimmed.isEmpty)
                        .accessibilityIdentifier("addNoteButton")
                    }
                } header: { Text("Notes") }
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle(Text("Session"))
    }
}
