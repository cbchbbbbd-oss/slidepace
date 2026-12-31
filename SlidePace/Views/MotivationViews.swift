import SwiftUI

// MARK: Coffee

struct CoffeeCard: View {
    /// Takes the height it is given.
    var fills = false
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var bump = false
    @State private var room: CGFloat = 0

    var body: some View {
        Card(tint: HeatmapScreen.coffeeColor, fills: fills) {
            VStack(spacing: 16) {
                head
                // with much room under it the card shows five weeks of cups instead of standing empty; the page does not count them as its height
                if fills, room > 240 { CoffeeWeeks().frame(minHeight: 0, idealHeight: 0, maxHeight: 320) }
            }
            .frame(maxHeight: fills ? .infinity : nil, alignment: room > 240 ? .top : .center)
        }
        .background(GeometryReader { g in Color.clear.onAppear { room = g.size.height }.onChange(of: g.size.height) { _, h in room = h } })
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coffeeCard")
    }

    private var head: some View {
        let today = store.coffeeCount()
        return HStack(spacing: 12) {
            ArtIcon(name: "coffee", size: 52)
                .scaleEffect(bump ? 1.15 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("Coffee today").font(.subheadline).foregroundStyle(.secondary)
                Text(Fmt.num(today)).font(theme.numberFont(30)).accessibilityIdentifier("coffeeToday")
            }
            Spacer(minLength: 0)
            Button { store.undoCoffee() } label: {
                Image(systemName: "minus").font(.system(size: 14, weight: .bold)).frame(width: 36, height: 36)
                    .background(Circle().fill(Color.primary.opacity(0.07)))
            }
            .buttonStyle(.borderless)
            .disabled(today == 0)
            .accessibilityLabel(Text("Remove a cup"))
            .accessibilityIdentifier("coffeeMinus")
            Button {
                store.addCoffee()
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { bump = true }
                withAnimation(.spring(response: 0.3).delay(0.18)) { bump = false }
            } label: {
                Image(systemName: "plus").font(.system(size: 16, weight: .bold)).frame(width: 44, height: 44)
                    .background(Circle().fill(HeatmapScreen.coffeeColor))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Add a cup"))
            .accessibilityIdentifier("coffeePlus")
        }
    }
}

/// The cups of this week and the four before it, a square for every day.
private struct CoffeeWeeks: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let cal = AppCalendar.current, now = Date(), today = cal.startOfDay(for: now)
        let first = cal.date(byAdding: .day, value: -28, to: cal.dateInterval(of: .weekOfYear, for: now)?.start ?? today) ?? today
        let days = (0..<35).compactMap { cal.date(byAdding: .day, value: $0, to: first) }.map { cal.startOfDay(for: $0) }
        let cups = store.coffeeByDay(), top = max(3, days.map { cups[$0] ?? 0 }.max() ?? 0)
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(days.prefix(7), id: \.self) { d in
                    Text(verbatim: Heat.formatter("EEE").string(from: d)).font(.caption2).foregroundStyle(.tertiary).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<5, id: \.self) { w in
                HStack(spacing: 6) {
                    ForEach(days.dropFirst(w * 7).prefix(7), id: \.self) { d in square(cups[d] ?? 0, top: top, today: d == today, far: d > today) }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func square(_ n: Int, top: Int, today: Bool, far: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let fill: Color = n > 0 ? HeatmapScreen.coffeeColor.opacity(0.35 + 0.65 * Double(n) / Double(top)) : Color.primary.opacity(0.06)
        return shape.fill(fill)
            .overlay { if today { shape.strokeBorder(Color.secondary, lineWidth: 1.5) } }
            .overlay { if n > 0 { Text(Fmt.num(n)).font(.caption.weight(.semibold).monospacedDigit()) } }
            .opacity(far ? 0.4 : 1)
    }
}

// MARK: Motivation

struct MotivationCard: View {
    @State private var offset = 0
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(Motivation.line(offset: offset))
                .font(theme.pixel ? .system(size: 19, weight: .heavy) : .system(size: 22, weight: .semibold, design: .serif).italic())
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .accessibilityIdentifier("motivationText")
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { offset += 1 }
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 14, weight: .bold))
                    .frame(width: 36, height: 30)
                    .foregroundStyle(theme.accent)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Another one"))
            .accessibilityIdentifier("motivationNext")
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("motivationCard")
    }
}

// MARK: Committee bar

struct CommitteeBar: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationLink { PlanScreen() } label: {
            HStack(spacing: 12) {
                ArtIcon(name: "exam", size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    if let c = store.currentCommittee {
                        Text(c.name).font(theme.titleFont(20)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7).accessibilityIdentifier("currentCommittee")
                        if let d = c.daysToExam() {
                            Text(d > 1 ? Lang.f("Exam in %@ days", Fmt.num(d)) : d == 1 ? Lang.t("Exam tomorrow") : d == 0 ? Lang.t("Exam today") : Lang.t("Exam passed"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(d <= 7 && d >= 0 ? Palette.over : theme.accent)
                                .lineLimit(1)
                                .accessibilityIdentifier("examCountdown")
                        }
                    } else {
                        Text("Set your committee").font(theme.titleFont(19)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
                        Text("Track hours per exam block").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("committeeBar")
    }
}

// MARK: Challenges

extension Quest {
    /// How far he is: "2 of 4", "1h 20m of 3h".
    func standing(_ value: Double) -> String {
        if kind == .beatSelf { return Lang.f("%@ left", Fmt.duration(max(1, Double(target) - value) * 60)) }
        if isTime { return Lang.f("%@ of %@", Fmt.duration(value * 60), Fmt.duration(Double(target) * 60)) }
        return Lang.f("%@ of %@", Fmt.num(min(Int(value), target)), Fmt.num(target))
    }
}

extension Store {
    func questRows(_ c: DailyChallenge) -> [(q: Quest, value: Double, done: Bool)] {
        (c.quests ?? []).map { q in
            let v = progress(q, in: c)
            return (q, v, v >= Double(q.target) || hasAchievement(q.recordKey(in: c), detail: c.firstDay))
        }
    }
}

private struct QuestHeading: View {
    @Environment(\.theme) private var theme
    let day: Bool
    let done: Int
    let total: Int
    @Binding var folded: Bool

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) { folded.toggle() }
        } label: {
            HStack(spacing: 8) {
                Text(day ? "Daily challenges" : "Weekly challenges").font(theme.titleFont(17)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if total > 0 {
                    Text(done == total ? Lang.t("Done") : Lang.f("%@ of %@ done", Fmt.num(done), Fmt.num(total)))
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        .accessibilityIdentifier(day ? "questCount" : "weekCount")
                }
                Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(folded ? 0 : 180))
            }
            .padding(.vertical, 14).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(day ? "foldQuests" : "foldWeek")
    }
}

private struct QuestRow: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    let q: Quest
    let challenge: DailyChallenge
    let value: Double
    let done: Bool
    let onStart: (StartTarget) -> Void
    var lessonsOpen = false
    var toggle: (() -> Void)? = nil

    private var standing: String { q.standing(value) }

    var body: some View {
        let share = min(1, max(0, value / Double(max(1, q.target))))
        let main = q.kind == .lessons || (q.kind == .hours && challenge.lessonIDs.isEmpty)
        HStack(spacing: 10) {
            if done {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 23)).foregroundStyle(Palette.under)
                    .accessibilityLabel(Text("Done")).accessibilityIdentifier(main ? "challengeDone" : "questDone-\(q.id)")
            } else {
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.10), lineWidth: 2.5)
                    Circle().trim(from: 0, to: share).stroke(theme.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90))
                }
                .frame(width: 23, height: 23).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(q.title(in: store, challenge: challenge)).font(theme.titleFont(16)).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true).strikethrough(done, color: .secondary)
                if !done {
                    if q.kind == .beatSelf {
                        Text(Lang.f("Against %@, you have %@", Fmt.duration(Double(q.target - 1) * 60), Fmt.duration(value * 60)))
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        ProgressView(value: share).tint(theme.accent).accessibilityHidden(true)
                    } else {
                        Text(q.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 0)
            if !done {
                if q.kind != .countdown {
                    Text(standing).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.8)
                }
                action
            }
        }
        .padding(.vertical, 10)
        .animation(.snappy, value: share)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(q.recordKey(in: challenge).replacingOccurrences(of: ":", with: "-"))
    }

    @ViewBuilder private var action: some View {
        switch q.kind {
        case .lessons:
            Button { toggle?() } label: { RoundIcon(symbol: lessonsOpen ? "chevron.up" : "chevron.down", size: 32) }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(lessonsOpen ? "Hide the lectures" : "Show the lectures"))
                .accessibilityIdentifier("questLessons")
        case .wins, .pile, .same, .finish: EmptyView()
        default:
            Button(action: start) { RoundIcon(symbol: "play.fill", size: 32, fill: theme.accent, ink: theme.onAccent) }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Start studying"))
                .accessibilityIdentifier("questStart-\(q.id)")
        }
    }

    private func start() {
        switch q.kind {
        case .countdown, .stretch, .stretches:
            QuickStart.shared.countdown(minutes: ((q.each ?? q.target) + 4) / 5 * 5)
        case .read: LibraryBell.shared.open = ""
        default:
            let subject = q.of.flatMap { store.subject($0) } ?? store.generalSubject()
            onStart(StartTarget(subject: subject))
        }
    }
}

/// The day's challenges and a crown for every day you win them all.
struct ChallengesPanel: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    var onStartLesson: (PlannedLesson) -> Void
    let onStart: (StartTarget) -> Void
    @AppStorage("foldQuests") private var folded = false
    /// 0 = not decided yet, 1 = open, 2 = closed
    @AppStorage("challengeLessons") private var lessonsFold = 0
    static let gold = Color(red: 0.93, green: 0.66, blue: 0.12)

    var body: some View {
        let c = store.todaysChallenge()
        let rows = c.map { store.questRows($0) } ?? []
        Card(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                QuestHeading(day: true, done: rows.filter(\.done).count, total: rows.count, folded: $folded)
                    .padding(.horizontal, 20)
                if !folded {
                    if let c, !rows.isEmpty {
                        ForEach(rows, id: \.q.id) { row in
                            Divider().opacity(0.7)
                            QuestRow(q: row.q, challenge: c, value: row.value, done: row.done, onStart: onStart, lessonsOpen: lessonsOpen) {
                                withAnimation(.snappy(duration: 0.25)) { lessonsFold = lessonsOpen ? 2 : 1 }
                            }
                            .padding(.horizontal, 20)
                            if row.q.kind == .lessons, !row.done, lessonsOpen { lessons(c) }
                        }
                    }
                    Divider().opacity(0.7)
                    hours
                    if rows.isEmpty {
                        Button("Give me today", action: make).buttonStyle(.bordered).frame(maxWidth: .infinity)
                            .padding(.bottom, 12).accessibilityIdentifier("makeChallenge")
                    } else {
                        Divider().opacity(0.7)
                        week
                    }
                }
            }
        }
        .onAppear { ensure() }
        .onChange(of: AppSettings.dayStamp()) { _, _ in ensure() }
        .onChange(of: store.lessons.count) { _, _ in ensure() }
        .onChange(of: store.sessions.isEmpty) { _, _ in ensure() }
        .onChange(of: store.currentCommitteeID) { _, _ in make() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dailyChallenge")
    }

    private var available: Double { settings.plannedOverride ?? store.leastHours(settings: settings) }

    private var hours: some View {
        HStack(spacing: 10) {
            Text(store.todaysChallenge()?.quests?.isEmpty == false ? "Hours I have today" : "Say how many hours you have, and the day gets its challenges.").font(.subheadline).foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Button { change(-0.5) } label: { stepIcon("minus") }.buttonStyle(.borderless)
                .disabled(available <= 0.5)
                .accessibilityLabel(Text("Fewer hours")).accessibilityIdentifier("hoursMinus")
            Text(String(format: "%.1f", available) + Lang.t("unit.hours"))
                .font(theme.numberFont(19)).frame(minWidth: 56)
                .accessibilityIdentifier("hoursToday")
            Button { change(0.5) } label: { stepIcon("plus") }.buttonStyle(.borderless)
                .disabled(available >= 16)
                .accessibilityLabel(Text("More hours")).accessibilityIdentifier("hoursPlus")
        }
        .padding(.horizontal, 20).padding(.vertical, 10)
    }

    /// The last seven days: a ring that fills with the day's challenges, and a crown when all were won.
    private var week: some View {
        let days = store.questWeek()
        return HStack(spacing: 0) {
            ForEach(days, id: \.day) { d in
                let today = AppCalendar.current.isDateInToday(d.day)
                VStack(spacing: 5) {
                    ZStack {
                        Circle().stroke(Color.primary.opacity(0.10), lineWidth: 3.5)
                        Circle().trim(from: 0, to: d.share).stroke(d.conquered ? Self.gold : theme.accent, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
                        if d.conquered { Image(systemName: "crown.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Self.gold) }
                    }
                    .frame(width: 30, height: 30)
                    Text(verbatim: Heat.formatter("EEE").string(from: d.day)).font(.caption.weight(today ? .bold : .regular)).foregroundStyle(today ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Lang.f("%@ crowns in the last 7 days", Fmt.num(days.filter(\.conquered).count))))
        .accessibilityIdentifier("questWeek")
    }

    // MARK: Lectures

    private var lessonsOpen: Bool {
        // the timetable next to it already lists the day's lectures
        lessonsFold == 0 ? !(settings.scheduleOn && store.lessons.contains { $0.day == AppSettings.dayStamp() && $0.committeeID == store.currentCommitteeID && $0.counts }) : lessonsFold == 1
    }

    private func lessons(_ c: DailyChallenge) -> some View {
        VStack(spacing: 10) {
            ForEach(c.lessonIDs.compactMap { store.lesson($0) }.filter(\.counts)) { p in lessonRow(p) }
        }
        .padding(.leading, 26).padding(.trailing, 16).padding(.top, 2).padding(.bottom, 14)
    }

    private func lessonRow(_ p: PlannedLesson) -> some View {
        let e = store.estimate(for: p, defaultHours: settings.defaultLessonHours)
        let subject = store.subject(p.subjectID)
        return HStack(spacing: 12) {
            Button { store.setLessonDone(p.id, done: !p.isDone) } label: {
                Image(systemName: p.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 23)).foregroundStyle(p.isDone ? Palette.under : .secondary)
                    .frame(width: 32, height: 34).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(Lang.t(p.isDone ? "Mark not done" : "Mark done")))
            .accessibilityIdentifier("challengeCheck-\(p.name)")
            VStack(alignment: .leading, spacing: 1) {
                Text(p.name).font(.subheadline.weight(.semibold)).strikethrough(p.isDone).lineLimit(1)
                Text(verbatim: Lang.line([subject?.name ?? "", p.isDone ? Lang.t("Done") : e.leftText].filter { !$0.isEmpty }))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if !p.isDone, subject != nil {
                Button { onStartLesson(p) } label: { RoundIcon(symbol: "play.fill", size: 34, fill: subject?.color ?? theme.accent, ink: .white) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("Start"))
                    .accessibilityIdentifier("challengeStart-\(p.name)")
            }
        }
    }

    // MARK: Making the day's challenges

    /// Makes today's challenges, and remakes them when there were no lectures yet but the plan now has some.
    private func ensure() {
        let today = AppSettings.dayStamp()
        guard !store.sessions.isEmpty || !store.lessons.isEmpty else { return }
        let open = store.currentCommitteeID != nil && store.lessons.contains { $0.committeeID == store.currentCommitteeID && !$0.isDone && $0.counts && ($0.day ?? today) <= today }
        if let c = store.todaysChallenge(), let quests = c.quests, !quests.isEmpty,
           !(c.lessonIDs.isEmpty && open && !quests.contains { $0.kind == .lessons }) { return }
        make()
    }

    private func make() {
        store.makeDailyChallenge(hours: available, defaultHours: settings.defaultLessonHours)
    }

    private func change(_ d: Double) {
        settings.plannedHoursToday = min(16, max(0.5, available + d))
        make()
    }

    private func stepIcon(_ s: String) -> some View { RoundIcon(symbol: s, size: 34, fill: theme.accent.opacity(0.15), ink: theme.accent) }
}

struct WeeklyChallengeCard: View {
    var fills = false
    let onStart: (StartTarget) -> Void
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @State private var asked: Int?
    @AppStorage("foldWeek") private var folded = false

    var body: some View {
        let c = store.challenge(.week)
        let fixed = (c?.hours ?? 0) > 0
        let hours = fixed ? Int(c?.hours ?? 0) : asked ?? min(100, max(5, settings.weeklyGoalHours))
        let label = Fmt.duration(Double(hours) * 3600)
        Card(fills: fills) {
            VStack(alignment: .leading, spacing: 14) {
                header(hours: hours, label: label, fixed: fixed)
                if !fixed {
                    Divider()
                    choose(hours: hours, label: label)
                }
                challenges(c, month: store.challenge(.month))
            }
        }
        .onChange(of: settings.weeklyGoalHours) { _, _ in
            asked = nil
            store.evaluateAchievements(announce: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("weeklyChallenge")
    }

    private func header(hours: Int, label: String, fixed: Bool) -> some View {
        let done = store.weekAwardSeconds(), goal = Double(hours) * 3600
        let share = min(1, done / goal)
        let cal = AppCalendar.current, end = QuestSpan.week.range(at: Date()).end
        let days = max(1, cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: end).day ?? 1)
        let last = Heat.formatter("EEEE").string(from: cal.date(byAdding: .day, value: -1, to: end)!)
        return HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.08), lineWidth: 7)
                Circle().trim(from: 0, to: share)
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 7, lineCap: theme.pixel ? .butt : .round))
                    .rotationEffect(.degrees(-90))
                Text(verbatim: "\(Int(share * 100))%").font(theme.numberFont(16)).accessibilityIdentifier("weekPercent")
            }
            .frame(width: 72, height: 72).animation(.snappy, value: share)
            VStack(alignment: .leading, spacing: 4) {
                Text("This week's goals").font(theme.titleFont(19))
                Text(Lang.f("%@ of %@ studied", Fmt.duration(done), Fmt.duration(goal))).font(.subheadline.monospacedDigit())
                    .accessibilityIdentifier("weekProgress")
                Text(done >= goal ? Lang.t("Done") : Lang.f("%@ a day to make it", Fmt.duration((goal - done) / Double(days))))
                    .font(.caption).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if fixed {
                Label(label, systemImage: "lock.fill").font(.caption.bold().monospacedDigit())
                    .padding(7).background(theme.accent.opacity(0.12), in: Capsule())
                    .help(Lang.f("Fixed until %@", last))
                    .accessibilityHint(Text(Lang.f("Fixed until %@", last))).accessibilityIdentifier("weekFixed")
            }
        }
    }

    private func choose(hours: Int, label: String) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Stepper {
                HStack {
                    Text("How many hours this week?")
                    Spacer(minLength: 0)
                    Text(label).font(theme.numberFont(17))
                }
            } onIncrement: {
                asked = min(100, hours + 5)
            } onDecrement: {
                asked = max(5, hours - 5)
            }
            .accessibilityIdentifier("weeklyGoal")
            Button {
                withAnimation(.snappy) {
                    settings.weeklyGoalHours = hours
                    store.fixWeek(hours: Double(hours))
                    asked = nil
                }
            } label: {
                Text(Lang.f("Fix %@ for this week", label)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(theme.accent).accessibilityIdentifier("weekFix")
            Text("It stands until the week is over, and brings the challenges that go with it.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func challenges(_ c: DailyChallenge?, month: DailyChallenge?) -> some View {
        let rows = c.map { store.questRows($0) } ?? []
        let duel = month.flatMap { store.questRows($0).first { $0.q.kind == .beatSelf } }
        if !rows.isEmpty || duel != nil {
            VStack(alignment: .leading, spacing: 0) {
                Divider()
                QuestHeading(day: false, done: rows.filter(\.done).count, total: rows.count, folded: $folded)
                if !folded {
                    if let c {
                        ForEach(rows, id: \.q.id) { row in
                            Divider().opacity(0.7)
                            QuestRow(q: row.q, challenge: c, value: row.value, done: row.done, onStart: onStart)
                        }
                    }
                    if let month, let duel {
                        Divider().opacity(0.7)
                        QuestRow(q: duel.q, challenge: month, value: duel.value, done: duel.done, onStart: onStart)
                    }
                    if store.canAskMore() {
                        Button {
                            withAnimation(.snappy) { _ = store.oneMore() }
                        } label: {
                            Label("One more challenge", systemImage: "plus").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(theme.accent).padding(.top, 8).accessibilityIdentifier("weekMore")
                    }
                }
            }
        }
    }
}

// MARK: Challenges that came in a content pack

struct SpecialChallengesCard: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var content = ContentStore.shared
    @Environment(\.theme) private var theme

    var body: some View {
        Card(tint: .purple) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    ArtIcon(name: "medal", size: 28)
                    Text("Special challenges").font(theme.titleFont(20))
                }
                ForEach(content.activeChallenges()) { g in row(g) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("specialChallenges")
    }

    private func row(_ g: ContentPack.Goal) -> some View {
        let value = store.progress(g)
        let done = value >= g.target
        return HStack(spacing: 12) {
            ArtIcon(name: g.image ?? "medal", size: 40)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(g.localizedTitle).font(.subheadline.weight(.semibold))
                    Spacer()
                    if done {
                        Label("Done", systemImage: "checkmark.seal.fill").font(.caption.weight(.bold)).foregroundStyle(Palette.under)
                    } else {
                        Text(verbatim: "\(Store.short(value)) / \(Store.short(g.target))").font(theme.numberFont(14))
                    }
                }
                if !g.localizedDetail.isEmpty { Text(g.localizedDetail).font(.caption).foregroundStyle(.secondary) }
                ProgressView(value: min(1, value / g.target)).tint(done ? Palette.under : .purple)
                if let to = g.to { Text(Lang.f("Ends %@", to)).font(.caption2).foregroundStyle(.tertiary) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("special-\(g.id)")
    }
}

// MARK: Coffee and study

struct CoffeeInsightCard: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var insight: CoffeeInsight?
    @State private var loaded = false

    var body: some View {
        Card(tint: HeatmapScreen.coffeeColor) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ArtIcon(name: "coffee", size: 34)
                    Text("Coffee and your studying").font(theme.titleFont(20))
                }
                if let i = insight {
                    headline(i)
                    HStack(alignment: .top, spacing: 12) {
                        Metric(title: "After a coffee", value: Fmt.duration(i.after), id: "coffeeAfter")
                        Metric(title: "Same time, no coffee", value: i.baseline.map { Fmt.duration($0) } ?? "–")
                        Metric(title: "Cups looked at", value: Fmt.num(i.cups))
                    }
                    ForEach(i.slots) { s in slotRow(s) }
                    if let late = i.lateKeepsGoing, i.lateCups >= 2 {
                        HStack(spacing: 8) {
                            ArtIcon(name: "moon", size: 22)
                            Text(Lang.f("After a coffee from 9 pm, you kept studying for about %@.", Fmt.duration(late)))
                                .font(.subheadline)
                        }
                    }
                    Text("Study in the 3 hours after each cup, compared with the same hours on days without coffee.")
                        .font(.caption).foregroundStyle(.secondary)
                } else if loaded {
                    Text(Lang.f("Log at least %@ coffees and keep studying; then this shows whether coffee helps you study more.", Fmt.num(CoffeeInsight.minimumCups)))
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("coffeeInsightEmpty")
                } else {
                    ProgressView()
                }
            }
        }
        .task(id: store.coffee.count + store.sessions.count) {
            insight = store.coffeeInsight()
            loaded = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coffeeInsight")
    }

    @ViewBuilder private func headline(_ i: CoffeeInsight) -> some View {
        if let c = i.change {
            let pct = Int((abs(c) * 100).rounded())
            Text(c >= 0.05 ? Lang.f("You study %@%% more after a coffee.", Fmt.num(pct))
                 : c <= -0.05 ? Lang.f("You study %@%% less after a coffee.", Fmt.num(pct))
                 : Lang.t("Coffee doesn't change how much you study."))
                .font(.title3.weight(.bold))
                .foregroundStyle(c >= 0.05 ? Palette.under : c <= -0.05 ? Palette.over : .primary)
                .accessibilityIdentifier("coffeeHeadline")
            if let best = i.best, (best.change ?? 0) > 0.05 {
                Text(Lang.f("Best time for coffee: %@.", slotTitle(best.id))).font(.subheadline.weight(.semibold))
            }
        } else {
            Text("No coffee-free days to compare with yet.").font(.subheadline)
        }
    }

    private func slotTitle(_ id: String) -> String {
        switch id {
        case "morning": return Lang.t("morning")
        case "afternoon": return Lang.t("afternoon")
        case "evening": return Lang.t("evening")
        default: return Lang.t("night")
        }
    }

    private func slotRow(_ s: CoffeeInsight.Slot) -> some View {
        HStack(spacing: 10) {
            ArtIcon(name: s.id == "night" || s.id == "evening" ? "moon" : "sun", size: 20)
            Text(slotTitle(s.id).localizedCapitalized).font(.subheadline.weight(.medium)).frame(width: 90, alignment: .leading)
            Text(Lang.f("%@ cups", Fmt.num(s.cups))).font(.caption).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
            Text(Fmt.duration(s.after)).font(.subheadline.monospacedDigit())
            Spacer()
            if let c = s.change {
                Text(verbatim: (c >= 0 ? "+" : "−") + "\(Int((abs(c) * 100).rounded()))%")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(c >= 0 ? Palette.under : Palette.over)
            }
        }
    }
}
