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
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: Palette.count), spacing: 10) {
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
        _seconds = State(initialValue: subject.secondsPerSlide)
        _kind = State(initialValue: .last(subject, settings: .shared))
        _model = State(initialValue: Store.shared.paceModel)
        // what is left of it, when some of it was done before
        _parts = State(initialValue: file.isEmpty ? [] : [Store.shared.partFor(file, subjectID: subject.id, pages: pages)])
        _loose = State(initialValue: file.isEmpty ? pages : nil)
    }

    /// The files as they stand now, with the one that is still being typed.
    private var chosen: [StudyPart] {
        let n = typed.trimmed
        guard !n.isEmpty, !parts.contains(where: { $0.name.caseInsensitiveCompare(n) == .orderedSame }) else { return parts }
        return parts + [store.partFor(n, subjectID: subject.id, pages: loose)]
    }
    private var pages: Int? { chosen.isEmpty ? loose : StudyPart.pages(chosen) }
    private var forecast: PaceModel.Forecast? { model.forecast(subject: subject.id, parts: chosen, loose: loose, ways: ways, fallback: Double(subject.secondsPerSlide)) }

    private func start() {
        let files = chosen, foreseen = kind == .pace ? forecast : nil
        if kind == .countdown || kind == .pomodoro { settings.countdownMinutes = minutes }
        if kind == .prayer { settings.prayerOn = true } else {
            if kind.mode == .countdown { settings.sheetKind = kind }
            if [.countdown, .pomodoro, .stopwatch].contains(kind) { settings.prayerOn = false }
        }
        // the slides he wrote beside a name he typed belong to that file from now on
        if let loose, !typed.trimmed.isEmpty { store.setPages(typed, subjectID: subject.id, loose) }
        let aim = kind == .prayer ? PrayerChoice.aim(call, settings: settings) : nil
        onStart(StartRequest(subject: subject, file: StudyPart.title(files), mode: kind.mode, seconds: seconds, pages: pages,
                             minutes: foreseen.map { PaceCard.minutes($0, nudge: nudge) } ?? minutes, aim: aim, parts: files, ways: ways,
                             pomodoro: kind == .pomodoro ? settings.plan(minutes: minutes) : nil, forecast: foreseen, intent: String(intent.trimmed.prefix(90))))
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack(spacing: 14) {
                        ArtIcon(name: Art.subject(subject), size: 46)
                            .frame(width: 64, height: 64)
                            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 18, style: .continuous).fill(subject.color.opacity(0.18)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(subject.name).font(theme.titleFont(27)).lineLimit(1).minimumScaleFactor(0.7)
                            Text("Ready when you are").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }

                    Picker("Mode", selection: $kind) {
                        ForEach(StartKind.allCases) { m in Text(m.title).tag(m) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("modePicker")

                    // by your own pace the time comes from the slides, so they come first
                    if kind == .pace { PartsPicker(subject: subject, parts: $parts, typed: $typed, loose: $loose) }
                    clockSection
                    if kind != .pace {
                        PartsPicker(subject: subject, parts: $parts, typed: $typed, loose: $loose)
                        estimate
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Study method").font(.headline)
                            Text("One or several.").font(.subheadline).foregroundStyle(.secondary)
                        }
                        WayPicker(chosen: $ways, tint: subject.color)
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
                .tint(subject.color)
                .disabled(kind == .pace && forecast == nil)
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

    @ViewBuilder private var clockSection: some View {
        switch kind {
        case .slides:
            VStack(alignment: .leading, spacing: 10) {
                Text("Time per slide").font(.headline)
                PaceAdjuster(seconds: $seconds, idPrefix: "start", tint: subject.color, large: true)
            }
        case .stopwatch:
            Label("The clock counts up until you stop. Pause any time.", systemImage: "stopwatch").font(.subheadline).foregroundStyle(.secondary)
        case .countdown:
            VStack(alignment: .leading, spacing: 10) {
                LengthPicker(minutes: $minutes, tint: subject.color)
                Label("Runs down to zero, then the bell rings. If you stop before it, the time counts but the awards don't.", systemImage: "bell")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        case .pomodoro:
            VStack(alignment: .leading, spacing: 16) {
                LengthPicker(minutes: $minutes, tint: subject.color)
                PomodoroSetup(settings: settings, focus: minutes, tint: subject.color)
                WholePlan(plan: settings.plan(minutes: minutes))
            }
        case .prayer:
            PrayerPanel(own: $call, tint: subject.color).environmentObject(settings)
        case .pace:
            PaceCard(subject: subject, model: model, forecast: forecast, nudge: $nudge, settings: settings) { rounds in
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
        let total = files.count > 1 ? store.estimate(parts: files, subjectID: subject.id) : pages.flatMap { store.estimate(pages: $0, subjectID: subject.id, file: files.first?.name) }
        if let pages, let total {
            HStack(spacing: 12) {
                Image(systemName: "hourglass").font(.system(size: 18, weight: .semibold)).foregroundStyle(subject.color)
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
                        .buttonStyle(.bordered).tint(subject.color)
                        .accessibilityIdentifier("useEstimate")
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).fill(Color.primary.opacity(0.05)))
        }
    }
}

/// "6h of study in all. The last bell rings at 17:33."
struct WholePlan: View {
    let plan: Pomodoro
    @ObservedObject private var clock = MinuteClock.shared
    var body: some View {
        if let whole = plan.whole {
            Text(Lang.f("%@ of study in all. The last bell rings at %@.", Fmt.duration(plan.focus * Double(plan.rounds)), Fmt.time(clock.now.addingTimeInterval(whole))))
                .font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("wholePlan")
        } else {
            Text("Round after round, until you stop.").font(.subheadline.weight(.medium)).accessibilityIdentifier("wholePlan")
        }
    }
}
