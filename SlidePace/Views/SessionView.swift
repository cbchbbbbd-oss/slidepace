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
    /// "What's next?" is open: after a finished file, or to change to something else.
    @State private var next: Turn?
    @State private var parking = false
    @State private var splitting = false
    /// The sheet "Where to?" is open.
    @State private var choosing = false
    /// How far the time is pulled from its corner while he holds it.
    @State private var pull = CGSize.zero
    /// The page of the arrival is put away: only the picture.
    @State private var onlyPicture = false
    /// The row that marks a hard slide takes room from the clock, so it is there when he wants it.
    @AppStorage("hardRow") private var marking = false
    /// How the last finished file went, for a moment.
    @State private var praise: String?
    /// On a road: he touched the page a moment ago, so that everything is there and not only the picture and the time. Every touch counts.
    @State private var near = true
    @State private var touches = 0
    @Environment(\.theme) private var daylight
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var world = WorldEngine.shared
    @EnvironmentObject private var store: Store

    private enum Turn: String, Identifiable { case finished, change; var id: String { rawValue } }
    private var accent: Color { engine.subject.color }

    /// Where the light is now (nil: the round clock).
    private var road: Road? { engine.way.id.flatMap { Roads.road($0) } }
    /// Everything on a road stands on a dark picture.
    private var theme: Theme { road == nil || daylight.isDark && !daylight.pixel ? daylight : .named("dark") }
    /// Something wants an answer, or the clock stands still: then nothing goes away.
    private var asks: Bool {
        let stands = engine.isPaused || engine.isComplete || controller.rest != nil || controller.ends
        let open = confirmEnd || next != nil || parking || splitting || choosing
        return stands || open || controller.question != nil || engine.gap != nil || UIAccessibility.isVoiceOverRunning
    }
    /// There is only the picture and the time.
    private var calm: Bool { road != nil && !asks && !near }
    private var lead: Color { road == nil ? accent : .white.opacity(0.93) }
    private var onLead: Color { road == nil ? .white : RoadInk(hex: "#10142a").color(1) }

    /// What stands under the clock at this moment.
    private enum Row { case pace, countdown, stopwatch, limit, paused, question, now, count, hard, files, rounds, laps, praise, book, goOn }
    /// The clock that turns with the slides counts them itself, and so does the row of your own pace.
    private var counts: Bool { controller.canTally && !engine.isComplete && (controller.perSlide == nil || controller.slides == 0) }
    /// `wide`: the slides are counted in the line of the file that is on, and need no row of their own.
    private func lines(wide: Bool) -> [Row] {
        var l: [Row] = []
        guard controller.rest == nil else { return controller.pomodoro == nil ? [] : [.rounds] }
        if controller.ends { return controller.pomodoro == nil ? [.goOn] : [.goOn, .rounds] }
        let paused = engine.pausedAt != nil && !engine.isComplete
        if controller.perSlide != nil { l.append(.pace) }
        if paused { l.append(.paused) } else if controller.question != nil { l.append(.question) } else if controller.perSlide == nil { l.append(engine.isCountdown ? .countdown : engine.isStopwatch ? .stopwatch : .limit) }
        if praise != nil && !paused { l.append(.praise) }
        if controller.book != nil { l.append(.book); return l }
        if !(engine.isComplete && controller.perSlide != nil) { l.append(.now) }
        if counts && !wide && !paused && controller.question == nil { l.append(.count) }
        if marking && !paused && controller.question == nil && !engine.isComplete && HardMark.fits(controller, in: store) { l.append(.hard) }
        if controller.parts.count > 1 && !paused { l.append(.files) }
        if controller.pomodoro != nil { l.append(.rounds) }
        if engine.hasSlides && !engine.completedLaps.isEmpty { l.append(.laps) }
        return l
    }
    private func height(_ r: Row) -> CGFloat {
        switch r {
        case .pace: return 98
        case .countdown: return engine.isComplete ? 60 : 78
        case .stopwatch: return 42
        case .limit: return 78
        case .paused: return 128
        case .question: return 132
        case .now: return 66
        case .count: return 56
        case .hard: return HardMark.height
        case .files: return 38
        case .rounds, .laps: return 32
        case .praise: return 24
        case .book: return 92
        case .goOn: return 118       // two lines of buttons in a narrow window
        }
    }
    private var targetBinding: Binding<Int> {
        Binding(get: { Int(engine.target) }, set: { controller.setTarget($0) })
    }

    var body: some View {
        page
            .onChange(of: ObjectIdentifier(engine), initial: true) { _, _ in controller.setOff() }
            .task(id: "\(touches) \(asks) \(road == nil)") {
                guard road != nil else { return }
                if !near { withAnimation(.easeInOut(duration: 0.4)) { near = true } }
                guard !asks else { return }
                try? await Task.sleep(for: .seconds(LaunchOptions.isUITest ? 7 : 2.6))   // a trial on a slow Mac needs longer to reach them
                if !Task.isCancelled { withAnimation(.easeInOut(duration: 0.7)) { near = false } }
            }
            .sheet(isPresented: $choosing) { RoadSheet(controller: controller).modifier(PageSized()).environmentObject(store).appEnvironment(AppSettings.shared) }
            .statusBarHidden(calm)
            .persistentSystemOverlays(calm ? .hidden : .automatic)
    }

    private func touched() { touches += 1 }

    private var page: some View {
        GeometryReader { geo in
            if let road { roadPage(geo, road) } else { dialPage(geo) }
        }
        // the bar at the top comes and goes on a road, and nothing may jump with it
        .ignoresSafeArea(.container, edges: road == nil ? [] : .top)
        .onChange(of: controller.askedToEnd, initial: true) { _, _ in endAsAsked() }
        .onChange(of: engine.isComplete) { _, _ in endAsAsked() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in writing = (controller.rest != nil || controller.ends && !parking) && !confirmEnd }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in writing = false }
        .background(background.ignoresSafeArea())
        .overlay { if road == nil && engine.isComplete && controller.pomodoro.map({ $0.isLast(controller.round) }) ?? true { Burst(colors: [accent]).ignoresSafeArea() } }
        .overlay(alignment: .bottomLeading) { probes }
        .sheet(isPresented: $confirmEnd) {
            if let book = controller.book {
                EndReadingSheet(controller: controller, book: store.book(book.id) ?? book, onSave: { finished in
                    // a book that is finished is shown in its place among the others
                    if finished { LibraryBell.shared.after = book.id.uuidString }
                    confirmEnd = false
                    onClose()
                }, onDiscard: controller.canDiscard ? {
                    controller.discard()
                    confirmEnd = false
                    onClose()
                } : nil, onGoOn: {
                    controller.goOn(resume: !pausedBeforeEnd)
                    confirmEnd = false
                })
                .interactiveDismissDisabled()
                .environmentObject(store)
                .appEnvironment(AppSettings.shared)
            } else {
            EndSessionSheet(controller: controller, accent: accent, onSave: { r in
                controller.end(pagesDone: r.pages, note: r.note, finishedLesson: r.finishedLesson, subject: r.subject, lesson: r.lesson, parts: r.parts, ways: r.ways, leaveOutPast: r.leaveOutPast, reasons: r.reasons)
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
        }
        .sheet(item: $next) { t in
            NextSheet(controller: controller, finished: t == .finished) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { end() } }
                .environmentObject(store)
                .appEnvironment(AppSettings.shared)
        }
        .sheet(isPresented: $splitting) { GapSheet(seconds: engine.gap ?? 0) { engine.dropGap(keep: $0) }.appEnvironment(AppSettings.shared) }
        .sheet(isPresented: $parking) { ParkSheet(controller: controller, tint: accent).appEnvironment(AppSettings.shared) }
        .onChange(of: controller.current?.id) { _, _ in tellHowItWent() }
        .task(id: praise) {
            guard praise != nil else { return }
            try? await Task.sleep(for: .seconds(LaunchOptions.isUITest ? 60 : 9))
            if !Task.isCancelled { withAnimation(.easeInOut(duration: 0.4)) { praise = nil } }
        }
        .alert(Text("Your session kept running"), isPresented: Binding(get: { engine.gap != nil && !splitting }, set: { _ in })) {
            Button("Count that time") { engine.keepGap() }.accessibilityIdentifier("gapKeep")
            if (engine.gap ?? 0) >= 120 { Button("Part of it") { splitting = true }.accessibilityIdentifier("gapPart") }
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
    }

    // MARK: The round clock

    private func dialPage(_ geo: GeometryProxy) -> some View {
        let compact = geo.size.width < 520, gap: CGFloat = compact ? 12 : 16, roomy = geo.size.width >= 740
        let rows = lines(wide: roomy)
        // the clock takes the room that the lines under it leave
        let room = geo.size.height - (compact ? 20 : 36) - (compact ? 92 : 98) - (compact ? 60 : 74) - rows.reduce(0) { $0 + height($1) + gap } - gap * 2
        let dial = min(geo.size.width - (compact ? 40 : 120), geo.size.height * (compact ? 0.46 : 0.54), controller.rest == nil ? room : .infinity, 560)
        return VStack(spacing: gap) {
            topBar(compact: compact)
            Spacer(minLength: 0)
            if let rest = controller.rest {
                restPanel(rest, dial: max(180, dial), wide: geo.size.width >= 940)
            } else if controller.ends {
                savedPanel(dial: max(180, dial), wide: geo.size.width >= 940)
            } else {
                TimerDial(engine: engine, color: accent, diameter: max(180, dial), pulse: tapPulse,
                          onTap: tapDial, onLongPress: { controller.toggleFloating() })
                if rows.contains(.pace) { SlideCounter(controller: controller, engine: engine, tint: accent) }
                if rows.contains(.paused) { PausePanel(controller: controller, engine: engine, tint: accent) }
                if rows.contains(.question), let q = controller.question { StopQuestion(controller: controller, stop: q, tint: accent) }
                if rows.contains(.countdown) { countdownRow }
                if rows.contains(.stopwatch) { stopwatchRow }
                if rows.contains(.limit) { paceRow(compact: compact) }
                if let praise, rows.contains(.praise) { FinishLine(text: praise).transition(.opacity) }
                if rows.contains(.now) {
                    NowBar(controller: controller, engine: engine, tint: accent, compact: compact, counts: counts && roomy, onFinish: finishFile) { next = controller.current?.finished == true ? .finished : .change }
                }
                if rows.contains(.count) {
                    SlideStepper(controller: controller, engine: engine, tint: accent)
                        .padding(.horizontal, 12).padding(.vertical, 8).background(CardBackground(radius: min(28, theme.radius * 2)))
                }
                if rows.contains(.hard) { HardMark(controller: controller, engine: engine, tint: accent, events: store.hardEvents) { store.addHardEvents($0) } }
                if rows.contains(.files) { FileRail(controller: controller, tint: accent) }
                if rows.contains(.book) { ReadingBar(controller: controller, engine: engine, compact: compact) }
            }
            Spacer(minLength: 0)
            if rows.contains(.goOn) { GoOnRow(controller: controller, tint: accent) }
            if !writing {
                if let plan = controller.pomodoro { roundsRow(plan) }
                if engine.hasSlides { LapStrip(laps: engine.completedLaps, target: engine.target) }
                controls(compact: compact)
            }
        }
        .padding(.horizontal, compact ? 14 : 32)
        .padding(.vertical, compact ? 10 : 18)
        .frame(width: geo.size.width, height: geo.size.height)
    }

    // MARK: The road

    /// The picture fills the page. The time stands in the upper corner; everything else comes with a touch and goes again.
    private func roadPage(_ geo: GeometryProxy, _ road: Road) -> some View {
        let compact = geo.size.width < 520, wide = geo.size.width >= 820, edge: CGFloat = compact ? 18 : 44
        return ZStack(alignment: .topLeading) {
            // the layer of the floating window stays on screen when everything else goes: without it iPadOS could not float it
            FloatingPreview(layer: floating.displayLayer).frame(width: 42, height: 42).opacity(0.02).allowsHitTesting(false).accessibilityHidden(true)

            VStack(spacing: compact ? 12 : 16) {
                topBar(compact: compact)
                if wide {
                    HStack(alignment: .top, spacing: 0) {
                        // beside the time, never under it
                        let other = RoadCorner.of(settings).left == Lang.isArabic && (arrived == nil || onlyPicture)
                        if !other { Spacer(minLength: 0) }
                        roadSide(compact: true).frame(width: min(440, geo.size.width - 420))
                        if other { Spacer(minLength: 0) }
                    }
                    Spacer(minLength: 0)
                } else {
                    Spacer(minLength: controller.rest == nil && !controller.ends ? 190 : arrived != nil && !onlyPicture ? max(270, geo.size.height * 0.42 + 20) : 330)
                    roadSide(compact: compact)
                }
                roadFoot(compact: compact)
            }
            .padding(.horizontal, compact ? 14 : 32)
            .padding(.top, 34)
            .padding(.bottom, compact ? 10 : 18)
            .simultaneousGesture(TapGesture().onEnded { touched() })
            .opacity(calm ? 0 : 1)
            .allowsHitTesting(!calm)
            .accessibilityHidden(calm)

            if let a = arrived, !onlyPicture {
                // beside the card of what is saved; on a narrow window above it, with room for the card to be scrolled to
                let room = wide ? geo.size.width - 440 - 32 * 2 - 24 : geo.size.width - 28
                ArrivalView(trip: a.trip, before: a.before, width: room) { withAnimation(.easeOut(duration: 0.35)) { onlyPicture = true } }
                    .frame(width: room, height: wide ? geo.size.height - 230 : max(260, geo.size.height * 0.42))
                    .padding(.leading, wide ? 32 : 14).padding(.top, 96)
            } else {
                roadTime(geo, road, wide: wide, edge: edge)
                if arrived != nil {
                    Button { withAnimation(.easeOut(duration: 0.35)) { onlyPicture = false } } label: { roadChip(Lang.t("How it went"), "flag.checkered", id: "tripOpenLabel") }
                        .buttonStyle(.plain).accessibilityIdentifier("tripOpen")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(.leading, edge).padding(.bottom, 200)
                }
            }

            if !engine.isComplete {
                RoadName(road: road)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.horizontal, 20)
                    .padding(.bottom, geo.size.height * (calm ? 0.23 : 0.34))
                    .allowsHitTesting(false)
            }
        }
        .frame(width: geo.size.width, height: geo.size.height)
        .environment(\.theme, theme)
        .environment(\.colorScheme, .dark)
        .environment(\.worldShown, true)
    }

    /// The last bell of a long journey has rung: what it was, with what he is writing about it now.
    private var arrived: (trip: Trip, before: [Trip])? {
        guard let b = controller.banked, let id = controller.pomodoro?.road else { return nil }
        let l = store.trips
        guard let i = l.lastIndex(where: { $0.road == id }) else { return nil }
        let r = controller.remarks
        return (trip: l[i].with(said: r.parts, was: b.parts, loose: (r.loose ?? 0) - b.loose), before: Array(l.prefix(i)))
    }

    /// The time in the corner he pulled it to. Hidden, it comes back while the page is awake, and always when it is over.
    private func roadTime(_ geo: GeometryProxy, _ road: Road, wide: Bool, edge: CGFloat) -> some View {
        let corner = RoadCorner.of(settings), told = settings.roadClock || !calm || engine.isComplete || controller.rest?.over == true
        // the bar lies above and the buttons below: the time steps aside while they are there
        let top: CGFloat = wide && (calm || corner.left != Lang.isArabic) ? 34 : 96, bottom: CGFloat = calm ? 40 : 190
        return VStack(alignment: .leading, spacing: 26) {
            RoadHud(controller: controller, engine: engine, road: road, way: engine.way, calm: calm)
                .contentShape(Rectangle())
                .offset(pull)
                .scaleEffect(pull == .zero ? 1 : 1.03)
                .gesture(DragGesture(minimumDistance: 8, coordinateSpace: .global)
                    .onChanged { pull = $0.translation }
                    .onEnded { v in
                        let c = RoadCorner.allCases.first { $0.top == (v.location.y < geo.size.height / 2) && $0.left == (v.location.x < geo.size.width / 2) }
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { settings.roadCorner = c?.rawValue ?? ""; pull = .zero }
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    })
                .simultaneousGesture(TapGesture().onEnded { touched() })
            if engine.isComplete { RoadEnd(controller: controller, road: road).allowsHitTesting(false) }
        }
        .frame(width: min(330, geo.size.width - edge * 2), alignment: .leading)
        .padding(.horizontal, edge)
        .padding(.top, top).padding(.bottom, bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner.alignment)
        .opacity(told ? 1 : 0)
        .allowsHitTesting(told)
        .animation(.easeInOut(duration: 0.4), value: calm)
    }

    /// What wants an answer, and the file that is on.
    @ViewBuilder private func roadSide(compact: Bool) -> some View {
        if controller.rest != nil {
            SnugScroll { RestCard(controller: controller, tint: accent) }
        } else if controller.ends {
            SnugScroll { SavedCard(controller: controller, tint: accent) }
                // the time is up: nothing comes next on this clock
                .onAppear { next = nil }
                .onChange(of: controller.isOver, initial: true) { _, over in if over { onClose() } }
        } else {
            roadRows(lines(wide: false), compact: compact)
        }
    }

    private func roadRows(_ rows: [Row], compact: Bool) -> some View {
        VStack(spacing: 12) {
            if rows.contains(.paused) { PausePanel(controller: controller, engine: engine, tint: accent) }
            if rows.contains(.question), let q = controller.question { StopQuestion(controller: controller, stop: q, tint: accent) }
            if rows.contains(.pace) { SlideCounter(controller: controller, engine: engine, tint: accent) }
            if let praise, rows.contains(.praise) { FinishLine(text: praise).transition(.opacity) }
            if rows.contains(.now) {
                NowBar(controller: controller, engine: engine, tint: accent, compact: compact, counts: false, onFinish: finishFile) { next = controller.current?.finished == true ? .finished : .change }
            }
            if rows.contains(.count) {
                SlideStepper(controller: controller, engine: engine, tint: accent)
                    .padding(.horizontal, 12).padding(.vertical, 8).background(CardBackground(radius: min(28, theme.radius * 2)))
            }
            if rows.contains(.hard) { HardMark(controller: controller, engine: engine, tint: accent, events: store.hardEvents) { store.addHardEvents($0) } }
            if rows.contains(.files) { FileRail(controller: controller, tint: accent) }
            if rows.contains(.book) { ReadingBar(controller: controller, engine: engine, compact: compact) }
        }
    }

    @ViewBuilder private func roadFoot(compact: Bool) -> some View {
        if controller.ends { GoOnRow(controller: controller, tint: accent) }
        if !writing {
            if !controller.ends { roadChips }
            controls(compact: compact)
        }
    }

    /// The round, when it rings, five minutes more, and the time a slide has.
    private var roadChips: some View {
        FlowLayout(spacing: 10) {
            if let plan = controller.pomodoro { roadChip(SessionStage.round(controller.round, of: plan.rounds), "arrow.triangle.2.circlepath", id: "roundLabel") }
            if controller.rest == nil, let line = controller.stage.ringLine { roadChip(line, engine.aim?.call.symbol ?? "bell", id: "ringsAt") }
            if controller.rest == nil, engine.canExtend, !engine.isComplete, controller.perSlide == nil {
                Button { controller.extendCountdown(minutes: 5) } label: {
                    Text("+5 min").font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).background(CardBackground(radius: 18))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("addFive")
            }
            if controller.rest == nil, engine.hasSlides {
                PaceAdjuster(seconds: targetBinding, idPrefix: "target", tint: theme.accent).padding(.horizontal, 12).padding(.vertical, 6).background(CardBackground(radius: 24))
            }
        }
        .frame(maxWidth: 620)
    }

    private func roadChip(_ text: String, _ symbol: String, id: String) -> some View {
        Label { Text(verbatim: text) } icon: { Image(systemName: symbol) }
            .font(.subheadline.weight(.medium).monospacedDigit()).lineLimit(1)
            .padding(.horizontal, 14).frame(height: 36).background(CardBackground(radius: 18))
            .accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: text)).accessibilityIdentifier(id)
    }

    /// The picture behind it all. A touch on it only wakes the page.
    private func scenery(_ road: Road) -> some View {
        let live = !engine.isPaused && !engine.isComplete && controller.rest == nil
        let lit = road.isSky ? Set(store.travels.filter { $0.value.whole > 0 }.keys) : []
        let goal = RoadGoal(share: engine.way.share, live: live, told: !calm, dim: controller.rest != nil ? 0 : engine.isComplete ? 0.25 : live ? 0 : 1, near: engine.isComplete ? 0 : 1,
                            names: settings.roadNames, camp: controller.rest != nil || controller.ends && controller.pomodoro?.road != nil, still: settings.worldMotion == .calm, jumps: false, lit: lit)
        let l = engine.road ?? [], next = road.isSky ? nil : l.firstIndex(of: road.id).flatMap { Roads.road(l[($0 + 1) % l.count]) }
        return RoadScene(road: road, next: next.flatMap { $0.isSky ? nil : $0.pic }, goal: goal)
            .overlay {
                if controller.rest != nil || controller.ends && controller.pomodoro?.road != nil, road.long != nil, road.painted { CampView(name: road.pic, air: road.air, still: settings.worldMotion == .calm).transition(.opacity) }
            }
            .animation(.easeInOut(duration: 0.6), value: controller.rest != nil)
            .contentShape(Rectangle())
            .onTapGesture { touched() }
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: road.name))
            .accessibilityIdentifier("scene")
    }

    // MARK: Pieces

    @ViewBuilder private var background: some View {
        if let road { scenery(road) } else { daylit }
    }

    private var daylit: some View {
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
                Group {
                    if controller.book != nil {
                        Text(Lang.f("Read for %@", Fmt.clock(engine.activeSeconds)))
                    } else if !engine.hasSlides {
                        Text("\(Fmt.clock(engine.activeSeconds)) studied")
                    } else {
                        Text(Lang.f("%@ studied · avg %@", Fmt.clock(engine.activeSeconds), engine.averageLap.map { Fmt.clock($0) } ?? "–"))
                    }
                }
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sessionStats")
                Text(Lang.f(controller.book == nil ? "Today %@" : "Read today: %@", Fmt.duration(controller.today)))
                    .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityIdentifier("sessionToday")
                if !controller.intent.isEmpty {
                    Text(verbatim: controller.intent).font(.subheadline.weight(.medium)).lineLimit(1).padding(.top, 3).accessibilityIdentifier("sessionIntent")
                }
            }
            // on a road the time stands here, and under it what is studied
            .opacity(road == nil ? 1 : 0).accessibilityHidden(road != nil)
            Spacer(minLength: 8)
            if controller.rest == nil {
                Button { parking = true } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 42, height: 42)
                        .background(CardBackground(radius: 21))
                        .foregroundStyle(theme.accent)
                        .overlay(alignment: .topTrailing) {
                            if !controller.jots.isEmpty {
                                Text(verbatim: Fmt.num(controller.jots.count)).font(.system(size: 11, weight: .bold).monospacedDigit()).foregroundStyle(.white)
                                    .frame(minWidth: 18, minHeight: 18).background(Circle().fill(accent)).offset(x: 4, y: -4)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Park a thought"))
                .accessibilityIdentifier("parkButton")
                if HardMark.fits(controller, in: store) {
                    Button { withAnimation(.snappy(duration: 0.25)) { marking.toggle() } } label: {
                        Image(systemName: marking ? "flag.fill" : "flag")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(width: 42, height: 42)
                            .background(CardBackground(radius: 21))
                            .foregroundStyle(theme.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Hard slides"))
                    .accessibilityAddTraits(marking ? .isSelected : [])
                    .accessibilityIdentifier("hardButton")
                }
            }
            if road != nil || !compact { roadButton("safari", "Where to?", id: "roadButton") { choosing = true } }
            if road != nil {
                roadButton(settings.roadNames ? "mappin" : "mappin.slash", settings.roadNames ? "Hide the names of places" : "Show the names of places", id: "namesButton") { settings.roadNames.toggle() }
                roadButton(settings.roadClock ? "timer" : "timer.circle", settings.roadClock ? "Hide the timer" : "Show the timer", id: "clockButton") { settings.roadClock.toggle() }
            }
            if !compact {
                Menu {
                    Picker(selection: $settings.calmSound) {
                        Text("Silent").tag(CalmNoise.Kind?.none)
                        ForEach(CalmNoise.Kind.allCases) { k in Text(verbatim: k.title).tag(Optional(k)) }
                    } label: { Text("Calm sounds") }
                } label: {
                    Image(systemName: "water.waves")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 42, height: 42)
                        .background(CardBackground(radius: 21))
                        .foregroundStyle(settings.calmSound == nil ? Color.secondary : theme.accent)
                }
                .accessibilityLabel(Text("Calm sounds"))
                .accessibilityIdentifier("calmButton")
            }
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
                let live = road == nil && (settings.autoFloat || floating.isActive)
                ZStack(alignment: live ? .bottomTrailing : .center) {
                    if road == nil {
                        FloatingPreview(layer: floating.displayLayer)
                            .frame(width: live ? (compact ? 72 : 96) : 42, height: live ? (compact ? 40 : 54) : 42)
                            .opacity(live ? 1 : 0.02)
                            .allowsHitTesting(false)
                    }
                    if live {
                        Image(systemName: floating.isActive ? "pip.exit" : "pip.enter")
                            .font(.system(size: 11, weight: .bold))
                            .padding(4)
                            .background(Circle().fill(.ultraThinMaterial))
                            .padding(3)
                    } else {
                        Image(systemName: floating.isActive ? "pip.exit" : "pip.enter").font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.accent)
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

    private func roadButton(_ symbol: String, _ name: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 42, height: 42)
                .background(CardBackground(radius: 21))
                .foregroundStyle(theme.accent)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier(id)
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
        // the round clock is turned by touching it; on a road there is a button for that
        let turns = road != nil && engine.hasSlides && !engine.isPaused
        return HStack(spacing: compact ? 10 : 18) {
            if engine.hasSlides {
                ControlButton(title: "Undo", symbol: "arrow.uturn.backward", tint: .primary, compact: compact) { controller.undo() }
                    .disabled(engine.lapMarks.isEmpty)
                    .accessibilityIdentifier("undoButton")
            }
            if let rest = controller.rest {
                ControlButton(title: "5 more minutes", symbol: "plus", tint: .primary, compact: compact) { controller.extendRest(minutes: 5) }
                    .accessibilityIdentifier("restLonger")
                ControlButton(title: rest.over ? "Start the round" : "Go on now", symbol: "play.fill", tint: lead, prominent: true, compact: compact, ink: onLead) { controller.endRest() }
                    .accessibilityIdentifier("restSkip")
                ControlButton(title: "End", symbol: "stop.fill", tint: Palette.over, compact: compact, action: end)
                    .accessibilityIdentifier("endButton")
            } else if controller.ends {
                ControlButton(title: "Done", symbol: "checkmark", tint: lead, prominent: true, compact: compact, ink: onLead) { controller.leave() }
                    .accessibilityIdentifier("savedDone")
            } else if engine.isComplete {
                if engine.canExtend && controller.perSlide == nil {
                    ControlButton(title: "15 more minutes", symbol: "plus", tint: .primary, compact: compact) { SoundPlayer.shared.stopRinging(); controller.extendCountdown(minutes: 15) }
                        .accessibilityIdentifier("extendButton")
                }
                ControlButton(title: "Save", symbol: "checkmark", tint: lead, prominent: true, compact: compact, ink: onLead, action: end)
                    .accessibilityIdentifier("endButton")
            } else {
                if turns {
                    ControlButton(title: "Next slide", symbol: "forward.fill", tint: lead, prominent: true, compact: compact, ink: onLead, action: tapDial)
                        .accessibilityIdentifier("nextButton")
                }
                ControlButton(title: engine.isPaused ? "Resume" : "Pause", symbol: engine.isPaused ? "play.fill" : "pause.fill",
                              tint: turns ? .primary : lead, prominent: !turns, compact: compact, ink: onLead) { controller.togglePause() }
                    .accessibilityIdentifier("pauseButton")
                ControlButton(title: "End", symbol: "stop.fill", tint: Palette.over, compact: compact, action: end)
                    .accessibilityIdentifier("endButton")
            }
        }
        .frame(maxWidth: 620)
    }

    private func end() {
        guard !controller.ends else { return }
        SoundPlayer.shared.stopRinging()
        pausedBeforeEnd = engine.isPaused
        controller.holdForEnding()
        confirmEnd = true
    }

    /// The notification that your time is up was tapped: straight to what was saved, or to saving where that is still to do. What is open closes first.
    private func endAsAsked() {
        guard controller.askedToEnd, engine.isComplete || engine.isPast, controller.rest == nil else { return }
        controller.askedToEnd = false
        guard !confirmEnd else { return }
        let open = next != nil || parking
        next = nil
        parking = false
        guard !controller.ends else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + (open ? 0.8 : 0.2)) { if !confirmEnd { end() } }
    }

    /// The file that is on is done: the next one that waits begins, or you choose.
    private func finishFile() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        var asks = false
        withAnimation(.snappy(duration: 0.3)) { asks = controller.finishFile() }
        if asks { next = .finished }
    }

    private func tellHowItWent() {
        guard let p = controller.justFinished, p.id != controller.current?.id, controller.measured else { return }
        withAnimation(.snappy(duration: 0.3)) { praise = FinishLine.words(p, seconds: controller.seconds(on: p), usual: controller.pace(of: p)) }
    }

    private func tapDial() {
        if engine.isComplete { SoundPlayer.shared.stopRinging() } else if engine.hasSlides { controller.nextSlide() } else { controller.togglePause() }
        tapPulse.toggle()
    }

    private var countdownRow: some View {
        VStack(spacing: 8) {
            if engine.isComplete {
                HStack(spacing: 12) {
                    ArtIcon(name: controller.book == nil ? "medal" : "lantern", size: 40)
                    Text(controller.book == nil ? "You went all the way. This one counts for your awards." : "Your reading time is over. Which page did you get to?").font(.headline).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(CardBackground(radius: min(24, theme.radius)))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("countdownDone")
            } else {
                HStack(spacing: 12) {
                    if let line = controller.stage.ringLine {
                        Label(line, systemImage: engine.aim?.call.symbol ?? (controller.stage.breakFollows ? "cup.and.saucer.fill" : "bell.fill")).font(.headline)
                            .accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: line)).accessibilityIdentifier("ringsAt")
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
                NoticesOffRow()
                if controller.book == nil {
                    Text(engine.reachedTarget != nil ? "Your awards are already safe. Stop whenever you like." : "Reach the bell and it counts for your awards")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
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

    /// Like the break: the clock as it stands, and a card beside it or under it.
    private func savedPanel(dial: CGFloat, wide: Bool) -> some View {
        let layout = wide ? AnyLayout(HStackLayout(alignment: .center, spacing: 34)) : AnyLayout(VStackLayout(spacing: 18))
        return layout {
            TimerDial(engine: engine, color: accent, diameter: wide ? dial : max(180, dial * 0.72), pulse: tapPulse, onTap: tapDial, onLongPress: { controller.toggleFloating() })
            SnugScroll { SavedCard(controller: controller, tint: accent) }
        }
        // the time is up: nothing comes next on this clock
        .onAppear { next = nil }
        // closed here, or from the notification
        .onChange(of: controller.isOver, initial: true) { _, over in if over { onClose() } }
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
                TestProbe(id: "stopsCounted", value: Fmt.num(engine.pauses.count))
                TestProbe(id: "stopReason", value: engine.pausedFor ?? engine.pauses.last?.reason ?? "-")
                TestProbe(id: "legsCounted", value: Fmt.num(controller.legs.count))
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
        if engine.isComplete { return "Complete" }
        if engine.isPaused { return "Paused" }
        if engine.isPast { return "Extra time" }
        if engine.isStopwatch { return engine.subject.isBook ? "Reading" : "Studying" }
        return engine.isOver ? "Flip the slide" : "Remaining"
    }

    private var subtitle: String {
        if engine.isStopwatch { return Lang.t("Stopwatch") }
        if engine.isComplete { return engine.expected != nil ? Lang.f("%@ expected", Fmt.duration(engine.expected ?? 0)) : engine.aim.map { Lang.f("The adhan of %@", $0.call.name) } ?? Lang.t("The bell has rung") }
        if engine.isPast { return Lang.f("after %@", Fmt.duration(engine.target)) }
        if engine.isWaiting, let a = engine.aim { return Lang.f("until %@", a.call.name) }
        return engine.isCountdown ? Lang.f("of %@", Fmt.duration(engine.target)) : Lang.f("Slide %@", Fmt.num(engine.slideNumber))
    }

    var body: some View {
        let over = engine.isOver, done = engine.isComplete || engine.isPast
        // a countdown empties; the others fill up
        let share = engine.isCountdown ? (done ? 1 : 1 - engine.progress) : engine.progress
        let color = done ? ChallengesPanel.gold : color
        let line = max(5, diameter * 0.016)
        // the time is up: what was reached stands there, and not a zero
        let figures = engine.isComplete ? Fmt.clock(engine.activeSeconds) : engine.displayTime, size = diameter * (figures.count > 5 ? 0.17 : 0.235)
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
                SteadyClock(text: figures, size: size)
                    .font(theme.numberFont(size))
                    .foregroundStyle(over ? Palette.over : (engine.isPaused && !done ? Color.secondary : Color.primary))
                    .animation(WorldEngine.shared.lively ? .snappy(duration: 0.25) : nil, value: figures)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: figures))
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
    /// What stands on a prominent one.
    var ink = Color.white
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
            .foregroundStyle(prominent ? ink : tint)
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
    /// What the stops were for, by the moment they began.
    var reasons: [Date: String] = [:]
}

/// Last step of a session: how far you got in each file, how you studied, a note. All of it can be skipped; every session is saved.
struct EndSessionSheet: View {
    let controller: SessionController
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
    @State private var ways: [StudyWay]
    @State private var parts: [StudyPart]
    /// The time after the bell was study time.
    @State private var countPast = true
    @State private var reasons: [Date: String] = [:]
    @State private var stopsOpen = false
    @FocusState private var pagesFocused: Bool

    /// Rounds of this Pomodoro that are saved already.
    private var savedRounds: Int { controller.savedRounds }
    /// This round began without you.
    private var byItself: Bool { controller.byItself }
    /// The clock knows what each file took, because you went from one to the next.
    private var measured: Bool { controller.measured }
    /// The files, one by one. With a single one its slides are asked below, together with the note.
    private var several: Bool { measured || parts.count > 1 }

    private var general: Bool { engine.subject.isGeneral }
    private var chosen: Subject? { subjectID.flatMap { store.subject($0) } }

    init(controller: SessionController, accent: Color, onSave: @escaping (EndResult) -> Void, onDiscard: (() -> Void)? = nil, onKeepStudying: @escaping () -> Void) {
        let engine = controller.engine, parts = controller.asked
        self.controller = controller
        self.onDiscard = onDiscard
        _ways = State(initialValue: engine.ways)
        _parts = State(initialValue: parts)
        self.engine = engine
        self.accent = accent
        self.onSave = onSave
        self.onKeepStudying = onKeepStudying
        let said = parts.count == 1 ? parts[0].done : parts.isEmpty && controller.loose > 0 ? controller.loose : nil
        let guess = said ?? engine.pagesPlanned ?? (!engine.hasSlides || engine.slideNumber <= 1 ? nil : engine.slideNumber)
        // by your own pace the number is what it learns from: stopped before the end, it is not taken for granted
        let unsure = engine.expected != nil && engine.missing > 0 && said == nil
        _pagesText = State(initialValue: unsure ? "" : guess.map(String.init) ?? "")
        _finishedLesson = State(initialValue: parts.count == 1 && parts[0].finished)
    }

    private var pages: Int? { Int(pagesText.trimmed).flatMap { $0 >= 0 ? $0 : nil } }
    /// The number as it is written down. What the clock had counted and he took out of the field is none.
    private var counted: Int? { several ? nil : pages ?? (controller.loose > 0 ? 0 : nil) }
    /// The files with what was said about them.
    private var said: [StudyPart] {
        guard !several, var only = parts.first else { return parts }
        only.done = pages
        only.finished = finishedLesson
        return [only]
    }
    /// Stops worth a word. The very short ones are only counted.
    private var stops: [StudyPause] { engine.pauses }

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

    /// The stops of this session, and what each was for if you want to say it.
    private var stopsSection: some View {
        Section {
            DisclosureGroup(isExpanded: $stopsOpen) {
                ForEach(stops) { p in
                    let r = PauseReason.read(reasons[p.start] ?? p.reason)
                    HStack(spacing: 12) {
                        Text(verbatim: Fmt.time(p.start)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        Text(p.seconds < 60 ? Fmt.clock(p.seconds) : Fmt.duration(p.seconds)).font(.system(size: 16, weight: .semibold).monospacedDigit())
                        Spacer(minLength: 8)
                        Menu {
                            ForEach(PauseReason.likely(for: p.seconds, at: p.start, sessions: store.sessions)) { x in
                                Button { reasons[p.start] = x.name } label: { Label(x.title, systemImage: x.symbol) }
                            }
                        } label: {
                            Label(r?.title ?? Lang.t("What was it?"), systemImage: r?.symbol ?? "questionmark").font(.system(size: 15, weight: .semibold)).lineLimit(1)
                        }
                        .tint(r == nil ? .secondary : accent)
                        .accessibilityIdentifier("endStop-\(stops.firstIndex(of: p) ?? 0)")
                    }
                }
            } label: {
                HStack {
                    Label(stops.count == 1 ? Lang.t("One stop") : Lang.f("%@ stops", Fmt.num(stops.count)), systemImage: "pause.circle")
                    Spacer()
                    Text(engine.pausedSeconds < 60 ? Fmt.clock(engine.pausedSeconds) : Fmt.duration(engine.pausedSeconds)).monospacedDigit().foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("endStops")
            }
            .tint(accent)
        } footer: { if !stopsOpen { Text("Not part of your study time. Open it to say what they were for.") } }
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
                    if let only = parts.first, !several {
                        LabeledContent("Lesson") { Text(verbatim: only.name).lineLimit(2) }
                    }
                    if measured, controller.alone >= 60 { LabeledContent("Without a file") { Text(Fmt.duration(controller.alone)).monospacedDigit() } }
                    if savedRounds > 0 {
                        Label(Lang.f("%@ rounds before this one are saved", Fmt.num(savedRounds)), systemImage: "checkmark.circle").foregroundStyle(.secondary)
                            .accessibilityIdentifier("endRounds")
                    }
                }
                if several && !parts.isEmpty {
                    Section {
                        ForEach(parts.indices, id: \.self) { i in
                            let s = parts[i].subject.flatMap { store.subject($0) }
                            PartRow(part: $parts[i], index: i, tint: s?.color ?? accent, seconds: measured ? controller.seconds(on: parts[i]) : nil, subject: controller.subjects > 1 ? s?.name : nil)
                        }
                        if !general && !measured { addPart }
                    } header: { Text("How far did you get?") } footer: { Text("Skip whatever you don't want to say. A finished file counts all of its slides and is ticked off in your plan.") }
                }
                if !stops.isEmpty { stopsSection }
                Section {
                    if !several { HStack {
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
                    if !several && parts.count == 1 || !lesson.isEmpty {
                        Toggle(isOn: $finishedLesson) {
                            Label("I finished this lesson", systemImage: "checkmark.seal")
                        }
                        .tint(accent)
                        .accessibilityIdentifier("finishedLessonToggle")
                    }
                    if !several && !general { addPart }
                    ForEach(controller.jots) { j in
                        Label { Text(verbatim: j.line).font(.subheadline) } icon: { Image(systemName: "pin.fill").foregroundStyle(accent) }
                            .accessibilityIdentifier("endJot")
                    }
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
                Button { onSave(EndResult(pages: counted, note: note, finishedLesson: finishedLesson, subject: chosen, lesson: lesson, ways: ways, parts: said, leaveOutPast: engine.isPast && !countPast, reasons: reasons)) } label: {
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
