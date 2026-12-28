import SwiftUI

// MARK: The banner

/// Slides in at the top when something is won: a painted card, or the pixel box in the pixel style.
struct AchievementToast: View {
    let achievement: UnlockedAchievement
    @Environment(\.theme) private var theme
    @ObservedObject private var settings = AppSettings.shared
    @State private var shine = false

    var body: some View {
        let info = AchievementInfo.info(achievement.key), pixel = Art.pixel(settings.artStyle, theme: theme)
        HStack(spacing: 16) {
            ArtIcon(name: info?.image ?? "medal", size: pixel ? 50 : 66)
                .shadow(color: pixel ? .clear : AchievementToast.gold.opacity(0.55), radius: 14)
            VStack(alignment: .leading, spacing: 4) {
                Text(achievement.key.hasPrefix(Quest.prefix) ? "Challenge complete!" : "Achievement Made!")
                    .font(pixel ? .custom("Silkscreen-Regular", size: 21) : .subheadline.weight(.heavy))
                    .foregroundStyle(pixel ? Color(red: 1, green: 1, blue: 0.33) : AchievementToast.gold)
                Text(verbatim: Lang.t(info?.title ?? achievement.key))
                    .font(pixel ? .custom("Silkscreen-Regular", size: 18) : theme.titleFont(24))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("achievementTitle")
                if let d = info?.detail, !d.isEmpty {
                    Text(verbatim: Lang.t(d)).font(.caption).foregroundStyle(.white.opacity(0.75))
                }
            }
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: 520)
        .background { if pixel { PixelFrame() } else { plate } }
        .environment(\.layoutDirection, Lang.direction)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("achievementBanner")
        .onAppear { withAnimation(.easeInOut(duration: 1.1).delay(0.35)) { shine = true } }
    }

    static let gold = Color(red: 1, green: 0.80, blue: 0.38)

    private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return shape.fill(LinearGradient(colors: [Color(red: 0.17, green: 0.12, blue: 0.09), Color(red: 0.08, green: 0.06, blue: 0.06)], startPoint: .top, endPoint: .bottom))
            .overlay {
                GeometryReader { g in
                    LinearGradient(colors: [.clear, .white.opacity(0.22), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 90).rotationEffect(.degrees(18)).offset(x: shine ? g.size.width + 60 : -160).frame(height: g.size.height * 1.6).offset(y: -g.size.height * 0.3)
                }
                .clipShape(shape)
            }
            .overlay(shape.strokeBorder(LinearGradient(colors: [AchievementToast.gold, AchievementToast.gold.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
    }
}

/// Black outer line, grey inner line, near-black fill: a pixel box.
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
    @ObservedObject private var realm = RealmBell.shared
    @State private var showing: UnlockedAchievement?
    /// What a sitting has brought the kingdom: after everything else that is to be told.
    @State private var coins: RealmBell.News?
    @State private var hideTask: Task<Void, Never>?

    /// Won once in a long while: these get sparks.
    static func great(_ key: String) -> Bool { ["quest-day", "quest-7", "day-12", "goal-month", "run-60", "pile-0", "eve"].contains(key) || key.hasPrefix("home-") }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let a = showing, AchievementOverlay.great(a.key) {
                    Burst(colors: [ChallengesPanel.gold]).ignoresSafeArea()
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
            .overlay(alignment: .top) {
                if let n = coins {
                    RealmToast(news: n)
                        .padding(.top, 12)
                        .padding(.horizontal, 20)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .zIndex(10)
                }
            }
            .onChange(of: store.celebrations) { _, _ in showNextIfIdle() }
            .onChange(of: realm.news) { _, _ in showNextIfIdle() }
            .onAppear { showNextIfIdle() }
    }

    private func showNextIfIdle() {
        guard showing == nil, coins == nil else { return }
        // the castle and its like belong to the kingdom: they are won in silence and stand on the page of achievements
        if !AppSettings.shared.realmNews { store.celebrations.removeAll { $0.key.hasPrefix("home-") } }
        if store.celebrations.isEmpty, let n = realm.news {
            realm.news = nil
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { coins = n }
            hideTask?.cancel()
            hideTask = Task {
                try? await Task.sleep(for: .seconds(5))
                if !Task.isCancelled { dismiss() }
            }
            return
        }
        guard let next = store.celebrations.first else { return }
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
        withAnimation(.easeIn(duration: 0.25)) { showing = nil; coins = nil }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            showNextIfIdle()
        }
    }
}

extension View {
    func achievementBanners(_ store: Store) -> some View { modifier(AchievementOverlay(store: store)) }
}

// MARK: The screen

struct AchievementsScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var open: AchievementInfo?

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 14)]

    var body: some View {
        let feats = store.feats(), won = Dictionary(grouping: store.achievements, by: \.key)
        let season = feats.filter { !$0.subject && !$0.info.key.hasPrefix("home-") }, subjects = feats.filter(\.subject)
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                let all = AchievementInfo.all.map(\.key) + feats.map(\.info.key)
                HStack(spacing: 14) {
                    ArtIcon(name: "trophy", size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Lang.f("%@ of %@ unlocked", Fmt.num(all.filter { won[$0] != nil }.count), Fmt.num(all.count)))
                            .font(theme.numberFont(26)).accessibilityIdentifier("achievementCount")
                        Text("Every one of these is earned by real study hours.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                KingdomCard()
                RoadOfHours(feats: feats.filter { $0.info.key.hasPrefix("home-") }, won: won) { open = $0 }
                section("Season two", "These count from 25 December 2026, so the old Forest years can't win them for you.") {
                    ForEach(season) { f in tile(f.info, won[f.info.key] ?? [], feat: f) }
                }
                if !subjects.isEmpty {
                    section("Your subjects", "15 and 50 hours of each, in this season.") { ForEach(subjects) { f in tile(f.info, won[f.info.key] ?? [], feat: f) } }
                }
                section("Season one", nil) { ForEach(AchievementInfo.all) { info in tile(info, won[info.key] ?? [], feat: nil) } }
            }
            .padding(20)
        }
        .background(WorldBackdrop(style: .quiet))
        .navigationTitle(Text("Achievements"))
        .sheet(item: $open) { info in
            AchievementDetail(info: info, won: won[info.key] ?? [], feat: feats.first { $0.info.key == info.key }).appEnvironment(AppSettings.shared)
        }
    }

    private func section<C: View>(_ title: LocalizedStringKey, _ note: LocalizedStringKey?, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(theme.titleFont(22))
                if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            LazyVGrid(columns: columns, spacing: 14, content: content)
        }
    }

    private func tile(_ info: AchievementInfo, _ unlocked: [UnlockedAchievement], feat: Feat?) -> some View {
        let on = !unlocked.isEmpty
        return Button { open = info } label: {
            Card {
                HStack(spacing: 14) {
                    AchievementPicture(info: info, on: on, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: Lang.t(info.title)).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                        Text(verbatim: Lang.t(info.detail)).font(.caption).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                        if let last = unlocked.last {
                            Text(unlocked.count > 1 ? Lang.f("%@ times · last %@", Fmt.num(unlocked.count), Heat.formatter("dMMMyyyy").string(from: last.date))
                                 : Heat.formatter("dMMMyyyy").string(from: last.date))
                                .font(.caption2.weight(.semibold)).foregroundStyle(theme.accent).lineLimit(1).minimumScaleFactor(0.8)
                        } else if let feat, feat.value > 0 {
                            HStack(spacing: 8) {
                                ProgressView(value: feat.share).tint(theme.accent).frame(maxWidth: 90)
                                Text(verbatim: feat.progress).font(.caption2.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 84)   // as tall as its neighbours, whatever it says
                .opacity(on ? 1 : 0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("achievement-\(info.key)")
    }
}

/// The picture of an achievement: in colour when it is won, a grey shadow of itself with a lock before.
struct AchievementPicture: View {
    let info: AchievementInfo
    let on: Bool
    var size: CGFloat
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(on ? theme.accent.opacity(0.16) : Color.primary.opacity(0.06))
            if let image = info.image {
                ArtIcon(name: image, size: size).saturation(on ? 1 : 0).opacity(on ? 1 : 0.38)
            } else {
                Image(systemName: info.symbol).font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(on ? theme.accent : .secondary)
            }
            if !on {
                Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                    .padding(4).background(Circle().fill(theme.cardColor)).offset(x: size * 0.46, y: size * 0.46)
            }
        }
        .frame(width: size * 1.36, height: size * 1.36)
    }
}

/// The road of hours: a cottage first, a palace in the end.
private struct RoadOfHours: View {
    let feats: [Feat]
    let won: [String: [UnlockedAchievement]]
    let open: (AchievementInfo) -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        let next = feats.first { $0.share < 1 }
        Card(padding: 18) {
            VStack(spacing: 12) {
                HStack(alignment: .bottom, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("The road of hours").font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                        Text(verbatim: next.map(\.progress) ?? Lang.t("Finished")).font(.headline.monospacedDigit()).accessibilityIdentifier("kingdomProgress")
                        Text("Every hour of this season lays a stone.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: 230, alignment: .leading)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(Array(feats.enumerated()), id: \.element.id) { i, f in
                            let on = won[f.info.key] != nil, now = f.id == next?.id
                            Button { open(f.info) } label: {
                                VStack(spacing: 5) {
                                    ArtIcon(name: f.info.image ?? "castle", size: 42 + CGFloat(i) * 4)
                                        .saturation(on ? 1 : now ? 0.35 : 0).opacity(on ? 1 : now ? 0.4 + 0.6 * f.share : 0.28)
                                    Text(verbatim: Fmt.duration(f.target * 3600)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(verbatim: Lang.t(f.info.title)))
                            .accessibilityIdentifier("achievement-\(f.info.key)")
                        }
                    }
                }
                ProgressView(value: next?.share ?? 1).tint(theme.accent)
            }
        }
    }
}

/// One achievement, large.
struct AchievementDetail: View {
    let info: AchievementInfo
    let won: [UnlockedAchievement]
    let feat: Feat?
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            HStack { Spacer(); Button { dismiss() } label: { RoundIcon(symbol: "xmark", size: 36) }.buttonStyle(.plain).accessibilityIdentifier("achievementClose") }
            Spacer(minLength: 0)
            ArtIcon(name: info.image ?? "medal", size: 230)
                .saturation(won.isEmpty ? 0 : 1).opacity(won.isEmpty ? 0.45 : 1)
                .shadow(color: won.isEmpty ? .clear : AchievementToast.gold.opacity(0.45), radius: 34)
            Text(verbatim: Lang.t(info.title)).font(theme.titleFont(34)).multilineTextAlignment(.center)
            Text(verbatim: Lang.t(info.detail)).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let last = won.last {
                Label { Text(won.count > 1 ? Lang.f("%@ times · last %@", Fmt.num(won.count), Heat.formatter("dMMMyyyy").string(from: last.date)) : Heat.formatter("dMMMyyyy").string(from: last.date)) } icon: { Image(systemName: "checkmark.seal.fill") }
                    .font(.headline).foregroundStyle(theme.accent)
            } else if let feat {
                VStack(spacing: 8) {
                    ProgressView(value: feat.share).tint(theme.accent).frame(maxWidth: 280)
                    Text(verbatim: feat.progress).font(.headline.monospacedDigit()).foregroundStyle(.secondary)
                }
            } else {
                Label("Not yet", systemImage: "lock.fill").font(.headline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.bg.ignoresSafeArea())
        .presentationDetents([.fraction(0.8), .large])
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
        ArtIcon(name: days >= 7 ? "cat" : "flame", size: size * (days >= 7 ? 1.3 : 1))
            .saturation(hot ? 1 : 0)
            .opacity(hot ? 1 : 0.4)
            .scaleEffect(flicker ? 1.08 : 1, anchor: .bottom)
            .shadow(color: hot ? Color.orange.opacity(0.5) : .clear, radius: 6)
            .task {
                // a greeting, not a machine that never stops: an endless animation keeps the whole screen awake
                guard hot, !LaunchOptions.isUITest else { return }
                for k in 0..<6 {
                    withAnimation(.easeInOut(duration: 0.55)) { flicker = k % 2 == 0 }
                    try? await Task.sleep(for: .milliseconds(560))
                }
                flicker = false
            }
            .accessibilityHidden(true)
    }
}
