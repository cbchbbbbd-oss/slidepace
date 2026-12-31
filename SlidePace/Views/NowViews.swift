import SwiftUI

// What the study screen shows under the clock: the file that is on, the stop that is on, and what comes next.

// MARK: What is on

/// The file that is on, the time that went into it, and the two things you do with it: finish it, or go over to something else.
struct NowBar: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    var tint: Color
    let compact: Bool
    /// The slides are counted in this line too, where there is room for it.
    var counts = false
    let onFinish: () -> Void
    let onChange: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        let now = controller.current
        HStack(spacing: compact ? 9 : 13) {
            ArtIcon(name: Art.subject(engine.subject), size: compact ? 32 : 38)
                .frame(width: compact ? 42 : 50, height: compact ? 42 : 50)
                .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 14, style: .continuous).fill(tint.opacity(0.20)))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: now?.name ?? Lang.t("No file chosen")).font(.system(size: compact ? 15 : 16.5, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                    .accessibilityIdentifier("nowFile")
                Text(facts(now)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .accessibilityIdentifier("nowTime")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if counts { SlideStepper(controller: controller, engine: engine, tint: tint) }
            if let now, !now.finished {
                button("Finished", "checkmark", strong: true, action: onFinish).accessibilityIdentifier("nowFinished")
                button("Change", "arrow.left.arrow.right", strong: false, action: onChange).accessibilityIdentifier("nowChange")
            } else {
                button(now == nil ? "Choose" : "What's next?", now == nil ? "doc.badge.plus" : "arrow.forward", strong: true, action: onChange).accessibilityIdentifier("nowChange")
            }
        }
        .padding(.leading, compact ? 9 : 11).padding(.trailing, compact ? 9 : 12).padding(.vertical, compact ? 7 : 8)
        .frame(maxWidth: counts ? 780 : 680)
        .background(CardBackground(radius: min(24, theme.radius)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowBar")
    }

    private func facts(_ p: StudyPart?) -> String {
        guard let p else { return Lang.t("The time goes to the subject alone") }
        if p.finished { return Lang.line([Lang.t(p.again ? "Revised" : "Finished"), Fmt.duration(controller.secondsHere)]) }
        let slides = p.pages.map { n in p.done.map { Lang.f("%@ of %@ slides", Fmt.num($0), Fmt.num(n)) } ?? Lang.f("%@ slides", Fmt.num(n)) }
        return Lang.line((p.again ? [Lang.t("Revision")] : []) + [Lang.f("%@ on it", Fmt.clock(controller.secondsHere))] + (slides.map { [$0] } ?? []))
    }

    private func button(_ title: LocalizedStringKey, _ symbol: String, strong: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 13, weight: .bold))
                if !compact { Text(title).font(.system(size: 15, weight: .semibold)).lineLimit(1) }
            }
            .padding(.horizontal, compact ? 0 : 14).frame(width: compact ? 42 : nil, height: 42)
            .background(theme.pixel ? AnyShape(Rectangle()).fill(strong ? tint : tint.opacity(0.16)) : AnyShape(Capsule()).fill(strong ? tint : tint.opacity(0.16)))
            .foregroundStyle(strong ? Color.white : tint)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(Text(title))
    }
}

/// The other files of this session. One tap goes over to them.
struct FileRail: View {
    @ObservedObject var controller: SessionController
    var tint: Color

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(controller.parts.enumerated()), id: \.element.id) { i, p in
                        let on = p.id == controller.current?.id
                        PickChip(title: p.name, symbol: p.finished ? "checkmark.seal.fill" : on ? "play.fill" : "doc.text", on: on, tint: tint) {
                            guard !on else { return }
                            UISelectionFeedbackGenerator().selectionChanged()
                            withAnimation(.snappy(duration: 0.25)) { controller.turn(to: p) }
                        }
                        .accessibilityIdentifier("liveFile-\(i)")
                        .accessibilityValue(p.finished ? "finished" : on ? "on" : "waiting")
                        .id(p.id)
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: controller.current?.id) { _, id in if let id { withAnimation { reader.scrollTo(id, anchor: .center) } } }
        }
        .frame(height: 38)
        .frame(maxWidth: 860)
        .fixedSize(horizontal: controller.parts.count < 4, vertical: true)
    }
}

/// "Thorax 2 is done: 40 slides in 38m, faster than usual."
struct FinishLine: View {
    let text: String
    var body: some View {
        Label { Text(verbatim: text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "checkmark.seal.fill").foregroundStyle(ChallengesPanel.gold) }
            .font(.system(size: 15, weight: .semibold)).multilineTextAlignment(.center)
            .accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: text))
            .accessibilityIdentifier("finishLine")
    }

    /// How a finished file went, against what it usually takes you.
    @MainActor static func words(_ p: StudyPart, seconds: Double, usual perSlide: Double) -> String {
        guard let n = p.pages, n > 0, seconds >= 60 else { return Lang.f("%@ is done: %@.", p.name, Fmt.duration(seconds)) }
        let share = seconds / (Double(n) * max(1, perSlide)) - 1
        let head = Lang.f("%@ is done: %@ slides in %@", p.name, Fmt.num(n), Fmt.duration(seconds))
        return head + (share < -0.08 ? Lang.t(", faster than usual.") : share > 0.08 ? Lang.t(", slower than usual.") : Lang.t(", as usual."))
    }
}

// MARK: The stop that is on

/// Reasons to choose from, the likeliest first; the others in a menu, with a place for your own.
struct ReasonChips: View {
    let likely: [PauseReason]
    let chosen: String?
    var tint: Color
    var prefix = "reason"
    let pick: (PauseReason) -> Void
    @ObservedObject private var settings = AppSettings.shared
    @State private var adding = false

    private var shown: [PauseReason] {
        // the one you chose from the menu stays in sight
        guard let c = chosen, !likely.contains(where: { $0.name == c }), let r = PauseReason.read(c) else { return likely }
        return Array(likely.dropLast()) + [r]
    }

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(shown) { r in
                PickChip(title: r.title, symbol: r.symbol, on: chosen == r.name, tint: tint) {
                    UISelectionFeedbackGenerator().selectionChanged()
                    pick(r)
                }
                .accessibilityIdentifier("\(prefix)-\(r.name)")
            }
            Menu {
                ForEach(PauseReason.all.filter { r in !shown.contains { $0.id == r.id } }) { r in
                    Button { pick(r) } label: { Label(r.title, systemImage: r.symbol) }
                }
                Divider()
                Button { adding = true } label: { Label("Add your own reason", systemImage: "plus") }.accessibilityIdentifier("\(prefix)Add")
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "ellipsis").font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                    Text("Something else").font(.system(size: 15, weight: .medium))
                }
                .padding(.horizontal, 14).frame(height: 38)
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .foregroundStyle(.primary).contentShape(Capsule())
            }
            .accessibilityIdentifier("\(prefix)More")
        }
        .sheet(isPresented: $adding) { ReasonEditor(tint: tint) { r in pick(r) }.appEnvironment(AppSettings.shared) }
    }
}

/// A reason of your own: its name, its sign, and whether that time is lost.
struct ReasonEditor: View {
    var tint: Color
    let done: (PauseReason) -> Void
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var symbol = PauseReason.symbols[0]
    @State private var lost = true
    @FocusState private var typing: Bool

    private var clean: String { StudyWay.clean(name) }

    private func save() {
        guard !clean.isEmpty else { return }
        let there = PauseReason.all.first { $0.id == clean.lowercased() || $0.title.caseInsensitiveCompare(clean) == .orderedSame }
        let r = there ?? PauseReason(name: clean, symbol: symbol, lost: lost)
        if there == nil { settings.ownReasons.append(r) }
        done(r)
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        Image(systemName: symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(tint).frame(width: 46, height: 46).background(Circle().fill(tint.opacity(0.18)))
                        TextField("Name, for example A phone call", text: $name).field().focused($typing).submitLabel(.done).onSubmit(save).accessibilityIdentifier("reasonName")
                    }
                    FlowLayout(spacing: 6) {
                        ForEach(PauseReason.symbols, id: \.self) { n in
                            Button { symbol = n } label: {
                                Image(systemName: n).font(.system(size: 16, weight: .medium)).frame(width: 42, height: 42)
                                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(symbol == n ? tint.opacity(0.26) : Color.primary.opacity(0.05)))
                                    .foregroundStyle(symbol == n ? tint : Color.primary).contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("reasonSymbol-\(n)")
                            .accessibilityAddTraits(symbol == n ? .isSelected : [])
                        }
                    }
                    Toggle(isOn: $lost) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("This time is lost").font(.system(size: 16, weight: .medium))
                            Text(lost ? "Counted with the time that slips away." : "Counted with the time you need.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .tint(tint)
                    .accessibilityIdentifier("reasonLost")
                }
                .padding(22)
            }
            .navigationTitle(Text("Your own reason")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add", action: save).disabled(clean.isEmpty).accessibilityIdentifier("reasonSave") }
            }
            .onAppear { typing = true }
        }
        .presentationDetents([.medium, .large])
    }
}

/// While the clock stands still: how long already, and what for. You can say it before you leave, when you are back, or never.
struct PausePanel: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    var tint: Color
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.theme) private var theme
    @State private var likely: [PauseReason] = []

    var body: some View {
        if let since = engine.pausedAt {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    // the system moves this clock, so the app can sleep
                    (Text("Paused for") + Text(verbatim: " ") + Text(timerInterval: cardSpan(since, since.addingTimeInterval(24 * 3600)), countsDown: false).font(theme.numberFont(20)))
                        .font(.system(size: 17, weight: .semibold)).lineLimit(1)
                        .accessibilityIdentifier("pausedFor")
                    Spacer(minLength: 8)
                    Text(Lang.f("since %@", Fmt.time(since))).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                ReasonChips(likely: likely, chosen: engine.pausedFor, tint: tint, prefix: "pause") { controller.stopFor($0.name) }
                Text(line).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pauseLine")
            }
            .padding(.horizontal, 17).padding(.vertical, 13)
            .frame(maxWidth: 680, alignment: .leading)
            .background(CardBackground(radius: min(24, theme.radius)))
            .onAppear { likely = PauseReason.likely(for: 300, at: since, sessions: store.sessions, limit: 5) }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pausePanel")
        }
    }

    private var line: String {
        let call = settings.callBackMinutes
        if let r = PauseReason.read(engine.pausedFor) {
            if let u = r.usual(in: store.sessions) { return Lang.f("Usually %@ for you.", Fmt.duration(max(60, u))) + (call > 0 ? " " + Lang.t("If it gets longer, you are called back.") : "") }
            return r.lost ? Lang.t("Written down as time that slips away.") : Lang.t("Written down as time you needed.")
        }
        return call > 0 ? Lang.f("What are you doing? Say it now or when you are back. After %@ you are called back.", Fmt.duration(Double(call) * 60)) : Lang.t("What are you doing? Say it now or when you are back.")
    }
}

/// Back at work after a longer stop. It asks once, and goes away by itself.
struct StopQuestion: View {
    @ObservedObject var controller: SessionController
    let stop: StudyPause
    var tint: Color
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var likely: [PauseReason] = []
    static let patience: Double = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text(Lang.f("You were away for %@. What was it?", stop.seconds < 60 ? Fmt.clock(stop.seconds) : Fmt.duration(stop.seconds))).font(.system(size: 17, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("stopQuestion")
                Spacer(minLength: 8)
                Button { withAnimation(.snappy(duration: 0.25)) { controller.answer(nil) } } label: { Text("Skip").font(.system(size: 15, weight: .semibold)).padding(.horizontal, 10).frame(height: 34).contentShape(Rectangle()) }
                    .buttonStyle(.borderless).tint(tint).accessibilityIdentifier("stopSkip")
            }
            ReasonChips(likely: likely, chosen: nil, tint: tint, prefix: "stop") { r in withAnimation(.snappy(duration: 0.25)) { controller.answer(r) } }
            Text(Lang.f("From %@ to %@, after %@ of study.", Fmt.time(stop.start), Fmt.time(stop.end), Fmt.duration(stop.after))).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 17).padding(.vertical, 13)
        .frame(maxWidth: 680, alignment: .leading)
        .background(CardBackground(radius: min(24, theme.radius)))
        .task(id: stop.start) {
            likely = PauseReason.likely(for: stop.seconds, at: stop.start, sessions: store.sessions, limit: 5)
            guard !LaunchOptions.isUITest else { return }
            try? await Task.sleep(for: .seconds(Self.patience))
            if !Task.isCancelled { withAnimation(.easeInOut(duration: 0.4)) { controller.answer(nil) } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stopCard")
    }
}

// MARK: A thought that would pull you away

/// Write it down and go on. It lands in the note of the session.
/// The clock ran while the app was closed, and only the first part of it was study.
struct GapSheet: View {
    let seconds: Double
    let count: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 0

    private var most: Int { max(1, Int(seconds / 60)) }
    private var step: Int { most > 20 ? 5 : 1 }

    var body: some View {
        NavigationStack {
            Form {
                Stepper(value: $minutes, in: step...max(step, most), step: step) {
                    LabeledContent { Text(verbatim: Fmt.duration(Double(minutes * 60))).monospacedDigit() } label: { Text("How much of it, from the start?") }
                }
                .accessibilityIdentifier("gapMinutes")
            }
            .navigationTitle(Text("Part of it"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { count(Double(minutes * 60)); dismiss() }.accessibilityIdentifier("gapSet") }
            }
        }
        .presentationDetents([.height(220)])
        .onAppear { minutes = max(step, most / 2 / step * step) }
    }
}

struct ParkSheet: View {
    @ObservedObject var controller: SessionController
    var tint: Color
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var typing: Bool

    private func park() {
        guard !text.trimmed.isEmpty else { return }
        controller.park(text)
        text = ""
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dismiss()
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("A question, a message to answer, something to look up: write it here and stay with your slides. The clock goes on, and it waits for you in the note of this session.")
                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    TextField("What came to your mind?", text: $text).field().focused($typing).submitLabel(.done).onSubmit(park).accessibilityIdentifier("parkField")
                    Button(action: park) { Text("Add").font(.headline).padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(tint)).foregroundStyle(.white) }
                        .buttonStyle(.borderless).disabled(text.trimmed.isEmpty).opacity(text.trimmed.isEmpty ? 0.45 : 1).accessibilityIdentifier("parkAdd")
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(controller.jots.reversed()) { j in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(verbatim: Fmt.time(j.at)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                Text(verbatim: j.text).font(.system(size: 16)).frame(maxWidth: .infinity, alignment: .leading)
                                Button { controller.drop(j) } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).frame(width: 32, height: 32).contentShape(Rectangle()) }
                                    .buttonStyle(.borderless).accessibilityLabel(Text("Remove"))
                            }
                            .padding(.vertical, 8)
                            Divider()
                        }
                    }
                }
            }
            .padding(22)
            .navigationTitle(Text("Park a thought")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.accessibilityIdentifier("parkClose") } }
            .onAppear { typing = true }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: What comes next

extension SessionController {
    /// What you finished in this sitting and is not in your records yet: it is finished all the same.
    func finishedHere(_ subject: UUID) -> [StudyPart] {
        parts.filter { $0.finished && !$0.name.isEmpty && !$0.again && ($0.subject ?? engine.subject.id) == subject }
    }
}

/// Choosing the next file while the clock goes on: what waits, what fits the time that is left, and every open lecture of every subject.
struct NextSheet: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    /// The file that is on was just finished.
    let finished: Bool
    let onEnd: () -> Void

    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var subjectID: UUID
    @State private var revising = false
    @State private var picked: [StudyPart] = []
    @State private var typed = ""
    @State private var loose: Int?
    @State private var model: PaceModel
    @State private var slides: Int?
    @State private var all = false

    /// Something you could go over to, and the time it will take.
    struct Option: Identifiable {
        var part: StudyPart
        var subject: Subject
        var seconds: Double?
        var id: String { part.id }
    }

    init(controller: SessionController, finished: Bool, onEnd: @escaping () -> Void) {
        self.controller = controller
        engine = controller.engine
        self.finished = finished
        self.onEnd = onEnd
        let current = controller.current
        _subjectID = State(initialValue: controller.engine.subject.isGeneral ? Store.shared.activeSubjects.first?.id ?? controller.engine.subject.id : controller.engine.subject.id)
        _model = State(initialValue: Store.shared.paceModel)
        _slides = State(initialValue: finished ? (current?.again == true ? current?.pages : controller.wholeSlides) : current?.done)
    }

    private var subject: Subject { store.subject(subjectID) ?? engine.subject }
    /// Study time to the bell (nil: no bell).
    private var left: Double? { engine.isCountdown && !engine.isComplete && !engine.isPast && controller.perSlide == nil ? max(0, engine.remaining) : nil }

    private func option(_ p: PlannedLesson, _ s: Subject) -> Option {
        let pages = store.partFor(p.name, subjectID: s.id).pages
        return option(StudyPart(name: p.name, pages: pages, subject: s.id, subjectName: s.name), s) ?? Option(part: StudyPart(name: p.name, subject: s.id, subjectName: s.name), subject: s, seconds: store.estimate(for: p, defaultHours: settings.defaultLessonHours).remaining)
    }
    private func option(_ p: StudyPart, _ s: Subject) -> Option? {
        guard let n = p.pages, n > 0 else { return nil }
        let ways = Set(engine.ways.map(\.name)).union(p.again ? [StudySession.again] : [])
        let per = exp(model.pace(subject: s.id, file: p.name, ways: ways, fallback: Double(s.secondsPerSlide)).log)
        return Option(part: p, subject: s, seconds: Double(n) * per)
    }

    private func isOn(_ name: String, _ s: UUID) -> Bool {
        guard let c = controller.current, !c.finished, !c.again else { return false }
        return Store.same(c.name, name) && (c.subject ?? engine.subject.id) == s
    }
    private func doneHere(_ name: String, _ s: UUID) -> Bool {
        controller.finishedHere(s).contains { Store.same($0.name, name) }
    }
    private func open(_ s: Subject) -> [Option] {
        store.plannedLessons(subjectID: s.id, committeeID: store.currentCommitteeID).filter { !$0.isDone && !doneHere($0.name, s.id) && !isOn($0.name, s.id) && !waits($0.name, s.id) }.map { option($0, s) }
    }
    private func waits(_ name: String, _ s: UUID) -> Bool {
        controller.queue.contains { !$0.again && $0.name.caseInsensitiveCompare(name) == .orderedSame && ($0.subject ?? engine.subject.id) == s }
    }

    /// What fills the time that is left best, without running over it. What is already due comes first.
    private var fitting: [Option] {
        guard !revising, let left, left >= 300 else { return [] }
        let today = AppSettings.dayStamp()
        let due = Set(store.lessons.filter { ($0.day ?? "9") <= today && !$0.isDone && $0.counts }.map { "\($0.subjectID)\($0.name.lowercased())" })
        let l = store.activeSubjects.flatMap(open).filter { ($0.seconds ?? .infinity) <= left + 180 && ($0.seconds ?? 0) >= 240 }
        return Array(l.sorted { a, b in
            let x = due.contains("\(a.subject.id)\(a.part.name.lowercased())"), y = due.contains("\(b.subject.id)\(b.part.name.lowercased())")
            return x != y ? x : (a.seconds ?? 0) > (b.seconds ?? 0)
        }.prefix(3))
    }

    private func go(_ p: StudyPart?, _ s: Subject) {
        tell()
        controller.turn(to: p, of: s)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        dismiss()
    }
    private func goPicked() {
        guard let first = picked.first else { return }
        let firstSubject = first.subject.flatMap { store.subject($0) } ?? subject
        for p in picked.dropFirst() {
            let s = p.subject.flatMap { store.subject($0) } ?? subject
            var q = p; q.subject = s.id; q.subjectName = s.name
            if let i = controller.parts.firstIndex(where: { $0.id == q.id }) {
                controller.parts[i].finished = false
                if let n = q.pages { controller.parts[i].pages = n }
            } else {
                controller.parts.append(q)
            }
        }
        go(first, firstSubject)
    }
    /// Keeps what was written about the file that is on.
    private func tell() {
        guard let now = controller.current else { return }
        if finished {
            if now.again {
                if let slides, slides > 0, slides != now.pages {
                    let sub = now.subject ?? engine.subject.id
                    if let i = controller.parts.firstIndex(where: { $0.id == now.id }) {
                        controller.parts[i].pages = slides
                        if controller.parts[i].finished { controller.parts[i].done = slides }
                    }
                    store.setPages(now.name, subjectID: sub, slides)
                }
            } else if let slides, slides != controller.wholeSlides {
                controller.hadSlides(slides)
            }
        } else if slides != now.done {
            controller.say(done: slides, finished: false)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let now = controller.current { report(now) }
                    clock
                    if !controller.queue.isEmpty {
                        group("Waiting in this session") { ForEach(controller.queue) { p in let s = p.subject.flatMap { store.subject($0) } ?? engine.subject; row(option(p, s) ?? Option(part: p, subject: s, seconds: nil)) } }
                    }
                    let fit = fitting
                    if !fit.isEmpty { group("Fits the time that is left") { ForEach(fit) { row($0, prefix: "fit") } } }
                    everything
                    VStack(spacing: 10) {
                        Button { go(nil, subject) } label: { wide("Go on without a file", "clock") }.buttonStyle(.plain).accessibilityIdentifier("nextNothing")
                        Button { tell(); dismiss(); onEnd() } label: { wide("End the session here", "stop.fill") }.buttonStyle(.plain).accessibilityIdentifier("nextEnd")
                    }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                if revising || !picked.isEmpty {
                    let goTint = picked.first?.subject.flatMap { store.subject($0)?.color } ?? (revising ? theme.accent : subject.color)
                    Button(action: goPicked) {
                        Label(Lang.t("Go on with it"), systemImage: "arrow.forward")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(goTint)
                    .disabled(picked.isEmpty)
                    .accessibilityIdentifier("turnGo")
                    .padding(20)
                    .background(SheetFade())
                }
            }
            .navigationTitle(Text(finished ? "What's next?" : "Something else")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { tell(); dismiss() }.accessibilityIdentifier("nextClose") } }
        }
    }

    /// The file that is on: how it went, and its slides if you want to write them down.
    private func report(_ p: StudyPart) -> some View {
        let reportText = finished
            ? (p.again ? Lang.line([Lang.t("Revised"), Lang.f("%@ on it", Fmt.duration(controller.seconds(on: p)))]) : FinishLine.words(with(p), seconds: controller.seconds(on: p), usual: controller.pace(of: p)))
            : Lang.f("%@ on it so far", Fmt.duration(controller.seconds(on: p)))
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ArtIcon(name: finished ? "medal" : Art.subject(engine.subject), size: 44).frame(width: 60, height: 60)
                    .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 17, style: .continuous).fill(engine.subject.color.opacity(0.18)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: p.name).font(theme.titleFont(21)).lineLimit(2)
                    Text(reportText).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("nextReport")
                }
            }
            HStack(spacing: 10) {
                Text(finished ? "How many slides did it have?" : "Slides done so far").font(.system(size: 16, weight: .medium))
                PagesField(pages: $slides, id: "nextSlides")
                Text("optional").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
    private func with(_ p: StudyPart) -> StudyPart { var p = p; p.pages = slides ?? p.pages; return p }

    private var clock: some View {
        HStack(spacing: 11) {
            Image(systemName: "stopwatch").font(.system(size: 17, weight: .semibold)).foregroundStyle(engine.subject.color)
            Text(left.map { Lang.f("The clock goes on: %@ to the bell.", Fmt.clock($0)) } ?? Lang.f("The clock goes on: %@ studied.", Fmt.clock(engine.activeSeconds))).font(.system(size: 16, weight: .medium).monospacedDigit())
                .accessibilityIdentifier("nextClock")
        }
        .padding(.horizontal, 15).padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 14, style: .continuous).fill(engine.subject.color.opacity(0.12)))
    }

    private func group<V: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            VStack(spacing: 8) { content() }
        }
    }

    private func doneFiles(for s: Subject) -> [FileMark] {
        let here = controller.finishedHere(s.id)
        var seen = Set<String>(), out: [FileMark] = []
        for f in store.filesFor(s.id) {
            let m = f.done ? f : store.fileMark(f.name, subjectID: s.id, finishedHere: here)
            if m.done, seen.insert(m.name.lowercased()).inserted { out.append(m) }
        }
        for p in here where seen.insert(p.name.lowercased()).inserted {
            out.append(store.fileMark(p.name, subjectID: s.id, finishedHere: here))
        }
        return out.enumerated().sorted { ($1.element.at ?? .distantPast, $0.offset) < ($0.element.at ?? .distantPast, $1.offset) }.map(\.element)
    }

    /// Every subject with its open lectures, Revision beside them, and a field for anything else.
    private var everything: some View {
        let s = subject, list = open(s), few = 6
        let recent = store.filesFor(s.id).filter { f in !f.done && !doneHere(f.name, s.id) && !isOn(f.name, s.id) && !waits(f.name, s.id) && !list.contains { Store.same($0.part.name, f.name) } }.prefix(6)
        let done = doneFiles(for: s)
        return VStack(alignment: .leading, spacing: 12) {
            Text(revising ? "What do you want to go through again?" : "From any subject").font(.headline)
            FlowLayout(spacing: 8) {
                ForEach(store.activeSubjects) { x in
                    let on = !revising && x.id == subjectID
                    Button { withAnimation(.snappy(duration: 0.2)) { revising = false; subjectID = x.id; all = false } } label: {
                        HStack(spacing: 7) {
                            ArtIcon(name: Art.subject(x), size: 24)
                            Text(verbatim: x.name).font(.system(size: 15, weight: on ? .semibold : .medium)).lineLimit(1)
                        }
                        .padding(.leading, 8).padding(.trailing, 14).frame(height: 40)
                        .background(Capsule().fill(on ? x.color.opacity(0.26) : Color.primary.opacity(0.06)))
                        .overlay(Capsule().strokeBorder(on ? x.color : .clear, lineWidth: 1.5)).contentShape(Capsule())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("nextSubject-\(x.name)")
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
                .buttonStyle(.plain).accessibilityAddTraits(revising ? .isSelected : []).accessibilityIdentifier("turnRevision")
            }
            if revising {
                RevisionPicker(first: subjectID, parts: $picked, finishedHere: { controller.finishedHere($0) })
            } else {
                if !picked.isEmpty {
                    RevisionCards(parts: $picked, defaultSubject: s.id, showSubject: true, finishedHere: { controller.finishedHere($0) })
                }
                HStack(spacing: 10) {
                    TextField("Another lecture or file", text: $typed).field().submitLabel(.go).onSubmit(goTyped).accessibilityIdentifier("nextField")
                    PagesField(pages: $loose, id: "nextPages")
                    Text("slides").font(.subheadline).foregroundStyle(.secondary)
                    if !typed.trimmed.isEmpty {
                        Button(action: goTyped) { Text("Go").font(.headline).padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(s.color)).foregroundStyle(.white) }
                            .buttonStyle(.borderless).accessibilityIdentifier("nextGo")
                    }
                }
                VStack(spacing: 8) { ForEach(all ? list : Array(list.prefix(few))) { row($0, prefix: "open") } }
                if list.count > few {
                    Button { withAnimation(.snappy(duration: 0.25)) { all.toggle() } } label: { Text(all ? Lang.t("Show less") : Lang.f("Show all %@", Fmt.num(list.count))).font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.borderless).tint(s.color).accessibilityIdentifier("nextAll")
                }
                if !recent.isEmpty {
                    Text("Studied lately").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    FlowLayout(spacing: 8) { ForEach(recent) { f in PickChip(title: f.name, symbol: "doc.text", on: false, tint: s.color) { go(store.partFor(f.name, subjectID: s.id), s) }.accessibilityIdentifier("nextRecent-\(f.name)") } }
                }
                if !done.isEmpty {
                    HStack {
                        Text(verbatim: Lang.f("Finished: %@", Fmt.num(done.count))).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        Spacer()
                        Button { withAnimation(.snappy(duration: 0.25)) { revising = true } } label: {
                            Text("Go through one again").font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.borderless)
                        .tint(s.color)
                        .accessibilityIdentifier("toRevision")
                    }
                    VStack(spacing: 6) {
                        ForEach(done.prefix(10)) { f in finishedRow(f) }
                    }
                }
            }
        }
    }

    private func finishedRow(_ f: FileMark) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.under)
            Text(verbatim: f.name)
                .font(.system(size: 15, weight: .medium))
                .strikethrough(true)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(verbatim: RevisionPicker.finishedWord(just: f.just, at: f.at))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 13).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 12, style: .continuous).fill(Color.primary.opacity(0.04)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("finished-\(f.name)")
    }

    private func goTyped() {
        let n = typed.trimmed
        guard !n.isEmpty else { return }
        let matched = store.lectureLike(n, subjectID: subject.id).flatMap { $0.subjectID == subject.id ? $0 : nil }
        let name = matched?.name ?? n
        if let loose { store.setPages(name, subjectID: subject.id, loose) }
        let p = store.partOf(name, subjectID: subject.id, pages: loose, finishedHere: controller.finishedHere(subject.id))
        go(p, subject)
    }

    private func row(_ o: Option, prefix: String = "wait") -> some View {
        Button { go(o.part, o.subject) } label: {
            HStack(spacing: 13) {
                ArtIcon(name: Art.subject(o.subject), size: 32).frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 12, style: .continuous).fill(o.subject.color.opacity(0.20)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: o.part.name).font(.system(size: 16, weight: .semibold)).lineLimit(2).multilineTextAlignment(.leading)
                    Text(Lang.line([o.subject.name] + (o.part.pages.map { [Lang.f("%@ slides", Fmt.num($0))] } ?? []))).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                if let need = o.seconds {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Lang.f("about %@", Fmt.duration(max(60, need)))).font(.system(size: 15, weight: .semibold).monospacedDigit())
                        if let left {
                            let over = need - left
                            Text(over <= 180 ? Lang.t("fits") : Lang.f("%@ too long", Fmt.duration(over))).font(.footnote.weight(.medium)).foregroundStyle(over <= 180 ? Palette.under : .secondary)
                        }
                    }
                }
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.leading, 10).padding(.trailing, 14).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 16, style: .continuous).fill(Color.primary.opacity(0.05)))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityIdentifier("\(prefix)-\(o.part.name)")
    }

    private func wide(_ title: LocalizedStringKey, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 14, style: .continuous).strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)).contentShape(Rectangle())
    }
}
