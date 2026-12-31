import Combine
import SwiftUI

/// Something asked the app to start studying at once (a shortcut, a challenge, a link).
@MainActor
final class QuickStart: ObservableObject {
    static let shared = QuickStart()
    @Published var request: StartRequest?

    func countdown(minutes: Int, subject: Subject? = nil, ways: [StudyWay] = [], pomodoro: Pomodoro? = nil) {
        request = StartRequest(subject: subject ?? Store.shared.generalSubject(), file: "", mode: .countdown, seconds: 300, pages: nil,
                               minutes: Countdown.clamp(minutes), ways: ways, pomodoro: pomodoro, remember: false)
    }

    /// What a widget, a control or a link asks for: slidepace://start?what=pomodoro&minutes=90. Without a word it is the countdown.
    func open(_ url: URL, store: Store, settings: AppSettings) {
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let asked = q.first { $0.name == "minutes" }?.value.flatMap(Int.init)
        func pomodoro(_ s: Subject? = nil) { let m = Countdown.clamp(asked ?? 90); countdown(minutes: m, subject: s, pomodoro: settings.plan(minutes: m)) }
        switch q.first(where: { $0.name == "what" })?.value.flatMap(BeginKind.init) {
        case .pomodoro: pomodoro()
        case .lecture:
            guard let p = WidgetSync.lectures(store: store, settings: settings).first(where: { !$0.isDone }), let s = store.subject(p.subjectID) else { return pomodoro() }
            let m = Countdown.clamp(asked ?? 90)
            request = StartRequest(subject: s, file: p.name, mode: .countdown, seconds: 300, pages: p.pages, minutes: m,
                                   parts: [StudyPart(name: p.name, pages: p.pages)], pomodoro: settings.plan(minutes: m), remember: false)
        case .prayer: if let aim = PrayerChoice.aim(nil, settings: settings) { adhan(aim) } else { pomodoro() }
        case .journey:
            let plan = JourneyPanel.plan(store, settings, anew: false)
            countdown(minutes: Int(plan.focus(of: 1) / 60), pomodoro: plan)
        case .stopwatch: stopwatch()
        case .countdown, nil: countdown(minutes: asked ?? settings.countdownMinutes)
        }
    }

    /// Until a call to prayer.
    func adhan(_ aim: PrayerAim, subject: Subject? = nil, ways: [StudyWay] = []) {
        request = StartRequest(subject: subject ?? Store.shared.generalSubject(), file: "", mode: .countdown, seconds: 300, pages: nil,
                               minutes: max(1, Int(aim.until.timeIntervalSinceNow / 60)), aim: aim, ways: ways, remember: false)
    }

    func stopwatch(subject: Subject? = nil, ways: [StudyWay] = []) {
        request = StartRequest(subject: subject ?? Store.shared.generalSubject(), file: "", mode: .stopwatch, seconds: 300, pages: nil,
                               minutes: nil, ways: ways, remember: false)
    }
}

// MARK: The clock of the day

/// A clock whose numerals are hours of study. Every subject is an arc in its own colour, and the hand is where you are now.
struct DayDial: View, Animatable {
    let shares: [SubjectTotal]
    let goal: Double
    let size: CGFloat
    /// Total to draw (moves up from zero when the screen appears).
    var shown: Double

    var animatableData: Double { get { shown } set { shown = newValue } }

    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    private var total: Double { shares.reduce(0) { $0 + $1.seconds } }
    /// Hours around the dial: the goal, or more once you pass it.
    private var hours: Int { max(1, max(Int((goal / 3600).rounded(.up)), Int((total / 3600).rounded(.up)))) }

    var body: some View {
        let reached = total >= goal
        ZStack {
            Circle().fill(theme.cardColor)
                .overlay { Circle().strokeBorder(theme.pixel ? Color.black : Color.primary.opacity(0.07), lineWidth: theme.pixel ? 3 : 1).padding(theme.pixel ? -3 : -1) }
                .shadow(color: .black.opacity(theme.pixel ? 0 : scheme == .dark ? 0.35 : 0.10), radius: 16, y: 6)
            Canvas { g, box in draw(&g, box) }
            VStack(spacing: size * 0.004) {
                Text("Today").font(.system(size: max(12, size * 0.042), weight: .semibold)).foregroundStyle(.secondary)
                BigDuration(seconds: total, size: size * 0.185)
                    .accessibilityIdentifier("todayTotal")
                Text(reached ? Lang.t("Goal reached") : Lang.f("of %@", Fmt.duration(goal)))
                    .font(.system(size: max(13, size * 0.045), weight: .semibold))
                    .foregroundStyle(reached ? Palette.under : .secondary)
                    .accessibilityIdentifier("goalProgress")
            }
            .frame(width: size * 0.58)
        }
        .frame(width: size, height: size)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
    }

    private func draw(_ g: inout GraphicsContext, _ box: CGSize) {
        let r = min(box.width, box.height) / 2, c = CGPoint(x: box.width / 2, y: box.height / 2)
        let whole = Double(hours) * 3600
        let line = r * 0.085, ring = r - line * 0.5 - r * 0.012
        func angle(_ s: Double) -> Angle { .degrees(s / whole * 360 - 90) }
        func arc(_ a: Double, _ b: Double) -> Path { Path { $0.addArc(center: c, radius: ring, startAngle: angle(a), endAngle: angle(b), clockwise: false) } }
        g.stroke(arc(0, whole), with: .color(.primary.opacity(0.09)), style: StrokeStyle(lineWidth: line))
        // each subject's share, one after the other
        var from = 0.0
        let gap = shares.count > 1 ? whole * 0.0035 : 0
        for s in shares {
            let to = min(shown, from + s.seconds)
            if to - gap > from { g.stroke(arc(from, to - gap), with: .color(Palette.color(s.colorIndex)), style: StrokeStyle(lineWidth: line, lineCap: .butt)) }
            from += s.seconds
            if from >= shown { break }
        }
        // hour marks with their numerals, quarter hours between them
        let quarters = hours <= 8 ? 4 : 2
        for i in 0..<(hours * quarters) {
            let long = i % quarters == 0
            let a = CGFloat(angle(Double(i) / Double(quarters) * 3600).radians)
            let outer = ring - line * 0.5 - r * 0.035, inner = outer - r * (long ? 0.062 : 0.028)
            var p = Path()
            p.move(to: CGPoint(x: c.x + cos(a) * inner, y: c.y + sin(a) * inner))
            p.addLine(to: CGPoint(x: c.x + cos(a) * outer, y: c.y + sin(a) * outer))
            let passed = Double(i) / Double(quarters) * 3600 <= shown && shown > 0
            g.stroke(p, with: .color(passed ? theme.accent : .primary.opacity(long ? 0.4 : 0.2)), style: StrokeStyle(lineWidth: long ? 2.4 : 1.4, lineCap: theme.pixel ? .butt : .round))
        }
        for h in 1...hours where hours <= 12 || h % 2 == 0 {
            let a = CGFloat(angle(Double(h) * 3600).radians), at = r * 0.735
            let passed = Double(h) * 3600 <= shown
            g.draw(Text(verbatim: String(h)).font(theme.numberFont(r * 0.105)).foregroundStyle(passed ? theme.accent : Color.secondary),
                   at: CGPoint(x: c.x + cos(a) * at, y: c.y + sin(a) * at))
        }
        // the hand
        let a = CGFloat(angle(min(shown, whole)).radians)
        let tip = CGPoint(x: c.x + cos(a) * (ring + line * 0.5), y: c.y + sin(a) * (ring + line * 0.5))
        let tail = CGPoint(x: c.x + cos(a) * (ring - line * 1.35), y: c.y + sin(a) * (ring - line * 1.35))
        let hand = Path { $0.move(to: tail); $0.addLine(to: tip) }
        g.stroke(hand, with: .color(theme.cardColor), style: StrokeStyle(lineWidth: r * 0.050, lineCap: .round))
        g.stroke(hand, with: .color(.primary), style: StrokeStyle(lineWidth: r * 0.026, lineCap: .round))
    }
}

// MARK: The time of day

/// The time of day, to the minute, for the few words on screen that depend on it.
///
/// One plain timer, asleep between minutes. (There are reports of SwiftUI's `TimelineView(.everyMinute)` hanging inside
/// scrolling content; it never did here, but this is all the screen needs.)
@MainActor
final class MinuteClock: ObservableObject {
    static let shared = MinuteClock()
    @Published private(set) var now: Date
    private var timer: Timer?
    private var bag = Set<AnyCancellable>()
    private let clock: () -> Date

    init(clock: @escaping () -> Date = Date.init) {
        self.clock = clock
        now = clock()
        let center = NotificationCenter.default
        // the iPad slept, the time zone changed, or someone set the clock
        for n in [UIApplication.didBecomeActiveNotification, UIApplication.significantTimeChangeNotification, .NSSystemClockDidChange] {
            center.publisher(for: n).receive(on: RunLoop.main).sink { [weak self] _ in MainActor.assumeIsolated { self?.look() } }.store(in: &bag)
        }
        wait()
    }

    /// Takes the time again. Tells the screen only when the minute is another one.
    func look() {
        let t = clock()
        if Int((t.timeIntervalSinceReferenceDate / 60).rounded(.down)) != Int((now.timeIntervalSinceReferenceDate / 60).rounded(.down)) { now = t }
        wait()
    }

    /// Seconds from `t` until the next full minute.
    nonisolated static func untilNext(_ t: Date) -> TimeInterval {
        60 - t.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
    }

    private func wait() {
        timer?.invalidate()
        let t = Timer(timeInterval: Self.untilNext(clock()) + 0.05, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .default)   // not in the middle of a drag
        timer = t
    }
}

/// When the bell would ring if you started now.
private struct RingsAt: View {
    let minutes: Int
    @ObservedObject private var clock = MinuteClock.shared
    var body: some View {
        Text(Lang.f("Rings at %@", Fmt.time(clock.now.addingTimeInterval(Double(minutes) * 60))))
            .font(.subheadline).foregroundStyle(.secondary)
            .accessibilityIdentifier("homeRingsAt")
    }
}

// MARK: Choosing a length

/// A ruler you pull sideways, one mark for every 5 minutes up to 3 hours.
struct LengthRuler: View {
    @Binding var minutes: Int
    var tint: Color
    @State private var pull: Double?
    @State private var start: Double?
    private let step: CGFloat = 15

    var body: some View {
        RulerMarks(value: pull ?? Double(minutes), tint: tint, step: step)
            .frame(height: 54)
            .contentShape(Rectangle())
            .overlay {
                SidewaysPull { width in
                    let from = start ?? Double(minutes)
                    start = from
                    let moved = Double(width / step) * Double(Countdown.step)
                    let v = min(Double(Countdown.range.upperBound), max(Double(Countdown.range.lowerBound), from - moved))
                    pull = v
                    let m = Countdown.clamp(Int(v.rounded()))
                    if m != minutes { minutes = m; UISelectionFeedbackGenerator().selectionChanged() }
                } ended: {
                    start = nil
                    withAnimation(.snappy(duration: 0.2)) { pull = nil }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement()
            .accessibilityLabel(Text("Length"))
            .accessibilityValue(Text(verbatim: Fmt.duration(Double(minutes) * 60)))
            .accessibilityAdjustableAction { d in minutes = Countdown.clamp(minutes + (d == .increment ? 5 : -5)) }
            .accessibilityIdentifier("lengthRuler")
    }
}

/// Feels a finger that goes sideways, and only that. One that goes up or down is the page's, which scrolls under it:
/// on an iPad that lies on its long side the ruler is in the middle of the screen, where the hand pulls the page.
private struct SidewaysPull: UIViewRepresentable {
    let moved: (CGFloat) -> Void
    let ended: () -> Void

    func makeCoordinator() -> Hand { Hand() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Hand.pull(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.moved = moved
        context.coordinator.ended = ended
    }

    @MainActor final class Hand: NSObject, UIGestureRecognizerDelegate {
        var moved: (CGFloat) -> Void = { _ in }
        var ended: () -> Void = {}

        @objc func pull(_ pan: UIPanGestureRecognizer) {
            switch pan.state {
            case .began, .changed: moved(pan.translation(in: pan.view).x)
            case .ended, .cancelled, .failed: ended()
            default: break
            }
        }

        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y)
        }
    }
}

private struct RulerMarks: View, Animatable {
    var value: Double
    let tint: Color
    let step: CGFloat
    @Environment(\.theme) private var theme
    var animatableData: Double { get { value } set { value = newValue } }

    var body: some View {
        Canvas { g, size in
            let mid = size.width / 2
            for m in stride(from: Countdown.range.lowerBound, through: Countdown.range.upperBound, by: Countdown.step) {
                let x = mid + CGFloat(Double(m) - value) / CGFloat(Countdown.step) * step
                guard x > -20, x < size.width + 20 else { continue }
                // the marks fade towards both ends, so the ruler looks as if it runs on
                let fade = max(0, 1 - pow(Double(abs(x - mid) / (size.width / 2)), 2.2))
                let big = m % 30 == 0, on = Double(m) <= value + 0.01
                var p = Path()
                p.move(to: CGPoint(x: x, y: 6)); let foot: CGFloat = big ? 27 : m % 15 == 0 ? 20 : 15
                p.addLine(to: CGPoint(x: x, y: foot))
                let strength: Double = on ? 1 : big ? 0.5 : 0.28
                g.stroke(p, with: .color((on ? tint : Color.primary).opacity(strength * fade)), style: StrokeStyle(lineWidth: big ? 2.6 : 1.6, lineCap: theme.pixel ? .butt : .round))
                if big { g.draw(Text(verbatim: String(m)).font(theme.numberFont(13)).foregroundStyle(Color.secondary.opacity(fade)), at: CGPoint(x: x, y: 41)) }
            }
            var needle = Path()
            needle.move(to: CGPoint(x: mid, y: 0)); needle.addLine(to: CGPoint(x: mid, y: 30))
            g.stroke(needle, with: .color(.primary), style: StrokeStyle(lineWidth: 3.4, lineCap: theme.pixel ? .butt : .round))
        }
    }
}

/// The whole length picker: the time in big figures, the ruler, and the usual lengths.
struct LengthPicker: View {
    @Binding var minutes: Int
    var tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                stepButton("minus", -5, id: "lengthMinus", label: "Less time").disabled(minutes <= Countdown.range.lowerBound)
                VStack(spacing: 0) {
                    BigDuration(seconds: Double(minutes) * 60, size: 46)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("lengthValue")
                    RingsAt(minutes: minutes)
                }
                .frame(maxWidth: .infinity)
                stepButton("plus", 5, id: "lengthPlus", label: "More time").disabled(minutes >= Countdown.range.upperBound)
            }
            .environment(\.layoutDirection, .leftToRight)
            LengthRuler(minutes: $minutes, tint: tint)
            HStack(spacing: 7) {
                ForEach(Countdown.presets, id: \.self) { p in
                    Button { withAnimation(.snappy(duration: 0.3)) { minutes = p } } label: {
                        Text(verbatim: short(p)).font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(chip.fill(minutes == p ? tint.opacity(0.24) : Color.primary.opacity(0.06)))
                            .overlay(chip.stroke(minutes == p ? tint : .clear, lineWidth: 1.5))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: Fmt.duration(Double(p) * 60)))
                    .accessibilityAddTraits(minutes == p ? .isSelected : [])
                    .accessibilityIdentifier("length-\(p)")
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var chip: AnyShape { theme.pixel ? AnyShape(Rectangle()) : AnyShape(RoundedRectangle(cornerRadius: min(10, theme.radius), style: .continuous)) }
    private func short(_ m: Int) -> String { m < 60 ? "\(m)" : m % 60 == 0 ? "\(m / 60):00" : "\(m / 60):\(String(format: "%02d", m % 60))" }

    private func stepButton(_ symbol: String, _ delta: Int, id: String, label: LocalizedStringKey) -> some View {
        Button { withAnimation(.snappy(duration: 0.2)) { minutes = Countdown.clamp(minutes + delta) } } label: {
            RoundIcon(symbol: symbol, size: 42, fill: tint.opacity(0.15), ink: tint)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(id)
    }
}

// MARK: Today, with Start inside it

/// The heart of the home screen: how much you studied today, and one press to add to it.
struct DayClock: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    /// The width it may use.
    let width: CGFloat

    @State private var shown = 0.0
    @State private var subjectID: UUID?
    @State private var ways: [StudyWay] = []
    /// The call to prayer he touched.
    @State private var call: String?

    private var beside: Bool { width >= 700 }
    private var dial: CGFloat { beside ? min(384, width * 0.43) : min(width * 0.72, 330) }
    private var subject: Subject? { subjectID.flatMap { store.subject($0) }.flatMap { $0.archived ? nil : $0 } }
    private var tint: Color { subject?.color ?? theme.accent }
    private var ink: Color { subject == nil ? theme.onAccent : .white }

    var body: some View {
        let shares = store.todayShares()
        let goal = store.leastHours(settings: settings) * 3600
        let total = shares.reduce(0) { $0 + $1.seconds }
        VStack(alignment: .leading, spacing: 14) {
            Group {
                if beside {
                    HStack(spacing: -dial * 0.5) {
                        DayDial(shares: shares, goal: goal, size: dial, shown: shown).zIndex(1)
                        launcher.padding(.leading, dial * 0.5 + 26).padding([.trailing, .vertical], 22).background(CardBackground())
                    }
                } else {
                    VStack(spacing: -dial * 0.30) {
                        DayDial(shares: shares, goal: goal, size: dial, shown: shown).zIndex(1)
                        launcher.padding(.top, dial * 0.30 + 14).padding([.horizontal, .bottom], 20).background(CardBackground())
                    }
                }
            }
            if !shares.isEmpty { legend(shares) }
        }
        .onAppear {
            guard shown == 0 else { shown = total; return }
            if LaunchOptions.isUITest || UIAccessibility.isReduceMotionEnabled { shown = total } else { withAnimation(.easeOut(duration: 1.1).delay(0.15)) { shown = total } }
        }
        .onChange(of: total) { _, t in withAnimation(.easeOut(duration: 0.9)) { shown = t } }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dayClock")
    }

    private func legend(_ shares: [SubjectTotal]) -> some View {
        FlowLayout(spacing: 8) {
            ForEach(shares) { s in
                HStack(spacing: 7) {
                    Circle().fill(Palette.color(s.colorIndex)).frame(width: 9, height: 9)
                    Text(s.name).font(.subheadline.weight(.medium)).lineLimit(1)
                    Text(Fmt.duration(s.seconds)).font(theme.numberFont(15)).lineLimit(1)
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(CardBackground(radius: min(17, theme.radius)))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("share-\(s.name)")
            }
        }
    }

    private var kind: StartKind { .usual(settings.quickMode, settings: settings) }

    private var launcher: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                modeButton(.countdown, id: "dayMode-countdown")
                modeButton(.pomodoro, id: "dayMode-pomodoro")
                modeButton(.stopwatch, id: "dayMode-stopwatch")
                modeButton(.prayer, id: "dayMode-prayer")
            }
            .padding(4)
            .background(shape(14).fill(Color.primary.opacity(0.06)))
            Group {
                if kind == .prayer {
                    PrayerPanel(own: $call, tint: tint)
                } else if kind != .stopwatch {
                    VStack(spacing: 12) {
                        LengthPicker(minutes: $settings.countdownMinutes, tint: tint)
                        if kind == .pomodoro { PomodoroSetup(settings: settings, focus: settings.countdownMinutes, tint: tint, compact: true) }
                    }
                } else {
                    VStack(spacing: 8) {
                        SteadyClock(text: "0:00", size: 58).font(theme.numberFont(58))
                        Text("Counts up until you stop. Pause any time.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(minHeight: 158)
            HStack(spacing: 10) { subjectMenu; methodMenu }
            Button(action: start) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill").font(.system(size: 20, weight: .bold))
                    Text("Start studying").font(theme.titleFont(21)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, minHeight: 60)
                .foregroundStyle(ink)
                .background(shape(18).fill(tint))
                .overlay { if theme.pixel { Rectangle().strokeBorder(Color.black, lineWidth: 3) } }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityIdentifier("dayStart")
        }
    }

    private func start() {
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        if kind == .prayer {
            if let aim = PrayerChoice.aim(call, settings: settings) { QuickStart.shared.adhan(aim, subject: subject, ways: ways) }
        } else if kind == .stopwatch {
            QuickStart.shared.stopwatch(subject: subject, ways: ways)
        } else {
            QuickStart.shared.countdown(minutes: settings.countdownMinutes, subject: subject, ways: ways, pomodoro: kind == .pomodoro ? settings.plan(minutes: settings.countdownMinutes) : nil)
        }
    }

    private func shape(_ r: CGFloat) -> AnyShape { theme.pixel ? AnyShape(Rectangle()) : AnyShape(RoundedRectangle(cornerRadius: min(r, theme.radius), style: .continuous)) }

    private func modeButton(_ k: StartKind, id: String) -> some View {
        let on = kind == k
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                settings.prayerOn = k == .prayer
                guard k != .prayer else { return }
                settings.quickMode = k.mode
                if k != .stopwatch { settings.pomodoroOn = k == .pomodoro }
            }
        } label: {
            HStack(spacing: 6) {
                if width >= 560 { Image(systemName: k.symbol).font(.system(size: 13, weight: .bold)) }
                Text(k.title).font(.system(size: 15, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 38)
            .foregroundStyle(on ? Color.primary : .secondary)
            .background { if on { shape(11).fill(theme.cardColor).shadow(color: .black.opacity(theme.pixel ? 0 : 0.14), radius: 4, y: 1) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func menuLabel(_ text: String, _ symbol: String, dot: Color? = nil) -> some View {
        HStack(spacing: 8) {
            if let dot { Circle().fill(dot).frame(width: 10, height: 10) } else { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary) }
            Text(text).font(.system(size: 15, weight: .medium)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 42)
        .background(shape(12).fill(Color.primary.opacity(0.06)))
        .contentShape(Rectangle())
    }

    private var subjectMenu: some View {
        Menu {
            Button { subjectID = nil } label: { Label("No subject", systemImage: "circle.dashed") }.accessibilityIdentifier("daySubject-none")
            ForEach(store.activeSubjects) { s in
                Button { subjectID = s.id } label: { Text(s.name) }.accessibilityIdentifier("daySubject-\(s.name)")
            }
        } label: {
            menuLabel(subject?.name ?? Lang.t("No subject"), "books.vertical", dot: subject?.color)
        }
        .accessibilityIdentifier("daySubject")
    }

    private var methodMenu: some View {
        Menu {
            Button { ways = [] } label: { Text("Any method") }.accessibilityIdentifier("dayMethod-none")
            ForEach(StudyWay.all) { w in
                Toggle(isOn: Binding(get: { ways.contains { $0.id == w.id } }, set: { on in ways.removeAll { $0.id == w.id }; if on { ways.append(w) } })) { Label(w.title, systemImage: w.symbol) }
                    .accessibilityIdentifier("dayMethod-\(w.name)")
            }
        } label: {
            menuLabel(ways.isEmpty ? Lang.t("Any method") : Lang.line(ways.map(\.title)), ways.first?.symbol ?? "sparkle.magnifyingglass")
        }
        .menuActionDismissBehavior(.disabled)   // several can be ticked in one go
        .accessibilityIdentifier("dayMethod")
    }
}

/// Puts things side by side and starts a new line when there is no room left.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = place(subviews, in: proposal.width ?? .infinity)
        return CGSize(width: min(proposal.width ?? rows.width, rows.width), height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, p) in place(subviews, in: bounds.width).points.enumerated() {
            let s = subviews[i].sizeThatFits(.init(width: bounds.width, height: nil))
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .init(width: min(s.width, bounds.width), height: s.height))
        }
    }

    private func place(_ subviews: Subviews, in width: CGFloat) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            var s = v.sizeThatFits(.init(width: width, height: nil))
            s.width = min(s.width, width)
            if x > 0, x + s.width > width { x = 0; y += line + spacing; line = 0 }
            points.append(CGPoint(x: x, y: y))
            x += s.width + spacing
            line = max(line, s.height)
            widest = max(widest, x - spacing)
        }
        return (points, widest, y + line)
    }
}

// MARK: Celebration

/// Glowing sparks thrown out from the middle: white hot at first, then gold, then ember, until they go out. Two and a half seconds, then gone.
struct Burst: View {
    /// The first one tints some of the sparks.
    let colors: [Color]
    var count = 190
    @State private var began = Date()
    /// Nothing is drawn any more, so the screen may rest.
    @State private var over = false
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    private struct Spark { var angle, speed, size, life, delay, flicker: Double }
    private static let sparks: [Spark] = {
        var seed = UInt64(77)
        func r() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
        return (0..<240).map { _ in Spark(angle: r() * 2 * .pi, speed: 0.22 + 0.98 * r() * r(), size: 1.1 + r() * 2.1, life: 1.1 + r() * 1.4, delay: r() * 0.14, flicker: 9 + r() * 16) }
    }()

    var body: some View {
        if UIAccessibility.isReduceMotionEnabled || over { EmptyView() } else if LaunchOptions.isUITest {
            Canvas { g, s in draw(&g, s, 0.75) }.allowsHitTesting(false).accessibilityHidden(true)
        } else {
            TimelineView(.animation) { t in Canvas { g, s in draw(&g, s, t.date.timeIntervalSince(began)) } }
                .allowsHitTesting(false).accessibilityHidden(true)
                .task {
                    try? await Task.sleep(for: .seconds(3))
                    over = true
                }
        }
    }

    /// Where a spark is after so many seconds: fast at first, held back by the air, and falling.
    private func place(_ b: Spark, _ t: Double, _ size: CGSize) -> CGPoint {
        let reach = Double(max(size.width, size.height)) * 0.60, out: Double = (1 - exp(-t * 2.7)) * b.speed * reach
        let x: Double = Double(size.width) / 2 + cos(b.angle) * out
        let y: Double = Double(size.height) * 0.46 + sin(b.angle) * out * 0.86 + t * t * 0.12 * Double(size.height)
        return CGPoint(x: x, y: y)
    }

    private func draw(_ g: inout GraphicsContext, _ size: CGSize, _ time: Double) {
        guard time < 2.8 else { return }
        if scheme == .dark { g.blendMode = .plusLighter }
        for (i, b) in Burst.sparks.prefix(count).enumerated() {
            let t = time - b.delay
            guard t > 0, t < b.life else { continue }
            let hot: Double = 1 - t / b.life, light: Double = hot * (0.76 + 0.24 * sin(time * b.flicker))
            let gold = scheme == .dark ? Color(red: 1, green: 0.42 + 0.54 * hot, blue: 0.10 + 0.76 * hot * hot) : Color(red: 0.88, green: 0.44 + 0.16 * hot, blue: 0.08)
            let ink = i % 6 == 0 ? colors.first ?? gold : gold
            let p = place(b, t, size)
            if theme.pixel {
                let s = CGFloat(3 * (b.size > 2.2 ? 3 : 2))
                g.fill(Path(CGRect(x: (p.x / 3).rounded() * 3, y: (p.y / 3).rounded() * 3, width: s, height: s)), with: .color(ink.opacity(light)))
                continue
            }
            var line = Path()
            line.move(to: place(b, max(0, t - 0.030 - 0.022 * hot), size))
            line.addLine(to: p)
            g.stroke(line, with: .color(ink.opacity(light * 0.16)), style: StrokeStyle(lineWidth: CGFloat(b.size * 4.5), lineCap: .round))
            g.stroke(line, with: .color(ink.opacity(light)), style: StrokeStyle(lineWidth: CGFloat(b.size * (0.45 + 0.55 * hot)), lineCap: .round))
        }
    }
}
