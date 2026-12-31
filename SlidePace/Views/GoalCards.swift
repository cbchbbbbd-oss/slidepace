import SwiftUI

/// The same words as on the laptop until they are in the shared strings file.
enum GoalText {
    static func word(_ key: String, _ arabic: String) -> String {
        Lang.bundle.localizedString(forKey: key, value: Lang.isArabic ? arabic : key, table: nil)
    }

    static var goals: String { word("Goals", "الأهداف") }
    static var new: String { word("New goal", "هدف جديد") }
    static var notToday: String { word("Not today", "مو اليوم") }
    static var free: String { word("My free time", "وقتي الفاضي") }
    static var off: String { word("Day off", "إجازة") }
    static var most: String { word("Most I can do in a day", "أكثر شي أقدر عليه في اليوم") }

    static func date(_ d: Int) -> Date { AppSettings.date(from: GoalDay.stamp(d)) ?? Date() }

    static func day(_ d: Int, _ template: String = "dMMM") -> String {
        let f = DateFormatter()
        f.locale = Lang.locale
        f.calendar = ScheduleDates.calendar
        f.timeZone = ScheduleDates.calendar.timeZone
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: Date(timeIntervalSince1970: Double(d) * 86400))
    }

    static func weekday(_ index: Int) -> String { day(2 + index, "EEEE") }

    static func number(_ n: Double) -> String {
        n.formatted(.number.locale(Lang.locale).grouping(.never).precision(.fractionLength(0...4)))
    }

    static func amount(_ unit: GoalUnit, _ n: Double) -> String {
        switch unit {
        case .pages: return Lang.f("%@ pages", number(n))
        case .lectures: return Lang.f("%@ lectures", number(n))
        case .hours: return Fmt.duration(n * 3600)
        case .money: return n.formatted(.number.locale(Lang.locale))
        case .weekly, .done:
            return unit == .weekly ? Lang.f("%@ {time|times}", number(n)) : Lang.f("%@ {step|steps}", number(n))
        }
    }

    static func progress(_ g: Goal, _ done: Double, _ of: Double?) -> String {
        guard let of else { return amount(g.unit, done) }
        let first = g.unit == .hours || g.unit == .money ? amount(g.unit, done) : number(done)
        return Lang.f("%@ of %@", first, amount(g.unit, of))
    }
}

/// The same circle on the first page and in today's column.
struct GoalCircle: View {
    @EnvironmentObject private var store: Store
    let goal: Goal
    let day: Int
    let onStart: (StartTarget) -> Void

    var body: some View {
        let over = goal.today > 0 && goal.wants == 0
        let subject = goal.subject.flatMap { UUID(uuidString: $0) }.flatMap { store.subject($0) }
        Button {
            if goal.inStudy, let subject {
                onStart(StartTarget(subject: subject))
            } else if let event = goal.turn(day) { store.sayGoal(event) }
        } label: {
            Image(systemName: over ? "checkmark.circle.fill" : goal.inStudy ? "play.circle" : "circle")
                .font(.title2).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .disabled(goal.inStudy && subject == nil)
        .accessibilityLabel(Text(goal.inStudy ? Lang.t("Start studying") : Lang.t(over ? "Mark not done" : "Mark done")))
        .accessibilityValue(Text(goal.name))
    }
}

struct TodayGoals: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var clock = MinuteClock.shared
    let onStart: (StartTarget) -> Void
    @State private var sheet: GoalSheet?

    var body: some View {
        Group {
            let today = GoalDay.number(ScheduleDates.stamp(clock.now))!
            let facts = store.goalFacts(settings)
            let goals = Goals(store.goalEvents, today: today, facts: facts, trial: true)
            let moved = goals.later.filter { $0.until == today + 1 && $0.sleeps.contains { $0.lowerBound == today } }
            // in the evening, one press takes everything that is still open
            let left = Calendar.current.component(.hour, from: clock.now) >= 20 ? goals.daily.filter { $0.wants > 0 } : []
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    NavigationLink { GoalsView(onStart: onStart) } label: {
                        HStack {
                            Text(GoalText.word("Today's goals", "أهداف اليوم")).font(.title3.weight(.semibold))
                            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("goalsButton")
                    Button { sheet = .new("") } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                        .accessibilityLabel(GoalText.new)
                }
                if goals.daily.isEmpty && moved.isEmpty {
                    Text(GoalText.word("No goal asks for anything today.", "ما عليك شيء من أهدافك اليوم."))
                        .font(.subheadline).foregroundStyle(.secondary).padding(.bottom, 12)
                }
                ForEach(goals.daily) { g in
                    Divider().padding(.leading, 50)
                    row(g, today)
                }
                if left.count > 1 {
                    HStack {
                        Text("What is left today can go to the other days.").font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        Button("Move them") { for g in left { store.sayGoal(g.skip(today)) } }.frame(minHeight: 44).accessibilityIdentifier("moveLeft")
                    }
                }
                ForEach(moved) { g in
                    HStack {
                        Text(g.name).foregroundStyle(.secondary)
                        Spacer()
                        Button("Undo") { store.sayGoal(g.event("wake", ["day": .date(today)])) }.frame(minHeight: 44)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .sheet(item: $sheet) { GoalSheetView(sheet: $0, goals: goals, facts: facts) }
        }
    }

    private func row(_ g: Goal, _ day: Int) -> some View {
        let over = g.today > 0 && g.wants == 0
        let amount = over ? g.today : g.wants
        let next = g.unit == .done ? g.steps.first { $0.done == nil } : nil
        return HStack(spacing: 6) {
            GoalCircle(goal: g, day: day, onStart: onStart)
            Button { sheet = .edit(g) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(g.name).strikethrough(over)
                    if !over, let next { Text(next.name).font(.footnote).foregroundStyle(.secondary) }
                    if !over && g.today > 0 && next == nil {
                        Text(String(format: GoalText.word("%@ done already", "خلصت %@"), GoalText.amount(g.unit, g.today)))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if !over && g.unit != .money && g.unit != .hours && amount * g.minutesEach >= 0.5 {
                        Text(Fmt.duration((amount * g.minutesEach).rounded() * 60)).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if g.unit != .done {
                Button { sheet = .amount(g, day) } label: {
                    Text(GoalText.amount(g.unit, amount)).font(.subheadline.monospacedDigit()).frame(minWidth: 44, minHeight: 44)
                }
                .disabled(g.inStudy)
            }
            if !over {
                Menu {
                    Button(GoalText.notToday) { store.sayGoal(g.skip(day)) }
                    Button("Edit") { sheet = .edit(g) }
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle()) }
                .accessibilityLabel(Text("More"))
            }
        }
        .accessibilityIdentifier("today-" + g.id)
    }
}

/// What came to your mind while you studied and could wait. Not there at all when nothing waits; one press ticks a line off, and it can be taken back until the page is left.
struct LaterCard: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var clock = MinuteClock.shared
    @State private var just: Set<String> = []

    var body: some View {
        let all = Thought.all(store.sittings, now: clock.now), done = Thought.done(settings.thoughtsDone)
        let rows = Array(all.filter { !done.contains($0.id) || just.contains($0.id) }.prefix(Thought.most))
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("Thoughts for later").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                ForEach(rows) { x in
                    let on = done.contains(x.id)
                    if x.id != rows.first?.id { Divider().padding(.leading, 50) }
                    Button {
                        if !on { just.insert(x.id) }
                        settings.thoughtsDone = Thought.ticked(all, done: settings.thoughtsDone, x.id, on: !on)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).frame(width: 44, height: 44)
                                .foregroundStyle(store.subject(x.subject).map { Palette.color($0.colorIndex) } ?? Color.accentColor)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(verbatim: x.text).foregroundStyle(on ? .secondary : .primary)
                                Text(verbatim: Calendar.current.isDate(x.at, inSameDayAs: clock.now) ? Lang.t("Today") : x.at.formatted(.dateTime.weekday(.wide).locale(Lang.locale)))
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("thought-" + x.id)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(CardBackground())
            .accessibilityIdentifier("thoughtsCard")
        }
    }
}

struct WeekGoals: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var clock = MinuteClock.shared
    let onStart: (StartTarget) -> Void

    var body: some View {
        Group {
            let facts = store.goalFacts(settings)
            let today = GoalDay.number(ScheduleDates.stamp(clock.now))!
            let goals = Goals(store.goalEvents, today: today, facts: facts, trial: true)
            let rows = goals.weekGoals(store.goalEvents, facts: facts)
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    NavigationLink { GoalsView(onStart: onStart) } label: {
                        HStack {
                            Text(GoalText.word("This week's goals", "أهداف الأسبوع")).font(.headline)
                            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ForEach(rows) { w in
                        Divider().padding(.leading, 32)
                        HStack(spacing: 10) {
                            Image(systemName: w.over ? "checkmark.circle.fill" : "circle").foregroundStyle(Color.accentColor).frame(width: 22)
                            Text(w.goal.name)
                            Spacer(minLength: 4)
                            Text(GoalText.progress(w.goal, w.done, w.of)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        .font(.subheadline).frame(minHeight: 44).accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 12)
                .accessibilityIdentifier("weekGoals")
            }
        }
    }
}
