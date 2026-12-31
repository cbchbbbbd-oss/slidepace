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
    /// Done with: crossed out.
    var struck = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? tint : Color.secondary)
                Text(verbatim: title).font(.system(size: 15, weight: on ? .semibold : .medium)).strikethrough(struck).foregroundStyle(struck ? Color.secondary : Color.primary).lineLimit(1)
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

/// The files you are going to study, each with all of its slides: said once, kept for good. One, several or none.
/// What is finished, here or on the laptop, stands at the end and is crossed out.
struct PartsPicker: View {
    let subject: Subject
    @Binding var parts: [StudyPart]
    /// What stands in the text field, and slides that belong to no file yet. They count when you start.
    @Binding var typed: String
    @Binding var loose: Int?
    @EnvironmentObject private var store: Store
    @State private var all = false
    @State private var allDone = false
    @State private var choosing = false
    /// Every file of the subject with what is known of it.
    @State private var files: [FileMark] = []
    /// The slides he wrote beside a file, before they are kept.
    @State private var wholes: [String: Int] = [:]
    @State private var told: [String: Int] = [:]
    @State private var keeping: Task<Void, Never>?
    private let few = 8

    var body: some View {
        let planned = files.filter { !$0.done && $0.lesson != nil }, recent = files.filter { !$0.done && $0.lesson == nil }, done = files.filter(\.done)
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Lectures and files").font(.headline)
                Text("Choose one or several. The slides of a file are said once, and kept.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in card(i, p) }
            HStack(spacing: 10) {
                TextField(parts.isEmpty ? "For example: Lecture 5, Inflammation" : "Another lecture or file", text: $typed).field().autocorrectionDisabled()
                    .submitLabel(.done).onSubmit { add(typed); typed = "" }
                    .accessibilityIdentifier("startFileField")
                if !typed.trimmed.isEmpty {
                    Button { add(typed); typed = "" } label: { Text("Add").font(.headline).padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(subject.color)).foregroundStyle(.white) }
                        .buttonStyle(.borderless).accessibilityIdentifier("partAdd")
                } else {
                    Button { choosing = true } label: { Label("Choose a file", systemImage: "folder").font(.system(size: 15, weight: .semibold)).padding(.horizontal, 14).frame(height: 44).background(Capsule().fill(subject.color.opacity(0.18))).contentShape(Capsule()) }
                        .buttonStyle(.borderless).tint(subject.color).accessibilityIdentifier("partChoose")
                        .fileImporter(isPresented: $choosing, allowedContentTypes: StudyFile.types, allowsMultipleSelection: true) { r in if case .success(let urls) = r { bring(urls) } }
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
                    ForEach(all ? planned : Array(planned.prefix(few))) { p in chip(p, p.before > 0 ? "doc.badge.ellipsis" : "doc.badge.clock", id: "plannedFile-\(p.name)") }
                }
            }
            if !recent.isEmpty {
                Text("Studied lately").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                FlowLayout(spacing: 8) { ForEach(recent.prefix(few)) { p in chip(p, "doc.text", id: "recentFile-\(p.name)") } }
            }
            if !done.isEmpty {
                HStack {
                    Text(verbatim: Lang.f("Finished: %@", Fmt.num(done.count))).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).accessibilityIdentifier("partsDone")
                    Spacer()
                    if done.count > few {
                        Button { withAnimation(.snappy(duration: 0.25)) { allDone.toggle() } } label: { Text(allDone ? Lang.t("Show less") : Lang.f("Show all %@", Fmt.num(done.count))).font(.subheadline.weight(.semibold)) }
                            .buttonStyle(.borderless).tint(subject.color).accessibilityIdentifier("partsAllDone")
                    }
                }
                FlowLayout(spacing: 8) { ForEach(allDone ? done : Array(done.prefix(few))) { p in behind(p) } }
            }
        }
        .onAppear { files = store.filesFor(subject.id) }
        .onChange(of: subject.id) { _, id in files = store.filesFor(id) }
        // the laptop may finish one while this page is open
        .onReceive(store.objectWillChange.debounce(for: .seconds(0.3), scheduler: RunLoop.main)) { _ in files = store.filesFor(subject.id) }
        .onDisappear { keeping?.cancel(); keep() }
    }

    // MARK: The slides of a file

    /// All slides of a file that is chosen. (`pages` is what is left of them.)
    private func whole(_ p: StudyPart) -> Int? {
        if let n = wholes[p.id] { return n }
        if p.again { return p.pages }
        let known = store.knownPages(p.name, subjectID: subject.id)
        return p.pages != nil && Store.left(known, before: store.pagesDone(of: p.name, subjectID: subject.id)) == p.pages ? known : p.pages
    }
    private func say(_ i: Int, _ n: Int?) {
        guard parts.indices.contains(i) else { return }
        let p = parts[i]
        guard n != whole(p) else { return }
        wholes[p.id] = n
        parts[i].pages = p.again ? n : Store.left(n, before: store.pagesDone(of: p.name, subjectID: subject.id))
        told[p.name] = n
        keeping?.cancel()
        keeping = Task { try? await Task.sleep(for: .seconds(0.9)); if !Task.isCancelled { keep() } }
    }
    private func keep() {
        for (name, n) in told { store.setPages(name, subjectID: subject.id, n) }
        told = [:]
    }

    /// Files from the iPad: which lecture each one is, and how many slides are in it.
    private func bring(_ urls: [URL]) {
        for f in urls.compactMap(StudyFile.read) {
            let l = store.lectureLike(f.name, subjectID: subject.id).flatMap { $0.subjectID == subject.id ? $0 : nil }, name = l?.name ?? f.name
            if let n = f.pages, store.knownPages(name, subjectID: subject.id) == nil { store.setPages(name, subjectID: subject.id, n) }
            if let i = parts.firstIndex(where: { Store.same($0.name, name) }) { if parts[i].pages == nil { say(i, f.pages) } } else { add(name, pages: f.pages) }
        }
        files = store.filesFor(subject.id)
    }

    private func has(_ name: String) -> Bool { parts.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame } }

    private func add(_ name: String, pages: Int? = nil) {
        let n = name.trimmed
        guard !n.isEmpty, !has(n) else { return }
        let all = store.knownPages(n, subjectID: subject.id) ?? pages ?? loose
        if let loose, all == loose { store.setPages(n, subjectID: subject.id, loose) }
        loose = nil
        withAnimation(.snappy(duration: 0.25)) { parts.append(store.partOf(n, subjectID: subject.id, pages: all)) }
    }

    /// Behind him: ticked and crossed out. It is taken up again only as revision.
    private func behind(_ f: FileMark) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.under)
            Text(verbatim: f.name).font(.system(size: 15, weight: .medium)).strikethrough().foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(.horizontal, 12).frame(height: 36)
        .background(Capsule().fill(Color.primary.opacity(0.04)))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Finished"))
        .accessibilityIdentifier("finishedFile-\(f.name)")
    }

    private func chip(_ f: FileMark, _ symbol: String, id: String) -> some View {
        let on = has(f.name)
        return PickChip(title: f.name, symbol: on ? "checkmark" : symbol, on: on, tint: subject.color, struck: f.done) {
            UISelectionFeedbackGenerator().selectionChanged()
            if on { withAnimation(.snappy(duration: 0.25)) { parts.removeAll { Store.same($0.name, f.name) } } } else { add(f.name, pages: f.pages) }
        }
        .accessibilityHint(f.done ? Text("Finished") : Text(verbatim: ""))
        .accessibilityIdentifier(id)
    }

    /// "Finished on 12 Dec", "28 done, 2 to go", and what a slide of it takes.
    private func note(_ p: StudyPart, _ m: FileMark) -> String {
        var out: [String] = p.again ? [Lang.t("Revision")] : []
        if m.done { out.append(m.at.map { Lang.f("Finished on %@", Heat.formatter("dMMM").string(from: $0)) } ?? Lang.t("Finished")) }
        else if m.before > 0 { if let all = whole(p), all > m.before { out.append(Lang.f("%@ done, %@ to go", Fmt.num(m.before), Fmt.num(all - m.before))) } else { out.append(Lang.f("%@ slides done before", Fmt.num(m.before))) } }
        if m.before > 0, let per = store.secondsPerPage(subjectID: subject.id, file: p.name) { out.append(Lang.f("%@ per slide", Fmt.clock(per))) }
        return Lang.line(out)
    }

    private func card(_ i: Int, _ p: StudyPart) -> some View {
        let mark = files.first { Store.same($0.name, p.name) } ?? store.fileMark(p.name, subjectID: subject.id), line = note(p, mark)
        return HStack(spacing: 12) {
            Group { if mark.done { Image(systemName: "checkmark") } else { Text(verbatim: Fmt.num(i + 1)) } }
                .font(.system(size: 15, weight: .bold).monospacedDigit()).foregroundStyle(subject.color)
                .frame(width: 30, height: 30).background(Circle().fill(subject.color.opacity(0.16)))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: p.name).font(.system(size: 16, weight: .semibold)).strikethrough(mark.done).foregroundStyle(mark.done ? .secondary : .primary).lineLimit(2).accessibilityIdentifier("part-\(i)-name")
                if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("part-\(i)-note") }
            }
            Spacer(minLength: 6)
            PagesField(pages: Binding(get: { parts.indices.contains(i) ? whole(parts[i]) : nil }, set: { say(i, $0) }), id: parts.count == 1 ? "pagesField" : "part-\(i)-pages")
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
            // a number is written over, not added to: 23 beside an old 40 would be 2340 slides
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { n in
                guard let f = n.object as? UITextField else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { if typing { f.selectedTextRange = f.textRange(from: f.beginningOfDocument, to: f.endOfDocument) } }
            }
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
                PickChip(title: Lang.t(part.again ? "Revised" : "Finished"), symbol: "checkmark.seal.fill", on: said == .finished, tint: tint) { say(.finished) }.accessibilityIdentifier("part-\(index)-finished")
                if said == .some {
                    HStack(spacing: 8) {
                        step("minus", -1, "Fewer slides").accessibilityIdentifier("part-\(index)-minus")
                        PagesField(pages: $part.done, id: "part-\(index)-field")
                        step("plus", 1, "More slides").accessibilityIdentifier("part-\(index)-plus")
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .transition(.opacity)
                }
                // finished, and nobody has said yet how many slides that were: asked once, kept for good
                if said == .finished, part.pages == nil {
                    HStack(spacing: 8) {
                        PagesField(pages: $part.done, id: "part-\(index)-whole")
                        Text("slides").font(.subheadline).foregroundStyle(.secondary)
                    }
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
        let files = store.filesFor(subject.id).filter { f in !taken.contains { Store.same($0.name, f.name) } }
        let open = files.filter { !$0.done && $0.lesson != nil }, recent = files.filter { !$0.done && $0.lesson == nil }.prefix(8), done = files.filter(\.done).prefix(12)
        if !files.isEmpty {
            Menu {
                ForEach(open) { f in Button { add(store.partFor(f.name, subjectID: subject.id)) } label: { Text(verbatim: f.name) } }
                if !recent.isEmpty { Section { ForEach(recent) { f in Button { add(store.partFor(f.name, subjectID: subject.id)) } label: { Text(verbatim: f.name) } } } header: { Text("Studied lately") } }
                if !done.isEmpty { Section { ForEach(done) { f in Button { add(store.partOf(f.name, subjectID: subject.id)) } label: { Label(f.name, systemImage: "arrow.triangle.2.circlepath") } } } header: { Text("Revision") } }
            } label: {
                Label("Add another lecture", systemImage: "plus.circle.fill").font(.system(size: 15, weight: .semibold))
            }
            .tint(tint)
            .accessibilityIdentifier("addPart")
        }
    }
}

// MARK: The time is up

/// The time is up, and it is written down. What you still want to say about it, if anything.
/// Studied without a subject, it is first asked what it was: that can be said for two minutes, or left as it is.
struct SavedCard: View {
    @ObservedObject var controller: SessionController
    var tint: Color
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if controller.wantsSubject { question } else { saved }
        }
        .padding(20)
        .frame(maxWidth: 580, alignment: .leading)
        .background(CardBackground())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("savedCard")
    }

    @ViewBuilder private var question: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("What was it?").font(theme.titleFont(24))
            Text("It is saved as general study if you say nothing.").font(.subheadline).foregroundStyle(.secondary)
        }
        FlowLayout(spacing: 8) {
            ForEach(store.activeSubjects) { s in
                Button { withAnimation(.snappy(duration: 0.25)) { _ = controller.bank(s) } } label: {
                    HStack(spacing: 7) {
                        ArtIcon(name: Art.subject(s), size: 24)
                        Text(verbatim: s.name).font(.system(size: 15, weight: .medium)).lineLimit(1)
                    }
                    .padding(.leading, 8).padding(.trailing, 14).frame(height: 40)
                    .background(Capsule().fill(s.color.opacity(0.20))).contentShape(Capsule())
                }
                .buttonStyle(.plain).accessibilityIdentifier("was-\(s.name)")
            }
        }
    }

    @ViewBuilder private var saved: some View {
        HStack(spacing: 14) {
            ArtIcon(name: "medal", size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text("Saved").font(theme.titleFont(24)).accessibilityIdentifier("savedTitle")
                Text(controller.perSlide != nil ? SlideCounter.verdict(controller.engine) : Lang.t("You went all the way. This one counts for your awards."))
                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("countdownDone")
            }
        }
        Text("Nothing more to press. You can still say how far you got.").font(.system(size: 16, weight: .medium)).fixedSize(horizontal: false, vertical: true)
        ForEach(Array(controller.remarks.parts.enumerated()), id: \.element.id) { i, p in
            let s = p.subject.flatMap { store.subject($0) }
            if i > 0 { Divider() }
            PartRow(part: part(i), index: i, tint: s?.color ?? tint, seconds: controller.measured ? controller.seconds(on: p) : nil, subject: controller.subjects > 1 ? s?.name : nil)
        }
        if controller.remarks.parts.isEmpty {
            HStack(spacing: 10) {
                Text("Slides done").font(.system(size: 16, weight: .medium))
                PagesField(pages: $controller.remarks.loose, id: "savedSlides")
                Text("optional").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        TextField("A note about it, if you like", text: $controller.remarks.note).field().submitLabel(.done)
            .accessibilityIdentifier("savedNote")
    }

    private func part(_ i: Int) -> Binding<StudyPart> {
        Binding(get: { controller.remarks.parts.indices.contains(i) ? controller.remarks.parts[i] : StudyPart(name: "") }, set: { if controller.remarks.parts.indices.contains(i) { controller.remarks.parts[i] = $0 } })
    }
}

/// Going on is always your own word: without an end, or for so many minutes.
struct GoOnRow: View {
    @ObservedObject var controller: SessionController
    var tint: Color
    @State private var own: Int?

    var body: some View {
        VStack(spacing: 9) {
            Text("Go on, if you want").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary)
            FlowLayout(spacing: 8) {
                PickChip(title: Lang.t("Keep counting"), symbol: "stopwatch", on: false, tint: tint, height: 40) { go(nil) }.accessibilityIdentifier("moreOpen")
                ForEach([5, 30, 60], id: \.self) { m in
                    PickChip(title: "\(Fmt.num(m)) \(Lang.t("min"))", symbol: "plus", on: false, tint: tint, height: 40) { go(m) }
                        .accessibilityLabel(Text(Lang.f("%@ more {minute|minutes}", Fmt.num(m)))).accessibilityIdentifier("more-\(m)")
                }
                HStack(spacing: 8) {
                    PagesField(pages: $own, id: "moreMinutes")
                    Text("min").font(.subheadline).foregroundStyle(.secondary)
                    if let own, own > 0 {
                        Button { go(own) } label: { RoundIcon(symbol: "plus", size: 40, fill: tint, ink: .white) }
                            .buttonStyle(PressScaleStyle()).accessibilityLabel(Text("Go on")).accessibilityIdentifier("moreGo")
                    }
                }
            }
        }
        .frame(maxWidth: 680)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("goOnRow")
    }

    private func go(_ minutes: Int?) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.snappy(duration: 0.3)) { controller.more(minutes: minutes) }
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
                longBreak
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

    /// Every so many rounds a longer break, and how long it is.
    private var longBreak: some View {
        let every = Pomodoro.everys, k = every.firstIndex(of: settings.longRestEvery) ?? 0, longs = Pomodoro.longs, j = longs.firstIndex(of: settings.longRestMinutes) ?? 2
        return HStack(spacing: 10) {
            stepper("A longer break", k == 0 ? Lang.t("Off") : Lang.f("every %@ rounds", Fmt.num(every[k])), id: "longRestEvery",
                    less: k > 0 ? { settings.longRestEvery = every[k - 1] } : nil, more: k < every.count - 1 ? { settings.longRestEvery = every[k + 1] } : nil)
            if k > 0 {
                stepper("How long", Fmt.duration(Double(longs[j]) * 60), id: "longRestMinutes",
                        less: j > 0 ? { settings.longRestMinutes = longs[j - 1] } : nil, more: j < longs.count - 1 ? { settings.longRestMinutes = longs[j + 1] } : nil)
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
