import SwiftUI

// MARK: Plan: committees and the lessons / PDFs of each subject

/// The committees of the year, one after the other: what is over, where you are, and how long to each exam. A touch goes to that one.
struct YearStrip: View {
    let year: [YearPart]
    let onPick: (UUID) -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { g in
            let w = YearPart.widths(year), room = g.size.width - 6 * CGFloat(year.count - 1)
            HStack(alignment: .top, spacing: 6) {
                ForEach(Array(year.enumerated()), id: \.element.id) { i, x in
                    Button { onPick(x.id) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            GeometryReader { b in
                                Capsule().fill(Color.primary.opacity(0.10))
                                if x.share > 0 { Capsule().fill(x.now ? theme.accent : Color.secondary.opacity(0.55)).frame(width: max(5, b.size.width * x.share)) }
                            }
                            .frame(height: 5).padding(.bottom, 4)
                            Text(verbatim: x.name).font(.subheadline.weight(x.now ? .semibold : .regular)).lineLimit(1)
                            Text(verbatim: x.days > 0 ? Lang.f("%@ days", Fmt.num(x.days)) : x.days == 0 ? Lang.t("Exam today") : Heat.formatter("dMMM").string(from: x.to))
                                .font(.caption.monospacedDigit()).foregroundStyle(x.now ? theme.accent : .secondary).lineLimit(1)
                        }
                        .frame(width: room * w[i], alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(x.now ? .isSelected : [])
                    .accessibilityIdentifier("year-\(x.name)")
                }
            }
        }
        .frame(height: 54).padding(.vertical, 6)
        .accessibilityIdentifier("yearStrip")
    }
}

struct PlanScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    @State private var editingCommittee: Committee?
    @State private var newCommittee = false
    @State private var addingTo: Subject?
    @State private var importing = false

    var body: some View {
        List {
            Group {
            Section {
                HStack(spacing: 14) {
                    ArtIcon(name: "exam", size: 54)
                    Text("A committee is one exam block. Every subject shares it, so you set it once and each session counts toward it.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                let year = YearPart.line(store.committees, lessons: store.lessons, current: store.currentCommitteeID, now: Date())
                if !year.isEmpty { YearStrip(year: year) { store.setCurrentCommittee($0) } }
                ForEach(Array(store.committees.reversed())) { c in committeeRow(c) }
                Button { newCommittee = true } label: { Label("New committee", systemImage: "plus.circle.fill") }
                    .accessibilityIdentifier("newCommittee")
                Button { importing = true } label: { Label("Insert timetable", systemImage: "tray.and.arrow.down") }
                    .accessibilityIdentifier("planImport")
            } header: {
                Text("Committees")
            }

            if let c = store.currentCommittee {
                if store.lessons.contains(where: \.scheduled) { Section { CardRow { w in AheadLedger(width: w) } } }
                ForEach(store.activeSubjects) { s in subjectSection(s, committee: c) }
            }
            }
            .themedRows()
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle(Text("Plan"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { InsightsScreen() } label: { Label("Forecast", systemImage: "brain.head.profile") }
                    .accessibilityIdentifier("openInsights")
            }
        }
        .sheet(isPresented: $importing) { ImportScheduleSheet(file: nil).environmentObject(store).environmentObject(settings).appEnvironment(settings) }
        .sheet(isPresented: $newCommittee) {
            CommitteeEditor(committee: nil) { name, date in store.addCommittee(name: name, examDate: date) }
                .appEnvironment(settings)
        }
        .sheet(item: $editingCommittee) { c in
            CommitteeEditor(committee: c) { name, date in
                var n = c; n.name = name; n.examDate = date
                store.updateCommittee(n)
            }
            .appEnvironment(settings)
        }
        .sheet(item: $addingTo) { s in
            LessonEditor(subject: s) { name, pages in
                if let id = store.currentCommitteeID { store.addLesson(subjectID: s.id, committeeID: id, name: name, pages: pages) }
            }
            .appEnvironment(settings)
        }
    }

    private func committeeRow(_ c: Committee) -> some View {
        let current = store.currentCommitteeID == c.id
        return HStack(spacing: 12) {
            Button { store.setCurrentCommittee(c.id) } label: {
                Image(systemName: current ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 22)).foregroundStyle(current ? theme.accent : .secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Make current"))
            .accessibilityIdentifier("selectCommittee-\(c.name)")
            VStack(alignment: .leading, spacing: 2) {
                Text(c.name).font(theme.titleFont(18))
                HStack(spacing: 8) {
                    Text(Fmt.duration(store.seconds(subjectID: nil, committeeID: c.id)))
                    if let d = c.examDate { Text("· " + Lang.f("Exam %@", Heat.formatter("dMMMyyyy").string(from: d))) }
                    if current { Text("· " + Lang.t("Current")).foregroundStyle(theme.accent) }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { editingCommittee = c } label: { Image(systemName: "pencil").frame(width: 34, height: 34) }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Edit"))
                .accessibilityIdentifier("editCommittee-\(c.name)")
        }
    }

    private func subjectSection(_ s: Subject, committee c: Committee) -> some View {
        let plan = store.plannedLessons(subjectID: s.id, committeeID: c.id)
        let f = store.forecast(subjectID: s.id, committeeID: c.id, defaultHours: settings.defaultLessonHours)
        return Section {
            ForEach(plan) { p in LessonRow(lesson: p) }
            Button { addingTo = s } label: {
                Label { Text("Add lesson / PDF") } icon: { ArtIcon(name: "notebook", size: 24) }
            }
                .accessibilityIdentifier("addLesson-\(s.name)")
        } header: {
            HStack {
                Circle().fill(s.color).frame(width: 9, height: 9)
                Text(s.name)
                Spacer()
                Text(verbatim: Lang.line([Lang.f("%@ this committee", Fmt.duration(f.studied))] + (plan.isEmpty ? [] : ["\(f.lessonsDone)/\(plan.count)"])))
            }
        } footer: {
            if f.lessonsLeft > 0 {
                Text(Lang.f("About %@ left.", Fmt.duration(f.remaining)))
            }
        }
    }
}

struct LessonRow: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    let lesson: PlannedLesson
    @State private var editing = false

    var body: some View {
        let e = store.estimate(for: lesson, defaultHours: settings.defaultLessonHours)
        HStack(spacing: 12) {
            Button { store.setLessonDone(lesson.id, done: !lesson.isDone) } label: {
                Image(systemName: lesson.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22)).foregroundStyle(lesson.isDone ? Palette.under : .secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(Lang.t(lesson.isDone ? "Mark not done" : "Mark done")))
            .accessibilityIdentifier("lessonCheck-\(lesson.name)")
            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.name).strikethrough(lesson.isDone)
                HStack(spacing: 6) {
                    if let d = lesson.day { Text(DayText.short(d)) }
                    if let p = lesson.pages { Text(Lang.f("%@ pages", Fmt.num(p))) }
                    Text(Lang.f("studied %@", Fmt.duration(e.studied)))
                    if !lesson.isDone {
                        Text("· " + e.leftText)
                        Text(basis(e.basis)).foregroundStyle(.tertiary)
                    }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .swipeActions(edge: .trailing) {
            Button { editing = true } label: { Label("Edit", systemImage: "pencil") }.tint(.blue)
            Button { store.dropLesson(lesson.id) } label: { Label("Remove from plan", systemImage: "minus.circle") }.tint(.gray)
        }
        .contextMenu {
            Button { editing = true } label: { Label("Edit", systemImage: "pencil") }
            Button { store.dropLesson(lesson.id) } label: { Label("Remove from plan", systemImage: "minus.circle") }
                .accessibilityIdentifier("dropLesson")
        }
        .sheet(isPresented: $editing) {
            LessonEditor(subject: store.subject(lesson.subjectID), name: lesson.name, pages: lesson.pages) { name, pages in
                var p = lesson; p.name = name; p.pages = pages
                store.updateLesson(p)
            }
            .appEnvironment(settings)
        }
    }

    private func basis(_ b: EstimateBasis) -> String {
        switch b {
        case .pages: return Lang.t("(your page pace)")
        case .lessons: return Lang.t("(your average lesson)")
        case .standard: return Lang.t("(default)")
        }
    }
}

struct CommitteeEditor: View {
    @Environment(\.dismiss) private var dismiss
    let committee: Committee?
    let onSave: (String, Date?) -> Void
    @State private var name = ""
    @State private var hasExam = false
    @State private var exam = Date().addingTimeInterval(21 * 86400)

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, e.g. Committee 304", text: $name).autocorrectionDisabled()
                    .accessibilityIdentifier("committeeName")
                Toggle("Exam date", isOn: $hasExam).accessibilityIdentifier("committeeHasExam")
                if hasExam {
                    DatePicker("Exam", selection: $exam, displayedComponents: .date)
                        .environment(\.calendar, AppCalendar.current)
                        .accessibilityIdentifier("committeeExamDate")
                }
            }
            .navigationTitle(Text(Lang.t(committee == nil ? "New committee" : "Edit committee")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("committeeCancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(name, hasExam ? exam : nil); dismiss() }
                        .accessibilityIdentifier("committeeSave")
                }
            }
            .onAppear {
                if let c = committee { name = c.name; hasExam = c.examDate != nil; exam = c.examDate ?? exam }
            }
        }
    }
}

struct LessonEditor: View {
    @Environment(\.dismiss) private var dismiss
    let subject: Subject?
    var name: String = ""
    var pages: Int? = nil
    let onSave: (String, Int?) -> Void
    @State private var text = ""
    @State private var pagesText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Lesson or PDF name", text: $text).autocorrectionDisabled().accessibilityIdentifier("lessonName")
                    TextField("Pages (optional)", text: $pagesText).keyboardType(.numberPad).accessibilityIdentifier("lessonPages")
                } footer: {
                    Text("With pages, the estimate uses your real pace per page in this subject.")
                }
            }
            .navigationTitle(Text(subject?.name ?? ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(text, Int(pagesText.filter(\.isNumber)).flatMap { $0 > 0 ? $0 : nil })
                        dismiss()
                    }
                    .disabled(text.trimmed.isEmpty)
                    .accessibilityIdentifier("lessonSave")
                }
            }
            .onAppear { text = name; pagesText = pages.map(String.init) ?? "" }
        }
    }
}

// MARK: Forecast and insights (code only, no AI)

struct InsightsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @State private var copied = false
    @State private var status: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 16) {
                    ArtIcon(name: "brain", size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Forecast").font(theme.titleFont(34))
                        Text("Worked out from your own study history: your pace, your hours, what's left.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                overview
                ForEach(store.activeSubjects) { s in subjectCard(s) }
                CoffeeInsightCard()
                actions
                if let status { Text(status).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("insightStatus") }
            }
            .padding(20)
        }
        .background(WorldBackdrop(style: .quiet))
        .navigationTitle(Text("Forecast"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var overview: some View {
        let best = store.bestHours()
        return Card {
            HStack(alignment: .top, spacing: 12) {
                Metric(title: "Daily average", value: Fmt.duration(store.dailyPace(subjectID: nil)), id: "avgDaily", big: true)
                Metric(title: "This week", value: Fmt.duration(store.weekSeconds()))
                HStack(spacing: 8) {
                    if let top = best.first { ArtIcon(name: (5..<18).contains(top.hour) ? "sun" : "moon", size: 34) }
                    Metric(title: "Best hours", value: best.isEmpty ? "–" : best.map { String(format: "%02d", $0.hour) }.joined(separator: Lang.comma))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let c = store.currentCommittee, let d = c.daysToExam() {
                    Metric(title: "Days to exam", value: Fmt.num(max(0, d)))
                }
            }
        }
    }

    private func subjectCard(_ s: Subject) -> some View {
        let f = store.forecast(subjectID: s.id, committeeID: store.currentCommitteeID, defaultHours: settings.defaultLessonHours)
        let breakdown = store.committeeBreakdown(subjectID: s.id)
        let total = store.seconds(in: nil, subjectID: s.id)
        return Card(tint: s.color) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(s.name).font(theme.titleFont(21))
                    Spacer()
                    Text(Lang.f("%@ in total", Fmt.duration(total))).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                }
                // hours per committee
                if !breakdown.isEmpty {
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            ForEach(Array(breakdown.enumerated()), id: \.offset) { i, b in
                                Rectangle().fill(s.color.opacity(1 - Double(i) * 0.18))
                                    .frame(width: max(3, geo.size.width * b.seconds / max(1, total) - 2))
                            }
                        }
                    }
                    .frame(height: 10)
                    .clipShape(Capsule())
                    FlowRow(items: breakdown.map { b in
                        let name = b.committee?.name ?? Lang.t("Before committees"), time = Fmt.duration(b.seconds)
                        return Lang.isArabic ? Lang.line([name, time]) : "\(name): \(time)"
                    })
                }
                Divider()
                HStack(alignment: .top, spacing: 12) {
                    Metric(title: "Lessons left", value: f.lessonsLeft == 0 && f.lessonsDone == 0 ? "–" : "\(f.lessonsLeft)")
                    Metric(title: "Time left", value: f.lessonsLeft == 0 ? "–" : Fmt.duration(f.remaining))
                    Metric(title: "Your pace", value: Lang.f("%@/day", Fmt.duration(f.dailyPace)))
                    Metric(title: "Finish", value: f.finishDate.map { Heat.formatter("dMMM").string(from: $0) } ?? "–")
                }
                verdict(f)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("forecast-\(s.name)")
    }

    @ViewBuilder private func verdict(_ f: Forecast) -> some View {
        HStack(spacing: 10) {
            ArtIcon(name: "hourglass", size: 26)
            Group {
                if f.lessonsLeft == 0 && f.lessonsDone == 0 {
                    Text("Add the lessons left in Plan to get a finish date.")
                } else if f.lessonsLeft == 0 {
                    Text("Everything planned is done. Revise.")
                } else if let needed = f.neededPerDay, let on = f.onTrack {
                    Text(on ? Lang.f("On track. You need %@ a day and you're doing %@.", Fmt.duration(needed), Fmt.duration(f.dailyPace))
                            : Lang.f("Behind. You need %@ a day; you're doing %@.", Fmt.duration(needed), Fmt.duration(f.dailyPace)))
                        .foregroundStyle(on ? Palette.under : Palette.over)
                } else if f.finishDate == nil {
                    Text("Study this subject a few days and the finish date appears.")
                } else {
                    Text("Set the exam date to see if you're on track.")
                }
            }
            .font(.subheadline.weight(.semibold))
        }
    }

    private var actions: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Plan with AI").font(.headline)
                Text("Copies a prompt with all of your numbers. Paste it into ChatGPT or send it to Sanad.")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = store.planningPrompt(defaultHours: settings.defaultLessonHours,
                                                                         availableToday: settings.plannedHoursToday)
                        copied = true
                        status = Lang.t("Copied. Paste it into ChatGPT.")
                    } label: { Label(Lang.t(copied ? "Copied" : "Copy prompt"), systemImage: copied ? "checkmark" : "doc.on.doc") }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("copyPrompt")
                    Button {
                        Task {
                            let ok = await SanadSync.shared.sendPlan(store: store, settings: settings)
                            status = ok ? Lang.t("Today's plan sent to Sanad.") : SanadSync.shared.statusText
                        }
                    } label: { Label("Send plan to Sanad", systemImage: "paperplane") }
                        .buttonStyle(.bordered)
                        .disabled(!settings.hasWebhook)
                        .accessibilityIdentifier("sendPlan")
                    Button {
                        Task {
                            let c = store.todaysChallenge() ?? store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
                            let blocks = CalendarExport.blocks(store: store, challenge: c, defaultHours: settings.defaultLessonHours)
                            if let n = await CalendarExport.add(blocks) {
                                status = Lang.f("Added %@ blocks to your calendar.", Fmt.num(n))
                            } else {
                                status = Lang.t("Calendar access is off. Turn it on in Settings › Privacy › Calendars.")
                            }
                        }
                    } label: { Label("Add today to Calendar", systemImage: "calendar.badge.plus") }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("addToCalendar")
                }
            }
        }
    }
}

/// Small capsules that wrap onto new lines.
struct FlowRow: View {
    let items: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { ForEach(items, id: \.self) { chip($0) } }
            VStack(alignment: .leading, spacing: 6) { ForEach(items, id: \.self) { chip($0) } }
        }
    }
    private func chip(_ t: String) -> some View {
        Text(t).font(.caption.weight(.medium)).padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
    }
}
