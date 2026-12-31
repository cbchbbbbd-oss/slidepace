import SwiftUI

// Slides that were hard: one tap marks them while you study, and before the exam they stand in one list. Beside it the thoughts you wrote down.
// The rules are in HardSlides.swift; the laptop shows the same (windows/src/ui/hard.jsx).
// `events` are the store's, and `onAdd` takes the new ones as a list. Nothing here opens anything or touches the clock.

private func corner(_ r: CGFloat, _ theme: Theme) -> RoundedRectangle { RoundedRectangle(cornerRadius: theme.pixel ? 0 : min(r, theme.radius), style: .continuous) }

// MARK: While you study

/// The slide you are at, and whether it is hard. It follows the slides you count; if you do not count them, you set the number here and it goes on from there.
struct HardMark: View {
    static let height: CGFloat = 56
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    var tint: Color
    let events: [HardEvent]
    let onAdd: ([HardEvent]) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    /// What you set yourself, for the file it was set for.
    @State private var own = Own()
    @State private var known = Known()

    private struct Own { var file = File(); var by = 0 }
    private struct File: Equatable { var name = ""; var subject: UUID? }
    /// Read once for each file and each new mark, not with every second of the clock.
    private struct Known { var lecture: PlannedLesson?; var pages: Int?; var before = 0; var slides: [HardSlides.Slide] = [] }
    private struct Key: Equatable { var file: File; var pages: Int?; var events: Int; var lessons: [PlannedLesson] }

    /// Only with a file on, and with a lecture for it, or a committee to put it in.
    @MainActor static func fits(_ c: SessionController, in store: Store) -> Bool {
        guard c.book == nil, c.rest == nil, !c.ends, let l = c.legs.last, let p = c.current, !p.name.isEmpty else { return false }
        return store.currentCommitteeID != nil || store.lectureOf(p.name, subjectID: l.subject) != nil
    }

    private var file: File { File(name: controller.current?.name ?? "", subject: controller.legs.last?.subject) }

    var body: some View {
        let now = HardSlides.slideNow(before: known.before, done: engine.hasSlides ? HardSlides.flipped(engine.lapMarks, legs: controller.legs) : controller.counted, pages: known.pages)
        let last = known.pages ?? 9999, at = max(1, min(last, now + (own.file == file ? own.by : 0)))
        let on = known.slides.contains { $0.lesson == known.lecture?.id.uuidString && $0.slide == at && !$0.seen }
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                step("minus", "One slide back", id: "hardMinus", off: at <= 1) { own = Own(file: file, by: at - 1 - now) }
                Text(verbatim: Lang.f("Slide %@", Fmt.num(at))).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
                    .contentTransition(.numericText()).frame(minWidth: 66)
                    .accessibilityIdentifier("hardSlide")
                step("plus", "One slide more", id: "hardPlus", off: at >= last) { own = Own(file: file, by: at + 1 - now) }
            }
            .environment(\.layoutDirection, .leftToRight)
            Button { mark(at) } label: {
                HStack(spacing: 6) {
                    if on { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(tint) }
                    Text(Lang.t(on ? "Marked as hard" : "Mark as hard")).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 14).frame(minWidth: 128, minHeight: 44)
                .background(corner(12, theme).fill(on ? tint.opacity(0.22) : Color.primary.opacity(0.07)))
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .keyboardShortcut("h", modifiers: [])
            .accessibilityAddTraits(on ? .isSelected : [])
            .accessibilityIdentifier("hardNow")
        }
        .padding(.horizontal, 6).frame(height: Self.height)
        .background(CardBackground(radius: min(28, theme.radius * 2)))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onChange(of: Key(file: file, pages: controller.current?.pages, events: events.count, lessons: store.lessons), initial: true) { _, _ in read() }
    }

    private func step(_ symbol: String, _ label: LocalizedStringKey, id: String, off: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy(duration: 0.2)) { action() } } label: { RoundIcon(symbol: symbol, size: 36).frame(width: 44, height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain).disabled(off).opacity(off ? 0.4 : 1)
            .accessibilityLabel(Text(label)).accessibilityIdentifier(id)
    }

    private func read() {
        guard let subject = file.subject, !file.name.isEmpty else { return }
        known = Known(lecture: store.lectureOf(file.name, subjectID: subject), pages: store.knownPages(file.name, subjectID: subject),
                      before: store.pagesDone(of: file.name, subjectID: subject), slides: HardSlides.slides(events))
    }

    /// A file that stands in no plan gets its lecture with the first mark, as it does when you finish it.
    private func mark(_ slide: Int) {
        guard let subject = file.subject,
              let p = known.lecture ?? store.currentCommitteeID.flatMap({ store.addLesson(subjectID: subject, committeeID: $0, name: file.name, pages: known.pages) }) else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onAdd([HardSlides.press(known.slides, lesson: p.id, slide: slide)])
    }
}

// MARK: Before the exam

/// Every hard slide in one list: the committee, its lectures, and a row for each slide. The one with the nearest exam lies open.
/// What you tick stays where it is until you come back, so that a second tap can take it back.
struct HardSlidesView: View {
    /// The width of the whole card.
    let width: CGFloat
    let events: [HardEvent]
    let onAdd: ([HardEvent]) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var folds: [String: Bool] = [:]
    @State private var seen: Set<String> = []
    @State private var fresh: Set<String> = []

    var body: some View {
        let all = HardSlides.list(events, lessons: store.lessons, committees: store.committees, now: Date())
        Card {
            VStack(alignment: .leading, spacing: 0) {
                Text("Hard slides").font(theme.titleFont(21))
                if all.isEmpty {
                    Text("Nothing is marked yet. While you study, one tap marks the slide you are at, and it waits for you here.")
                        .font(.subheadline).foregroundStyle(.secondary).padding(.top, 8)
                }
                ForEach(Array(all.enumerated()), id: \.element.id) { i, b in
                    Divider().padding(.top, i == 0 ? 12 : 0)
                    block(b, open: folds[b.id] ?? (i == 0))
                }
            }
        }
        .onDisappear { fresh = [] }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hardSlides")
    }

    @ViewBuilder private func block(_ b: HardSlides.Block, open: Bool) -> some View {
        let name = b.committee?.name ?? Lang.t("No date yet"), done = b.lectures.flatMap(\.slides).filter { $0.seen && !fresh.contains($0.id) }.count
        Button { withAnimation(.snappy(duration: 0.25)) { folds[b.id] = !open } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name).font(.headline).lineLimit(2)
                    Text(verbatim: Lang.line([exam(b.days), b.open > 0 ? Lang.f("%@ {slide|slides} to see again", Fmt.num(b.open)) : Lang.t("All seen again")]))
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(open ? 180 : 0)).accessibilityHidden(true)
            }
            .padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(Lang.t(open ? "Open" : "Closed")))
        .accessibilityIdentifier("hard-\(b.committee?.name ?? "")")
        if open {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(b.lectures) { l in
                    let slides = l.slides.filter { !$0.seen || seen.contains(b.id) || fresh.contains($0.id) }
                    if !slides.isEmpty { lecture(l.lesson, slides) }
                }
                if done > 0 {
                    more(seen.contains(b.id) ? Lang.t("Hide what you have seen") : Lang.f("Show what you have seen (%@)", Fmt.num(done)), id: "hardSeen-\(b.committee?.name ?? "")") { seen.formSymmetricDifference([b.id]) }
                }
            }
            .padding(.bottom, 12)
        }
    }

    private func exam(_ days: Int?) -> String {
        guard let days else { return Lang.t("No exam date yet") }
        return days > 1 ? Lang.f("Exam in %@ days", Fmt.num(days)) : days == 1 ? Lang.t("Exam tomorrow") : days == 0 ? Lang.t("Exam today") : Lang.t("The exam is over")
    }

    /// The lecture at the side of its slides, or above them where it is narrow.
    private func lecture(_ p: PlannedLesson, _ slides: [HardSlides.Slide]) -> some View {
        let wide = width >= 740, day = Heat.formatter("dMMM"), layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 20)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Circle().fill(Palette.color(store.colorIndex(for: p.subjectID))).frame(width: 9, height: 9).accessibilityHidden(true)
                Text(verbatim: p.name).font(.subheadline.weight(.semibold)).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 11).frame(width: wide ? (width - 60) * 0.4 : nil)
            VStack(spacing: 0) {
                ForEach(slides, id: \.slide) { x in
                    if x.slide != slides.first?.slide { Divider().padding(.leading, 36) }
                    TickRow(text: Lang.f("Slide %@", Fmt.num(x.slide)), side: day.string(from: Date(timeIntervalSince1970: Double(x.at) / 1000)), on: x.seen) {
                        fresh.insert(x.id)
                        onAdd([HardSlides.tick(x)])
                    }
                    .accessibilityIdentifier("hard-\(p.name)-\(x.slide)")
                }
            }
        }
    }
}

/// One thing to tick off. The whole row takes the tap.
private struct TickRow: View {
    let text: String
    let side: String
    let on: Bool
    let onFlip: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        // large words take the whole line, and the day goes under them
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.2)) { onFlip() }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Palette.under : .secondary)
                layout {
                    Text(verbatim: text).font(.body.monospacedDigit()).strikethrough(on).foregroundStyle(on ? .secondary : .primary).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: side).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(.vertical, 6).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A quiet line that shows more, or less.
@MainActor private func more(_ text: String, id: String, action: @escaping () -> Void) -> some View {
    Button { withAnimation(.snappy(duration: 0.25)) { action() } } label: { Text(verbatim: text).font(.subheadline.weight(.semibold)).frame(minHeight: 44).contentShape(Rectangle()) }
        .buttonStyle(.borderless).accessibilityIdentifier(id)
}

// MARK: Thoughts

/// What came to your mind while you studied, the newest first, to be ticked off.
struct ThoughtsView: View {
    let events: [HardEvent]
    let onAdd: ([HardEvent]) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var fresh: Set<String> = []
    @State private var whole = false
    @State private var seen = false
    private static let few = 8

    var body: some View {
        let all = HardSlides.thoughts(events, sessions: store.sessions, notes: store.notes), open = all.filter { !$0.done || fresh.contains($0.id) }
        let shown = seen ? all : open, day = Heat.formatter("dMMM")
        Card {
            VStack(alignment: .leading, spacing: 0) {
                Text("Thoughts").font(theme.titleFont(21)).padding(.bottom, 8)
                if shown.isEmpty { Text("What you write down while you study waits for you here.").font(.subheadline).foregroundStyle(.secondary) }
                ForEach(whole ? shown : Array(shown.prefix(Self.few))) { x in
                    if x.id != shown.first?.id { Divider().padding(.leading, 36) }
                    TickRow(text: x.text, side: Lang.line([day.string(from: x.at), x.clock]), on: x.done) {
                        fresh.insert(x.id)
                        onAdd([HardSlides.tick(x)])
                    }
                    .accessibilityIdentifier("thought-\(x.id)")
                }
                if shown.count > Self.few { more(whole ? Lang.t("Show less") : Lang.f("Show all (%@)", Fmt.num(shown.count)), id: "thoughtsMore") { whole.toggle() } }
                if all.count > open.count { more(seen ? Lang.t("Hide what is done") : Lang.f("Show what is done (%@)", Fmt.num(all.count - open.count)), id: "thoughtsSeen") { seen.toggle() } }
            }
        }
        .onDisappear { fresh = [] }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("thoughts")
    }
}

/// The list and, beside it where there is room, the thoughts.
struct AgainView: View {
    let width: CGFloat
    let events: [HardEvent]
    let onAdd: ([HardEvent]) -> Void

    var body: some View {
        if width >= 1000 {
            HStack(alignment: .top, spacing: 16) {
                HardSlidesView(width: (width - 16) * 0.62, events: events, onAdd: onAdd).frame(width: (width - 16) * 0.62)
                ThoughtsView(events: events, onAdd: onAdd)
            }
        } else {
            VStack(spacing: 16) {
                HardSlidesView(width: width, events: events, onAdd: onAdd)
                ThoughtsView(events: events, onAdd: onAdd)
            }
        }
    }
}
