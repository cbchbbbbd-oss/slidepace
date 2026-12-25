import SwiftUI

struct SessionView: View {
    @ObservedObject var controller: SessionController
    @ObservedObject private var engine: SessionEngine
    @ObservedObject private var floating: FloatingTimer
    @ObservedObject private var sound = SoundPlayer.shared
    let onClose: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmEnd = false
    @State private var pausedBeforeEnd = false
    @State private var tapPulse = false
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var world = WorldEngine.shared
    @EnvironmentObject private var store: Store

    init(controller: SessionController, onClose: @escaping () -> Void) {
        self.controller = controller
        _engine = ObservedObject(wrappedValue: controller.engine)
        _floating = ObservedObject(wrappedValue: controller.floating)
        self.onClose = onClose
    }

    private var accent: Color { engine.subject.color }
    private var targetBinding: Binding<Int> {
        Binding(get: { Int(engine.target) }, set: { controller.setTarget($0) })
    }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 520
            let dial = min(geo.size.width - (compact ? 40 : 120), geo.size.height * (compact ? 0.46 : 0.52), 560)
            VStack(spacing: compact ? 12 : 20) {
                topBar(compact: compact)
                Spacer(minLength: 0)
                TimerDial(engine: engine, color: accent, diameter: max(180, dial), pulse: tapPulse,
                          onTap: tapDial, onLongPress: { controller.toggleFloating() })
                if engine.isCountdown { countdownRow } else if engine.isStopwatch { stopwatchRow } else { paceRow(compact: compact) }
                Spacer(minLength: 0)
                if engine.hasSlides { LapStrip(laps: engine.completedLaps, target: engine.target) }
                controls(compact: compact)
            }
            .padding(.horizontal, compact ? 14 : 32)
            .padding(.vertical, compact ? 10 : 20)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(background.ignoresSafeArea())
        .overlay { if engine.isComplete { Burst(colors: [accent, ChallengesPanel.gold, theme.accent, .white, .pink]).ignoresSafeArea() } }
        .overlay(alignment: .bottomLeading) { probes }
        .sheet(isPresented: $confirmEnd) {
            EndSessionSheet(engine: engine, accent: accent, onSave: { r in
                controller.end(pagesDone: r.pages, note: r.note, finishedLesson: r.finishedLesson, subject: r.subject, lesson: r.lesson, method: r.method)
                confirmEnd = false
                onClose()
            }, onDiscard: controller.canDiscard ? {
                controller.discard()
                confirmEnd = false
                onClose()
            } : nil, onKeepStudying: {
                if !pausedBeforeEnd { controller.togglePause() }
                confirmEnd = false
            })
            .interactiveDismissDisabled()
            .environmentObject(store)
            .appEnvironment(AppSettings.shared)
        }
        .alert(Text("Your session kept running"), isPresented: Binding(get: { engine.gap != nil }, set: { _ in })) {
            Button("Count that time") { engine.keepGap() }.accessibilityIdentifier("gapKeep")
            Button("Leave it out") { engine.dropGap() }.accessibilityIdentifier("gapDrop")
        } message: {
            Text(Lang.f("The app was closed for %@. Were you studying?", Fmt.duration(engine.gap ?? 0)))
        }
        .onChange(of: scenePhase) { _, phase in controller.scenePhaseChanged(phase) }
        .onChange(of: engine.isComplete) { _, done in
            guard done else { return }
            WorldEngine.shared.pulse("done")
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        .onChange(of: engine.isOver) { _, over in if over { WorldEngine.shared.pulse("over") } }
        .onChange(of: engine.lapMarks.count) { a, b in if b > a { WorldEngine.shared.pulse("slide") } }
        .statusBarHidden(false)
    }

    // MARK: Pieces

    private var background: some View {
        ZStack {
            WorldBackdrop(style: .session)
            // calmer towards the middle, where the clock is
            if settings.worldOn && settings.worldInSession {
                RadialGradient(colors: [theme.bg.opacity(0.72), theme.bg.opacity(0.18)], center: .center, startRadius: 120, endRadius: 760)
                LinearGradient(colors: [theme.bg.opacity(0.55), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.2))
                // a dark screen lights fewer pixels
                if theme.isDark { Color.black.opacity(world.dim ? 0.55 : 0).animation(.easeInOut(duration: world.dim ? 2.5 : 0.35), value: world.dim) }
            }
            if engine.isOver && !engine.isPaused {
                Palette.over.opacity(0.09).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: engine.isOver)
    }

    private func topBar(compact: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Rectangle().fill(accent).frame(width: 4, height: 24)
                    Text(engine.subject.isGeneral ? Lang.t(Subject.generalName) : engine.subject.name).font(theme.titleFont(24)).lineLimit(1)
                        .accessibilityIdentifier("sessionSubject")
                    if let m = engine.method {
                        Label(Lang.t(m.title), systemImage: m.symbol).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).labelStyle(.titleAndIcon)
                            .accessibilityIdentifier("sessionMethod")
                    }
                }
                if !engine.fileName.isEmpty {
                    Text(engine.fileName).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        .accessibilityIdentifier("sessionFile")
                }
                Group {
                    if !engine.hasSlides {
                        Text("\(Fmt.clock(engine.activeSeconds)) studied")
                    } else {
                        Text("\(Fmt.clock(engine.activeSeconds)) studied · avg \(engine.averageLap.map { Fmt.clock($0) } ?? "–")")
                    }
                }
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sessionStats")
                Text(Lang.f("Today %@", Fmt.duration(controller.todayBefore + engine.activeSeconds)))
                    .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityIdentifier("sessionToday")
            }
            Spacer(minLength: 8)
            Button { controller.muted.toggle() } label: {
                Image(systemName: controller.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .background(CardBackground(radius: 21))
                    .foregroundStyle(controller.muted ? Color.secondary : theme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(controller.muted ? Text("Sound off") : Text("Sound on"))
            .accessibilityValue(controller.muted ? "muted" : "on")
            .accessibilityIdentifier("muteButton")

            Button { controller.toggleFloating() } label: {
                // the window's layer has to stay on screen for iPadOS to float it; without the floating window it hides behind a plain button
                let live = settings.autoFloat || floating.isActive
                ZStack(alignment: live ? .bottomTrailing : .center) {
                    FloatingPreview(layer: floating.displayLayer)
                        .frame(width: live ? (compact ? 72 : 96) : 42, height: live ? (compact ? 40 : 54) : 42)
                        .opacity(live ? 1 : 0.02)
                        .allowsHitTesting(false)
                    if live {
                        Image(systemName: floating.isActive ? "pip.exit" : "pip.enter")
                            .font(.system(size: 11, weight: .bold))
                            .padding(4)
                            .background(Circle().fill(.ultraThinMaterial))
                            .padding(3)
                    } else {
                        Image(systemName: "pip.enter").font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.accent)
                            .frame(width: 42, height: 42).background(CardBackground(radius: 21))
                    }
                }
                .overlay { if live { RoundedRectangle(cornerRadius: 8).strokeBorder(floating.isActive ? accent : Color.primary.opacity(0.15), lineWidth: floating.isActive ? 2 : 1) } }
                .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(floating.isActive ? Text("Stop floating") : Text("Float timer"))
            .accessibilityIdentifier("floatButton")
        }
    }

    private func paceRow(compact: Bool) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text("Limit").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                PaceAdjuster(seconds: targetBinding, idPrefix: "target", tint: accent)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(CardBackground(radius: min(24, theme.radius)))
            if let last = engine.lastLap {
                Text("Last slide \(Fmt.clock(last))")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(last > engine.target ? Palette.over : .secondary)
                    .accessibilityIdentifier("lastLapLabel")
            } else {
                Text("Tap the circle when you flip the slide")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func controls(compact: Bool) -> some View {
        HStack(spacing: compact ? 10 : 18) {
            if engine.hasSlides {
                ControlButton(title: "Undo", symbol: "arrow.uturn.backward", tint: .primary, compact: compact) { controller.undo() }
                    .disabled(engine.lapMarks.isEmpty)
                    .accessibilityIdentifier("undoButton")
            }
            if engine.isComplete {
                if engine.canExtend {
                    ControlButton(title: "15 more minutes", symbol: "plus", tint: .primary, compact: compact) { SoundPlayer.shared.stopRinging(); controller.extendCountdown(minutes: 15) }
                        .accessibilityIdentifier("extendButton")
                }
                ControlButton(title: "Save", symbol: "checkmark", tint: accent, prominent: true, compact: compact, action: end)
                    .accessibilityIdentifier("endButton")
            } else {
                ControlButton(title: engine.isPaused ? "Resume" : "Pause", symbol: engine.isPaused ? "play.fill" : "pause.fill",
                              tint: accent, prominent: true, compact: compact) { controller.togglePause() }
                    .accessibilityIdentifier("pauseButton")
                ControlButton(title: "End", symbol: "stop.fill", tint: Palette.over, compact: compact, action: end)
                    .accessibilityIdentifier("endButton")
            }
        }
        .frame(maxWidth: 620)
    }

    private func end() {
        SoundPlayer.shared.stopRinging()
        pausedBeforeEnd = engine.isPaused
        controller.holdForEnding()
        confirmEnd = true
    }

    private func tapDial() {
        if engine.isComplete { SoundPlayer.shared.stopRinging() } else if engine.hasSlides { controller.nextSlide() } else { controller.togglePause() }
        tapPulse.toggle()
    }

    private var countdownRow: some View {
        VStack(spacing: 8) {
            if engine.isComplete {
                HStack(spacing: 12) {
                    ArtIcon(name: "medal", size: 40)
                    Text("You went all the way. This one counts for your awards.").font(.headline).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(CardBackground(radius: min(24, theme.radius)))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("countdownDone")
            } else {
                HStack(spacing: 12) {
                    if let at = engine.ringsAt {
                        Label(Lang.f("Rings at %@", Fmt.time(at)), systemImage: "bell.fill").font(.headline).accessibilityIdentifier("ringsAt")
                    } else {
                        Label("The bell waits while you pause", systemImage: "bell").font(.headline)
                    }
                    if engine.canExtend {
                        Button { controller.extendCountdown(minutes: 5) } label: {
                            Text("+5 min").font(.subheadline.weight(.bold)).padding(.horizontal, 13).frame(height: 36)
                                .background(Capsule().fill(accent.opacity(0.16))).foregroundStyle(accent).contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("addFive")
                    }
                }
                .padding(.leading, 18).padding(.trailing, engine.canExtend ? 8 : 18).padding(.vertical, 8)
                .background(CardBackground(radius: min(26, theme.radius)))
                Text(engine.reachedTarget != nil ? "Your awards are already safe. Stop whenever you like." : "Reach the bell and it counts for your awards")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var stopwatchRow: some View {
        VStack(spacing: 6) {
            if let p = engine.pagesPlanned {
                Text(Lang.f("%@ pages planned", Fmt.num(p))).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    .accessibilityIdentifier("pagesPlannedLabel")
            }
            if let finish = engine.expectedFinish {
                Label("Done around \(Fmt.time(finish)) at your pace", systemImage: "hourglass")
                    .font(.footnote).foregroundStyle(accent)
                    .accessibilityIdentifier("expectedFinish")
            } else {
                Text("Tap the circle to pause or resume").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var probes: some View {
        if LaunchOptions.isUITest {
            VStack(spacing: 0) {
                TestProbe(id: "alertCount", value: Fmt.num(engine.alertCount))
                TestProbe(id: "lastSound", value: sound.lastPlayed)
                TestProbe(id: "playCount", value: Fmt.num(sound.playCount))
                TestProbe(id: "pipState", value: floating.isActive ? "active" : "inactive")
                TestProbe(id: "pipPossible", value: floating.isPossible ? "yes" : "no")
                TestProbe(id: "pipError", value: floating.lastError ?? "-")
                TestProbe(id: "pipStarts", value: Fmt.num(floating.startCount))
                TestProbe(id: "pipWindowPresses", value: Fmt.num(floating.windowButtonPresses))
                TestProbe(id: "lapsCount", value: Fmt.num(engine.lapMarks.count))
                TestProbe(id: "isOver", value: engine.isOver ? "yes" : "no")
                TestProbe(id: "isComplete", value: engine.isComplete ? "yes" : "no")
                TestProbe(id: "worldDim", value: world.dim ? "yes" : "no")
                TestProbe(id: "ticks", value: Fmt.num(engine.frame))
                TestProbe(id: "cpuTime", value: String(format: "%.3f", Double(clock()) / Double(CLOCKS_PER_SEC)))
                TestProbe(id: "cardShown", value: SessionCardCenter.shared.isShowing ? "yes" : "no: \(SessionCardCenter.shared.trace)")
            }
        }
    }
}

/// Sixty marks, like a watch; the ones already passed take the subject's colour.
private struct DialMarks: View {
    let progress: Double
    let over: Bool
    let color: Color
    let square: Bool

    var body: some View {
        Canvas { g, size in
            let radius: CGFloat = min(size.width, size.height) / 2
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let cap: CGLineCap = square ? .butt : .round
            for i in 0..<60 {
                let long = i % 5 == 0
                let share = Double(i) / 60
                let angle = CGFloat(share * 2 * Double.pi - Double.pi / 2)
                let outer: CGFloat = radius * 0.896
                let inner: CGFloat = outer - radius * (long ? 0.076 : 0.040)
                let dx = cos(angle), dy = sin(angle)
                var p = Path()
                p.move(to: CGPoint(x: centre.x + dx * inner, y: centre.y + dy * inner))
                p.addLine(to: CGPoint(x: centre.x + dx * outer, y: centre.y + dy * outer))
                let passed = over || share < progress
                let ink: Color = passed ? color : Color.primary.opacity(long ? 0.34 : 0.17)
                g.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: long ? 2.6 : 1.5, lineCap: cap))
            }
        }
        .accessibilityHidden(true)
    }
}

struct TimerDial: View {
    @ObservedObject var engine: SessionEngine
    let color: Color
    let diameter: CGFloat
    let pulse: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    private var status: LocalizedStringKey {
        if engine.isComplete { return "Done" }
        if engine.isPaused { return "Paused" }
        if engine.isStopwatch { return "Studying" }
        return engine.isOver ? "Flip the slide" : "Remaining"
    }

    private var subtitle: String {
        if engine.isStopwatch { return Lang.t("Stopwatch") }
        if engine.isComplete { return Lang.t("The bell has rung") }
        return engine.isCountdown ? Lang.f("of %@", Fmt.duration(engine.target)) : Lang.f("Slide %@", Fmt.num(engine.slideNumber))
    }

    var body: some View {
        let over = engine.isOver, done = engine.isComplete
        // a countdown empties; the others fill up
        let share = engine.isCountdown ? (done ? 1 : 1 - engine.progress) : engine.progress
        let color = done ? ChallengesPanel.gold : color
        let line = max(5, diameter * 0.016)
        ZStack {
            Circle()
                .fill(theme.cardColor.opacity(scheme == .dark ? 0.70 : 0.82))
            DialMarks(progress: share, over: over || done, color: over ? Palette.over : color, square: theme.pixel)
            Circle().inset(by: line / 2)
                .stroke(Color.primary.opacity(0.10), lineWidth: line)
            Circle().inset(by: line / 2)
                .trim(from: 0, to: over ? 1 : share)
                .stroke(over ? Palette.over : color, style: StrokeStyle(lineWidth: line, lineCap: theme.pixel ? .butt : .round))
                .rotationEffect(.degrees(-90))
                // it moves once a second, like the hand of a watch; gliding all the time would keep the whole iPad busy
                .animation(WorldEngine.shared.lively ? .easeOut(duration: 0.24) : nil, value: share)
                .animation(.easeInOut(duration: 0.3), value: over)
            VStack(spacing: diameter * 0.012) {
                Text(status)
                    .font(.system(size: max(13, diameter * 0.040), weight: .semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(done ? ChallengesPanel.gold : over && !engine.isPaused ? Palette.over : .secondary)
                    .accessibilityIdentifier("dialStatus")
                SteadyClock(text: engine.displayTime, size: diameter * (engine.displayTime.count > 5 ? 0.17 : 0.235))
                    .font(theme.numberFont(diameter * (engine.displayTime.count > 5 ? 0.17 : 0.235)))
                    .foregroundStyle(over ? Palette.over : (engine.isPaused && !done ? Color.secondary : Color.primary))
                    .animation(WorldEngine.shared.lively ? .snappy(duration: 0.25) : nil, value: engine.displayTime)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: engine.displayTime))
                    .accessibilityIdentifier("timerLabel")
                Text(verbatim: subtitle)
                    .font(theme.titleFont(max(15, diameter * 0.052)))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("slideNumber")
            }
            .padding(diameter * 0.12)
        }
        .frame(width: diameter, height: diameter)
        .environment(\.layoutDirection, .leftToRight)
        .phaseAnimator([false, true], trigger: pulse) { view, phase in
            view.scaleEffect(phase ? 0.97 : 1)
        } animation: { _ in .snappy(duration: 0.12) }
        .contentShape(Circle())
        .onTapGesture(perform: onTap)
        .onLongPressGesture(minimumDuration: 0.6, perform: onLongPress)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(engine.hasSlides ? "Next slide" : "Pause or resume"))
        .accessibilityHint(Text("Touch and hold to float the timer"))
        .accessibilityAction { onTap() }
        .accessibilityIdentifier("timerButton")
    }
}

struct LapStrip: View {
    let laps: [Double]
    let target: Double

    var body: some View {
        GeometryReader { geo in
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(laps.enumerated()), id: \.offset) { i, lap in
                        HStack(spacing: 5) {
                            Text(Fmt.num(i + 1)).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                            Text(Fmt.clock(lap)).font(.footnote.weight(.semibold).monospacedDigit())
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(CardBackground(tint: lap > target ? Palette.over : Palette.under, radius: 8))
                        .foregroundStyle(.primary)
                        .id(i)
                    }
                }
                .padding(.horizontal, 2)
                .frame(minWidth: geo.size.width)
                .environment(\.layoutDirection, .leftToRight)
            }
            .onChange(of: laps.count) { _, n in
                if n > 0 { withAnimation { proxy.scrollTo(n - 1, anchor: .trailing) } }
            }
        }
        }
        .frame(height: laps.isEmpty ? 0 : 32)
        .opacity(laps.isEmpty ? 0 : 1)
        .accessibilityIdentifier("lapStrip")
    }
}

struct ControlButton: View {
    let title: LocalizedStringKey
    let symbol: String
    let tint: Color
    var prominent = false
    var compact = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: compact ? 18 : 22, weight: .semibold))
                Text(title).font(.footnote.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: compact ? 60 : 74)
            .background {
                if prominent { RoundedRectangle(cornerRadius: min(18, theme.radius), style: .continuous).fill(tint) } else { CardBackground(radius: min(18, theme.radius)) }
            }
            .foregroundStyle(prominent ? Color.white : tint)
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// What the last step of a session decided.
struct EndResult {
    var pages: Int?
    var note = ""
    var finishedLesson = false
    var subject: Subject?
    var lesson = ""
    var method: StudyMethod?
}

/// Last step of a session: how many pages were done and an optional note. Every session is saved.
struct EndSessionSheet: View {
    @ObservedObject var engine: SessionEngine
    let accent: Color
    let onSave: (EndResult) -> Void
    /// Only in the first minute: leave without saving.
    let onDiscard: (() -> Void)?
    let onKeepStudying: () -> Void

    @EnvironmentObject private var store: Store
    @State private var pagesText: String
    @State private var note = ""
    @State private var finishedLesson = false
    /// A session started without a subject gets one here.
    @State private var subjectID: UUID?
    @State private var lesson = ""
    @State private var method: StudyMethod?
    @FocusState private var pagesFocused: Bool

    private var general: Bool { engine.subject.isGeneral }
    private var chosen: Subject? { subjectID.flatMap { store.subject($0) } }

    init(engine: SessionEngine, accent: Color, onSave: @escaping (EndResult) -> Void, onDiscard: (() -> Void)? = nil, onKeepStudying: @escaping () -> Void) {
        self.onDiscard = onDiscard
        _method = State(initialValue: engine.method)
        self.engine = engine
        self.accent = accent
        self.onSave = onSave
        self.onKeepStudying = onKeepStudying
        let guess = engine.pagesPlanned ?? (!engine.hasSlides || engine.slideNumber <= 1 ? nil : engine.slideNumber)
        _pagesText = State(initialValue: guess.map(String.init) ?? "")
    }

    private var pages: Int? { Int(pagesText.trimmed).flatMap { $0 >= 0 ? $0 : nil } }

    private func stepIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .bold))
            .frame(width: 36, height: 36)
            .background(Circle().fill(accent.opacity(0.14)))
            .foregroundStyle(accent)
            .contentShape(Circle())
    }

    /// −/+ while the number is being typed: finish typing first, then change it (otherwise the field puts the old text back).
    private func step(_ delta: Int) {
        let next = String(max(0, (pages ?? 0) + delta))
        if pagesFocused {
            pagesFocused = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { pagesText = next }
        } else {
            pagesText = next
        }
    }

    /// Nothing was chosen at the start; the hours can still go to the right subject.
    private var subjectSection: some View {
        Section {
            FlowLayout(spacing: 8) {
                chip(Lang.t(Subject.generalName), color: .secondary, on: subjectID == nil, id: "endSubject-none") { subjectID = nil; lesson = ""; finishedLesson = false }
                ForEach(store.activeSubjects) { s in
                    chip(s.name, color: s.color, on: subjectID == s.id, id: "endSubject-\(s.name)") { subjectID = s.id; lesson = ""; finishedLesson = false }
                }
            }
            .padding(.vertical, 6)
            if let chosen {
                let open = store.plannedLessons(subjectID: chosen.id, committeeID: store.currentCommitteeID).filter { !$0.isDone && ($0.day ?? "") <= AppSettings.dayStamp() }
                if !open.isEmpty {
                    Picker(selection: $lesson) {
                        Text("No lesson").tag("")
                        ForEach(open) { p in Text(p.name).tag(p.name) }
                    } label: { Text("Lesson") }
                    .accessibilityIdentifier("endLesson")
                }
            }
        } header: { Text("What did you study?") }
    }

    private func chip(_ title: String, color: Color, on: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text(title).font(.subheadline.weight(.medium)).lineLimit(1)
            }
            .padding(.horizontal, 13).frame(height: 36)
            .background(Capsule().fill(on ? color.opacity(0.24) : Color.primary.opacity(0.06)))
            .overlay(Capsule().strokeBorder(on ? color : .clear, lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    var body: some View {
        NavigationStack {
            Form {
                if engine.missing > 0 {
                    Section {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "bell.slash.fill").font(.title2).foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Lang.f("%@ to the bell", Fmt.clock(engine.missing.rounded(.up)))).font(.headline.monospacedDigit())
                                Text("If you stop now, the time is saved but this session earns no awards.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("earlyWarning")
                    }
                } else if engine.isCountdown {
                    Section {
                        Label("You reached the bell. It counts for your awards.", systemImage: "bell.badge.fill").font(.headline).foregroundStyle(Palette.under)
                            .accessibilityIdentifier("bellReached")
                    }
                }
                if general { subjectSection }
                Section {
                    LabeledContent("Studied") {
                        Text(Fmt.clock(engine.activeSeconds)).monospacedDigit().accessibilityIdentifier("endStudied")
                    }
                    if engine.hasSlides {
                        LabeledContent("Slides") {
                            Text(Fmt.num(engine.slideNumber)).monospacedDigit()
                        }
                    }
                    if !engine.fileName.isEmpty {
                        LabeledContent("Lesson") { Text(engine.fileName).lineLimit(2) }
                    }
                }
                Section {
                    HStack {
                        Text("Pages done")
                        Spacer()
                        Button { step(-1) } label: { stepIcon("minus") }
                            .buttonStyle(.borderless).accessibilityIdentifier("pagesMinus")
                            .accessibilityLabel(Text("Fewer pages"))
                        TextField("–", text: $pagesText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.center)
                            .font(.title3.monospacedDigit().weight(.semibold))
                            .frame(width: 70)
                            .focused($pagesFocused)
                            .submitLabel(.done)
                            .onSubmit { pagesFocused = false }
                            .accessibilityIdentifier("pagesDoneField")
                        Button { step(1) } label: { stepIcon("plus") }
                            .buttonStyle(.borderless).accessibilityIdentifier("pagesPlus")
                            .accessibilityLabel(Text("More pages"))
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("endNoteField")
                    Picker(selection: $method) {
                        Text("Any method").tag(StudyMethod?.none)
                        ForEach(StudyMethod.allCases) { m in Text(Lang.t(m.title)).tag(StudyMethod?.some(m)) }
                    } label: { Text("Study method") }
                    .accessibilityIdentifier("endMethod")
                    if !engine.fileName.trimmed.isEmpty || !lesson.isEmpty {
                        Toggle(isOn: $finishedLesson) {
                            Label("I finished this lesson", systemImage: "checkmark.seal")
                        }
                        .tint(accent)
                        .accessibilityIdentifier("finishedLessonToggle")
                    }
                } footer: {
                    Text("Saved sessions are permanent. If something is wrong, add a note to the session later.")
                }
                if let onDiscard {
                    Section {
                        Button("Started by mistake: don't save", action: onDiscard).foregroundStyle(Palette.over)
                            .accessibilityIdentifier("discardSession")
                    } footer: { Text("Only in the first minute.") }
                }
            }
            .navigationTitle(Text("End session"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Keep studying", action: onKeepStudying).accessibilityIdentifier("keepStudying")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { onSave(EndResult(pages: pages, note: note, finishedLesson: finishedLesson, subject: chosen, lesson: lesson, method: method)) } label: {
                    Label(engine.missing > 0 ? "Stop and save the time" : "Save session", systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(accent)
                .accessibilityIdentifier("saveSession")
                .padding(20)
                .background(SheetFade())
            }
        }
    }
}
