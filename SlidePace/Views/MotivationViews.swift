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
                Text(achievement.key.hasPrefix(Quest.prefix) ? "Challenge complete!" : "Achievement Made!")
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
                if let a = showing, ["quest-day", "quest-7"].contains(a.key) {
                    Burst(colors: [ChallengesPanel.gold, .orange, .pink, .cyan, .white]).ignoresSafeArea()
                }
            }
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
        .background(WorldBackdrop(style: .quiet))
        .navigationTitle(Text("Achievements"))
    }

    private func tile(_ info: AchievementInfo) -> some View {
        let unlocked = store.achievements.filter { $0.key == info.key }
        let on = !unlocked.isEmpty
        return Card {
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
                    Text(Lang.t(info.title)).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                    Text(Lang.t(info.detail)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    if let last = unlocked.last {
                        Text(unlocked.count > 1 ? Lang.f("%@ times · last %@", Fmt.num(unlocked.count), Heat.formatter("dMMMyyyy").string(from: last.date))
                             : Heat.formatter("dMMMyyyy").string(from: last.date))
                            .font(.caption2.weight(.semibold)).foregroundStyle(theme.accent).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 74)   // as tall as its neighbours, whatever it says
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
                PixelArt(name: "PixelExam", size: 34)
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

/// The day's challenges, at the top of the home screen: a few things to win today, each with its own progress,
/// and a crown for every day you win them all.
struct ChallengesPanel: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    var onStartLesson: (PlannedLesson) -> Void
    /// 0 = not decided yet, 1 = open, 2 = closed
    @AppStorage("challengeLessons") private var lessonsFold = 0

    var body: some View {
        let challenge = store.todaysChallenge()
        let quests = challenge?.quests ?? []
        // worked out once: where each challenge stands, and whether it is won
        let standings = challenge.map { c in quests.map { q in (now: store.progress(q, in: c), won: store.hasAchievement(q.recordKey, detail: c.day)) } } ?? []
        let done = zip(quests, standings).filter { $1.won || $1.now >= Double($0.target) }.count
        Card(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header(done: done, of: quests.count)
                if let c = challenge {
                    ForEach(Array(zip(quests, standings)), id: \.0.id) { q, s in
                        Divider().padding(.leading, 74).opacity(0.7)
                        row(q, c, now: s.now, done: s.won || s.now >= Double(q.target))
                        if q.kind == .lessons, lessonsOpen { lessons(c) }
                    }
                }
                Divider().opacity(0.7)
                hours
                Divider().opacity(0.7)
                week
            }
        }
        .onAppear { ensure() }
        .onChange(of: store.lessons.count) { _, _ in ensure() }
        .onChange(of: store.currentCommitteeID) { _, _ in make() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dailyChallenge")
    }

    // MARK: Pieces

    private func header(done: Int, of all: Int) -> some View {
        let won = all > 0 && done == all
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Daily challenges").font(theme.titleFont(22)).lineLimit(1).fixedSize()
                    Text(won ? Lang.t("The day is yours") : Lang.t("Win them all for today's crown"))
                        .font(.subheadline).foregroundStyle(won ? Palette.under : .secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                if won {
                    Image(systemName: "crown.fill").font(.system(size: 30, weight: .bold)).foregroundStyle(Self.gold)
                        .accessibilityLabel(Text("Day Conquered")).accessibilityIdentifier("dayWon")
                } else {
                    (Text(verbatim: "\(done)").font(theme.numberFont(36)) + Text(verbatim: "/\(all)").font(theme.numberFont(20)).foregroundStyle(.secondary))
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityLabel(Text(verbatim: "\(done)/\(all)"))
                        .accessibilityIdentifier("questCount")
                }
            }
            HStack(spacing: 5) {
                ForEach(0..<max(1, all), id: \.self) { i in
                    bar.fill(i < done ? (won ? Self.gold : theme.accent) : Color.primary.opacity(0.12)).frame(height: 7)
                }
            }
            .animation(.snappy, value: done)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 14)
    }

    static let gold = Color(red: 0.93, green: 0.66, blue: 0.12)
    private var bar: AnyShape { theme.pixel ? AnyShape(Rectangle()) : AnyShape(Capsule()) }

    private func row(_ q: Quest, _ c: DailyChallenge, now: Double, done: Bool) -> some View {
        let main = q.kind == .lessons || (q.kind == .hours && c.lessonIDs.isEmpty)
        return HStack(spacing: 14) {
            PixelArt(name: q.image, size: 40).saturation(done ? 1 : 0.9)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(q.title).font(theme.titleFont(17)).lineLimit(2).fixedSize(horizontal: false, vertical: true).strikethrough(done, color: .secondary)
                    Spacer(minLength: 4)
                    // a countdown's length is already in its title
                    if !done, q.kind != .countdown { Text(standing(q, now)).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).fixedSize() }
                }
                if done {
                    Text("Done").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.under)
                } else {
                    Text(q.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            bar.fill(Color.primary.opacity(0.10))
                            bar.fill(theme.accent).frame(width: g.size.width * min(1, now / Double(max(1, q.target))))
                        }
                    }
                    .frame(height: 5).accessibilityHidden(true)
                }
            }
            if done {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 26, weight: .bold)).foregroundStyle(Palette.under)
                    .frame(width: 38)
                    .accessibilityLabel(Text("Done")).accessibilityIdentifier(main ? "challengeDone" : "questDone-\(q.kind.rawValue)")
            } else {
                action(q)
            }
        }
        .padding(.leading, 20).padding(.trailing, 16).padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quest-\(q.kind.rawValue)")
    }

    @ViewBuilder private func action(_ q: Quest) -> some View {
        switch q.kind {
        case .lessons:
            Button { withAnimation(.snappy(duration: 0.25)) { lessonsFold = lessonsOpen ? 2 : 1 } } label: {
                RoundIcon(symbol: lessonsOpen ? "chevron.up" : "chevron.down", size: 38)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(lessonsOpen ? "Hide the lectures" : "Show the lectures"))
            .accessibilityIdentifier("questLessons")
        case .countdown, .bells:
            Button { QuickStart.shared.countdown(minutes: q.kind == .countdown ? q.target : settings.countdownMinutes) } label: {
                RoundIcon(symbol: "play.fill", size: 38, fill: theme.accent, ink: theme.onAccent)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Start"))
            .accessibilityIdentifier("questStart-\(q.kind.rawValue)")
        default:
            Color.clear.frame(width: 0, height: 38)
        }
    }

    /// "1h 20m / 6h", "1/4"
    private func standing(_ q: Quest, _ now: Double) -> String {
        switch q.kind {
        case .hours, .early: return Fmt.duration(now * 60) + " / " + Fmt.duration(Double(q.target) * 60)
        default: return "\(Int(now))/\(q.target)"
        }
    }

    private var hours: some View {
        HStack(spacing: 10) {
            Text("Hours I have today").font(.subheadline).foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Button { change(-0.5) } label: { stepIcon("minus") }.buttonStyle(.borderless)
                .disabled(settings.plannedHoursToday <= 0.5)
                .accessibilityLabel(Text("Fewer hours")).accessibilityIdentifier("hoursMinus")
            Text(String(format: "%.1f", settings.plannedHoursToday) + Lang.t("unit.hours"))
                .font(theme.numberFont(19)).frame(minWidth: 56)
                .accessibilityIdentifier("hoursToday")
            Button { change(0.5) } label: { stepIcon("plus") }.buttonStyle(.borderless)
                .disabled(settings.plannedHoursToday >= 16)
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
        let open = store.lessons.contains { $0.committeeID == store.currentCommitteeID && !$0.isDone && $0.counts && ($0.day ?? today) <= today }
        if let c = store.todaysChallenge(), c.quests != nil, !(c.lessonIDs.isEmpty && open) { return }
        make()
    }

    private func make() {
        store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours)
        store.evaluateAchievements(announce: !store.quiet)
    }

    private func change(_ d: Double) {
        settings.plannedHoursToday = min(16, max(0.5, settings.plannedHoursToday + d))
        make()
    }

    private func stepIcon(_ s: String) -> some View { RoundIcon(symbol: s, size: 34, fill: theme.accent.opacity(0.15), ink: theme.accent) }
}

struct WeeklyChallengeCard: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        let done = store.weekAwardSeconds()
        let left = store.weekSeconds() - done
        let goal = Double(max(1, settings.weeklyGoalHours)) * 3600
        let p = min(1, done / goal)
        let cal = AppCalendar.current
        let week = cal.dateInterval(of: .weekOfYear, for: Date())!
        let daysLeft = max(1, cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: week.end).day ?? 1)
        Card {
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
                        Text("Weekly challenge").font(theme.titleFont(19)).lineLimit(1).minimumScaleFactor(0.7)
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
                    if left >= 60 {
                        Text(Lang.f("%@ more from countdowns stopped early (time only)", Fmt.duration(left))).font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("weekLeftOut")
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
