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
                if engine.isStopwatch { stopwatchRow } else { paceRow(compact: compact) }
                Spacer(minLength: 0)
                if !engine.isStopwatch { LapStrip(laps: engine.completedLaps, target: engine.target) }
                controls(compact: compact)
            }
            .padding(.horizontal, compact ? 14 : 32)
            .padding(.vertical, compact ? 10 : 20)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(background.ignoresSafeArea())
        .overlay(alignment: .bottomLeading) { probes }
        .sheet(isPresented: $confirmEnd) {
            EndSessionSheet(engine: engine, accent: accent, onSave: { pages, note, finished in
                controller.end(pagesDone: pages, note: note, finishedLesson: finished)
                confirmEnd = false
                onClose()
            }, onKeepStudying: {
                if !pausedBeforeEnd { controller.togglePause() }
                confirmEnd = false
            })
            .interactiveDismissDisabled()
            .appEnvironment(AppSettings.shared)
        }
        .onChange(of: scenePhase) { _, phase in controller.scenePhaseChanged(phase) }
        .statusBarHidden(false)
    }

    // MARK: Pieces

    private var background: some View {
        ZStack {
            Color(uiColor: .systemBackground)
            LinearGradient(colors: [accent.opacity(0.10), .clear], startPoint: .top, endPoint: .center)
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
                    Circle().fill(accent).frame(width: 10, height: 10)
                    Text(engine.subject.name).font(.headline).lineLimit(1)
                }
                if !engine.fileName.isEmpty {
                    Text(engine.fileName).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        .accessibilityIdentifier("sessionFile")
                }
                Group {
                    if engine.isStopwatch {
                        Text("\(Fmt.clock(engine.activeSeconds)) studied")
                    } else {
                        Text("\(Fmt.clock(engine.activeSeconds)) studied · avg \(engine.averageLap.map { Fmt.clock($0) } ?? "–")")
                    }
                }
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sessionStats")
            }
            Spacer(minLength: 8)
            Button { controller.muted.toggle() } label: {
                Image(systemName: controller.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.primary.opacity(0.07)))
                    .foregroundStyle(controller.muted ? Color.secondary : accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(controller.muted ? Text("Sound off") : Text("Sound on"))
            .accessibilityValue(controller.muted ? "muted" : "on")
            .accessibilityIdentifier("muteButton")

            Button { controller.toggleFloating() } label: {
                ZStack(alignment: .bottomTrailing) {
                    FloatingPreview(layer: floating.displayLayer)
                        .frame(width: compact ? 72 : 96, height: compact ? 40 : 54)
                        .allowsHitTesting(false)
                    Image(systemName: floating.isActive ? "pip.exit" : "pip.enter")
                        .font(.system(size: 11, weight: .bold))
                        .padding(4)
                        .background(Circle().fill(.ultraThinMaterial))
                        .padding(3)
                }
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(floating.isActive ? accent : Color.primary.opacity(0.15), lineWidth: floating.isActive ? 2 : 1))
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
            if !engine.isStopwatch {
                ControlButton(title: "Undo", symbol: "arrow.uturn.backward", tint: .primary, compact: compact) { controller.undo() }
                    .disabled(engine.lapMarks.isEmpty)
                    .accessibilityIdentifier("undoButton")
            }
            ControlButton(title: engine.isPaused ? "Resume" : "Pause", symbol: engine.isPaused ? "play.fill" : "pause.fill",
                          tint: accent, prominent: true, compact: compact) { controller.togglePause() }
                .accessibilityIdentifier("pauseButton")
            ControlButton(title: "End", symbol: "stop.fill", tint: Palette.over, compact: compact) {
                pausedBeforeEnd = engine.isPaused
                controller.holdForEnding()
                confirmEnd = true
            }
            .accessibilityIdentifier("endButton")
        }
        .frame(maxWidth: 620)
    }

    private func tapDial() {
        if engine.isStopwatch { controller.togglePause() } else { controller.nextSlide() }
        tapPulse.toggle()
    }

    private var stopwatchRow: some View {
        VStack(spacing: 6) {
            if let p = engine.pagesPlanned {
                Text("\(Fmt.num(p)) pages planned").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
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
            }
        }
    }
}

struct TimerDial: View {
    @ObservedObject var engine: SessionEngine
    let color: Color
    let diameter: CGFloat
    let pulse: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        let over = engine.isOver
        let line = max(14, diameter * 0.055)
        ZStack {
            Circle()
                .fill(Color(uiColor: .secondarySystemBackground).opacity(0.6))
                .padding(line / 2)
            Circle()
                .stroke(Color.primary.opacity(0.07), lineWidth: line)
            Circle()
                .trim(from: 0, to: over ? 1 : engine.progress)
                .stroke(over ? Palette.over : color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.22), value: engine.progress)
                .animation(.easeInOut(duration: 0.3), value: over)
            VStack(spacing: diameter * 0.02) {
                Text(engine.isPaused ? "Paused" : (engine.isStopwatch ? "Studying" : (over ? "Flip the slide" : "Remaining")))
                    .font(.system(size: max(13, diameter * 0.04), weight: .semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(over && !engine.isPaused ? Palette.over : .secondary)
                    .accessibilityIdentifier("dialStatus")
                Text(engine.displayTime)
                    .font(.system(size: diameter * 0.22, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(over ? Palette.over : (engine.isPaused ? Color.secondary : Color.primary))
                    .contentTransition(.numericText(countsDown: !over))
                    .animation(.snappy(duration: 0.25), value: engine.displayTime)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("timerLabel")
                Text(engine.isStopwatch ? "Stopwatch" : "Slide \(Fmt.num(engine.slideNumber))")
                    .font(.system(size: max(15, diameter * 0.05), weight: .medium, design: .rounded))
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
        .accessibilityLabel(Text("Next slide"))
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
                        .background(Capsule().fill((lap > target ? Palette.over : Palette.under).opacity(0.15)))
                        .foregroundStyle(lap > target ? Palette.over : Palette.under)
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

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: compact ? 18 : 22, weight: .semibold))
                Text(title).font(.footnote.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: compact ? 60 : 74)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(prominent ? AnyShapeStyle(tint) : AnyShapeStyle(Color.primary.opacity(0.06)))
            )
            .foregroundStyle(prominent ? Color.white : tint)
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// Last step of a session: how many pages were done and an optional note. Every session is saved.
struct EndSessionSheet: View {
    @ObservedObject var engine: SessionEngine
    let accent: Color
    let onSave: (Int?, String, Bool) -> Void
    let onKeepStudying: () -> Void

    @State private var pagesText: String
    @State private var note = ""
    @State private var finishedLesson = false
    @FocusState private var pagesFocused: Bool

    init(engine: SessionEngine, accent: Color, onSave: @escaping (Int?, String, Bool) -> Void, onKeepStudying: @escaping () -> Void) {
        self.engine = engine
        self.accent = accent
        self.onSave = onSave
        self.onKeepStudying = onKeepStudying
        let guess = engine.pagesPlanned ?? (engine.isStopwatch || engine.slideNumber <= 1 ? nil : engine.slideNumber)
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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Studied") {
                        Text(Fmt.clock(engine.activeSeconds)).monospacedDigit().accessibilityIdentifier("endStudied")
                    }
                    if !engine.isStopwatch {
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
                    if !engine.fileName.trimmed.isEmpty {
                        Toggle(isOn: $finishedLesson) {
                            Label("I finished this lesson", systemImage: "checkmark.seal")
                        }
                        .tint(accent)
                        .accessibilityIdentifier("finishedLessonToggle")
                    }
                } footer: {
                    Text("Saved sessions are permanent. If something is wrong, add a note to the session later.")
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
                Button { onSave(pages, note, finishedLesson) } label: {
                    Label("Save session", systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(accent)
                .padding(20)
                .accessibilityIdentifier("saveSession")
            }
        }
    }
}
