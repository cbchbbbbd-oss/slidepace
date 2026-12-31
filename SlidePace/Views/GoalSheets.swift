import SwiftUI

enum GoalSheet: Identifiable {
    case new(String), edit(Goal), amount(Goal, Int), free, day(Int)

    var id: String {
        switch self {
        case .new: return "new"
        case .edit(let g): return "edit-" + g.id
        case .amount(let g, let d): return "amount-\(g.id)-\(d)"
        case .free: return "free"
        case .day(let d): return "day-\(d)"
        }
    }
}

struct GoalSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: AppSettings
    let sheet: GoalSheet
    let goals: Goals
    let facts: GoalFacts
    var added: () -> Void = {}

    var body: some View {
        NavigationStack {
            Group {
                switch sheet {
                case .new(let line): GoalEdit(goals: goals, facts: facts, line: line, added: added)
                case .edit(let g): GoalEdit(goals: goals, facts: facts, old: g)
                case .amount(let g, let d): GoalAmount(goal: g, day: d, today: goals.today)
                case .free: GoalFreeTime(goals: goals, first: facts.weekStart)
                case .day(let d): GoalFreeTime(goals: goals, first: facts.weekStart, day: d)
                }
            }
            .formStyle(.grouped)
            .textCase(nil)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .appEnvironment(settings)
    }
}

private extension GoalUnit {
    var label: String {
        switch self {
        case .pages: return Lang.t("Pages")
        case .lectures: return Lang.t("Lectures")
        case .hours: return GoalText.word("hours", "ساعات")
        case .weekly: return GoalText.word("times a week", "مرات في الأسبوع")
        case .money: return GoalText.word("Money", "المال")
        case .done: return GoalText.word("just done or not", "يخلص أو ما يخلص")
        }
    }

    var per: String {
        switch self {
        case .pages: return GoalText.word("One page takes me", "الصفحة تاخذ مني")
        case .lectures: return GoalText.word("One lecture takes me", "المحاضرة تاخذ مني")
        case .weekly: return GoalText.word("One time takes me", "المرة الوحدة تاخذ مني")
        default: return GoalText.word("It takes me", "ياخذ مني")
        }
    }
}

private struct GoalNumber: View {
    let label: String
    @Binding var value: Double?
    var minutes = false

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            TextField(label, value: $value, format: .number.locale(Lang.locale).grouping(.never).precision(.fractionLength(0...4)), prompt: Text(verbatim: "–"))
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).monospacedDigit()
                .frame(minWidth: 68, maxWidth: 130, minHeight: 44)
            if minutes { Text("min").foregroundStyle(.secondary) }
        }
    }
}

private struct GoalEdit: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let goals: Goals
    let facts: GoalFacts
    let old: Goal?
    let added: () -> Void
    @State private var goal: Goal
    @State private var step = ""

    init(goals: Goals, facts: GoalFacts, old: Goal? = nil, line: String = "", added: @escaping () -> Void = {}) {
        self.goals = goals
        self.facts = facts
        self.old = old
        self.added = added
        var g = old ?? Goal(id: UUID().uuidString)
        if old == nil {
            var fields = GoalWords.readLine(line, today: goals.today, facts: facts)
            if line.isEmpty { fields["unit"] = .text("pages") }
            fields["day"] = .date(goals.today)
            g.take(GoalEvent(g.event("goal", fields)))
            g.auto = g.subject != nil && g.unit == .hours
        }
        g.minutes = g.minutes ?? g.unit.minutes(facts.lecture)
        _goal = State(initialValue: g)
    }

    private var ready: Bool {
        guard !goal.name.trimmed.isEmpty else { return false }
        if goal.unit != .done {
            guard let n = goal.target, n > 0, n <= 1e9 else { return false }
        }
        if goal.unit != .hours && goal.unit != .money {
            guard let n = goal.minutes, n > 0, n <= 6000 else { return false }
        }
        if let n = goal.most, n <= 0 || n > 960 { return false }
        return true
    }

    private func addStep() {
        guard !step.trimmed.isEmpty else { return }
        goal.steps.append(Goal.Step(id: UUID().uuidString, name: step.trimmed))
        step = ""
    }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $goal.name).frame(minHeight: 44).accessibilityIdentifier("goalName")
                Picker(GoalText.word("Goal", "هدف"), selection: $goal.unit) {
                    ForEach(GoalUnit.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .onChange(of: goal.unit) { _, unit in
                    goal.minutes = unit.minutes(facts.lecture)
                    if unit == .done { goal.target = nil }
                    if unit == .weekly, (goal.target ?? 0) > 7 { goal.target = 3 }
                }
                if goal.unit != .done {
                    GoalNumber(label: goal.unit.label, value: $goal.target).accessibilityIdentifier("goalTarget")
                }
                Toggle("Has a day", isOn: Binding(get: { goal.end != nil }, set: { goal.end = $0 ? goals.today + 30 : nil }))
                if let end = goal.end {
                    DatePicker("Day", selection: Binding(get: { GoalText.date(end) }, set: { goal.end = GoalDay.number(ScheduleDates.stamp($0)) }),
                               in: GoalText.date(min(goals.today, end))..., displayedComponents: .date)
                }
            }
            if goal.unit != .money { timing }
            Section {
                belongs
                if goal.subject != nil && (goal.unit == .lectures || goal.unit == .hours) {
                    Toggle(GoalText.word("Counts by itself from what I study", "ينحسب لحاله من مذاكرتي"), isOn: $goal.auto)
                }
                Toggle(GoalText.word("Sleeps before exams", "ينام قبل الاختبارات"),
                       isOn: Binding(get: { goal.rest > 0 }, set: { goal.rest = $0 ? 14 : 0 }))
                if goal.rest > 0 {
                    Stepper(Lang.f("%@ days before the exam", Fmt.num(goal.rest)), value: $goal.rest, in: 1...90)
                }
                TextField("Note (optional)", text: $goal.why, axis: .vertical).frame(minHeight: 44)
            }
            if old != nil || goal.unit == .done || !goal.steps.isEmpty { steps }
            if ready { preview }
        }
        .navigationTitle(old == nil ? GoalText.new : Lang.t("Edit"))
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    addStep()
                    store.writeGoals(goal.changes(from: old, today: goals.today))
                    if old == nil { added() }
                    dismiss()
                }
                .disabled(!ready).accessibilityIdentifier("goalSave")
            }
        }
    }

    private var timing: some View {
        Section {
            if goal.unit != .hours {
                GoalNumber(label: goal.unit.per, value: $goal.minutes, minutes: true).accessibilityIdentifier("goalMinutes")
            }
            if goal.unit != .weekly && goal.unit != .done {
                Toggle(GoalText.most, isOn: Binding(get: { goal.most != nil }, set: { goal.most = $0 ? 60 : nil }))
                if goal.most != nil { GoalNumber(label: Lang.t("Limit"), value: $goal.most, minutes: true) }
            }
            DisclosureGroup("Days") {
                ForEach(0..<7, id: \.self) { i in
                    let w = (facts.weekStart - 1 + i) % 7 + 1
                    let selected = goal.days ?? Array(1...7)
                    Button {
                        let list = selected.contains(w) ? selected.filter { $0 != w } : (selected + [w]).sorted()
                        if !list.isEmpty { goal.days = list.count == 7 ? nil : list }
                    } label: {
                        HStack {
                            Text(GoalText.weekday(w)).foregroundStyle(.primary)
                            Spacer()
                            if selected.contains(w) { Image(systemName: "checkmark") }
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(selected.contains(w) ? .isSelected : [])
                }
            }
        }
    }

    private var belongs: some View {
        let parts = ["study", "body", "faith", "people", "money", "self"]
        let names = [Lang.t("Study"), GoalText.word("Health", "الصحة"), GoalText.word("Faith", "العبادة"),
                     GoalText.word("Family and friends", "الأهل والأصحاب"), GoalUnit.money.label, GoalText.word("For myself", "لنفسي")]
        return Picker(GoalText.word("Belongs to", "يتبع"), selection: Binding(get: { goal.subject ?? goal.part ?? "" }, set: { value in
            let subject = !value.isEmpty && !parts.contains(value)
            goal.subject = subject ? value : nil
            goal.part = subject ? "study" : value.isEmpty ? nil : value
            if subject && old == nil && goal.unit == .hours { goal.auto = true }
        })) {
            Text("No subject").tag("")
            ForEach(facts.subjects) { Text($0.name).tag($0.id) }
            ForEach(parts.indices, id: \.self) { Text(names[$0]).tag(parts[$0]) }
        }
    }

    private var steps: some View {
        Section {
            ForEach($goal.steps) { $s in
                if !s.gone {
                    Button { s.done = s.done == nil ? goals.today : nil } label: {
                        Label(s.name, systemImage: s.done == nil ? "circle" : "checkmark.circle.fill")
                            .strikethrough(s.done != nil).frame(minHeight: 44)
                    }
                    .swipeActions { Button("Remove", role: .destructive) { s.gone = true } }
                }
            }
            HStack {
                TextField(GoalText.word("Another step", "خطوة ثانية"), text: $step).frame(minHeight: 44).onSubmit(addStep)
                Button(action: addStep) { Image(systemName: "plus").frame(width: 44, height: 44) }
                    .accessibilityLabel(Text("Add")).buttonStyle(.borderless)
            }
        }
    }

    @ViewBuilder private var preview: some View {
        let events = GoalEvent.write(goal.changes(from: old, today: goals.today), last: goals.last)
        let next = Goals(store.goalEvents + events, today: goals.today, facts: facts)
        if let g = next.on.first(where: { $0.id == goal.id }), let p = next.plan.by[g.id] {
            Section {
                if p.now > 0 { LabeledContent("Today", value: GoalText.amount(g.unit, p.now)) }
                if let d = p.ends { LabeledContent("End", value: GoalText.day(d, "dMMMy")) }
                if !p.fits {
                    GoalWays(goal: g, row: p) { fields in goal.take(GoalEvent(g.event("change", fields))) }
                }
            }
        }
    }
}

private struct GoalAmount: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    let day: Int
    @State private var amount: Double?

    init(goal: Goal, day: Int, today: Int) {
        self.goal = goal
        self.day = day
        let suggested = day == today && goal.tap > 0 ? goal.tap : goal.usual ?? (goal.tap > 0 ? goal.tap : 1)
        let n = goal.unit == .weekly || goal.unit == .done ? 1 : suggested
        _amount = State(initialValue: goal.unit == .hours ? n * 60 : n)
    }

    var body: some View {
        let entries = goal.dids.filter { $0.day == day && $0.amount > 0 }
        let single = goal.unit == .done || goal.unit == .weekly
        Form {
            Section {
                ForEach(entries) { x in
                    HStack {
                        Text(GoalText.amount(goal.unit, x.amount))
                        Spacer()
                        Button("Undo") { store.sayGoal(goal.undo(x)); dismiss() }.frame(minHeight: 44)
                    }
                }
                if !single || entries.isEmpty {
                    if !single {
                        GoalNumber(label: goal.unit == .hours ? Lang.t("Minutes") : goal.unit.label, value: $amount)
                            .accessibilityIdentifier("didAmount")
                    }
                    Button(single ? Lang.t("Mark done") : Lang.t("Add")) {
                        guard let amount else { return }
                        let n = goal.unit == .hours ? amount / 60 : amount
                        store.sayGoal(goal.event("did", ["day": .date(day), "amount": .number(n)]))
                        dismiss()
                    }
                    .frame(minHeight: 44).disabled((amount ?? 0) <= 0 || (amount ?? 0) > (goal.unit == .hours ? 960 : 99999))
                    .accessibilityIdentifier("didSave")
                }
            } header: { Text(GoalText.day(day, "EEEEdMMM")) }
        }
        .navigationTitle(goal.name)
    }
}

private struct GoalFreeTime: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let goals: Goals
    let first: Int
    let day: Int?
    @State private var time: GoalTime
    @State private var start: Date
    @State private var end: Date
    @State private var takingOff = false

    init(goals: Goals, first: Int, day: Int? = nil) {
        self.goals = goals
        self.first = first
        self.day = day
        _time = State(initialValue: goals.time)
        _start = State(initialValue: GoalText.date(goals.today))
        _end = State(initialValue: GoalText.date(goals.today))
    }

    var body: some View {
        Form {
            if let day { single(day) } else { weekdays }
        }
        .navigationTitle(day.map { GoalText.day($0, "EEEEdMMM") } ?? GoalText.free)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if day == nil && takingOff, let a = GoalDay.number(ScheduleDates.stamp(start)), let b = GoalDay.number(ScheduleDates.stamp(end)) {
                        time.offs.formUnion(a...max(a, b))
                    }
                    store.writeGoals(time.changes(from: goals.time, day: day))
                    dismiss()
                }
            }
        }
    }

    private func hours(_ name: String, _ binding: Binding<Double>) -> some View {
        Stepper(value: binding, in: 0...16, step: 0.25) {
            LabeledContent(name, value: Fmt.duration(binding.wrappedValue * 3600)).monospacedDigit()
        }
        .frame(minHeight: 44)
    }

    @ViewBuilder private func single(_ d: Int) -> some View {
        let weekday = GoalDay.weekday(d), usual = time.week[weekday - 1]
        Toggle(GoalText.off, isOn: Binding(get: { time.offs.contains(d) }, set: {
            if $0 { time.offs.insert(d) } else { time.offs.remove(d) }
        }))
        if !time.offs.contains(d) {
            hours(GoalText.free, Binding(get: { time.days[d] ?? usual }, set: { time.days[d] = $0 }))
            if time.days[d] != nil {
                Button(String(format: GoalText.word("Every %@", "كل %@"), GoalText.weekday(weekday))) {
                    time.week[weekday - 1] = time.days[d] ?? usual
                    time.days[d] = nil
                    store.writeGoals(time.changes(from: goals.time, day: d))
                    dismiss()
                }
                .frame(minHeight: 44)
                Button { time.days[d] = nil } label: {
                    LabeledContent(GoalText.weekday(weekday), value: Fmt.duration(usual * 3600)).frame(minHeight: 44)
                }
            }
        }
    }

    @ViewBuilder private var weekdays: some View {
        Section {
            ForEach(0..<7, id: \.self) { i in
                let index = (first - 1 + i) % 7
                hours(GoalText.weekday(index + 1), $time.week[index])
            }
            Toggle(GoalText.word("My lectures are in it too", "ومنه وقت محاضراتي"), isOn: $time.keep)
        }
        Section {
            Toggle(GoalText.off, isOn: $takingOff)
            if takingOff {
                DatePicker("Starts", selection: $start, in: GoalText.date(goals.today)..., displayedComponents: .date)
                    .onChange(of: start) { _, date in end = max(end, date) }
                DatePicker("End", selection: $end, in: start..., displayedComponents: .date)
            }
            ForEach(time.offs.filter { $0 >= goals.today }.sorted(), id: \.self) { d in
                HStack {
                    Text(GoalText.day(d, "EEEEdMMM"))
                    Spacer()
                    Button("Remove") { time.offs.remove(d) }.frame(minHeight: 44)
                }
            }
        }
    }
}
