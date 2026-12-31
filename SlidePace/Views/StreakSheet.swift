import SwiftUI

// The streak: how long it is, and what a day has to have to count for it. The rule holds on the laptop too.

extension StreakRule {
    /// "1h 30m", "20 slides", "1h 30m and 20 slides"
    var text: String {
        let a = Fmt.duration(seconds), b = Lang.f("%@ slides", Fmt.num(slides))
        switch kind {
        case .time: return a
        case .slides: return b
        case .both: return Lang.f("%@ and %@", a, b)
        case .either: return Lang.f("%@ or %@", a, b)
        }
    }
}

extension StreakDay {
    /// "45m more, and today counts."
    func text(_ rule: StreakRule) -> String {
        if done { return Lang.t("Today counts.") }
        let a = needsSeconds > 0 ? Fmt.duration(max(60, needsSeconds)) : nil, b = needsSlides > 0 ? Lang.f("%@ slides", Fmt.num(needsSlides)) : nil
        let both: String
        if let a, let b { both = Lang.f(rule.kind == .either ? "%@ or %@" : "%@ and %@", a, b) } else { both = a ?? b ?? "" }
        return Lang.f("%@ more, and today counts.", both)
    }
}

struct StreakSheet: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    /// How it stood when the sheet was opened, to say what another rule does to it.
    @State private var before: (days: Int, rule: StreakRule)?

    private var rule: StreakRule { settings.streakRule }
    private var minutes: Int { settings.streakMinutes }

    var body: some View {
        let now = Date(), rule = rule, days = store.streak(rule: rule, now: now), today = store.streakToday(rule: rule, now: now)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack(spacing: 20) {
                        StreakFlame(days: days, size: 62)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: Lang.f("%@ days", Fmt.num(days))).font(theme.numberFont(38)).accessibilityIdentifier("streakNow")
                            Text(verbatim: Lang.f("The longest so far: %@", Lang.f("%@ days", Fmt.num(store.longestRun(rule: rule))))).font(.subheadline).foregroundStyle(.secondary)
                            if let before, before.rule != rule, before.days != days {
                                Text(verbatim: Lang.f("With the rule before it was %@.", Fmt.num(before.days))).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: today.text(rule)).font(.headline).foregroundStyle(today.done ? Palette.under : .primary).accessibilityIdentifier("streakToday")
                            Spacer(minLength: 8)
                            Text(verbatim: Lang.line((rule.kind == .slides ? [] : ["\(Fmt.duration(today.seconds)) / \(Fmt.duration(rule.seconds))"]) + (rule.kind == .time ? [] : ["\(Fmt.num(today.slides)) / \(Lang.f("%@ slides", Fmt.num(rule.slides)))"])))
                                .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.08))
                                Capsule().fill(today.done ? Palette.under : theme.accent).frame(width: g.size.width * today.share)
                            }
                        }
                        .frame(height: 9)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        Text("A day counts when I have").font(.headline)
                        Picker("A day counts when I have", selection: $settings.streakKind) {
                            Text("Time").tag(StreakRule.Kind.time)
                            Text("Slides").tag(StreakRule.Kind.slides)
                            Text("Both").tag(StreakRule.Kind.both)
                            Text("One of the two").tag(StreakRule.Kind.either)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("streakKind")
                        if rule.kind != .slides { timeChoice }
                        if rule.kind != .time { slideChoice }
                    }
                    daysOff(rule, now: now)
                    weeks(rule, now: now)
                }
                .padding(24)
                .animation(.snappy(duration: 0.25), value: rule)
            }
            .navigationTitle(Text("Your streak")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.fontWeight(.semibold).accessibilityIdentifier("streakDone") } }
        }
        .onAppear { if before == nil { before = (store.streak(rule: rule), rule) } }
        .onDisappear { WidgetSync.publish(store: store, settings: settings) }
    }

    private var timeChoice: some View {
        let goal = settings.dailyGoalHours * 60
        return HStack(alignment: .center, spacing: 14) {
            FlowLayout(spacing: 8) {
                ForEach(Array(Set([15, 30, 60, 90, 120, 180, goal])).sorted(), id: \.self) { x in
                    PickChip(title: Fmt.duration(Double(x) * 60) + (x == goal ? Lang.comma + Lang.t("my goal") : ""), symbol: x == goal ? "target" : "clock", on: x == minutes, tint: theme.accent) { say(x) }
                        .accessibilityIdentifier("streak-\(x)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            stepper(Fmt.duration(Double(minutes) * 60), id: "streakMinutes", less: minutes > 5, more: minutes < 960,
                    minus: { say(minutes - (minutes > 60 ? 15 : 5)) }, plus: { say(minutes + (minutes >= 60 ? 15 : 5)) })
        }
    }
    private func say(_ m: Int) { settings.streakMinutes = max(5, min(960, m)) }

    private var slideChoice: some View {
        let n = settings.streakSlides
        return HStack(alignment: .center, spacing: 14) {
            FlowLayout(spacing: 8) {
                ForEach([10, 20, 30, 50, 80], id: \.self) { x in
                    PickChip(title: Lang.f("%@ slides", Fmt.num(x)), symbol: "rectangle.on.rectangle", on: x == n, tint: theme.accent) { settings.streakSlides = x }
                        .accessibilityIdentifier("streakSlides-\(x)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            stepper(Fmt.num(n), id: "streakSlides", less: n > 1, more: n < 500, minus: { settings.streakSlides = max(1, n - 5) }, plus: { settings.streakSlides = min(500, n == 1 ? 5 : n + 5) })
        }
    }

    private func stepper(_ value: String, id: String, less: Bool, more: Bool, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Button(action: minus) { RoundIcon(symbol: "minus", size: 38, fill: theme.accent.opacity(0.15), ink: theme.accent) }.buttonStyle(.borderless).disabled(!less)
                .accessibilityLabel(Text("Less")).accessibilityIdentifier("\(id)Minus")
            Text(verbatim: value).font(.system(size: 18, weight: .semibold).monospacedDigit()).lineLimit(1).frame(minWidth: 62).accessibilityIdentifier(id)
            Button(action: plus) { RoundIcon(symbol: "plus", size: 38, fill: theme.accent.opacity(0.15), ink: theme.accent) }.buttonStyle(.borderless).disabled(!more)
                .accessibilityLabel(Text("More")).accessibilityIdentifier("\(id)Plus")
        }
        .fixedSize()
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The days of the week he takes off. Two at most.
    private func daysOff(_ rule: StreakRule, now: Date) -> some View {
        let cal = AppCalendar.current, first = cal.dateInterval(of: .weekOfYear, for: now)!.start
        return VStack(alignment: .leading, spacing: 10) {
            Text("Days off in the week").font(.headline)
            FlowLayout(spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    let d = cal.date(byAdding: .day, value: i, to: first)!, w = cal.component(.weekday, from: d) - 1, on = rule.rest.contains(w)
                    PickChip(title: Heat.formatter("EEEE").string(from: d), symbol: "moon", on: on, tint: theme.accent) {
                        settings.streakRest = (on ? rule.rest.filter { $0 != w } : (rule.rest + [w]).sorted()).map(String.init).joined(separator: ",")
                    }
                    .disabled(!on && rule.rest.count >= 2)
                    .opacity(!on && rule.rest.count >= 2 ? 0.45 : 1)
                    .accessibilityIdentifier("streakRest-\(w)")
                }
            }
            Text("A day off never breaks the streak, and studying on it still counts. Two at most.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func weeks(_ rule: StreakRule, now: Date) -> some View {
        let cal = AppCalendar.current, first = cal.date(byAdding: .day, value: -35, to: cal.dateInterval(of: .weekOfYear, for: now)!.start)!, seconds = store.daySeconds()
        return VStack(alignment: .leading, spacing: 10) {
            Text("The last six weeks with this rule").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Text(verbatim: Heat.formatter("EEE").string(from: cal.date(byAdding: .day, value: i, to: first)!)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                ForEach(0..<42, id: \.self) { i in
                    let d = cal.date(byAdding: .day, value: i, to: first)!, ok = store.dayCounts(d, rule: rule), some = (seconds[d] ?? 0) >= 60
                    RoundedRectangle(cornerRadius: theme.pixel ? 0 : 9, style: .continuous)
                        .fill(ok ? Color.orange.opacity(0.24) : Color.primary.opacity(some ? 0.09 : 0.04))
                        .frame(height: 34)
                        .overlay {
                            if ok { Image(systemName: "flame.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(.orange) }
                            else if rule.isOff(d, calendar: cal) { Image(systemName: "moon").font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary) }
                            else { Text(verbatim: String(cal.component(.day, from: d))).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                        }
                        .overlay { if cal.isDateInToday(d) { RoundedRectangle(cornerRadius: theme.pixel ? 0 : 9, style: .continuous).stroke(Color.primary.opacity(0.5), lineWidth: 1.5) } }
                        .opacity(d > now ? 0.3 : 1)
                        .accessibilityElement()
                        .accessibilityLabel(Text(verbatim: "\(Heat.formatter("EEEdMMM").string(from: d)): \(Fmt.duration(seconds[d] ?? 0))"))
                }
            }
        }
    }
}
