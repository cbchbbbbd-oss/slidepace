import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// A file handed to SlidePace from another app.
struct IncomingFile: Identifiable {
    let id = UUID()
    var name: String
    var data: Data
}

enum DayText {
    static func full(_ stamp: String) -> String { AppSettings.date(from: stamp).map { Heat.formatter("EEEEdMMMM").string(from: $0) } ?? stamp }
    static func short(_ stamp: String) -> String { AppSettings.date(from: stamp).map { Heat.formatter("EEEdMMM").string(from: $0) } ?? stamp }
    /// "08:30–09:20", always left to right.
    static func hours(_ a: String?, _ b: String?) -> String? { a.map { "\u{200E}" + $0 + (b.map { "–" + $0 } ?? "") } }
}

// MARK: The day's lectures on the home screen

/// The committee day by day: today is open, earlier days fold away, and what piled up waits at the end, subject by subject.
struct DayLecturesPanel: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    let onStart: (PlannedLesson) -> Void

    @State private var importing = false
    @State private var messaging = false
    @State private var finishing: PlannedLesson?
    @State private var editing: PlannedLesson?
    @State private var today = AppSettings.dayStamp()
    @AppStorage("lectureFolds") private var savedFolds = ""
    @AppStorage("lecturesOldestFirst") private var oldestFirst = false

    private var folds: LectureFolds { LectureFolds(savedFolds, today: today) }
    private func fold(_ change: (inout LectureFolds) -> Void) {
        var f = folds
        change(&f)
        withAnimation(.snappy) { savedFolds = f.saved }
    }
    /// Midnight, or coming back the next morning: the new day's lectures open.
    private func checkDay() {
        let now = AppSettings.dayStamp()
        if now != today { withAnimation(.snappy) { today = now } }
    }

    var body: some View {
        Card(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if store.hasSchedule { schedule } else { invitation }
            }
        }
        .sheet(isPresented: $importing) { ImportScheduleSheet(file: nil).environmentObject(store).environmentObject(settings).appEnvironment(settings) }
        .sheet(isPresented: $messaging) { ScheduleMessageSheet().environmentObject(store).environmentObject(settings).appEnvironment(settings) }
        .sheet(item: $finishing) { p in FinishLessonSheet(lesson: p).environmentObject(store).environmentObject(settings).appEnvironment(settings) }
        .sheet(item: $editing) { p in LectureEditor(lesson: p).environmentObject(store).environmentObject(settings).appEnvironment(settings) }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in checkDay() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in checkDay() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in checkDay() }
        .onAppear { checkDay() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dayLectures")
    }

    private var invitation: some View {
        HStack(alignment: .center, spacing: 16) {
            PixelArt(name: "PixelNotebook", size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text("Put your committee's timetable in").font(theme.titleFont(20))
                Text("Choose the Word, PDF, Excel or a photo of it. Every day's lectures then appear here by themselves.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button { importing = true } label: { Label("Insert timetable", systemImage: "tray.and.arrow.down").foregroundStyle(theme.onAccent).padding(.horizontal, 6) }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 6)
                    .accessibilityIdentifier("importSchedule")
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    @ViewBuilder private var schedule: some View {
        let now = store.lectures(on: today)
        let open = now.filter { $0.counts && !$0.isDone }
        let days = store.lectureDays(through: today)
        let piles = store.piles(before: today)
        let waiting = store.undated
        VStack(alignment: .leading, spacing: 4) {
            PanelTitle(title: "Lectures", size: 23) {
                HStack(spacing: 4) {
                    if days.count > 1 {
                        tool(oldestFirst ? "arrow.up" : "arrow.down", oldestFirst ? "Newest day first" : "Oldest day first", "lectureOrder") { withAnimation(.snappy) { oldestFirst.toggle() } }
                    }
                    tool("bubble.left.and.text.bubble.right", "The timetable changed", "scheduleMessage") { messaging = true }
                    tool("tray.and.arrow.down", "Insert timetable", "importSchedule") { importing = true }
                }
            }
            Text(headline(total: now.filter(\.counts).count, open: open.count, piled: 0))
                .font(.subheadline).foregroundStyle(.secondary)
                .accessibilityIdentifier("dayLecturesCount")
        }
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 10)

        if days.isEmpty, let next = store.nextLectureDay(after: today) {
            Text(Lang.f("The first lectures are on %@. The day appears here by itself.", DayText.full(next))).font(.subheadline)
                .padding(.horizontal, 20).padding(.vertical, 12)
        } else if now.isEmpty {
            Text("No lectures today. A good day to clear the pile.").font(.subheadline)
                .padding(.horizontal, 20).padding(.vertical, 12)
        }
        ForEach(oldestFirst ? days : days.reversed(), id: \.self) { d in dayFold(d) }
        if !piles.isEmpty { pile(piles) }
        if !waiting.isEmpty {
            heading(Lang.f("Postponed, no date yet: %@", Fmt.num(waiting.count)), color: .orange)
            ForEach(waiting) { p in row(p, late: false) }
        }
        Color.clear.frame(height: 6)
    }

    /// One day: only its name while closed, its lectures when open.
    @ViewBuilder private func dayFold(_ day: String) -> some View {
        let l = store.lectures(on: day)
        let count = l.filter(\.counts)
        let done = count.filter(\.isDone).count
        let isOpen = folds.days.contains(day)
        VStack(spacing: 0) {
            Divider().opacity(0.7)
            Button { fold { $0.toggle(day: day) } } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Text(DayText.full(day)).font(theme.titleFont(17)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.75)
                            if day == today {
                                Text("Today").font(.caption.weight(.bold)).foregroundStyle(theme.accent)
                                    .padding(.horizontal, 8).padding(.vertical, 2).background(theme.accent.opacity(0.16), in: Capsule())
                            }
                        }
                        // a mark for each lecture in its subject's colour, solid once studied
                        HStack(spacing: 4) {
                            ForEach(count) { p in
                                Capsule().fill((store.subject(p.subjectID)?.color ?? .gray).opacity(p.isDone ? 1 : 0.34)).frame(maxWidth: 26).frame(height: 4)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Spacer(minLength: 6)
                    if !count.isEmpty && done == count.count { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.under).accessibilityHidden(true) }
                    Text(verbatim: "\u{200E}\(done)/\(count.count)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                    chevron(isOpen)
                }
                .padding(.horizontal, 20).padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(Lang.t(isOpen ? "Open" : "Closed")))
            .accessibilityIdentifier("lectureDay-\(day)")
            if isOpen {
                VStack(spacing: 0) { ForEach(l) { p in row(p, late: false) } }
                    .background(theme.accent.opacity(0.045))
                    .transition(.opacity)
            }
        }
    }

    /// Everything left from earlier days: closed it is one line, open it is the subjects, and a subject opens to its numbered lectures.
    @ViewBuilder private func pile(_ piles: [Store.SubjectPile]) -> some View {
        let all = piles.flatMap(\.lessons)
        VStack(spacing: 0) {
            Divider().opacity(0.7)
            Button { fold { $0.pile.toggle() } } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Lang.f("Piled up: %@", Fmt.num(all.count))).font(theme.titleFont(17)).foregroundStyle(Palette.over)
                        Text(left(all)).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 6)
                    chevron(folds.pile)
                }
                .padding(.horizontal, 20).padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(Lang.t(folds.pile ? "Open" : "Closed")))
            .accessibilityIdentifier("piledUp")
            if folds.pile {
                ForEach(piles) { g in subjectPile(g) }.transition(.opacity)
            }
        }
    }

    @ViewBuilder private func subjectPile(_ g: Store.SubjectPile) -> some View {
        let subject = store.subject(g.id)
        let isOpen = folds.subject == g.id
        VStack(spacing: 0) {
            Divider().padding(.leading, 20).opacity(0.7)
            Button { fold { $0.toggle(subject: g.id) } } label: {
                HStack(spacing: 12) {
                    Rectangle().fill(subject?.color ?? .gray).frame(width: 4, height: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(subject?.name ?? "").font(.body.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                        Text(left(g.lessons)).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 6)
                    Text(Fmt.num(g.lessons.count)).font(theme.numberFont(22)).foregroundStyle(subject?.color ?? .secondary)
                    chevron(isOpen)
                }
                .padding(.horizontal, 20).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(Lang.t(isOpen ? "Open" : "Closed")))
            .accessibilityIdentifier("pile-\(subject?.name ?? "")")
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(Array(g.lessons.enumerated()), id: \.element.id) { i, p in row(p, late: true, number: i + 1) }
                }
                .background((subject?.color ?? .gray).opacity(0.07))
                .transition(.opacity)
            }
        }
    }

    private func left(_ l: [PlannedLesson]) -> String {
        Lang.f("about %@ left", Fmt.duration(l.reduce(0) { $0 + store.estimate(for: $1, defaultHours: settings.defaultLessonHours).remaining }))
    }

    private func chevron(_ open: Bool) -> some View {
        Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
            .rotationEffect(.degrees(open ? 180 : 0)).frame(width: 20)
    }

    private func headline(total: Int, open: Int, piled: Int) -> String {
        if total == 0 { return DayText.full(today) }
        let a = open == 0 ? Lang.f("All %@ of today's lectures done", Fmt.num(total)) : Lang.f("%@ of %@ left to study", Fmt.num(open), Fmt.num(total))
        return DayText.full(today) + " · " + a
    }

    private func tool(_ symbol: String, _ title: LocalizedStringKey, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { RoundIcon(symbol: symbol, size: 40, fill: theme.accent.opacity(0.14), ink: theme.accent) }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(title))
            .accessibilityIdentifier(id)
    }

    private func heading(_ t: String, color: Color) -> some View {
        Text(t).font(.subheadline.weight(.bold)).foregroundStyle(color)
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 4)
    }

    private func row(_ p: PlannedLesson, late: Bool, number: Int? = nil) -> some View {
        let subject = store.subject(p.subjectID)
        let cost = store.cost(of: p)
        let e = store.estimate(for: p, defaultHours: settings.defaultLessonHours)
        return VStack(spacing: 0) {
            Divider().padding(.leading, 20).opacity(0.7)
            HStack(alignment: .center, spacing: 12) {
                Rectangle().fill(subject?.color ?? .gray).frame(width: 4).frame(minHeight: 42)
                Button {
                    if p.isDone { store.setLessonDone(p.id, done: false) } else { finishing = p }
                } label: {
                    Image(systemName: p.cancelled ? "xmark.circle" : p.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 25)).foregroundStyle(p.isDone ? Palette.under : .secondary)
                        .frame(width: 34, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(p.cancelled)
                .accessibilityLabel(Text(Lang.t(p.isDone ? "Mark not done" : "I studied it")))
                .accessibilityIdentifier("lectureCheck-\(p.name)")
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: (number.map { Fmt.num($0) + ". " } ?? "") + p.name).font(.body.weight(.semibold)).strikethrough(p.isDone || p.cancelled).foregroundStyle(p.isDone || p.cancelled ? .secondary : .primary).lineLimit(2)
                    HStack(spacing: 6) {
                        if late, let d = p.day { Text(DayText.short(d)).foregroundStyle(Palette.over) } else if let h = DayText.hours(p.start, nil) { Text(verbatim: h).monospacedDigit() }
                        Text(subject?.name ?? "").foregroundStyle(subject?.color ?? .secondary).fontWeight(.semibold)
                        if p.cancelled { Text("Cancelled").foregroundStyle(Palette.over) } else {
                            if p.online { Text("Online") }
                            if let t = p.lecturer { Text(t) }
                        }
                    }
                    .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    Text(detail(p, cost: cost, estimate: e)).font(.footnote).foregroundStyle(p.isDone ? Palette.under : .secondary).lineLimit(1).minimumScaleFactor(0.8)
                        .accessibilityIdentifier("lectureCost-\(p.name)")
                }
                Spacer(minLength: 4)
                if !p.isDone && !p.cancelled && subject != nil {
                    Button { onStart(p) } label: { RoundIcon(symbol: "play.fill", size: 38, fill: subject?.color ?? theme.accent, ink: .white) }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(Text("Start studying"))
                        .accessibilityIdentifier("lectureStart-\(p.name)")
                }
                Menu {
                    Button { editing = p } label: { Label("Edit", systemImage: "pencil") }
                    if p.cancelled {
                        Button { change(p) { $0.cancelled = false } } label: { Label("Not cancelled", systemImage: "arrow.uturn.backward") }
                    } else {
                        Button { change(p) { $0.day = ScheduleDates.add(1, to: AppSettings.dayStamp()) } } label: { Label("Move to tomorrow", systemImage: "arrow.right.circle") }
                        Button { change(p) { $0.cancelled = true } } label: { Label("Lecture cancelled", systemImage: "xmark.circle") }
                    }
                    Button { store.dropLesson(p.id) } label: { Label("Cross it off", systemImage: "minus.circle") }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 15, weight: .bold)).rotationEffect(.degrees(90)).frame(width: 32, height: 44).foregroundStyle(.secondary).contentShape(Rectangle())
                }
                .accessibilityLabel(Text("More"))
                .accessibilityIdentifier("lectureMenu-\(p.name)")
            }
            .padding(.leading, 20).padding(.trailing, 8).padding(.vertical, 9)
        }
    }

    private func change(_ p: PlannedLesson, _ edit: (inout PlannedLesson) -> Void) {
        guard var n = store.lesson(p.id) else { return }
        edit(&n)
        store.updateLesson(n)
    }

    /// "Took 1h 5m · 32 pages · 2:01 a page" once it's done; how long it should take before.
    private func detail(_ p: PlannedLesson, cost: LessonCost, estimate e: LessonEstimate) -> String {
        var parts: [String] = []
        if p.isDone {
            parts.append(cost.seconds > 0 ? Lang.f("Took %@", Fmt.duration(cost.seconds)) : Lang.t("Done"))
            if let n = cost.pages { parts.append(Lang.f("%@ pages", Fmt.num(n))) }
            if let r = cost.perPage { parts.append(Lang.f("%@ a page", Fmt.clock(r))) }
        } else if p.cancelled { return "" } else {
            if cost.seconds >= 60 { parts.append(Lang.f("studied %@", Fmt.duration(cost.seconds))) }
            parts.append(e.leftText)
            if let n = p.pages { parts.append(Lang.f("%@ pages", Fmt.num(n))) }
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: "I studied it"

struct FinishLessonSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let lesson: PlannedLesson
    @State private var pages = ""
    @State private var hours = 0
    @State private var minutes = 0

    var body: some View {
        let cost = store.cost(of: lesson)
        let extra = Double(hours * 3600 + minutes * 60)
        let total = cost.seconds + extra
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Studied with the timer") { Text(Fmt.duration(cost.seconds)).monospacedDigit().accessibilityIdentifier("finishTimed") }
                    HStack {
                        Text("Pages")
                        Spacer()
                        TextField("How many?", text: $pages).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(maxWidth: 140).accessibilityIdentifier("finishPages")
                    }
                    Stepper(value: $hours, in: 0...12) { LabeledContent("Hours without the timer") { Text(Fmt.num(hours)).monospacedDigit() } }
                        .accessibilityIdentifier("finishHours")
                    Stepper(value: $minutes, in: 0...55, step: 5) { LabeledContent("Minutes without the timer") { Text(Fmt.num(minutes)).monospacedDigit().accessibilityIdentifier("finishMinutesValue") } }
                        .accessibilityIdentifier("finishMinutes")
                } footer: {
                    Text("Add time only if neither the timer nor Forest recorded it, so nothing is counted twice.")
                }
                Section {
                    LabeledContent("This lesson cost you") { Text(Fmt.duration(total)).font(.headline).monospacedDigit().accessibilityIdentifier("finishTotal") }
                    if let n = Int(pages.filter(\.isNumber)), n > 0, total > 0 { LabeledContent("Per page") { Text(Fmt.clock(total / Double(n))).monospacedDigit() } }
                }
            }
            .navigationTitle(Text(lesson.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("finishCancel") } }
            .safeAreaInset(edge: .bottom) {
                Button {
                    store.finishLesson(lesson.id, pages: Int(pages.filter(\.isNumber)), extraSeconds: extra)
                    WorldEngine.shared.pulse("done")
                    dismiss()
                } label: { Label("I studied it", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity, minHeight: 34) }
                    .buttonStyle(.borderedProminent).controlSize(.large).padding(20)
                    .accessibilityIdentifier("finishSave")
            }
            .onAppear { pages = cost.pages.map(String.init) ?? "" }
        }
    }
}

// MARK: Changing one lecture by hand

struct LectureEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let lesson: PlannedLesson
    @State private var name = ""
    @State private var pages = ""
    @State private var hasDay = false
    @State private var day = Date()
    @State private var time = Date()
    @State private var hasTime = false
    @State private var lecturer = ""
    @State private var online = false
    @State private var cancelled = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Lesson or PDF name", text: $name).accessibilityIdentifier("lectureName")
                    TextField("Pages (optional)", text: $pages).keyboardType(.numberPad).accessibilityIdentifier("lecturePages")
                    TextField("Lecturer (optional)", text: $lecturer).accessibilityIdentifier("lectureLecturer")
                }
                Section {
                    Toggle("Has a day", isOn: $hasDay).accessibilityIdentifier("lectureHasDay")
                    if hasDay { DatePicker("Day", selection: $day, displayedComponents: .date).accessibilityIdentifier("lectureDay") }
                    Toggle("Has a time", isOn: $hasTime)
                    if hasTime { DatePicker("Starts", selection: $time, displayedComponents: .hourAndMinute) }
                    Toggle("Online", isOn: $online).accessibilityIdentifier("lectureOnline")
                    Toggle("Cancelled", isOn: $cancelled).accessibilityIdentifier("lectureCancelled")
                }
            }
            .navigationTitle(Text(store.subject(lesson.subjectID)?.name ?? ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save(); dismiss() }.disabled(name.trimmed.isEmpty).accessibilityIdentifier("lectureSave") }
            }
            .onAppear {
                name = lesson.name; pages = lesson.pages.map(String.init) ?? ""; lecturer = lesson.lecturer ?? ""; online = lesson.online; cancelled = lesson.cancelled
                hasDay = lesson.day != nil; day = lesson.day.flatMap(AppSettings.date(from:)) ?? Date()
                hasTime = lesson.start != nil
                time = AppCalendar.current.date(byAdding: .minute, value: lesson.start.map(ScheduleDates.minutes) ?? 510, to: AppCalendar.current.startOfDay(for: Date())) ?? Date()
            }
        }
    }

    private func save() {
        guard var p = store.lesson(lesson.id) else { return }
        p.name = name; p.pages = Int(pages.filter(\.isNumber)).flatMap { $0 > 0 ? $0 : nil }
        p.lecturer = lecturer.trimmed.isEmpty ? nil : lecturer.trimmed
        p.online = online; p.cancelled = cancelled
        p.day = hasDay ? AppSettings.dayStamp(day) : nil
        if hasTime {
            let c = AppCalendar.current.dateComponents([.hour, .minute], from: time)
            let m = (c.hour ?? 8) * 60 + (c.minute ?? 0)
            let length = p.start.flatMap { a in p.end.map { ScheduleDates.minutes($0) - ScheduleDates.minutes(a) } } ?? 50
            p.start = ScheduleDates.clock(m); p.end = ScheduleDates.clock(m + max(10, length))
        } else { p.start = nil; p.end = nil }
        p.scheduled = p.scheduled || hasDay
        store.updateLesson(p)
    }
}

// MARK: Insert a timetable

struct ImportScheduleSheet: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let file: IncomingFile?

    @State private var picking = false
    @State private var photo: PhotosPickerItem?
    @State private var reading = false
    @State private var error: String?
    @State private var draft: ScheduleDraft?
    @State private var intoCurrent = false
    @State private var pasted = ""
    @State private var copied = false
    @State private var result: ScheduleImportResult?
    @State private var showPaste = false

    var body: some View {
        NavigationStack {
            Group {
                if let result { done(result) } else if draft != nil { preview } else { choose }
            }
            .navigationTitle(Text("Insert timetable"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if result == nil { Button("Cancel") { dismiss() }.accessibilityIdentifier("importCancel") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let d = draft, result == nil {
                        Button { insert() } label: { Text(Lang.f("Insert %@", Fmt.num(d.lectures.filter(\.include).count))).bold() }
                            .disabled(!d.lectures.contains { $0.include } || (d.name.trimmed.isEmpty && !intoCurrent))
                            .accessibilityIdentifier("importConfirm")
                    }
                }
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: ScheduleFileReader.types) { r in
            guard case .success(let url) = r else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            guard let d = try? Data(contentsOf: url) else { error = Lang.t("This file could not be opened."); return }
            read(d, url.lastPathComponent)
        }
        .onChange(of: photo) { _, p in
            guard let p else { return }
            Task { if let d = try? await p.loadTransferable(type: Data.self) { read(d, "photo.jpg") } else { error = Lang.t("This file could not be opened.") } }
        }
        .onAppear {
            if let file, draft == nil { read(file.data, file.name) }
            // the automated tests can't use the system file window
            if LaunchOptions.isUITest, let f = LaunchOptions.value(after: "-scheduleFile"), draft == nil, let u = URL(string: f) {
                Task { if let (d, _) = try? await URLSession.shared.data(from: u) { read(d, u.lastPathComponent) } }
            }
        }
    }

    private var choose: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Text("The app reads the days, hours, subjects, titles and lecturers, and shows you everything before saving it.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button { picking = true } label: { Label("Choose a file (Word, PDF, Excel)", systemImage: "doc.badge.plus").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("importPickFile")
                    PhotosPicker(selection: $photo, matching: .images) { Label("Choose a photo or screenshot", systemImage: "photo").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("importPickPhoto")
                    if reading { HStack(spacing: 10) { ProgressView(); Text("Reading the timetable…") }.accessibilityIdentifier("importReading") }
                    if let error { Text(error).font(.subheadline).foregroundStyle(Palette.over).accessibilityIdentifier("importError") }
                }
                .padding(.vertical, 6)
            }
            Section {
                DisclosureGroup(isExpanded: $showPaste) {
                    TextEditor(text: $pasted).frame(minHeight: 130).font(.footnote.monospaced()).accessibilityIdentifier("importText")
                    Button { read(Data(pasted.utf8), "pasted.txt") } label: { Label("Read this text", systemImage: "text.viewfinder") }
                        .disabled(pasted.trimmed.isEmpty)
                        .accessibilityIdentifier("importReadText")
                    Button { UIPasteboard.general.string = ScheduleReader.prompt; copied = true } label: { Label(Lang.t(copied ? "Copied" : "Copy the request for ChatGPT"), systemImage: copied ? "checkmark" : "doc.on.doc") }
                        .accessibilityIdentifier("importCopyPrompt")
                } label: {
                    Text("Paste text, or read it with ChatGPT").accessibilityIdentifier("importPaste")
                }
            } footer: {
                Text("If a file is hard to read: copy the request, send it to ChatGPT with the file, and paste the answer here.")
            }
        }
    }

    private func read(_ data: Data, _ name: String) {
        reading = true; error = nil
        let today = AppSettings.dayStamp(), known = store.knownLecturers
        Task {
            do {
                let d = try await ScheduleFileReader.read(data: data, fileName: name, today: today, lecturers: known)
                intoCurrent = store.currentCommittee.map { MedSubject.plain($0.name) == MedSubject.plain(d.name) || number($0.name) == number(d.name) && number(d.name) != nil } ?? false
                draft = d
            } catch { self.error = error.localizedDescription }
            reading = false
        }
    }

    private func number(_ s: String) -> Int? { Int(s.filter(\.isNumber)) }

    private var binding: Binding<ScheduleDraft> { Binding(get: { draft ?? ScheduleDraft() }, set: { draft = $0 }) }

    private var preview: some View {
        let d = draft ?? ScheduleDraft()
        let subjects = Array(Set(d.lectures.map(\.subject))).sorted()
        return Form {
            Section {
                if store.currentCommittee != nil {
                    Picker("Where to", selection: $intoCurrent) {
                        Text("A new committee").tag(false)
                        Text(store.currentCommittee?.name ?? "").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("importTarget")
                }
                if !intoCurrent { TextField("Committee name", text: binding.name).accessibilityIdentifier("importName") }
                LabeledContent("Lectures") { Text(Fmt.num(d.lectures.count)).monospacedDigit().accessibilityIdentifier("importCount") }
                if let a = d.days.first, let b = d.days.last { LabeledContent("Days") { Text(verbatim: DayText.short(a) + " – " + DayText.short(b)) } }
                if let e = d.examDay { LabeledContent("Exam") { Text(verbatim: DayText.full(e) + (d.examStart.map { " · \u{200E}" + $0 } ?? "")).accessibilityIdentifier("importExam") } }
            } header: { Text("Is this right?") } footer: {
                if !d.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 4) { ForEach(d.notes, id: \.self) { n in Label(note(n), systemImage: "exclamationmark.triangle").foregroundStyle(.orange) } }
                        .accessibilityIdentifier("importNotes")
                }
            }
            Section {
                ForEach(subjects, id: \.self) { s in
                    HStack {
                        Circle().fill(store.subject(matching: s)?.color ?? Color.secondary).frame(width: 10, height: 10)
                        Text(s.isEmpty ? Lang.t("No subject in the file") : s).foregroundStyle(s.isEmpty ? Palette.over : .primary)
                        Spacer()
                        Text(Fmt.num(d.lectures.filter { $0.subject == s }.count)).monospacedDigit().foregroundStyle(.secondary)
                        if let mine = store.subject(matching: s), !s.isEmpty { Text(Lang.f("goes to %@", mine.name)).font(.caption).foregroundStyle(.secondary) } else if !s.isEmpty { Text("New").font(.caption.weight(.semibold)).foregroundStyle(theme.accent) }
                    }
                }
            } header: { Text("Subjects") }
            // lectures without a subject: choose it once per lecturer
            let orphans = Array(Set(d.lectures.filter { $0.subject.isEmpty }.map { $0.lecturer ?? "" })).sorted()
            if !orphans.isEmpty {
                Section {
                    ForEach(orphans, id: \.self) { who in
                        Picker(selection: Binding(get: { "" }, set: { new in assign(new, to: who) })) {
                            Text("Choose").tag("")
                            ForEach(names, id: \.self) { Text($0).tag($0) }
                        } label: { Text(who.isEmpty ? Lang.t("Without a lecturer") : who) }
                    }
                } header: { Text("Which subject do they teach?") }
            }
            ForEach(d.days, id: \.self) { day in
                Section {
                    ForEach(binding.lectures) { $l in if l.day == day { lectureRow($l) } }
                } header: { Text(verbatim: DayText.full(day)) }
            }
            if d.lectures.contains(where: { $0.day == nil }) {
                Section { ForEach(binding.lectures) { $l in if l.day == nil { lectureRow($l) } } } header: { Text("No day") }
            }
        }
    }

    private var names: [String] { Array(Set(store.activeSubjects.map(\.name) + MedSubject.all.map(\.name))).sorted() }

    private func assign(_ subject: String, to who: String) {
        guard !subject.isEmpty, var d = draft else { return }
        for i in d.lectures.indices where d.lectures[i].subject.isEmpty && (d.lectures[i].lecturer ?? "") == who { d.lectures[i].subject = subject }
        d.notes.removeAll { $0.key.hasPrefix("Lectures without a subject") && !d.lectures.contains { $0.subject.isEmpty } }
        draft = d
    }

    private func note(_ n: ScheduleDraft.Note) -> String {
        switch n.args.count {
        case 0: return Lang.t(n.key)
        case 1: return Lang.f(n.key, n.args[0])
        default: return Lang.f(n.key, n.args[0], n.args[1])
        }
    }

    private func lectureRow(_ l: Binding<ScheduleDraft.Lecture>) -> some View {
        Toggle(isOn: l.include) {
            VStack(alignment: .leading, spacing: 2) {
                TextField("Title", text: l.title, axis: .vertical).font(.body.weight(.medium))
                HStack(spacing: 6) {
                    if let h = DayText.hours(l.wrappedValue.start, l.wrappedValue.end) { Text(verbatim: h).monospacedDigit() }
                    Text(l.wrappedValue.subject)
                    if l.wrappedValue.online { Text("Online") }
                    if let t = l.wrappedValue.lecturer { Text(t) }
                }
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .accessibilityIdentifier("importRow-\(l.wrappedValue.title)")
    }

    private func insert() {
        guard let d = draft else { return }
        result = store.importSchedule(d, into: intoCurrent ? store.currentCommitteeID : nil)
        store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
        settings.scheduleOn = true
        WorldEngine.shared.pulse("done")
    }

    private func done(_ r: ScheduleImportResult) -> some View {
        VStack(spacing: 16) {
            Spacer()
            PixelArt(name: "PixelNotebook", size: 90)
            Text(Lang.f("%@ is in", r.committee)).font(theme.titleFont(30))
            Text(Lang.f("%@ lectures added · %@ changed · %@ already there", Fmt.num(r.added), Fmt.num(r.moved), Fmt.num(r.unchanged)))
                .font(.headline).foregroundStyle(.secondary).accessibilityIdentifier("importResult")
            Text("Every day's lectures appear on the home screen on their day, and stay there until you study them or cross them off.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).frame(maxWidth: 440)
            Button { dismiss() } label: { Text("Done").font(.headline).frame(minWidth: 180, minHeight: 34) }
                .buttonStyle(.borderedProminent).accessibilityIdentifier("importDone")
            Spacer()
        }
        .padding(30)
    }
}

// MARK: "The timetable changed"

struct ScheduleMessageSheet: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var changes: [ScheduleChange]?
    @State private var off = Set<String>()
    @State private var undo: ScheduleUndo?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text).frame(minHeight: 120).focused($focused).accessibilityIdentifier("messageText")
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty { Text("Paste the message from the group, or write it in your own words.").foregroundStyle(.tertiary).padding(.top, 8).padding(.leading, 5).allowsHitTesting(false) }
                        }
                    HStack(spacing: 12) {
                        PasteButton(payloadType: String.self) { s in Task { @MainActor in text = s.joined(separator: "\n"); understand() } }
                            .accessibilityIdentifier("messagePaste")
                        Button { understand() } label: { Label("Understand it", systemImage: "wand.and.stars").frame(maxWidth: .infinity) }
                            .buttonStyle(.borderedProminent)
                            .disabled(text.trimmed.isEmpty)
                            .accessibilityIdentifier("messageRead")
                    }
                } footer: {
                    Text("For example: “Today's pathology is postponed to Thursday at 10:30”, “no lectures tomorrow”, or “the exam is moved to 11 January”. Arabic, English and Turkish work.")
                }
                if let undo {
                    Section {
                        Label("Changed. The home screen shows the new timetable.", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.under).accessibilityIdentifier("messageApplied")
                        Button { store.revert(undo); self.undo = nil; changes = nil } label: { Label("Undo", systemImage: "arrow.uturn.backward") }.accessibilityIdentifier("messageUndo")
                    }
                } else if let changes {
                    if changes.isEmpty {
                        Section { Label("I couldn't tell what changed. Name the subject or the lecture, and the day.", systemImage: "questionmark.circle").accessibilityIdentifier("messageNothing") }
                    } else {
                        ForEach(changes) { c in section(c) }
                        Section {
                            Button { apply(changes) } label: { Text("Change the timetable").font(.headline).frame(maxWidth: .infinity, minHeight: 34) }
                                .buttonStyle(.borderedProminent)
                                .disabled(kept(changes).isEmpty)
                                .accessibilityIdentifier("messageApply")
                        }
                    }
                }
            }
            .navigationTitle(Text("The timetable changed"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() }.accessibilityIdentifier("messageClose") } }
        }
    }

    private func understand() {
        focused = false
        undo = nil; off = []
        changes = ScheduleMessage(today: AppSettings.dayStamp(), items: store.scheduledItems).read(text)
    }

    private func key(_ c: ScheduleChange, _ id: UUID?) -> String { c.id.uuidString + (id?.uuidString ?? "") }

    private func kept(_ all: [ScheduleChange]) -> [ScheduleChange] {
        all.compactMap { c in
            if c.items.isEmpty { return off.contains(key(c, nil)) ? nil : c }
            var n = c
            n.items = c.items.filter { !off.contains(key(c, $0)) }
            return n.items.isEmpty ? nil : n
        }
    }

    private func apply(_ all: [ScheduleChange]) {
        undo = store.apply(kept(all))
        store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
    }

    private func toggle(_ k: String) -> Binding<Bool> { Binding(get: { !off.contains(k) }, set: { if $0 { off.remove(k) } else { off.insert(k) } }) }

    private func section(_ c: ScheduleChange) -> some View {
        Section {
            if c.items.isEmpty {
                Toggle(isOn: toggle(key(c, nil))) { Text(verbatim: summary(c)).font(.body.weight(.semibold)) }
            } else {
                ForEach(c.items, id: \.self) { id in
                    if let p = store.lesson(id) {
                        Toggle(isOn: toggle(key(c, id))) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.name).font(.body.weight(.semibold))
                                Text(verbatim: [store.subject(p.subjectID)?.name, p.day.map(DayText.short), DayText.hours(p.start, nil)].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("messageItem-\(p.name)")
                    }
                }
            }
        } header: {
            Label { Text(verbatim: summary(c)).textCase(nil).font(.subheadline.weight(.bold)) } icon: { Image(systemName: symbol(c)) }
                .accessibilityIdentifier("messageChange")
        } footer: {
            if c.guessed { Text("The message didn't say exactly which one, so this is a guess. Turn off what's wrong.") }
        }
    }

    private func symbol(_ c: ScheduleChange) -> String {
        switch c.kind {
        case .cancel: return "xmark.circle"
        case .move: return "calendar.badge.clock"
        case .online: return "video"
        case .add: return "plus.circle"
        case .exam: return "graduationcap"
        }
    }

    private func summary(_ c: ScheduleChange) -> String {
        switch c.kind {
        case .cancel: return Lang.t("Cancelled")
        case .online(let on): return Lang.t(on ? "Moves online" : "Back in the classroom")
        case .move(nil, _, _): return Lang.t("Postponed, no date yet")
        case .move(let d?, let s, _): return Lang.f("Moves to %@", DayText.full(d) + (s.map { " · \u{200E}" + $0 } ?? ""))
        case .add(let d, let s, _, _, let title, _): return Lang.f("New: %@", title) + (d.map { " · " + DayText.full($0) } ?? "") + (s.map { " · \u{200E}" + $0 } ?? "")
        case .exam(let d, let s): return Lang.f("Exam on %@", DayText.full(d) + (s.map { " · \u{200E}" + $0 } ?? ""))
        }
    }
}

// MARK: Going through it all again

struct RevisionScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    let onStart: (PlannedLesson) -> Void
    @State private var committeeID: UUID?
    @State private var perDay = 6.0

    var body: some View {
        let id = committeeID ?? store.currentCommitteeID
        let c = store.committee(id)
        let plan = store.revisionPlan(committeeID: id, speed: settings.revisionSpeed > 0 ? settings.revisionSpeed : nil, defaultHours: settings.defaultLessonHours)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if store.committees.count > 1 {
                    Picker("Committee", selection: Binding(get: { id }, set: { committeeID = $0 })) {
                        ForEach(store.committees.reversed()) { Text($0.name).tag(Optional($0.id)) }
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("revisionCommittee")
                }
                Card {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top, spacing: 24) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("It cost you").font(.subheadline).foregroundStyle(.secondary)
                                BigDuration(seconds: plan.spent, size: 44).accessibilityIdentifier("revisionFirst")
                            }
                            Image(systemName: "arrow.forward").font(.title2.weight(.bold)).foregroundStyle(.tertiary).padding(.top, 34)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Going through it again").font(.subheadline).foregroundStyle(.secondary)
                                BigDuration(seconds: plan.again, size: 44).foregroundStyle(theme.accent).accessibilityIdentifier("revisionAgain")
                            }
                            Spacer(minLength: 0)
                        }
                        Text(facts(plan)).font(.subheadline).foregroundStyle(.secondary)
                        Picker("Speed", selection: $settings.revisionSpeed) {
                            Text(plan.learned.map { Lang.f("Mine (%@%%)", Fmt.num(Int(($0 * 100).rounded()))) } ?? Lang.t("Half the time")).tag(0.0)
                            Text("Quick look 30%").tag(0.3)
                            Text("Careful 70%").tag(0.7)
                            Text("From zero 100%").tag(1.0)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("revisionSpeed")
                        Divider()
                        Stepper(value: $perDay, in: 1...16, step: 0.5) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Lang.f("%@ a day", Fmt.duration(perDay * 3600))).font(.headline)
                                Text(finish(plan, c)).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("revisionFinish")
                            }
                        }
                        .accessibilityIdentifier("revisionPerDay")
                    }
                }
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(plan.rows) { r in
                            HStack(spacing: 14) {
                                Rectangle().fill(store.subject(r.id)?.color ?? .gray).frame(width: 4, height: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.name).font(theme.titleFont(18))
                                    Text(Lang.f("%@ lessons · %@ timed", Fmt.num(r.lessons), Fmt.num(r.measured))).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(Fmt.duration(r.spent)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                Image(systemName: "arrow.forward").font(.caption2.weight(.bold)).foregroundStyle(.tertiary)
                                Text(Fmt.duration(r.again)).font(theme.numberFont(18)).frame(minWidth: 84, alignment: .trailing)
                            }
                            .padding(.horizontal, 20).padding(.vertical, 11)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("revisionRow-\(r.name)")
                            if r.id != plan.rows.last?.id { Divider().padding(.leading, 20).opacity(0.7) }
                        }
                        if plan.rows.isEmpty { Text("Add this committee's lessons first.").foregroundStyle(.secondary).padding(20) }
                    }
                }
                if let c, plan.lessons > 0 { round(c) }
            }
            .padding(20)
        }
        .background(WorldBackdrop(style: .quiet))
        .navigationTitle(Text("Revise it all"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { perDay = max(1, settings.plannedHoursToday) }
    }

    private func facts(_ p: RevisionPlan) -> String {
        var t = Lang.f("%@ lessons", Fmt.num(p.lessons))
        if p.pages > 0 { t += " · " + Lang.f("%@ pages", Fmt.num(p.pages)) }
        if p.guessed > 0 { t += " · " + Lang.f("%@ without recorded time, counted at your average", Fmt.num(p.guessed)) }
        return t
    }

    private func finish(_ p: RevisionPlan, _ c: Committee?) -> String {
        guard p.again > 0 else { return "" }
        let days = Int((p.again / (perDay * 3600)).rounded(.up))
        let end = AppCalendar.current.date(byAdding: .day, value: max(0, days - 1), to: Date()) ?? Date()
        var t = Lang.f("Done in %@ days, on %@", Fmt.num(days), Heat.formatter(Lang.isArabic ? "EEEEdMMMM" : "EEEdMMM").string(from: end))
        if let left = c?.daysToExam(), left > 0 {
            t += " · " + (days == left ? Lang.t("just in time for the exam") : days < left ? Lang.f("%@ days before the exam", Fmt.num(left - days)) : Lang.f("too late: you need %@ a day", Fmt.duration(p.again / Double(left))))
        }
        return t
    }

    @ViewBuilder private func round(_ c: Committee) -> some View {
        if c.revisionStartedAt != nil {
            let all = store.lessons.filter { $0.committeeID == c.id && $0.counts }.sorted { ($0.day ?? "", $0.start ?? "") < ($1.day ?? "", $1.start ?? "") }
            let done = all.filter(store.isRevised).count
            Card(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    PanelTitle(title: "Revision round") {
                        Text(verbatim: "\(done)/\(all.count)").font(theme.numberFont(20)).foregroundStyle(theme.accent).accessibilityIdentifier("revisionProgress")
                    }
                    .padding(20)
                    ForEach(all) { p in
                        Divider().padding(.leading, 20).opacity(0.7)
                        HStack(spacing: 12) {
                            Button { store.setRevised(p.id, !store.isRevised(p)) } label: {
                                Image(systemName: store.isRevised(p) ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(store.isRevised(p) ? Palette.under : .secondary).frame(width: 36, height: 42)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("reviseCheck-\(p.name)")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.body.weight(.medium)).strikethrough(store.isRevised(p)).lineLimit(2)
                                Text(verbatim: (store.subject(p.subjectID)?.name ?? "") + " · " + (store.cost(of: p).seconds >= 60 ? Lang.f("took %@", Fmt.duration(store.cost(of: p).seconds)) : Lang.t("No time recorded yet"))).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !store.isRevised(p) {
                                Button { onStart(p) } label: { RoundIcon(symbol: "play.fill", size: 34, fill: store.subject(p.subjectID)?.color ?? theme.accent, ink: .white) }.buttonStyle(.borderless)
                                    .accessibilityLabel(Text("Start"))
                            }
                        }
                        .padding(.horizontal, 20).padding(.vertical, 5)
                    }
                    Button { store.stopRevision(committeeID: c.id) } label: { Text("End this round").font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.borderless).padding(20).accessibilityIdentifier("revisionStop")
                }
            }
        } else {
            Button { store.startRevision(committeeID: c.id) } label: {
                Label("Start going through it again", systemImage: "arrow.triangle.2.circlepath").font(.headline).frame(maxWidth: .infinity, minHeight: 38)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("revisionStart")
        }
    }
}

// MARK: Worlds

/// Full-screen view of the living worlds: choose one, or turn them off.
struct WorldsScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Lang.t(theme.name)).font(theme.titleFont(30)).accessibilityIdentifier("worldName")
                        Text(Lang.t(theme.world)).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Picker("Movement", selection: $settings.worldMotion) { ForEach(WorldMotion.allCases) { Text($0.title).tag($0) } }
                        .pickerStyle(.segmented).frame(maxWidth: 260).disabled(!settings.worldOn)
                        .accessibilityIdentifier("worldMotion")
                    Toggle("Living world", isOn: $settings.worldOn).fixedSize().accessibilityIdentifier("worldToggle")
                }
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(Theme.all) { t in
                                ThemeSwatch(theme: t, selected: settings.themeID == t.id, prefix: "world") { settings.themeID = t.id }.frame(width: 168).id(t.id)
                            }
                        }
                        .padding(4)
                    }
                    .onAppear { proxy.scrollTo(settings.themeID, anchor: .center) }
                }
            }
            .padding(20)
            .background(CardBackground())
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WorldBackdrop(style: .live))
        .overlay(alignment: .topLeading) {
            if LaunchOptions.isUITest { WorldProbe() }
        }
        .navigationTitle(Text("Worlds"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

/// Lets the automated tests see that a world is drawn and moving.
struct WorldProbe: View {
    @ObservedObject private var engine = WorldEngine.shared
    @State private var clock = 0.0
    var body: some View {
        VStack {
            TestProbe(id: "worldState", value: engine.state)
            TestProbe(id: "worldClock", value: String(format: "%.2f", clock))
        }
        .task { while !Task.isCancelled { clock = await engine.readClock(); try? await Task.sleep(for: .milliseconds(400)) } }
    }
}
