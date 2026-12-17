import SwiftUI

// MARK: Achievement banner

/// The "Achievement Made!" banner: a dark pixel box that slides in at the top.
struct AchievementToast: View {
    let achievement: UnlockedAchievement
    var body: some View {
        let info = AchievementInfo.info(achievement.key)
        HStack(spacing: 16) {
            PixelArt(name: "PixelCap", size: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text("Achievement Made!")
                    .font(.custom("Silkscreen-Regular", size: 21))
                    .foregroundStyle(Color(red: 1, green: 1, blue: 0.33))
                Text(Lang.t(info?.title ?? achievement.key))
                    .font(.custom("Silkscreen-Regular", size: 18))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("achievementTitle")
                if let d = info?.detail {
                    Text(Lang.t(d)).font(.caption).foregroundStyle(.white.opacity(0.7))
                }
            }
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: 520)
        .background(PixelFrame())
        .environment(\.layoutDirection, Lang.direction)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("achievementBanner")
    }
}

/// Black outer line, grey inner line, near-black fill — like the reference image.
struct PixelFrame: View {
    var fill = Color(red: 0.17, green: 0.17, blue: 0.16)
    var body: some View {
        ZStack {
            Rectangle().fill(Color.black)
            Rectangle().fill(Color(white: 0.36)).padding(3)
            Rectangle().fill(fill).padding(6)
        }
        .clipShape(PixelCorners(step: 3))
    }
}

/// A rectangle with one-pixel-step notched corners.
struct PixelCorners: Shape {
    var step: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        let s = step
        p.move(to: CGPoint(x: r.minX + s, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.minY + s))
        p.closeSubpath()
        return p
    }
}

/// Shows queued achievements one at a time over any screen.
struct AchievementOverlay: ViewModifier {
    @ObservedObject var store: Store
    @State private var showing: UnlockedAchievement?
    @State private var hideTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let a = showing {
                    AchievementToast(achievement: a)
                        .padding(.top, 12)
                        .padding(.horizontal, 20)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .zIndex(10)
                }
            }
            .onChange(of: store.celebrations) { _, _ in showNextIfIdle() }
            .onAppear { showNextIfIdle() }
    }

    private func showNextIfIdle() {
        guard showing == nil, let next = store.celebrations.first else { return }
        store.celebrations.removeFirst()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { showing = next }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if AppSettings.shared.sound != .none && !LaunchOptions.isUITest { SoundPlayer.shared.play(.chime) }
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { dismiss() }
        }
    }

    private func dismiss() {
        withAnimation(.easeIn(duration: 0.25)) { showing = nil }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            showNextIfIdle()
        }
    }
}

extension View {
    func achievementBanners(_ store: Store) -> some View { modifier(AchievementOverlay(store: store)) }
}

// MARK: Achievements screen

struct AchievementsScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                let got = AchievementInfo.all.filter { store.hasAchievement($0.key) }.count
                HStack(spacing: 14) {
                    PixelArt(name: "PixelMedal", size: 60)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Lang.f("%@ of %@ unlocked", Fmt.num(got), Fmt.num(AchievementInfo.all.count)))
                            .font(theme.numberFont(26)).accessibilityIdentifier("achievementCount")
                        Text("Every one of these is earned by real study hours.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 14)], spacing: 14) {
                    ForEach(AchievementInfo.all) { info in tile(info) }
                }
            }
            .padding(20)
        }
        .background(theme.bg.ignoresSafeArea())
        .navigationTitle(Text("Achievements"))
    }

    private func tile(_ info: AchievementInfo) -> some View {
        let unlocked = store.achievements.filter { $0.key == info.key }
        let on = !unlocked.isEmpty
        return Card(tint: on ? theme.accent : nil) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? theme.accent.opacity(0.16) : Color.primary.opacity(0.06))
                    if let image = info.image {
                        PixelArt(name: image, size: 40)
                            .saturation(on ? 1 : 0)
                            .opacity(on ? 1 : 0.35)
                    } else {
                        Image(systemName: info.symbol).font(.system(size: 22, weight: .semibold)).foregroundStyle(on ? theme.accent : .secondary)
                    }
                    if !on {
                        Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                            .padding(4).background(Circle().fill(theme.cardColor)).offset(x: 20, y: 20)
                    }
                }
                .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(Lang.t(info.title)).font(.headline)
                    Text(Lang.t(info.detail)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    if let last = unlocked.last {
                        Text(unlocked.count > 1 ? Lang.f("%@ times · last %@", Fmt.num(unlocked.count), Heat.formatter("dMMMyyyy").string(from: last.date))
                             : Heat.formatter("dMMMyyyy").string(from: last.date))
                            .font(.caption2.weight(.semibold)).foregroundStyle(theme.accent)
                    }
                }
                Spacer(minLength: 0)
            }
            .opacity(on ? 1 : 0.7)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("achievement-\(info.key)")
    }
}

// MARK: Streak flame

/// The streak flame: grey with no streak, a flickering flame, and the fire cat from a 7-day streak.
struct StreakFlame: View {
    let days: Int
    var size: CGFloat = 34
    @State private var flicker = false

    var body: some View {
        let hot = days > 0
        Image(days >= 7 ? "FireCat" : "PixelFlame")
            .resizable()
            .interpolation(days >= 7 ? .medium : .none)
            .scaledToFit()
            .frame(width: size * (days >= 7 ? 1.3 : 1), height: size * (days >= 7 ? 1.3 : 1))
            .saturation(hot ? 1 : 0)
            .opacity(hot ? 1 : 0.4)
            .scaleEffect(hot && flicker ? 1.07 : 1, anchor: .bottom)
            .shadow(color: hot ? Color.orange.opacity(0.5) : .clear, radius: flicker ? 10 : 4)
            .onAppear {
                guard hot, !LaunchOptions.isUITest else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { flicker = true }
            }
            .accessibilityHidden(true)
    }
}

// MARK: Coffee

struct CoffeeCard: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var bump = false

    var body: some View {
        let today = store.coffeeCount()
        Card(tint: HeatmapScreen.coffeeColor) {
            HStack(spacing: 12) {
                PixelArt(name: "PixelCoffee", size: 52)
                    .scaleEffect(bump ? 1.15 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Coffee today").font(.caption.weight(.medium)).foregroundStyle(.secondary).textCase(.uppercase)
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
}

// MARK: Motivation

struct MotivationCard: View {
    @State private var offset = 0
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Image(systemName: "quote.opening")
                .font(.system(size: 26, weight: .black))
                .foregroundStyle(theme.accent)
            Text(Motivation.line(offset: offset))
                .font(.system(size: 21, weight: .heavy, design: .default))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .accessibilityIdentifier("motivationText")
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { offset += 1 }
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 15, weight: .bold))
                    .frame(width: 38, height: 38).background(Circle().fill(Color.white.opacity(0.12)))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Another one"))
            .accessibilityIdentifier("motivationNext")
        }
        .padding(20)
        .background(
            Group {
                if theme.pixel { PixelFrame() } else {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [Color(white: 0.09), Color(white: 0.16)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
            }
        )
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
                PixelArt(name: "PixelExam", size: 34)
                if let c = store.currentCommittee {
                    Text(c.name).font(.headline).foregroundStyle(.primary).accessibilityIdentifier("currentCommittee")
                    if let d = c.daysToExam() {
                        Text(d > 0 ? Lang.f("Exam in %@ days", Fmt.num(d)) : d == 0 ? Lang.t("Exam today") : Lang.t("Exam passed"))
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Capsule().fill((d <= 7 ? Palette.over : theme.accent).opacity(0.15)))
                            .foregroundStyle(d <= 7 ? Palette.over : theme.accent)
                            .accessibilityIdentifier("examCountdown")
                    }
                } else {
                    Text("Set your committee").font(.headline).foregroundStyle(.primary)
                    Text("Track hours per exam block").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Text("Plan").font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(CardBackground(radius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("committeeBar")
    }
}

// MARK: Challenges

struct DailyChallengeCard: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    var onStartLesson: (PlannedLesson) -> Void

    var body: some View {
        let challenge = store.todaysChallenge()
        Card(tint: .orange) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    HStack(spacing: 8) {
                        PixelArt(name: "PixelAlarm", size: 28)
                        Text("Today's challenge").font(.headline).foregroundStyle(.primary)
                    }
                    Spacer()
                    if let c = challenge, store.isComplete(c) {
                        Label("Done", systemImage: "checkmark.seal.fill").font(.subheadline.weight(.bold)).foregroundStyle(Palette.under)
                            .accessibilityIdentifier("challengeDone")
                    }
                }
                HStack(spacing: 10) {
                    PixelArt(name: "PixelHourglass", size: 30)
                    Text("Hours I have today").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button { change(-0.5) } label: { stepIcon("minus") }.buttonStyle(.borderless)
                        .disabled(settings.plannedHoursToday <= 0.5)
                        .accessibilityLabel(Text("Fewer hours")).accessibilityIdentifier("hoursMinus")
                    Text(String(format: "%.1f", settings.plannedHoursToday) + Lang.t("unit.hours"))
                        .font(theme.numberFont(20)).frame(minWidth: 58)
                        .accessibilityIdentifier("hoursToday")
                    Button { change(0.5) } label: { stepIcon("plus") }.buttonStyle(.borderless)
                        .disabled(settings.plannedHoursToday >= 16)
                        .accessibilityLabel(Text("More hours")).accessibilityIdentifier("hoursPlus")
                }
                .environment(\.layoutDirection, Lang.direction)
                if let c = challenge {
                    let lessons = c.lessonIDs.compactMap { store.lesson($0) }.filter { !$0.dropped }
                    if lessons.isEmpty {
                        let today = store.seconds(in: StatsRange.today.interval())
                        Text(store.currentCommittee == nil
                             ? Lang.f("Study %@ today. Add your lessons in Plan and the app picks them for you.", Fmt.duration(c.hours * 3600))
                             : Lang.f("Study %@ today. Add the PDFs left in Plan and the app picks them for you.", Fmt.duration(c.hours * 3600)))
                            .font(.subheadline)
                        ProgressView(value: min(1, today / max(1, c.hours * 3600))).tint(.orange)
                    } else {
                        Text(lessons.count == 1 ? Lang.t("Finish this today:") : Lang.f("Finish these %@ today:", Fmt.num(lessons.count)))
                            .font(.subheadline.weight(.semibold))
                        ForEach(lessons) { p in lessonRow(p) }
                    }
                }
            }
        }
        .onAppear { ensure() }
        .onChange(of: store.lessons.count) { _, _ in ensure() }
        .onChange(of: store.currentCommitteeID) { _, _ in
            store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dailyChallenge")
    }

    /// Makes today's challenge, and remakes it when it has no lessons yet but the plan now has some.
    private func ensure() {
        let open = store.lessons.contains { $0.committeeID == store.currentCommitteeID && !$0.isDone && !$0.dropped }
        if let c = store.todaysChallenge(), !(c.lessonIDs.isEmpty && open) { return }
        store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
    }

    private func change(_ d: Double) {
        settings.plannedHoursToday = min(16, max(0.5, settings.plannedHoursToday + d))
        store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
    }

    private func stepIcon(_ s: String) -> some View {
        Image(systemName: s).font(.system(size: 13, weight: .bold)).frame(width: 32, height: 32)
            .background(Circle().fill(Color.orange.opacity(0.15))).foregroundStyle(.orange)
    }

    private func lessonRow(_ p: PlannedLesson) -> some View {
        let e = store.estimate(for: p, defaultHours: settings.defaultLessonHours)
        let subject = store.subject(p.subjectID)
        return HStack(spacing: 10) {
            Button { store.setLessonDone(p.id, done: !p.isDone) } label: {
                Image(systemName: p.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22)).foregroundStyle(p.isDone ? Palette.under : .secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(Lang.t(p.isDone ? "Mark not done" : "Mark done")))
            .accessibilityIdentifier("challengeCheck-\(p.name)")
            VStack(alignment: .leading, spacing: 1) {
                Text(p.name).font(.subheadline.weight(.semibold)).strikethrough(p.isDone).lineLimit(1)
                Text("\(subject?.name ?? "") · " + (p.isDone ? Lang.t("Done") : e.leftText))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !p.isDone, subject != nil {
                Button { onStartLesson(p) } label: {
                    Image(systemName: "play.fill").font(.system(size: 12, weight: .bold)).frame(width: 32, height: 32)
                        .background(Circle().fill(subject?.color ?? .orange)).foregroundStyle(.white)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Start"))
                .accessibilityIdentifier("challengeStart-\(p.name)")
            }
        }
    }
}

struct WeeklyChallengeCard: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        let done = store.weekSeconds()
        let goal = Double(max(1, settings.weeklyGoalHours)) * 3600
        let p = min(1, done / goal)
        let cal = AppCalendar.current
        let week = cal.dateInterval(of: .weekOfYear, for: Date())!
        let daysLeft = max(1, cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: week.end).day ?? 1)
        Card(tint: theme.accent) {
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.08), lineWidth: 10)
                    Circle().trim(from: 0, to: p)
                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 10, lineCap: theme.pixel ? .butt : .round))
                        .rotationEffect(.degrees(-90))
                    PixelArt(name: p >= 1 ? "PixelTree" : "PixelSprout", size: p >= 1 ? 50 : 22 + 22 * p)
                }
                .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Weekly challenge").font(.headline)
                        Spacer()
                        Text(verbatim: "\(Int((p * 100).rounded()))%").font(theme.numberFont(18)).foregroundStyle(theme.accent)
                            .accessibilityIdentifier("weekPercent")
                    }
                    Text(Lang.f("%@ of %@ this week", Fmt.duration(done), Fmt.duration(goal))).font(.subheadline)
                        .accessibilityIdentifier("weekProgress")
                    if done >= goal {
                        Text("Week conquered. Anything more is a bonus.").font(.caption.weight(.semibold)).foregroundStyle(Palette.under)
                    } else {
                        Text(Lang.f("%@ a day to make it", Fmt.duration((goal - done) / Double(daysLeft))))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Stepper(value: $settings.weeklyGoalHours, in: 1...100) {
                        Text(Lang.f("Goal: %@", Fmt.duration(goal))).font(.caption.weight(.semibold))
                    }
                    .accessibilityIdentifier("weeklyGoalStepper")
                }
            }
        }
        .onChange(of: settings.weeklyGoalHours) { _, _ in store.evaluateAchievements(announce: true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("weeklyChallenge")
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
                    PixelArt(name: "PixelMedal", size: 28)
                    Text("Special challenges").font(.headline)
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
            PixelArt(name: g.image ?? "PixelMedal", size: 40)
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
                    PixelArt(name: "PixelCoffee", size: 34)
                    Text("Coffee and your studying").font(.headline)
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
                            PixelArt(name: "PixelMoon", size: 22)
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
            PixelArt(name: s.id == "night" || s.id == "evening" ? "PixelMoon" : "PixelSun", size: 20)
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
