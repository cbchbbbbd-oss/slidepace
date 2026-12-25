import SwiftUI

/// The study screen. With a Pomodoro it stays, while one round follows the other.
struct SessionView: View {
    @ObservedObject var controller: SessionController
    let onClose: () -> Void
    var body: some View { SessionScreen(controller: controller, engine: controller.engine, floating: controller.floating, onClose: onClose) }
}

struct SessionScreen: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    @ObservedObject var floating: FloatingTimer
    let onClose: () -> Void
    @ObservedObject private var sound = SoundPlayer.shared

    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmEnd = false
    @State private var pausedBeforeEnd = false
    @State private var tapPulse = false
    /// Writing in the break: the keyboard needs the room of the buttons.
    @State private var writing = false
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var world = WorldEngine.shared
    @EnvironmentObject private var store: Store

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
                if let rest = controller.rest {
                    restPanel(rest, dial: max(180, dial), wide: geo.size.width >= 940)
                } else {
                    TimerDial(engine: engine, color: accent, diameter: max(180, dial), pulse: tapPulse,
                              onTap: tapDial, onLongPress: { controller.toggleFloating() })
                    if controller.perSlide != nil { SlideCounter(controller: controller, engine: engine, tint: accent) } else if engine.isCountdown { countdownRow } else if engine.isStopwatch { stopwatchRow } else { paceRow(compact: compact) }
                    if controller.parts.count > 1 && controller.perSlide == nil { filesRow }
                }
                Spacer(minLength: 0)
                if !writing {
                    if let plan = controller.pomodoro { roundsRow(plan) }
                    if engine.hasSlides { LapStrip(laps: engine.completedLaps, target: engine.target) }
                    controls(compact: compact)
                }
            }
            .padding(.horizontal, compact ? 14 : 32)
            .padding(.vertical, compact ? 10 : 20)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in writing = controller.rest != nil && !confirmEnd }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in writing = false }
        .background(background.ignoresSafeArea())
        .overlay { if engine.isComplete && controller.pomodoro.map({ $0.isLast(controller.round) }) ?? true { Burst(colors: [accent, ChallengesPanel.gold, theme.accent, .white, .pink]).ignoresSafeArea() } }
        .overlay(alignment: .bottomLeading) { probes }
        .sheet(isPresented: $confirmEnd) {
            EndSessionSheet(engine: engine, parts: controller.parts, accent: accent, savedRounds: controller.savedRounds, byItself: controller.byItself, onSave: { r in
                controller.end(pagesDone: r.pages, note: r.note, finishedLesson: r.finishedLesson, subject: r.subject, lesson: r.lesson, parts: r.parts, ways: r.ways, leaveOutPast: r.leaveOutPast)
                confirmEnd = false
                onClose()
            }, onDiscard: controller.canDiscard ? {
                controller.discard()
                confirmEnd = false
                onClose()
            } : nil, onKeepStudying: {
                controller.goOn(resume: !pausedBeforeEnd)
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
        .onChange(of: engine.isPast) { _, past in if past { WorldEngine.shared.pulse("done") } }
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
                    if let first = engine.ways.first {
                        Label(Lang.line(engine.ways.map(\.title)), systemImage: first.symbol).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).labelStyle(.titleAndIcon).lineLimit(1)
                            .accessibilityElement(children: .ignore).accessibilityLabel(Lang.line(engine.ways.map(\.title)))
                            .accessibilityIdentifier("sessionMethod")
                    }
                }
                if !engine.fileName.isEmpty && controller.parts.count < 2 {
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
                Text(Lang.f("Today %@", Fmt.duration(controller.today)))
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
            if let rest = controller.rest {
                ControlButton(title: "5 more minutes", symbol: "plus", tint: .primary, compact: compact) { controller.extendRest(minutes: 5) }
                    .accessibilityIdentifier("restLonger")
                ControlButton(title: rest.over ? "Start the round" : "Go on now", symbol: "play.fill", tint: accent, prominent: true, compact: compact) { controller.endRest() }
                    .accessibilityIdentifier("restSkip")
                ControlButton(title: "End", symbol: "stop.fill", tint: Palette.over, compact: compact, action: end)
                    .accessibilityIdentifier("endButton")
            } else if engine.isComplete {
                if engine.canExtend && controller.perSlide == nil {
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
                        Label(Lang.f(controller.stage.breakFollows ? "Break at %@" : "Rings at %@", Fmt.time(at)), systemImage: controller.stage.breakFollows ? "cup.and.saucer.fill" : "bell.fill").font(.headline).accessibilityIdentifier("ringsAt")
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

    /// Tick a file off the moment you finish it. The last step asks about all of them again.
    private var filesRow: some View {
        FlowLayout(spacing: 8) {
            ForEach(Array(controller.parts.enumerated()), id: \.element.id) { i, p in
                PickChip(title: p.name, symbol: p.finished ? "checkmark.seal.fill" : "doc.text", on: p.finished, tint: accent) {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    controller.parts[i].finished.toggle()
                    controller.parts[i].done = controller.parts[i].finished ? p.pages : nil
                }
                .accessibilityIdentifier("liveFile-\(i)")
            }
        }
        .frame(maxWidth: 860)
    }

    private func roundsRow(_ plan: Pomodoro) -> some View {
        VStack(spacing: 7) {
            Text(SessionStage.round(controller.round, of: plan.rounds)).font(.system(size: 14, weight: .semibold).monospacedDigit()).foregroundStyle(.secondary)
                .accessibilityIdentifier("roundLabel")
            RoundsStrip(plan: plan, tint: accent, done: controller.rest == nil ? controller.round - 1 : controller.round, now: controller.rest == nil ? engine.progress : nil,
                        resting: controller.rest.map { $0.length > 0 ? 1 - controller.restLeft / $0.length : 1 })
                .frame(height: 9)
        }
        .frame(maxWidth: 620)
    }

    private func restPanel(_ rest: Rest, dial: CGFloat, wide: Bool) -> some View {
        let layout = wide ? AnyLayout(HStackLayout(alignment: .center, spacing: 34)) : AnyLayout(VStackLayout(spacing: 18))
        return layout {
            RestDial(rest: rest, left: controller.restLeft, diameter: wide ? dial : dial * 0.72)
            // one card that scrolls when it has to: two to choose from would forget what is being typed when they change places
            SnugScroll { RestCard(controller: controller, tint: accent) }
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
                TestProbe(id: "roundNow", value: Fmt.num(controller.round))
                TestProbe(id: "roundsSaved", value: Fmt.num(controller.savedRounds))
                TestProbe(id: "resting", value: controller.rest.map { $0.over ? "over" : "yes" } ?? "no")
                TestProbe(id: "worldDim", value: world.dim ? "yes" : "no")
                TestProbe(id: "worldState", value: world.state)
                TestProbe(id: "ticks", value: Fmt.num(engine.frame))
                TestProbe(id: "cpuTime", value: String(format: "%.3f", Double(clock()) / Double(CLOCKS_PER_SEC)))
                TestProbe(id: "cardShown", value: SessionCardCenter.shared.isShowing ? "yes" : "no: \(SessionCardCenter.shared.trace)")
            }
        }
    }
}

/// Sixty marks, like a watch; the ones already passed take the subject's colour.
struct DialMarks: View {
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
        if engine.isPast { return "Extra time" }
        if engine.isStopwatch { return "Studying" }
        return engine.isOver ? "Flip the slide" : "Remaining"
    }

    private var subtitle: String {
        if engine.isStopwatch { return Lang.t("Stopwatch") }
        if engine.isComplete { return engine.expected != nil ? Lang.f("%@ expected", Fmt.duration(engine.expected ?? 0)) : Lang.t("The bell has rung") }
        if engine.isPast { return Lang.f("after %@", Fmt.duration(engine.target)) }
        return engine.isCountdown ? Lang.f("of %@", Fmt.duration(engine.target)) : Lang.f("Slide %@", Fmt.num(engine.slideNumber))
    }

    var body: some View {
        let over = engine.isOver, done = engine.isComplete || engine.isPast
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
    var ways: [StudyWay] = []
    var parts: [StudyPart] = []
    var leaveOutPast = false
}

/// Last step of a session: how far you got in each file, how you studied, a note. All of it can be skipped; every session is saved.
struct EndSessionSheet: View {
    @ObservedObject var engine: SessionEngine
    let accent: Color
    /// Rounds of this Pomodoro that are saved already.
    let savedRounds: Int
    /// This round began without you.
    let byItself: Bool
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
    @State private var ways: [StudyWay]
    @State private var parts: [StudyPart]
    /// The time after the bell was study time.
    @State private var countPast = true
    @FocusState private var pagesFocused: Bool

    private var general: Bool { engine.subject.isGeneral }
    private var chosen: Subject? { subjectID.flatMap { store.subject($0) } }

    init(engine: SessionEngine, parts: [StudyPart] = [], accent: Color, savedRounds: Int = 0, byItself: Bool = false,
         onSave: @escaping (EndResult) -> Void, onDiscard: (() -> Void)? = nil, onKeepStudying: @escaping () -> Void) {
        self.onDiscard = onDiscard
        self.savedRounds = savedRounds
        self.byItself = byItself
        _ways = State(initialValue: engine.ways)
        _parts = State(initialValue: parts)
        self.engine = engine
        self.accent = accent
        self.onSave = onSave
        self.onKeepStudying = onKeepStudying
        let said = parts.count == 1 ? parts[0].done : nil
        let guess = said ?? engine.pagesPlanned ?? (!engine.hasSlides || engine.slideNumber <= 1 ? nil : engine.slideNumber)
        // by your own pace the number is what it learns from: stopped before the end, it is not taken for granted
        let unsure = engine.expected != nil && engine.missing > 0 && said == nil
        _pagesText = State(initialValue: unsure ? "" : guess.map(String.init) ?? "")
        _finishedLesson = State(initialValue: parts.count == 1 && parts[0].finished)
    }

    private var pages: Int? { Int(pagesText.trimmed).flatMap { $0 >= 0 ? $0 : nil } }
    /// The files with what was said about them.
    private var said: [StudyPart] { parts.count == 1 ? [StudyPart(name: parts[0].name, pages: parts[0].pages, done: pages, finished: finishedLesson)] : parts }

    /// What was expected and what it took; and the time after the bell, if nobody was studying any more.
    private var paceSection: some View {
        Section {
            LabeledContent("Expected") { Text(Fmt.duration(engine.expected ?? engine.target)).monospacedDigit() }.accessibilityIdentifier("endExpected")
            if engine.isPast {
                Toggle(isOn: $countPast) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Lang.f("Count the %@ after the bell", Fmt.duration(engine.overtime))).font(.system(size: 16, weight: .medium))
                        Text(countPast ? "Counted in your hours and in Forest." : "Left out. The session ends where the bell rang.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .tint(accent)
                .accessibilityIdentifier("countPast")
            }
        }
    }

    /// One more file that you also studied.
    private var addPart: some View {
        AddPartMenu(subject: engine.subject, taken: parts, tint: accent) { p in
            // what was said about the only one so far moves into its own row
            withAnimation(.snappy) { parts = said + [p] }
        }
    }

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
                if engine.expected != nil && (engine.missing <= 0 || engine.isPast) {
                    paceSection
                } else if engine.missing > 0 {
                    Section {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "bell.slash.fill").font(.title2).foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Lang.f("%@ to the bell", Fmt.clock(engine.missing.rounded(.up)))).font(.headline.monospacedDigit())
                                Text(engine.expected != nil ? "Done already? Tick it off below and it counts for your awards too." : "If you stop now, the time is saved but this session earns no awards.").font(.subheadline).foregroundStyle(.secondary)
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
                    if let only = parts.first, parts.count == 1 {
                        LabeledContent("Lesson") { Text(verbatim: only.name).lineLimit(2) }
                    }
                    if savedRounds > 0 {
                        Label(Lang.f("%@ rounds before this one are saved", Fmt.num(savedRounds)), systemImage: "checkmark.circle").foregroundStyle(.secondary)
                            .accessibilityIdentifier("endRounds")
                    }
                }
                if parts.count > 1 {
                    Section {
                        ForEach(parts.indices, id: \.self) { i in PartRow(part: $parts[i], index: i, tint: accent) }
                        if !general { addPart }
                    } header: { Text("How far did you get?") } footer: { Text("Skip whatever you don't want to say. A finished file counts all of its slides and is ticked off in your plan.") }
                }
                Section {
                    if parts.count < 2 { HStack {
                        Text("Slides done")
                        Spacer()
                        Button { step(-1) } label: { stepIcon("minus") }
                            .buttonStyle(.borderless).accessibilityIdentifier("pagesMinus")
                            .accessibilityLabel(Text("Fewer slides"))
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
                            .accessibilityLabel(Text("More slides"))
                    }
                    .environment(\.layoutDirection, .leftToRight) }
                    if parts.count == 1 || !lesson.isEmpty {
                        Toggle(isOn: $finishedLesson) {
                            Label("I finished this lesson", systemImage: "checkmark.seal")
                        }
                        .tint(accent)
                        .accessibilityIdentifier("finishedLessonToggle")
                    }
                    if parts.count < 2 && !general { addPart }
                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("endNoteField")
                } footer: {
                    Text("Saved sessions are permanent. If something is wrong, add a note to the session later.")
                }
                Section { WayPicker(chosen: $ways, tint: accent, prefix: "endMethod").padding(.vertical, 6) } header: { Text("Study method") }
                if let onDiscard {
                    Section {
                        Button(byItself ? "I wasn't studying: leave this round out" : "Started by mistake: don't save", action: onDiscard).foregroundStyle(Palette.over)
                            .accessibilityIdentifier("discardSession")
                    } footer: { Text(byItself ? "This round began by itself. The ones before it stay saved." : "Only in the first minute.") }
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
                Button { onSave(EndResult(pages: parts.count > 1 ? nil : pages, note: note, finishedLesson: finishedLesson, subject: chosen, lesson: lesson, ways: ways, parts: said, leaveOutPast: engine.isPast && !countPast)) } label: {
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
