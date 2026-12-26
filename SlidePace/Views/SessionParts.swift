import SwiftUI

// The pieces that the start sheet, the study screen, the break and the last step share.

/// A quiet field that suits every theme.
struct FieldBack: ViewModifier {
    var height: CGFloat = 44
    @Environment(\.theme) private var theme
    func body(content: Content) -> some View {
        content.textFieldStyle(.plain).padding(.horizontal, 13).frame(height: height)
            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 12, style: .continuous).fill(Color.primary.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 12, style: .continuous).strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
    }
}

extension View {
    func field(height: CGFloat = 44) -> some View { modifier(FieldBack(height: height)) }
}

/// Something you can switch on, in the subject's colour.
struct PickChip: View {
    let title: String
    let symbol: String
    let on: Bool
    var tint: Color
    var height: CGFloat = 38
    var dashed = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? tint : Color.secondary)
                Text(verbatim: title).font(.system(size: 15, weight: on ? .semibold : .medium)).lineLimit(1)
            }
            .padding(.horizontal, 14).frame(height: height)
            .background(Capsule().fill(on ? tint.opacity(0.24) : Color.primary.opacity(dashed ? 0 : 0.06)))
            .overlay(Capsule().strokeBorder(on ? tint : Color.primary.opacity(dashed ? 0.28 : 0), style: StrokeStyle(lineWidth: on ? 1.5 : 1, dash: dashed ? [4, 3] : [])))
            .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: How you study

/// Your ways of studying: choose one or several, or add your own.
struct WayPicker: View {
    @Binding var chosen: [StudyWay]
    var tint: Color
    var prefix = "method"
    @ObservedObject private var settings = AppSettings.shared
    @State private var adding = false
    @State private var name = ""
    @State private var symbol = StudyWay.symbols[0]
    @FocusState private var typing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8) {
                ForEach(StudyWay.all) { w in
                    PickChip(title: w.title, symbol: w.symbol, on: chosen.contains { $0.id == w.id }, tint: tint) { toggle(w) }
                        .accessibilityIdentifier("\(prefix)-\(w.name)")
                }
                // ways from an old session that are no longer in the list
                ForEach(chosen.filter { c in !StudyWay.all.contains { $0.id == c.id } }) { w in
                    PickChip(title: w.title, symbol: w.symbol, on: true, tint: tint) { toggle(w) }.accessibilityIdentifier("\(prefix)-\(w.name)")
                }
                PickChip(title: Lang.t("Add your own way"), symbol: adding ? "minus" : "plus", on: false, tint: tint, dashed: true) {
                    withAnimation(.snappy(duration: 0.25)) { adding.toggle() }
                    typing = adding
                }
                .accessibilityIdentifier("\(prefix)Add")
            }
            if adding { editor.transition(.opacity.combined(with: .move(edge: .top))) }
        }
    }

    private func toggle(_ w: StudyWay) {
        UISelectionFeedbackGenerator().selectionChanged()
        if let i = chosen.firstIndex(where: { $0.id == w.id }) { chosen.remove(at: i) } else { chosen.append(w) }
    }

    private var clean: String { StudyWay.clean(name) }

    private func save() {
        guard !clean.isEmpty else { return }
        // a name that is there already is simply chosen
        let there = StudyWay.all.first { $0.id == clean.lowercased() || $0.title.caseInsensitiveCompare(clean) == .orderedSame }
        let w = there ?? StudyWay(name: clean, symbol: symbol)
        if there == nil { settings.ownWays.append(w) }
        if !chosen.contains(where: { $0.id == w.id }) { chosen.append(w) }
        name = ""
        typing = false
        withAnimation(.snappy(duration: 0.25)) { adding = false }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(tint)
                    .frame(width: 44, height: 44).background(Circle().fill(tint.opacity(0.18)))
                TextField("Name, for example Group work", text: $name).field().autocorrectionDisabled()
                    .focused($typing).submitLabel(.done).onSubmit(save)
                    .accessibilityIdentifier("\(prefix)Name")
                Button(action: save) { Text("Add").font(.headline).padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(tint)).foregroundStyle(.white) }
                    .buttonStyle(.borderless).disabled(clean.isEmpty).opacity(clean.isEmpty ? 0.45 : 1)
                    .accessibilityIdentifier("\(prefix)Save")
            }
            FlowLayout(spacing: 6) {
                ForEach(StudyWay.symbols, id: \.self) { n in
                    Button { symbol = n } label: {
                        Image(systemName: n).font(.system(size: 16, weight: .medium)).frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(symbol == n ? tint.opacity(0.26) : Color.primary.opacity(0.05)))
                            .foregroundStyle(symbol == n ? tint : Color.primary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("\(prefix)Symbol-\(n)")
                    .accessibilityAddTraits(symbol == n ? .isSelected : [])
                }
            }
            if !settings.ownWays.isEmpty {
                Text("Yours. Taking one off the list changes nothing in your old sessions.").font(.footnote).foregroundStyle(.secondary)
                FlowLayout(spacing: 8) {
                    ForEach(settings.ownWays) { w in
                        PickChip(title: w.name, symbol: "xmark", on: false, tint: tint) {
                            withAnimation(.snappy(duration: 0.25)) {
                                settings.ownWays.removeAll { $0.id == w.id }
                                chosen.removeAll { $0.id == w.id }
                            }
                        }
                        .accessibilityLabel(Text(Lang.f("Remove %@", w.name)))
                        .accessibilityIdentifier("\(prefix)Remove-\(w.name)")
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.04)))
    }
}

// MARK: The files of a session

/// The files you are going to study, each with its number of slides. One, several or none.
struct PartsPicker: View {
    let subject: Subject
    @Binding var parts: [StudyPart]
    /// What stands in the text field, and slides that belong to no file yet. They count when you start.
    @Binding var typed: String
    @Binding var loose: Int?
    @EnvironmentObject private var store: Store
    @State private var all = false
    private let few = 8

    private var planned: [PlannedLesson] { store.plannedLessons(subjectID: subject.id, committeeID: store.currentCommitteeID).filter { !$0.isDone } }

    var body: some View {
        let planned = planned
        let recent = store.recentFiles(for: subject.id).filter { f in !planned.contains { $0.name == f } }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Lectures and files").font(.headline)
                Text("Choose one or several. The number of slides is optional.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in card(i, p) }
            HStack(spacing: 10) {
                TextField(parts.isEmpty ? "For example: Lecture 5, Inflammation" : "Another lecture or file", text: $typed).field().autocorrectionDisabled()
                    .submitLabel(.done).onSubmit { add(typed); typed = "" }
                    .accessibilityIdentifier("startFileField")
                if !typed.trimmed.isEmpty {
                    Button { add(typed); typed = "" } label: { Text("Add").font(.headline).padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(subject.color)).foregroundStyle(.white) }
                        .buttonStyle(.borderless).accessibilityIdentifier("partAdd")
                }
            }
            if parts.isEmpty {
                HStack(spacing: 10) {
                    Text("Slides to study").font(.system(size: 16, weight: .medium))
                    PagesField(pages: $loose, id: "pagesField")
                    Text("optional").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if !planned.isEmpty {
                HStack {
                    Text("Left in \(store.currentCommittee?.name ?? "")").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if planned.count > few {
                        Button { withAnimation(.snappy(duration: 0.25)) { all.toggle() } } label: { Text(all ? Lang.t("Show less") : Lang.f("Show all %@", Fmt.num(planned.count))).font(.subheadline.weight(.semibold)) }
                            .buttonStyle(.borderless).tint(subject.color).accessibilityIdentifier("partsAll")
                    }
                }
                FlowLayout(spacing: 8) {
                    ForEach(all ? planned : Array(planned.prefix(few))) { p in chip(p.name, "doc.badge.clock", pages: p.pages, id: "plannedFile-\(p.name)") }
                }
            }
            if !recent.isEmpty {
                Text("Studied lately").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                FlowLayout(spacing: 8) { ForEach(recent, id: \.self) { f in chip(f, "doc.text", pages: nil, id: "recentFile-\(f)") } }
            }
        }
    }

    private func has(_ name: String) -> Bool { parts.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame } }

    private func add(_ name: String, pages: Int? = nil) {
        let n = name.trimmed
        guard !n.isEmpty, !has(n) else { return }
        var known = pages ?? planned.first { $0.name.caseInsensitiveCompare(n) == .orderedSame }?.pages
        // what is left of a file you have begun
        if let all = known { let before = store.pagesDone(of: n, subjectID: subject.id); if before > 0 && before < all { known = all - before } }
        known = known ?? loose
        loose = nil
        withAnimation(.snappy(duration: 0.25)) { parts.append(StudyPart(name: n, pages: known)) }
    }

    private func chip(_ name: String, _ symbol: String, pages: Int?, id: String) -> some View {
        let on = has(name)
        return PickChip(title: name, symbol: on ? "checkmark" : symbol, on: on, tint: subject.color) {
            UISelectionFeedbackGenerator().selectionChanged()
            if on { withAnimation(.snappy(duration: 0.25)) { parts.removeAll { $0.name.caseInsensitiveCompare(name) == .orderedSame } } } else { add(name, pages: pages) }
        }
        .accessibilityIdentifier(id)
    }

    private func card(_ i: Int, _ p: StudyPart) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: Fmt.num(i + 1)).font(.system(size: 15, weight: .bold).monospacedDigit()).foregroundStyle(subject.color)
                .frame(width: 30, height: 30).background(Circle().fill(subject.color.opacity(0.16)))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: p.name).font(.system(size: 16, weight: .semibold)).lineLimit(2).accessibilityIdentifier("part-\(i)-name")
                let done = store.pagesDone(of: p.name, subjectID: subject.id), all = planned.first { $0.name.caseInsensitiveCompare(p.name) == .orderedSame }?.pages
                if done > 0 {
                    let pace = store.secondsPerPage(subjectID: subject.id, file: p.name).map { [Lang.f("%@ per slide", Fmt.clock($0))] } ?? []
                    Text(Lang.line([all.map { Lang.f("%@ of %@ slides done before", Fmt.num(done), Fmt.num($0)) } ?? Lang.f("%@ slides done before", Fmt.num(done))] + pace))
                        .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("part-\(i)-note")
                }
            }
            Spacer(minLength: 6)
            PagesField(pages: Binding(get: { parts.indices.contains(i) ? parts[i].pages : nil }, set: { if parts.indices.contains(i) { parts[i].pages = $0 } }), id: parts.count == 1 ? "pagesField" : "part-\(i)-pages")
            Text("slides").font(.subheadline).foregroundStyle(.secondary)
            Button { withAnimation(.snappy(duration: 0.25)) { parts.removeAll { $0.id == p.id } } } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).frame(width: 32, height: 32).background(Circle().fill(Color.primary.opacity(0.07))).contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(Lang.f("Remove %@", p.name)))
            .accessibilityIdentifier("part-\(i)-remove")
        }
        .padding(.leading, 12).padding(.trailing, 10).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(subject.color.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(subject.color.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("part-\(i)")
    }
}

/// A small field for a number of slides that may stay empty.
struct PagesField: View {
    @Binding var pages: Int?
    let id: String
    var width: CGFloat = 74
    @State private var text = ""
    @FocusState private var typing: Bool

    var body: some View {
        TextField("–", text: $text)
            .keyboardType(.numberPad).multilineTextAlignment(.center)
            .font(.system(size: 18, weight: .semibold).monospacedDigit())
            .field(height: 40).frame(width: width)
            .focused($typing)
            .submitLabel(.done).onSubmit { typing = false }
            .onAppear { text = pages.map(String.init) ?? "" }
            .onChange(of: text) { _, t in
                let n = Int(t.filter(\.isNumber).prefix(4))
                if n != pages { pages = n }
            }
            .onChange(of: pages) { _, p in
                guard Int(text) != p else { return }
                let t = p.map(String.init) ?? ""
                // changed by a button while it is being typed: finish typing first, otherwise the field puts the old text back
                if typing {
                    typing = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { if pages == p { text = t } }
                } else { text = t }
            }
            .accessibilityIdentifier(id)
    }
}

/// How far you got in one file: nothing said, a number of slides, or all of it.
struct PartRow: View {
    @Binding var part: StudyPart
    let index: Int
    var tint: Color
    /// The time it took, when the clock measured it, and its subject when there are several.
    var seconds: Double? = nil
    var subject: String? = nil
    @State private var some = false

    private enum Said { case skip, some, finished }
    private var said: Said { part.finished ? .finished : some || part.done != nil ? .some : .skip }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: part.name).font(.system(size: 16, weight: .semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if let subject { Text(verbatim: subject).font(.subheadline).foregroundStyle(tint) }
                }
                Spacer(minLength: 8)
                if let seconds { Text(Fmt.duration(seconds)).font(.system(size: 16, weight: .semibold).monospacedDigit()).lineLimit(1).layoutPriority(1).accessibilityIdentifier("part-\(index)-time") }
                if let p = part.pages { Text(Lang.f("%@ slides", Fmt.num(p))).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1) }
            }
            FlowLayout(spacing: 8) {
                PickChip(title: Lang.t("Skip"), symbol: "forward", on: said == .skip, tint: .secondary) { say(.skip) }.accessibilityIdentifier("part-\(index)-skip")
                PickChip(title: Lang.t("Some slides"), symbol: "number", on: said == .some, tint: tint) { say(.some) }.accessibilityIdentifier("part-\(index)-some")
                PickChip(title: Lang.t("Finished"), symbol: "checkmark.seal.fill", on: said == .finished, tint: tint) { say(.finished) }.accessibilityIdentifier("part-\(index)-finished")
                if said == .some {
                    HStack(spacing: 8) {
                        step("minus", -1, "Fewer slides").accessibilityIdentifier("part-\(index)-minus")
                        PagesField(pages: $part.done, id: "part-\(index)-field")
                        step("plus", 1, "More slides").accessibilityIdentifier("part-\(index)-plus")
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .transition(.opacity)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func say(_ s: Said) {
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.snappy(duration: 0.2)) {
            some = s == .some
            part.finished = s == .finished
            // finished means all of its slides, if you said how many it has
            part.done = s == .finished ? part.pages : s == .skip ? nil : part.done == part.pages ? nil : part.done
        }
    }

    private func step(_ symbol: String, _ by: Int, _ label: LocalizedStringKey) -> some View {
        Button { part.done = max(0, min(part.pages ?? 9999, (part.done ?? 0) + by)) } label: { RoundIcon(symbol: symbol, size: 36, fill: tint.opacity(0.15), ink: tint) }
            .buttonStyle(.borderless).accessibilityLabel(Text(label))
    }
}

/// The lectures that are still open in a subject, to add one more.
struct AddPartMenu: View {
    let subject: Subject
    var taken: [StudyPart]
    var tint: Color
    let add: (StudyPart) -> Void
    @EnvironmentObject private var store: Store

    var body: some View {
        let open = store.plannedLessons(subjectID: subject.id, committeeID: store.currentCommitteeID).filter { p in !p.isDone && !taken.contains { $0.name.caseInsensitiveCompare(p.name) == .orderedSame } }
        let recent = store.recentFiles(for: subject.id).filter { f in !open.contains { $0.name == f } && !taken.contains { $0.name.caseInsensitiveCompare(f) == .orderedSame } }
        if !open.isEmpty || !recent.isEmpty {
            Menu {
                ForEach(open) { p in Button { add(StudyPart(name: p.name, pages: p.pages)) } label: { Text(verbatim: p.name) } }
                if !recent.isEmpty { Section { ForEach(recent, id: \.self) { f in Button { add(StudyPart(name: f)) } label: { Text(verbatim: f) } } } header: { Text("Studied lately") } }
            } label: {
                Label("Add another lecture", systemImage: "plus.circle.fill").font(.system(size: 15, weight: .semibold))
            }
            .tint(tint)
            .accessibilityIdentifier("addPart")
        }
    }
}

// MARK: Study and rest by turns

/// Your own Pomodoro: the break, the number of rounds, and what happens after a break.
struct PomodoroSetup: View {
    @ObservedObject var settings: AppSettings
    /// Minutes of study in a round.
    let focus: Int
    var tint: Color
    /// The short form for the home screen.
    var compact = false
    @Environment(\.theme) private var theme

    var body: some View {
        let plan = settings.plan(minutes: focus)
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            HStack(spacing: 10) {
                stepper("Break", Fmt.duration(plan.rest), id: "rest",
                        less: settings.restMinutes > 1 ? { settings.restMinutes = Pomodoro.clampRest(settings.restMinutes > 5 ? settings.restMinutes - 5 : settings.restMinutes - 1) } : nil,
                        more: settings.restMinutes < 60 ? { settings.restMinutes = Pomodoro.clampRest(settings.restMinutes >= 5 ? settings.restMinutes + 5 : settings.restMinutes + 1) } : nil)
                stepper("Rounds", settings.rounds == 0 ? Lang.t("No end") : Fmt.num(settings.rounds), id: "rounds",
                        less: settings.rounds != 1 ? { settings.rounds = settings.rounds == 0 ? Pomodoro.mostRounds : settings.rounds - 1 } : nil,
                        more: settings.rounds != 0 ? { settings.rounds = settings.rounds == Pomodoro.mostRounds ? 0 : settings.rounds + 1 } : nil)
            }
            RoundsStrip(plan: plan, tint: tint).frame(height: compact ? 10 : 14)
            if !compact {
                Toggle(isOn: $settings.roundsGoOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("The next round starts by itself").font(.system(size: 16, weight: .medium))
                        Text(settings.roundsGoOn ? "The bell calls you back and the clock goes on." : "The bell calls you back and the clock waits for you.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .tint(tint)
                .accessibilityIdentifier("roundsGoOn")
                Label("Only the study counts. The breaks go nowhere: not into your hours, not into Forest.", systemImage: "leaf").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func stepper(_ title: LocalizedStringKey, _ value: String, id: String, less: (() -> Void)?, more: (() -> Void)?) -> some View {
        HStack(spacing: 6) {
            button("minus", less).accessibilityIdentifier("\(id)Minus")
            VStack(spacing: 0) {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Text(verbatim: value).font(theme.numberFont(20)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                    .accessibilityIdentifier("\(id)Value")
            }
            .frame(maxWidth: .infinity)
            button("plus", more).accessibilityIdentifier("\(id)Plus")
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 14, style: .continuous).fill(Color.primary.opacity(0.06)))
        .environment(\.layoutDirection, .leftToRight)
    }

    private func button(_ symbol: String, _ action: (() -> Void)?) -> some View {
        Button { withAnimation(.snappy(duration: 0.2)) { action?() } } label: { RoundIcon(symbol: symbol, size: 36, fill: tint.opacity(0.15), ink: tint) }
            .buttonStyle(.borderless).disabled(action == nil).opacity(action == nil ? 0.35 : 1)
    }
}

/// The whole sitting at a glance: long blocks of study, short gaps of rest.
struct RoundsStrip: View {
    let plan: Pomodoro
    var tint: Color
    /// Rounds behind you, and how far you are in the one that is on (nil: not started yet).
    var done = 0
    var now: Double? = nil
    /// The break after `done` is on, and how far it is.
    var resting: Double? = nil
    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { g in
            // without an end: a few rounds, fading out
            let n = plan.rounds == 0 ? max(4, done + 2) : plan.rounds, open = plan.rounds == 0
            let gaps = CGFloat(max(0, n - 1)), share = min(0.45, max(0.05, plan.rest / max(1, plan.focus)))
            let block = g.size.width / (CGFloat(n) + gaps * CGFloat(share)), gap = block * CGFloat(share)
            HStack(spacing: 0) {
                ForEach(0..<n, id: \.self) { i in
                    bar(i < done ? 1 : i == done && resting == nil ? now ?? 0 : 0, color: tint, idle: now == nil && resting == nil && done == 0).frame(width: block)
                    if i < n - 1 {
                        ZStack {
                            Capsule().fill(Color.primary.opacity(0.10))
                            if i == done - 1, let resting { GeometryReader { r in Capsule().fill(ChallengesPanel.gold).frame(width: max(3, r.size.width * CGFloat(resting))) } }
                        }
                        .frame(width: max(2, gap - 6), height: 3).frame(width: gap)
                    }
                }
            }
            .mask { if open { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing) } else { Rectangle() } }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func bar(_ full: Double, color: Color, idle: Bool) -> some View {
        GeometryReader { r in
            let shape = RoundedRectangle(cornerRadius: theme.pixel ? 0 : r.size.height / 2, style: .continuous)
            shape.fill(color.opacity(idle ? 0.85 : 0.20))
            if full > 0 { shape.fill(color).frame(width: max(r.size.height, r.size.width * CGFloat(min(1, full)))) }
        }
    }
}
