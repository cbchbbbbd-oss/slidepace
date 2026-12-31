import SwiftUI

struct SubjectEditor: View {
    @Environment(\.dismiss) private var dismiss
    let isNew: Bool
    @State var name: String
    @State var colorIndex: Int
    @State var seconds: Int
    @State var icon: String? = nil
    let onSave: (String, Int, Int, String?) -> Void

    static let presets = [60, 120, 180, 240, 300, 360, 480, 600]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("e.g. Pathology", text: $name).autocorrectionDisabled()
                        .font(.title3)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .accessibilityIdentifier("subjectNameField")
                } header: { Text("Name") }

                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 14) {
                        ForEach(0..<Palette.count, id: \.self) { i in
                            Button { colorIndex = i } label: {
                                Circle()
                                    .fill(Palette.color(i))
                                    .frame(width: 34, height: 34)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: colorIndex == i ? 3 : 0))
                                    .overlay(Circle().strokeBorder(Palette.color(i), lineWidth: colorIndex == i ? 1.5 : 0).padding(-3))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text("Color \(Fmt.num(i + 1))"))
                            .accessibilityAddTraits(colorIndex == i ? .isSelected : [])
                            .accessibilityIdentifier("color-\(i)")
                        }
                    }
                    .padding(.vertical, 6)
                } header: { Text("Color") }

                Section {
                    SubjectPicturePicker(name: name, icon: $icon, tint: Palette.color(colorIndex))
                } header: { Text("Picture") }

                Section {
                    HStack {
                        Text("Time per slide")
                        Spacer()
                        PaceAdjuster(seconds: $seconds, idPrefix: "seconds", tint: Palette.color(colorIndex))
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                        ForEach(Self.presets, id: \.self) { p in
                            Button { withAnimation(.snappy(duration: 0.2)) { seconds = p } } label: {
                                Text(Fmt.clock(p))
                                    .font(.callout.weight(.semibold).monospacedDigit())
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(Capsule().fill(seconds == p ? Palette.color(colorIndex) : Color.primary.opacity(0.06)))
                                    .foregroundStyle(seconds == p ? Color.white : Color.primary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("preset-\(p)")
                        }
                    }
                    .padding(.vertical, 4)
                    .environment(\.layoutDirection, .leftToRight)
                } header: {
                    Text("Pace")
                } footer: {
                    Text("When the time is up you hear a sound: flip the slide. If you need longer, the extra time keeps counting so you learn your real pace.")
                }
            }
            .navigationTitle(isNew ? Text("New subject") : Text("Edit subject"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("editorCancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard !name.trimmed.isEmpty else { return }
                        onSave(name.trimmed, colorIndex, seconds, icon)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmed.isEmpty)
                    .accessibilityIdentifier("editorSave")
                }
            }
        }
    }
}

/// The ways to run a session, as the start sheet and the home screen offer them.
enum StartKind: String, CaseIterable, Identifiable {
    case slides, stopwatch, countdown, pomodoro, pace
    /// A countdown to the next call to prayer. It is kept apart (`prayerOn`) and never as a word that an older version could not read.
    case prayer
    var id: String { rawValue }
    var mode: StudyMode { self == .slides ? .slides : self == .stopwatch ? .stopwatch : .countdown }
    var title: LocalizedStringKey { self == .pomodoro ? "Pomodoro" : self == .pace ? "My pace" : self == .prayer ? "Until adhan" : mode.title }
    var symbol: String { self == .pomodoro ? "arrow.triangle.2.circlepath" : self == .pace ? "gauge.with.needle" : self == .prayer ? "sunset" : mode.symbol }

    /// On the home screen, where no file is chosen.
    @MainActor static func usual(_ m: StudyMode, settings: AppSettings) -> StartKind { settings.prayerOn ? .prayer : m == .stopwatch ? .stopwatch : settings.pomodoroOn ? .pomodoro : .countdown }
    /// In the sheet of a subject: the way you studied it last.
    @MainActor static func last(_ s: Subject, settings: AppSettings) -> StartKind { s.preferredMode == .slides ? .slides : settings.prayerOn ? .prayer : s.preferredMode == .stopwatch ? .stopwatch : settings.sheetKind.mode == .countdown ? settings.sheetKind : .countdown }
}

struct StartSessionSheet: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let subject: Subject
    let onStart: (StartRequest) -> Void

    @State private var subjectID: UUID
    @State private var revising = false
    /// Rounds of his own, or a day on a long journey. Remembered on this iPad only.
    @AppStorage("sheetJourney") private var journey = false
    @State private var anew = false
    @State private var parts: [StudyPart]
    @State private var typed = ""
    @State private var loose: Int?
    @State private var seconds: Int
    @State private var kind: StartKind
    @State private var minutes = AppSettings.shared.countdownMinutes
    @State private var ways: [StudyWay] = []
    @State private var intent = ""
    /// By your own pace: minutes you added or took away.
    @State private var nudge = 0
    @State private var model: PaceModel
    /// The call to prayer he touched.
    @State private var call: String?

    init(subject: Subject, file: String = "", pages: Int? = nil, onStart: @escaping (StartRequest) -> Void) {
        self.subject = subject
        self.onStart = onStart
        _subjectID = State(initialValue: subject.id)
        _seconds = State(initialValue: subject.secondsPerSlide)
        _kind = State(initialValue: .last(subject, settings: .shared))
        _model = State(initialValue: Store.shared.paceModel)
        // what is left of it, or all of it as revision when it was finished already
        _parts = State(initialValue: file.isEmpty ? [] : [Store.shared.partOf(file, subjectID: subject.id, pages: pages)])
        _loose = State(initialValue: file.isEmpty ? pages : nil)
    }

    private var currentSubject: Subject { store.subject(subjectID) ?? subject }
    private var activeSubject: Subject { (revising ? parts.first?.subject.flatMap { store.subject($0) } : nil) ?? currentSubject }
    private var tint: Color { revising && parts.isEmpty ? theme.accent : activeSubject.color }
    private var ready: Bool { (!revising || !parts.isEmpty) && (kind != .pace || forecast != nil) }

    /// The files as they stand now, with the one that is still being typed.
    private var chosen: [StudyPart] {
        guard !revising else { return parts }
        let n = typed.trimmed
        guard !n.isEmpty, !parts.contains(where: { $0.name.caseInsensitiveCompare(n) == .orderedSame }) else { return parts }
        return parts + [store.partOf(n, subjectID: currentSubject.id, pages: loose)]
    }
    private var pages: Int? { chosen.isEmpty ? (revising ? nil : loose) : StudyPart.pages(chosen) }
    private var forecast: PaceModel.Forecast? { model.forecast(subject: activeSubject.id, parts: chosen, loose: revising ? nil : loose, ways: ways, fallback: Double(activeSubject.secondsPerSlide)) }

    private func selectSubject(_ x: Subject) {
        let changed = subjectID != x.id
        revising = false
        subjectID = x.id
        if changed {
            seconds = x.secondsPerSlide
            parts = parts.map { p in p.subject != nil ? p : store.partOf(p.name, subjectID: x.id, pages: p.pages) }
        }
    }

    private func start() {
        guard ready else { return }
        let files = chosen, foreseen = kind == .pace ? forecast : nil
        let s = files.first?.subject.flatMap { store.subject($0) } ?? currentSubject
        if kind == .countdown || kind == .pomodoro { settings.countdownMinutes = minutes }
        if kind == .prayer { settings.prayerOn = true } else {
            if kind.mode == .countdown { settings.sheetKind = kind }
            if [.countdown, .pomodoro, .stopwatch].contains(kind) { settings.prayerOn = false }
        }
        // the slides he wrote beside a name he typed belong to that file from now on
        if !revising, let loose, !typed.trimmed.isEmpty { store.setPages(typed, subjectID: currentSubject.id, loose) }
        let aim = kind == .prayer ? PrayerChoice.aim(call, settings: settings) : nil
        let own = !revising && s.id == currentSubject.id
        onStart(StartRequest(subject: s, file: StudyPart.title(files), mode: kind.mode, seconds: own ? seconds : s.secondsPerSlide, pages: pages,
                             minutes: foreseen.map { PaceCard.minutes($0, nudge: nudge) } ?? minutes, aim: aim, parts: files, ways: ways,
                             pomodoro: kind != .pomodoro ? nil : journey ? JourneyPanel.plan(store, settings, anew: anew) : settings.plan(minutes: minutes), forecast: foreseen, remember: own, intent: String(intent.trimmed.prefix(90))))
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack(spacing: 14) {
                        Group {
                            if revising {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(tint)
                            } else {
                                ArtIcon(name: Art.subject(currentSubject), size: 46)
                            }
                        }
                        .frame(width: 64, height: 64)
                        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 18, style: .continuous).fill(tint.opacity(0.18)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: revising ? Lang.t("Revision") : currentSubject.name).font(theme.titleFont(27)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(revising ? "What do you want to go through again?" : "Ready when you are").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }

                    subjectBar

                    Picker("Mode", selection: $kind) {
                        ForEach(StartKind.allCases) { m in Text(m.title).tag(m) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("modePicker")

                    // by your own pace the time comes from the slides, so they come first
                    if kind == .pace { filesSection }
                    clockSection
                    if kind != .pace {
                        filesSection
                        estimate
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Study method").font(.headline)
                            Text("One or several.").font(.subheadline).foregroundStyle(.secondary)
                        }
                        WayPicker(chosen: $ways, tint: tint)
                    }
                    TextField("What will be done when it rings?", text: $intent).field().submitLabel(.done).accessibilityIdentifier("startIntent")
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button(action: start) {
                    Label("Start studying", systemImage: kind == .stopwatch ? "stopwatch.fill" : kind == .slides ? "play.fill" : kind.symbol)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(tint)
                .disabled(!ready)
                .accessibilityIdentifier("startButton")
                .padding(20)
                .background(SheetFade())
            }
            .navigationTitle(Text("New session"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("startCancel")
                }
            }
        }
    }

    private var subjectBar: some View {
        FlowLayout(spacing: 8) {
            ForEach(store.activeSubjects) { x in
                let on = !revising && x.id == subjectID
                Button { withAnimation(.snappy(duration: 0.2)) { selectSubject(x) } } label: {
                    HStack(spacing: 7) {
                        ArtIcon(name: Art.subject(x), size: 24)
                        Text(verbatim: x.name).font(.system(size: 15, weight: on ? .semibold : .medium)).lineLimit(1)
                    }
                    .padding(.leading, 8).padding(.trailing, 14).frame(height: 40)
                    .background(Capsule().fill(on ? x.color.opacity(0.26) : Color.primary.opacity(0.06)))
                    .overlay(Capsule().strokeBorder(on ? x.color : .clear, lineWidth: 1.5)).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("startSubject-\(x.name)")
            }
            Button { withAnimation(.snappy(duration: 0.2)) { revising = true } } label: {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 14, weight: .semibold)).foregroundStyle(revising ? theme.accent : .secondary)
                    Text("Revision").font(.system(size: 15, weight: revising ? .semibold : .medium)).lineLimit(1)
                }
                .padding(.leading, 12).padding(.trailing, 14).frame(height: 40)
                .background(Capsule().fill(revising ? theme.accent.opacity(0.24) : Color.primary.opacity(0.06)))
                .overlay(Capsule().strokeBorder(revising ? theme.accent : .clear, lineWidth: 1.5)).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(revising ? .isSelected : [])
            .accessibilityIdentifier("subjectRevision")
        }
    }

    @ViewBuilder private var filesSection: some View {
        if revising {
            VStack(alignment: .leading, spacing: 12) {
                Text("What do you want to go through again?").font(.headline)
                RevisionPicker(first: subjectID, parts: $parts)
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                PartsPicker(subject: currentSubject, parts: $parts, typed: $typed, loose: $loose)
                if !store.finishedOf(currentSubject.id).isEmpty {
                    Button { withAnimation(.snappy(duration: 0.25)) { revising = true } } label: {
                        Label("Go through one again", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    .tint(currentSubject.color)
                    .accessibilityIdentifier("toRevision")
                }
            }
        }
    }

    @ViewBuilder private var clockSection: some View {
        switch kind {
        case .slides:
            VStack(alignment: .leading, spacing: 10) {
                Text("Time per slide").font(.headline)
                PaceAdjuster(seconds: $seconds, idPrefix: "start", tint: tint, large: true)
            }
        case .stopwatch:
            Label("The clock counts up until you stop. Pause any time.", systemImage: "stopwatch").font(.subheadline).foregroundStyle(.secondary)
        case .countdown:
            VStack(alignment: .leading, spacing: 10) {
                LengthPicker(minutes: $minutes, tint: tint)
                Label("Runs down to zero, then the bell rings. If you stop before it, the time counts but the awards don't.", systemImage: "bell")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        case .pomodoro:
            VStack(alignment: .leading, spacing: 16) {
                Picker("Pomodoro", selection: $journey) {
                    Text("Rounds of my own").tag(false).accessibilityIdentifier("rounds-kind-own")
                    Text("A long journey").tag(true).accessibilityIdentifier("rounds-kind-journey")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("rounds-kind")
                if journey {
                    JourneyPanel(anew: $anew)
                } else {
                    LengthPicker(minutes: $minutes, tint: tint)
                    PomodoroSetup(settings: settings, focus: minutes, tint: tint)
                    WholePlan(plan: settings.plan(minutes: minutes))
                }
            }
        case .prayer:
            PrayerPanel(own: $call, tint: tint).environmentObject(settings)
        case .pace:
            PaceCard(subject: activeSubject, model: model, forecast: forecast, nudge: $nudge, settings: settings) { rounds in
                withAnimation(.snappy) {
                    settings.rounds = Pomodoro.clampRounds(rounds)
                    kind = .pomodoro
                }
            }
        }
    }

    /// All the slides together, and how long they usually take you.
    @ViewBuilder private var estimate: some View {
        let files = chosen
        let total = !files.isEmpty ? store.estimate(parts: files, subjectID: activeSubject.id) : pages.flatMap { store.estimate(pages: $0, subjectID: activeSubject.id, file: nil) }
        if let pages, let total {
            HStack(spacing: 12) {
                Image(systemName: "hourglass").font(.system(size: 18, weight: .semibold)).foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Lang.f("About %@ at your pace", Fmt.duration(total))).font(.system(size: 16, weight: .semibold))
                        .accessibilityIdentifier("estimateLabel")
                    Text(files.count > 1 ? Lang.f("%@ slides in %@ files", Fmt.num(pages), Fmt.num(files.count)) : Lang.f("%@ slides", Fmt.num(pages))).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if kind.mode == .countdown, kind != .prayer {
                    Button {
                        withAnimation(.snappy) {
                            if kind == .pomodoro { settings.rounds = max(1, Pomodoro.clampRounds(Int((total / Double(minutes * 60)).rounded(.up)))) } else { minutes = Countdown.covering(total) }
                        }
                    } label: { Text(kind == .pomodoro ? "Set the rounds" : "Use it").font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.bordered).tint(tint)
                        .accessibilityIdentifier("useEstimate")
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).fill(Color.primary.opacity(0.05)))
        }
    }
}

/// Chosen files with their slide counts, editable once and kept.
struct RevisionCards: View {
    @Binding var parts: [StudyPart]
    var defaultSubject: UUID? = nil
    var showSubject = true
    var finishedHere: (UUID) -> [StudyPart] = { _ in [] }
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var wholes: [String: Int] = [:]
    @State private var told: [String: (name: String, subject: UUID, pages: Int)] = [:]
    @State private var keeping: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in card(i, p) }
        }
        .onDisappear { keeping?.cancel(); keep() }
    }

    private func subjectID(of p: StudyPart) -> UUID? { p.subject ?? defaultSubject }

    private func whole(_ p: StudyPart) -> Int? {
        if let n = wholes[p.id] { return n }
        guard !p.again, let s = subjectID(of: p) else { return p.pages }
        let known = store.knownPages(p.name, subjectID: s)
        return p.pages != nil && Store.left(known, before: store.pagesDone(of: p.name, subjectID: s)) == p.pages ? known : p.pages
    }

    private func say(_ i: Int, _ n: Int?) {
        guard parts.indices.contains(i) else { return }
        let p = parts[i]
        guard n != whole(p) else { return }
        wholes[p.id] = n
        let s = subjectID(of: p)
        parts[i].pages = p.again ? n : Store.left(n, before: s.map { store.pagesDone(of: p.name, subjectID: $0) } ?? 0)
        if let s, let n, n > 0 { told[p.id] = (p.name, s, n) } else { told.removeValue(forKey: p.id) }
        keeping?.cancel()
        keeping = Task { try? await Task.sleep(for: .seconds(0.9)); if !Task.isCancelled { keep() } }
    }

    private func keep() {
        for (_, x) in told { store.setPages(x.name, subjectID: x.subject, x.pages) }
        told = [:]
    }

    private func note(_ p: StudyPart) -> String {
        let s = subjectID(of: p)
        let m = s.map { store.fileMark(p.name, subjectID: $0, finishedHere: finishedHere($0)) }
        var out: [String] = []
        if p.again { out.append(Lang.t("Revision")) }
        if let m, m.done { out.append(RevisionPicker.finishedWord(just: m.just, at: m.at)) }
        if let subName = p.subjectName, showSubject || p.subject != defaultSubject { out.append(subName) }
        if m?.done != true, let before = m?.before, before > 0 {
            if let all = whole(p), all > before { out.append(Lang.f("%@ done, %@ to go", Fmt.num(before), Fmt.num(all - before))) }
            else { out.append(Lang.f("%@ slides done before", Fmt.num(before))) }
        }
        if !p.again, let s, let per = store.secondsPerPage(subjectID: s, file: p.name) { out.append(Lang.f("%@ per slide", Fmt.clock(per))) }
        return Lang.line(out)
    }

    private func card(_ i: Int, _ p: StudyPart) -> some View {
        let color = subjectID(of: p).flatMap { store.subject($0)?.color } ?? theme.accent
        let line = note(p)
        return HStack(spacing: 12) {
            Image(systemName: p.again ? "arrow.triangle.2.circlepath" : "doc.text")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 30, height: 30)
                .background(Circle().fill(color.opacity(0.16)))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: p.name).font(.system(size: 16, weight: .semibold)).lineLimit(2).accessibilityIdentifier("part-\(i)-name")
                if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("part-\(i)-note") }
            }
            Spacer(minLength: 6)
            PagesField(pages: Binding(get: { parts.indices.contains(i) ? whole(parts[i]) : nil }, set: { say(i, $0) }), id: "pages-\(i)")
            Text("slides").font(.subheadline).foregroundStyle(.secondary)
            Button { withAnimation(.snappy(duration: 0.25)) { parts.removeAll { $0.id == p.id } } } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).frame(width: 32, height: 32).background(Circle().fill(Color.primary.opacity(0.07))).contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(Lang.f("Remove %@", p.name)))
            .accessibilityIdentifier("part-\(i)-remove")
        }
        .padding(.leading, 12).padding(.trailing, 10).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).fill(color.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).strokeBorder(color.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("part-\(i)")
    }
}

/// Revision: the subjects, and under each one what you have finished in it. One tap takes a lecture, another leaves it.
struct RevisionPicker: View {
    let first: UUID?
    @Binding var parts: [StudyPart]
    var finishedHere: (UUID) -> [StudyPart] = { _ in [] }
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var open: UUID?
    @State private var didOpen = false

    static func finishedWord(just: Bool, at: Date?) -> String {
        if just { return Lang.t("Finished just now") }
        return at.map { Lang.f("Finished on %@", Heat.formatter("dMMM").string(from: $0)) } ?? Lang.t("Finished")
    }

    private var groups: [(Subject, [FinishedFile])] {
        store.activeSubjects.map { s in (s, store.finishedOf(s.id, finishedHere: finishedHere(s.id))) }.filter { !$0.1.isEmpty }
    }

    var body: some View {
        let all = groups
        VStack(alignment: .leading, spacing: 12) {
            if !parts.isEmpty {
                RevisionCards(parts: $parts, defaultSubject: first, showSubject: true, finishedHere: finishedHere)
            }
            if all.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nothing is finished yet").font(.system(size: 16, weight: .semibold))
                    Text("What you finish comes here by itself, ready to be gone through again.").font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).fill(Color.primary.opacity(0.05)))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("againNone")
            } else {
                VStack(spacing: 10) {
                    ForEach(all, id: \.0.id) { s, list in subjectCard(s, list) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("again")
            }
        }
        .onAppear {
            if !didOpen {
                didOpen = true
                let l = groups
                open = (l.first { $0.0.id == first } ?? (l.count == 1 ? l.first : nil))?.0.id
            }
        }
    }

    private func isPicked(_ subjectID: UUID, _ name: String) -> Bool {
        parts.contains { $0.again && $0.subject == subjectID && Store.same($0.name, name) }
    }

    private func make(_ s: Subject, _ x: FinishedFile) -> StudyPart {
        var p = store.partOf(x.name, subjectID: s.id, pages: x.pages, finishedHere: finishedHere(s.id))
        p.again = true
        p.subject = s.id
        p.subjectName = s.name
        return p
    }

    private func flip(_ s: Subject, _ x: FinishedFile) {
        if isPicked(s.id, x.name) {
            parts.removeAll { $0.again && $0.subject == s.id && Store.same($0.name, x.name) }
        } else {
            parts.append(make(s, x))
        }
    }

    private func toggleAll(_ s: Subject, _ list: [FinishedFile], whole: Bool) {
        if whole {
            parts.removeAll { p in p.again && p.subject == s.id && list.contains { Store.same($0.name, p.name) } }
        } else {
            for x in list where !isPicked(s.id, x.name) { parts.append(make(s, x)) }
        }
    }

    private func detail(_ x: FinishedFile) -> String {
        let done = Self.finishedWord(just: x.just, at: x.at)
        let rev: String
        if x.times > 0, let last = x.last {
            rev = Lang.f("revised %@ {time|times}, last on %@", Fmt.num(x.times), Heat.formatter("dMMM").string(from: last))
        } else {
            rev = Lang.t("not revised yet")
        }
        return Lang.line([done, rev])
    }

    private func subjectCard(_ s: Subject, _ list: [FinishedFile]) -> some View {
        let on = open == s.id
        let taken = list.filter { isPicked(s.id, $0.name) }.count
        let whole = taken == list.count
        let old = list.firstIndex { !$0.now }
        return VStack(spacing: 0) {
            Button {
                UISelectionFeedbackGenerator().selectionChanged()
                withAnimation(.snappy(duration: 0.25)) { open = on ? nil : s.id }
            } label: {
                HStack(spacing: 12) {
                    ArtIcon(name: Art.subject(s), size: 28)
                        .frame(width: 38, height: 38)
                        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 11, style: .continuous).fill(s.color.opacity(0.20)))
                    Text(verbatim: s.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(verbatim: taken > 0 ? Lang.f("%@ of %@", Fmt.num(taken), Fmt.num(list.count)) : Lang.f("%@ finished", Fmt.num(list.count)))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(taken > 0 ? s.color : .secondary)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(on ? 180 : 0))
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(Lang.t(on ? "Open" : "Closed")))
            .accessibilityIdentifier("again-\(s.name)")

            if on {
                if list.count > 1 {
                    Divider().padding(.leading, 14)
                    HStack(spacing: 10) {
                        Text("What you have not seen for the longest time comes first.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button {
                            UISelectionFeedbackGenerator().selectionChanged()
                            withAnimation(.snappy(duration: 0.2)) { toggleAll(s, list, whole: whole) }
                        } label: {
                            Text(verbatim: Lang.t(whole ? "None" : "All of them"))
                                .font(.footnote.weight(.semibold))
                        }
                        .buttonStyle(.borderless)
                        .tint(s.color)
                        .accessibilityIdentifier("againAll-\(s.name)")
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
                ForEach(Array(list.enumerated()), id: \.element.id) { i, x in
                    if i == old, i > 0 {
                        Divider().padding(.leading, 14)
                        Text("From earlier committees")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 4)
                    }
                    let picked = isPicked(s.id, x.name)
                    Divider().padding(.leading, 14)
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(.snappy(duration: 0.2)) { flip(s, x) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(picked ? s.color : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: x.name)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(verbatim: detail(x))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            if let pages = x.pages, pages > 0 {
                                Text(verbatim: Lang.f("%@ slides", Fmt.num(pages)))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(picked ? .isSelected : [])
                    .accessibilityIdentifier("revise-\(x.name)")
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).strokeBorder(on ? s.color.opacity(0.35) : .clear, lineWidth: 1))
    }
}

/// "6h of study in all. The last bell rings at 17:33."
struct WholePlan: View {
    let plan: Pomodoro
    @ObservedObject private var clock = MinuteClock.shared
    var body: some View {
        if let whole = plan.whole {
            Text(Lang.f("%@ of study in all. The last bell rings at %@.", Fmt.duration(plan.study ?? 0), Fmt.time(clock.now.addingTimeInterval(whole))))
                .font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("wholePlan")
        } else {
            Text("Round after round, until you stop.").font(.subheadline.weight(.medium)).accessibilityIdentifier("wholePlan")
        }
    }
}
