import SwiftUI

// What the app has to say for a moment, the same as on the laptop (windows/src/ui/toast.jsx). It falls from the edge as a small drop, opens into a pane of glass, and closes the same way.
// More than one lie behind each other; a tap spreads them out. Pushed upwards, or tapped, one is gone.

/// What he lets drop down.
enum NoticeChoice: String, CaseIterable, Identifiable {
    case all, few, none
    var id: String { rawValue }
    var title: String { [.all: Lang.t("All"), .few: Lang.t("Only what matters"), .none: Lang.t("Off")][self] ?? "" }
    var foot: String {
        switch self {
        case .all: return Lang.t("What you win, what was saved, and the bell.")
        case .few: return Lang.t("Only the bell and answers to what you press. What you win waits on its page.")
        case .none: return Lang.t("Nothing drops down any more. The bell still rings, and what you win stands on its page.")
        }
    }
    /// An answer to what he pressed is a small sign; everything else is told unasked.
    func lets(_ n: Notice) -> Bool { self == .all || self == .few && n.slim && !n.won }
}

struct Notice: Identifiable, Equatable {
    enum Mark: Equatable {
        /// A picture of the app.
        case art(String)
        /// A small sign in a coloured circle.
        case sign(String, Color)
        /// The part of the day that is done: it runs from where it stood to where it stands now.
        case ring(from: Double, to: Double)
    }
    /// Where a tap leads.
    enum Way: Equatable { case achievements, kingdom }

    let id = UUID()
    var mark: Mark
    var label = ""
    var title: String
    var text = ""
    var more = ""
    /// Won: it glows, and a light runs over it.
    var won = false
    /// Won once in a long while: sparks.
    var great = false
    var way: Way? = nil
    /// Only a short word: a small capsule instead of a pane.
    var slim: Bool { if case .sign = mark { return true } else { return false } }
    var full: Bool { if case .ring(_, let to) = mark { return to >= 1 } else { return false } }
    /// What the tests read.
    var name: (box: String, title: String) = ("notice", "noticeTitle")

    static func == (a: Notice, b: Notice) -> Bool { a.id == b.id }
}

/// Everything that is waiting to be said. Only the one in front grows old, and only while he can see it.
@MainActor
final class NoticeDesk: ObservableObject {
    static let shared = NoticeDesk()
    /// The oldest first; the last lies in front.
    @Published private(set) var list: [Notice] = []
    /// On their way out.
    @Published private(set) var leaving: Set<UUID> = []
    @Published var spread = false { didSet { if spread != oldValue { turn() } } }
    /// Something lies over the page: they wait.
    var covered = false { didSet { if covered != oldValue { turn() } } }
    private var clock: Task<Void, Never>?
    static let gone = 0.42

    var here: [Notice] { list.filter { !leaving.contains($0.id) } }

    func say(_ n: Notice) {
        guard !LaunchOptions.isUnitTest, AppSettings.shared.notices.lets(n) else { return }
        list.append(n)
        if here.count > 6, let first = here.first { drop(first.id) }
        turn()
    }

    /// He wants less of it: what is there and does not belong any more goes.
    func sift(_ c: NoticeChoice) { for n in here where !c.lets(n) { drop(n.id) } }

    func drop(_ id: UUID) {
        guard list.contains(where: { $0.id == id }), !leaving.contains(id) else { return }
        leaving.insert(id)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.gone))
            guard let self else { return }
            self.list.removeAll { $0.id == id }
            self.leaving.remove(id)
        }
        if here.isEmpty { spread = false }
        turn()
    }

    private func turn() {
        clock?.cancel()
        guard !covered, let front = here.last else { return }
        let wait = spread ? 8 : here.count > 1 ? 3.6 : 5.2
        clock = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            if self.spread { self.spread = false } else { self.drop(front.id) }
        }
    }
}

extension NoticeDesk {
    /// A sitting is over: how long it was, how much that makes today, and what is left to the goal of the day.
    func saved(_ seconds: Double, store: Store, settings: AppSettings, now: Date) {
        guard seconds >= 1, !LaunchOptions.isUITest || LaunchOptions.arguments.contains("-notices") else { return }
        let all = store.todaySeconds(now: now), goal = store.leastHours(at: now, settings: settings) * 3600, left = goal - all
        say(Notice(mark: goal > 0 ? .ring(from: max(0, all - seconds) / goal, to: all / goal) : .sign("checkmark", .green), title: Lang.f("%@ saved", Fmt.duration(seconds)), text: Lang.f("%@ today", Fmt.duration(all)),
                   more: goal <= 0 ? "" : left <= 0 ? Lang.t("Today's goal is reached") : Lang.f("%@ left to today's goal", Fmt.duration(max(60, left)))))
    }
}

// MARK: How it looks

/// The glass: Apple's own where the iPad has it, otherwise its blur with a thin light along the upper edge.
private struct NoticeGlass: View {
    let shape: RoundedRectangle
    let shade: Bool
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            shape.fill(.ultraThinMaterial)
            shape.fill(theme.cardColor.opacity(scheme == .dark ? 0.34 : 0.42))
            shape.fill(Color.white.opacity(scheme == .dark ? 0.09 : 0.18))
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(scheme == .dark ? 0.42 : 0.95), .white.opacity(scheme == .dark ? 0.15 : 0.35)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(shade ? (scheme == .dark ? 0.34 : 0.15) : 0), radius: 26, y: 16)
        .shadow(color: .black.opacity(shade ? (scheme == .dark ? 0.2 : 0.09) : 0), radius: 7, y: 4)
    }
}

/// The part of the day, with a tick at the end.
private struct NoticeRing: View {
    let from: Double
    let to: Double
    @State private var share: Double
    @State private var ticked = false
    @Environment(\.accessibilityReduceMotion) private var calm

    init(from: Double, to: Double) { self.from = from; self.to = to; _share = State(initialValue: min(1, from)) }

    var body: some View {
        let done = to >= 1
        ZStack {
            Circle().stroke(.tertiary, lineWidth: 5)
            Circle().trim(from: 0, to: share).stroke(style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            NoticeTick().trim(from: 0, to: ticked ? 1 : 0).stroke(style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round)).frame(width: 18, height: 13)
        }
        .foregroundStyle(done ? AnyShapeStyle(Color.green) : AnyShapeStyle(.tint))
        .frame(width: 50, height: 50).padding(3)
        .onAppear {
            if calm { share = min(1, to); ticked = true; return }
            withAnimation(.timingCurve(0.3, 0.05, 0.15, 1, duration: 1.1).delay(0.42)) { share = min(1, to) }
            withAnimation(.easeOut(duration: 0.36).delay(1.2)) { ticked = true }
        }
    }
}

private struct NoticeTick: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.52)); p.addLine(to: CGPoint(x: r.minX + r.width * 0.35, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// How one of them lies: the first in front, the others a little smaller behind it, no wider and no higher than the one in front.
private struct NoticePlace: Equatable {
    var index = 0
    var y = 0.0
    var scale = 1.0
    /// What is cut off at the top and at both sides.
    var top = 0.0
    var side = 0.0
    var opacity = 1.0
}

private struct NoticeCard: View {
    let notice: Notice
    let place: NoticePlace
    let front: Bool
    let leaving: Bool
    let width: Double
    let onSize: (CGSize) -> Void
    let onTap: () -> Void
    let onDrop: () -> Void

    @State private var size = CGSize.zero
    @State private var down = false
    @State private var open = false
    @State private var told = false
    @State private var gleam = false
    @State private var turned = false
    @State private var pull = 0.0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var calm

    private var gold: Color { scheme == .dark ? Color(red: 0.95, green: 0.80, blue: 0.47) : Color(red: 0.58, green: 0.38, blue: 0.04) }
    private var mark: Double { notice.slim ? 34 : 56 }
    private var drop: Double { min(Double(size.height), mark + 16) }
    private var wide: Double { max(0, open ? Double(size.width) - place.side * 2 : drop) }
    private var high: Double { max(0, open ? Double(size.height) - place.top : drop) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: notice.slim || !open ? high / 2 : 28, style: .continuous) }

    var body: some View {
        pane
            .contentShape(shape)
            .scaleEffect(down || calm ? 1 : 0.72)
            .offset(y: (down || calm ? 0 : -170) + pull)
            .opacity(size == .zero || (calm && !down) ? 0 : 1)
            .scaleEffect(place.scale, anchor: .top)
            .offset(y: place.y)
            .opacity(place.opacity)
            .zIndex(Double(50 - place.index))
            .environment(\.layoutDirection, Lang.direction)
            .onTapGesture(perform: onTap)
            .gesture(push)
            .allowsHitTesting(front && !leaving && (!LaunchOptions.isUITest || LaunchOptions.arguments.contains("-notices")))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(notice.name.box)
            .accessibilityAddTraits(.isButton)
            .onChange(of: leaving) { _, v in if v { close() } }
    }

    private var pane: some View {
        HStack(spacing: notice.slim ? 11 : 15) {
            sign.offset(x: open ? 0 : middle)
            words.opacity(told ? 1 : 0).blur(radius: told || calm ? 0 : 8).offset(x: told ? 0 : (Lang.isArabic ? -18 : 18))
            if !notice.slim { Spacer(minLength: 0) }
        }
        .opacity(front ? 1 : 0)
        .padding(.leading, notice.slim ? 10 : 16).padding(.trailing, 22).padding(.vertical, notice.slim ? 9 : 14)
        .frame(width: notice.slim ? nil : width).frame(minHeight: notice.slim ? 52 : 84)
        .fixedSize(horizontal: notice.slim, vertical: true)
        .background { GeometryReader { g in Color.clear.onAppear { take(g.size) }.onChange(of: g.size) { _, s in take(s) } } }
        .overlay { if notice.won || notice.full { light } }
        .mask(alignment: .bottom) { shape.frame(width: wide, height: high).frame(width: size.width, height: size.height, alignment: open ? .bottom : .center) }
        .background { NoticeGlass(shape: shape, shade: told && !leaving).frame(width: wide, height: high).frame(width: size.width, height: size.height, alignment: open ? .bottom : .center) }
    }

    /// From the middle of the pane to where the picture stands.
    private var middle: Double {
        let lead = (notice.slim ? 10.0 : 16.0) + mark / 2, d = Double(size.width) / 2 - lead
        return Lang.isArabic ? -d : d
    }

    private func take(_ s: CGSize) {
        onSize(s)
        let first = size == .zero
        size = s
        if first, s != .zero { fall() }
    }

    private func fall() {
        if calm { open = true; told = true; turned = true; withAnimation(.easeOut(duration: 0.2)) { down = true }; return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { down = true }
        withAnimation(.spring(response: 0.52, dampingFraction: 0.86).delay(0.21)) { open = true }
        withAnimation(.timingCurve(0.2, 0.7, 0.2, 1, duration: 0.46).delay(0.38)) { told = true }
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.15).delay(0.3)) { turned = true }
        withAnimation(.easeInOut(duration: 1.25).delay(1)) { gleam = true }
    }

    private func close() {
        if calm { withAnimation(.easeIn(duration: 0.18)) { down = false }; return }
        withAnimation(.easeOut(duration: 0.15)) { told = false }
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.3)) { open = false }
        withAnimation(.timingCurve(0.5, 0, 0.75, 0.3, duration: 0.4)) { down = false; pull = 0 }
    }

    private var push: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { v in let d = Double(v.translation.height); pull = d < 0 ? d : 14 * (1 - exp(-d / 40)) }
            .onEnded { v in
                if v.translation.height < -22 || v.predictedEndTranslation.height < -90 { onDrop() } else { withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { pull = 0 } }
            }
    }

    @ViewBuilder private var sign: some View {
        switch notice.mark {
        case .art(let name):
            ArtIcon(name: name, size: 56)
                .shadow(color: .black.opacity(0.28), radius: 5, y: 4)
                .rotation3DEffect(.degrees(turned || !notice.won ? 0 : -300), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .background { if notice.won { RadialGradient(colors: [Color(red: 1, green: 0.81, blue: 0.45).opacity(0.42), .clear], center: .center, startRadius: 0, endRadius: 54).frame(width: 108, height: 108).opacity(turned ? 1 : 0) } }
        case .sign(let symbol, let color):
            Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 34, height: 34).background(Circle().fill(color.gradient))
        case .ring(let from, let to):
            NoticeRing(from: from, to: to)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: notice.slim ? 0 : 1) {
            if !notice.label.isEmpty { Text(verbatim: notice.label).font(.system(size: 13, weight: .semibold)).foregroundStyle(gold) }
            Text(verbatim: notice.title).font(.system(size: notice.slim ? 15 : 17, weight: .semibold)).foregroundStyle(.primary).monospacedDigit().accessibilityIdentifier(notice.name.title)
            if !notice.text.isEmpty { Text(verbatim: notice.text).font(.system(size: notice.slim ? 13 : 14)).foregroundStyle(.secondary).monospacedDigit() }
            if !notice.more.isEmpty { Text(verbatim: notice.more).font(.system(size: 13)).foregroundStyle(.secondary).monospacedDigit() }
        }
        .lineLimit(3)
        .multilineTextAlignment(.leading)
    }

    /// A light that runs over the glass once.
    private var light: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0.4), .init(color: .white.opacity(0.26), location: 0.5), .init(color: .clear, location: 0.6)], startPoint: .init(x: 0, y: 0.35), endPoint: .init(x: 1, y: 0.65))
            .offset(x: gleam ? size.width : -size.width)
            .opacity(calm ? 0 : 1)
            .allowsHitTesting(false)
    }
}

/// They lie over the page, under the upper edge.
private struct NoticeStack: ViewModifier {
    let active: Bool
    let onGo: (Notice.Way) -> Void
    @ObservedObject private var desk = NoticeDesk.shared
    @State private var sizes: [UUID: CGSize] = [:]

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if active, desk.here.contains(where: \.great) { Burst(colors: [ChallengesPanel.gold]).ignoresSafeArea() }
            }
            .overlay(alignment: .top) {
                if active, !desk.list.isEmpty {
                    GeometryReader { g in
                        let wide = min(408, Double(g.size.width) - 32), places = lie(desk.here.reversed()), here = desk.here
                        ZStack(alignment: .top) {
                            ForEach(desk.list) { n in
                                let gone = desk.leaving.contains(n.id), first = here.last?.id == n.id
                                NoticeCard(notice: n, place: places[n.id] ?? NoticePlace(index: -1), front: first || desk.spread || gone, leaving: gone, width: wide,
                                           onSize: { sizes[n.id] = $0 }, onTap: { tap(n) }, onDrop: { desk.drop(n.id) })
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .top)
                        .animation(.spring(response: 0.5, dampingFraction: 0.84), value: places)
                    }
                    .padding(.top, 10)
                }
            }
    }

    private func tap(_ n: Notice) {
        if !desk.spread, desk.here.count > 1 { desk.spread = true; return }
        desk.drop(n.id)
        if let w = n.way { onGo(w) }
    }

    private func lie(_ live: [Notice]) -> [UUID: NoticePlace] {
        var out: [UUID: NoticePlace] = [:], y = 0.0
        let front = live.first.flatMap { sizes[$0.id] } ?? .zero
        for (i, n) in live.enumerated() {
            let s = sizes[n.id] ?? front
            if desk.spread {
                out[n.id] = NoticePlace(index: i, y: y, opacity: i > 4 ? 0 : 1)
                y += Double(s.height) + 10
            } else {
                let k = 1 - Double(min(i, 3)) * 0.055, h = Double(s.height), fh = Double(front.height)
                var p = NoticePlace(index: i, scale: k, opacity: i > 2 ? 0 : 1)
                if i > 0 { p.y = fh + Double(i) * 9 - h * k; p.top = max(0, h - fh / k); p.side = max(0, Double(s.width - front.width) / 2) }
                out[n.id] = p
            }
        }
        return out
    }
}

extension View {
    /// Where the app says something for a moment. `active`: this page is the one he sees.
    func notices(active: Bool = true, onGo: @escaping (Notice.Way) -> Void = { _ in }) -> some View { modifier(NoticeStack(active: active, onGo: onGo)) }
}
