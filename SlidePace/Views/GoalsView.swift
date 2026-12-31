import SwiftUI

struct GoalsView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var clock = MinuteClock.shared
    let onStart: (StartTarget) -> Void

    var body: some View {
        let today = GoalDay.number(ScheduleDates.stamp(clock.now))!
        let facts = store.goalFacts(settings)
        GoalPage(goals: Goals(store.goalEvents, today: today, facts: facts), facts: facts, onStart: onStart)
            .navigationTitle(GoalText.goals)
            .toolbar(.visible, for: .navigationBar)
    }
}

private struct GoalPage: View {
    @EnvironmentObject private var store: Store
    let goals: Goals
    let facts: GoalFacts
    let onStart: (StartTarget) -> Void
    @State private var offset = 0
    @State private var line = ""
    @State private var sheet: GoalSheet?

    private var days: [Int] {
        let start = goals.today - 1 + offset * 7
        return Array(start..<(start + 7))
    }

    private func planned(_ d: Int) -> GoalPlan.Day? {
        let i = d - goals.today
        return goals.plan.days.indices.contains(i) ? goals.plan.days[i] : nil
    }

    private func add() {
        sheet = .new(line.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var body: some View {
        let load = goals.load
        List {
            Section {
                HStack {
                    TextField(GoalText.new, text: $line).frame(minHeight: 44).submitLabel(.next).onSubmit(add).accessibilityIdentifier("goalLine")
                    Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2).frame(width: 44, height: 44) }
                        .buttonStyle(.borderless).accessibilityLabel(GoalText.new)
                }
                Button { sheet = .free } label: {
                    Label(GoalText.free, systemImage: "calendar.badge.clock").frame(minHeight: 44)
                }
            }
            if let first = goals.first {
                Section {
                    LabeledContent(first.name, value: GoalText.amount(first.unit, first.wants))
                } header: { Text(GoalText.word("This comes first today.", "هذا أول شي اليوم.")) }
            }
            Section {
                HStack {
                    Button { offset -= 1 } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }
                        .accessibilityLabel(Text("Previous"))
                    Spacer()
                    Button { offset = 0 } label: {
                        Text(Lang.f("%@ to %@", GoalText.day(days[0]), GoalText.day(days[6])))
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .accessibilityHint(Text("Today"))
                    Spacer()
                    Button { offset += 1 } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 44) }
                        .disabled(offset >= 0 && planned(days[6] + 1) == nil).accessibilityLabel(Text("Next"))
                }
                .buttonStyle(.borderless)
                ScrollView(.horizontal) {
                    SwiftUI.Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 0) {
                        heading
                        ForEach(rows) { g in
                            Divider().padding(.leading, 4).gridCellUnsizedAxes(.horizontal)
                            goalLine(g)
                        }
                        Divider().padding(.leading, 4).gridCellUnsizedAxes(.horizontal)
                        GridRow {
                            Text("Time left").font(.subheadline)
                            ForEach(days, id: \.self) { d in
                                Text(planned(d).map { Fmt.duration($0.left * 60) } ?? "")
                                    .font(.footnote.monospacedDigit()).frame(minWidth: 68, minHeight: 44)
                            }
                        }
                    }
                    .buttonStyle(.borderless)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
            }
            ForEach(rows) { g in
                if let p = goals.plan.by[g.id], !p.fits {
                    Section {
                        GoalWays(goal: g, row: p) { fields in store.sayGoal(g.event("change", fields)) }
                        if load?.id == g.id, let wait = load?.wait {
                            Button(String(format: GoalText.word("Let “%@” wait", "خلّ «%@» ينتظر"), "\u{2068}\(wait.name)\u{2069}")) {
                                store.sayGoal(wait.event("sleep", ["day": .date(goals.today)]))
                            }
                            .frame(minHeight: 44)
                        }
                    } header: { Text(g.name) }
                }
            }
            shelf(goals.later, Lang.t("Paused"))
            shelf(goals.done, Lang.t("Done"))
            shelf(goals.dropped, GoalText.word("Let go", "تركتها"))
        }
        .listStyle(.insetGrouped)
        .textCase(nil)
        .sheet(item: $sheet) { item in
            GoalSheetView(sheet: item, goals: goals, facts: facts) { line = "" }
        }
    }

    private var rows: [Goal] {
        let order = goals.plan.order
        return goals.on.sorted { (order.firstIndex(of: $0.id) ?? Int.max) < (order.firstIndex(of: $1.id) ?? Int.max) }
    }

    @ViewBuilder private var heading: some View {
        GridRow {
            Text("Week").font(.headline).frame(minWidth: 192, alignment: .leading)
            ForEach(days, id: \.self) { d in
                VStack(spacing: 4) {
                    Text(d == goals.today ? Lang.t("Today") : GoalText.day(d, "EEE")).font(.caption)
                    Text(GoalText.day(d)).font(.headline)
                    ForEach(facts.exams.filter { $0.day == d }, id: \.id) { exam in
                        Text(exam.name).font(.caption).foregroundStyle(.orange).lineLimit(2)
                    }
                }
                .foregroundStyle(d == goals.today ? Color.accentColor : Color.primary)
                .frame(width: 76).frame(minHeight: 56).padding(.vertical, 4)
            }
            Text("End").font(.subheadline)
        }
        GridRow {
            Text(GoalText.free).font(.subheadline)
            ForEach(days, id: \.self) { d in
                if let x = planned(d) {
                    Button { sheet = .day(d) } label: {
                        Text(goals.time.offs.contains(d) ? GoalText.off : Fmt.duration(x.free * 60))
                            .font(.subheadline.monospacedDigit()).frame(minWidth: 68, minHeight: 44)
                    }
                } else {
                    Color.clear.frame(width: 68, height: 44)
                }
            }
        }
    }

    private func goalLine(_ g: Goal) -> some View {
        let p = goals.plan.by[g.id]
        return GridRow {
            HStack(spacing: 0) {
                Button { sheet = .edit(g) } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(g.name).font(.headline).foregroundStyle(.primary)
                        Text(GoalText.progress(g, g.weekOf == nil ? g.done : g.weekDone, g.weekOf ?? g.whole))
                            .font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                        if let until = g.until { Text(Lang.f("Until %@", GoalText.day(until))).font(.caption) }
                    }
                    .frame(width: 158, alignment: .leading).frame(minHeight: 44).padding(.vertical, 8)
                }
                Menu {
                    Button("Edit") { sheet = .edit(g) }
                    if g.state == "exam" { Button("Resume") { store.sayGoal(g.event("wake", ["day": .date(goals.today)])) } }
                    Button(GoalText.notToday) { store.sayGoal(g.skip(goals.today)) }
                    Button("Pause") { store.sayGoal(g.event("sleep", ["day": .date(goals.today)])) }
                    Button("Remove", role: .destructive) { store.sayGoal(g.event("drop", ["day": .date(goals.today)])) }
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }
                .accessibilityLabel(Text("More"))
            }
            ForEach(days, id: \.self) { d in
                cell(g, d, p?.amounts[d])
            }
            VStack(alignment: .leading, spacing: 4) {
                if let day = p?.ends { Text(GoalText.day(day)) }
                if let end = g.end, p?.ends != end { Text(GoalText.day(end)).foregroundStyle(.secondary) }
                if p?.fits == false { Image(systemName: "exclamationmark.circle").foregroundStyle(.orange) }
            }
            .font(.subheadline)
        }
    }

    private func cell(_ g: Goal, _ d: Int, _ planned: Double?) -> some View {
        let did = g.byDay[d] ?? 0
        let today = d == goals.today
        let n = today && g.wants > 0 ? g.wants : did > 0 ? did : planned ?? 0
        let circle = today && n > 0
        return HStack(spacing: 0) {
            if circle { GoalCircle(goal: g, day: d, onStart: onStart) }
            if !circle || (g.unit != .done && g.unit != .weekly) {
                Button {
                    if g.unit == .done && !g.steps.isEmpty { sheet = .edit(g) }
                    else { sheet = .amount(g, d) }
                } label: {
                    Text(n > 0 ? (g.unit == .hours ? Fmt.duration(n * 3600) : GoalText.number(n)) : "–")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(today && g.wants > 0 ? Color.accentColor : did > 0 ? Color.green : Color.primary)
                        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .disabled(d > goals.today || g.inStudy || (today && did == 0 && g.awake(d, d) == 0))
            }
        }
        .frame(minWidth: 68)
    }

    @ViewBuilder private func shelf(_ list: [Goal], _ label: String) -> some View {
        if !list.isEmpty {
            Section {
                DisclosureGroup(label) {
                    ForEach(list) { g in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(g.name)
                                if let d = g.until ?? g.doneOn { Text(GoalText.day(d)).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            if g.state == "done" {
                                if !g.inStudy, let event = reopen(g) { Button("Undo") { store.sayGoal(event) }.frame(minHeight: 44) }
                            } else {
                                Button("Bring back") { store.sayGoal(g.event(g.dropped ? "back" : "wake", ["day": .date(goals.today)])) }
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                }
                .frame(minHeight: 44)
            }
        }
    }

    private func reopen(_ g: Goal) -> GoalFields? {
        if let x = g.dids.last(where: { $0.amount > 0 }) { return g.undo(x) }
        return g.steps.filter { $0.done != nil }.max { ($0.done ?? 0) < ($1.done ?? 0) }.map { g.tick($0, goals.today) }
    }
}

struct GoalWays: View {
    let goal: Goal
    let row: GoalPlan.Row
    let change: (GoalFields) -> Void

    var body: some View {
        Label(GoalText.word("Does not fit", "ما يلحق"), systemImage: "exclamationmark.circle").foregroundStyle(.orange)
        if row.lack > 0 {
            if row.short > 0 { LabeledContent("Needed time", value: Fmt.duration(row.short * 60)) }
            else { Text(GoalText.amount(goal.unit, row.lack)) }
        }
        if let d = row.ways?.later {
            Button(Lang.f("Ends %@", GoalText.day(d, "dMMMy"))) { change(["due": .date(d)]) }.frame(minHeight: 44)
        }
        if let cap = row.ways?.most {
            Button(Lang.f("Use %@ as the limit", Fmt.duration(cap * 60))) { change(["most": .number(cap)]) }.frame(minHeight: 44)
        }
        if let n = row.ways?.less {
            Button(Lang.f("Goal: %@", GoalText.amount(goal.unit, n))) { change(["target": .number(n)]) }.frame(minHeight: 44)
        }
    }
}
