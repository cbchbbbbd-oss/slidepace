import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject private var store: Store
    @State private var range: StatsRange = .week

    private var interval: DateInterval? { range.interval() }
    private var sessions: [StudySession] { store.sessions(in: interval) }

    var body: some View {
        List {
            Section {
                Picker("Range", selection: $range) {
                    ForEach(StatsRange.allCases) { r in Text(r.title).tag(r) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("statsRange")
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                let total = sessions.reduce(0) { $0 + $1.activeSeconds }
                let slides = sessions.reduce(0) { $0 + $1.slides }
                let laps = sessions.reduce(0.0) { $0 + $1.laps.reduce(0, +) }
                HStack(alignment: .top, spacing: 12) {
                    Metric(title: "Study time", value: Fmt.duration(total), id: "statsTotal", big: true)
                    Metric(title: "Sessions", value: Fmt.num(sessions.count), id: "statsSessions")
                    Metric(title: "Slides", value: Fmt.num(slides), id: "statsSlides")
                    Metric(title: "Per slide", value: slides > 0 ? Fmt.clock(laps / Double(slides)) : "–", id: "statsAvg")
                }
                .padding(.vertical, 6)
            }

            Section {
                let stops = StopInsight(sessions: sessions)
                NavigationLink { StopsScreen(range: range) } label: {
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

            if let interval, range != .today, !sessions.isEmpty {
                Section {
                    DayChart(bars: store.dayBars(in: interval), interval: interval)
                        .frame(height: 210)
                        .padding(.vertical, 8)
                } header: { Text("By day") }
            }

            Section {
                let totals = store.totals(in: interval)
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

            if !sessions.isEmpty {
                Section {
                    ForEach(sessions.prefix(40)) { s in
                        NavigationLink { SessionDetailView(sessionID: s.id) } label: {
                            SessionRow(session: s, colorIndex: store.colorIndex(for: s.subjectID), noteCount: store.notes(for: s.id).count)
                        }
                    }
                } header: { Text("Sessions") }
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle(Text("Statistics"))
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
        let all = store.sessions.filter { $0.subjectID == subjectID }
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
