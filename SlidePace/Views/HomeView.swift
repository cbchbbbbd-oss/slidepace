import SwiftUI
import Combine

/// What the start sheet opens with.
struct StartTarget: Identifiable {
    var subject: Subject
    var file = ""
    var pages: Int? = nil
    var id: UUID { subject.id }
}

struct StartRequest {
    var subject: Subject
    var file: String
    var mode: StudyMode
    var seconds: Int
    var pages: Int?
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.scenePhase) private var scenePhase

    @State private var startingSubject: StartTarget? = nil
    @State private var pendingStart: StartRequest? = nil
    @State private var activeSession: SessionController? = nil

    var body: some View {
        NavigationStack {
            HomeView(onStart: { startingSubject = $0 })
        }
        .achievementBanners(store)
        .sheet(item: $startingSubject, onDismiss: beginPendingSession) { t in
            StartSessionSheet(subject: t.subject, file: t.file, pages: t.pages) { pendingStart = $0 }
                .environmentObject(store)
                .appEnvironment(settings)
        }
        .fullScreenCover(item: $activeSession) { controller in
            SessionView(controller: controller) { activeSession = nil }
                .environmentObject(store)
                .environmentObject(settings)
                .appEnvironment(settings)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                WidgetSync.collect(store: store)
                Task { await syncEverything() }
            }
            if phase == .background {
                RelaySync.shared.sendInBackground(store: store, settings: settings)
                WidgetSync.publish(store: store, settings: settings)
                BackupOutbox.writeToDocuments(store: store, settings: settings)
            }
        }
        .onOpenURL { url in
            if url.isFileURL { openFile(url) } else { WidgetSync.handle(url, store: store) }
        }
        .onReceive(store.objectWillChange.debounce(for: .seconds(1.5), scheduler: RunLoop.main)) { _ in
            WidgetSync.publish(store: store, settings: settings)
        }
        .task {
            WidgetSync.collect(store: store)
            WidgetSync.publish(store: store, settings: settings)
            if LaunchOptions.driveTestFolder { await DriveSync.shared.sync(store: store) }
            await syncEverything()
        }
    }

    /// A backup or a content file opened with SlidePace (from Files, Google Drive or a chat).
    private func openFile(_ url: URL) {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else { return }
        if let b = try? Store.decodeBackup(d) {
            let fresh = store.sessions.isEmpty && store.coffee.isEmpty
            let r = store.merge(b)
            if fresh { settings.apply(backup: b.settings) }
            store.notice = Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements",
                                  Fmt.num(r.sessions), Fmt.num(r.lessons), Fmt.num(r.coffee), Fmt.num(r.achievements))
        } else if ContentStore.shared.install(json: d, images: [:]) || ContentStore.shared.status != nil {
            store.evaluateAchievements(announce: true)
            store.notice = ContentStore.shared.status
        }
    }

    private func syncEverything() async {
        if RelaySync.shared.pending { await RelaySync.shared.send(store: store, settings: settings, force: true) }
        await RelaySync.shared.fetchContent(store: store)
        if let url = URL(string: settings.contentURL.trimmed), !settings.contentURL.trimmed.isEmpty {
            await ContentStore.shared.update(from: url)
            store.evaluateAchievements(announce: true)
        }
        if settings.autoSend { await SanadSync.shared.sendPending(store: store, settings: settings) }
        await ForestSync.shared.syncAll(store: store, settings: settings)
        await DriveSync.shared.sync(store: store)
    }

    private func beginPendingSession() {
        guard let p = pendingStart else { return }
        pendingStart = nil
        var s = store.subject(p.subject.id) ?? p.subject
        if s.secondsPerSlide != p.seconds || s.preferredMode != p.mode {
            s.secondsPerSlide = p.seconds
            s.preferredMode = p.mode
            store.updateSubject(s)
        }
        activeSession = SessionController(subject: s, fileName: p.file, mode: p.mode, pagesPlanned: p.pages,
                                          store: store, settings: settings)
    }
}

enum EditorTarget: Identifiable {
    case new
    case edit(Subject)
    var id: String {
        switch self {
        case .new: return "new"
        case .edit(let s): return s.id.uuidString
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    let onStart: (StartTarget) -> Void
    @Environment(\.theme) private var theme
    @ObservedObject private var drive = DriveSync.shared
    @ObservedObject private var relay = RelaySync.shared
    @ObservedObject private var content = ContentStore.shared

    @State private var editor: EditorTarget? = nil
    @State private var archiving: Subject? = nil

    private var today: DateInterval? { StatsRange.today.interval() }
    private var week: DateInterval? { StatsRange.week.interval() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let notice = store.notice {
                    NoticeBanner(text: notice) { withAnimation { store.notice = nil } }
                }
                if !drive.isLinked && !store.sessions.isEmpty && !relay.isConfigured
                    && (BackupOutbox.lastShortcutBackup.map { Date().timeIntervalSince($0) > 3 * 86400 } ?? true) {
                    NavigationLink { SettingsView() } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "exclamationmark.icloud.fill").font(.title2).foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Your study data is only on this iPad").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                Text("Set up the Google Drive backup in Settings so deleting the app never loses it.").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.orange.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("backupWarning")
                }
                CommitteeBar()
                summaryCard
                MotivationCard()
                HStack(alignment: .firstTextBaseline) {
                    Text("Subjects").font(.title2.weight(.bold))
                    Spacer()
                    Button { editor = .new } label: {
                        Label("Add subject", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("addSubjectButton")
                }
                if store.activeSubjects.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 16)], spacing: 16) {
                        ForEach(store.activeSubjects) { subject in
                            SubjectCard(subject: subject,
                                        todaySeconds: store.seconds(in: today, subjectID: subject.id),
                                        totalSeconds: store.seconds(in: nil, subjectID: subject.id),
                                        committee: committeeLine(subject),
                                        onStart: { onStart(StartTarget(subject: subject)) },
                                        onEdit: { editor = .edit(subject) },
                                        onArchive: { archiving = subject })
                        }
                    }
                }
                if !content.activeChallenges().isEmpty { SpecialChallengesCard() }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        DailyChallengeCard(onStartLesson: startLesson).frame(maxWidth: .infinity)
                        VStack(spacing: 16) {
                            WeeklyChallengeCard()
                            CoffeeCard()
                        }
                        .frame(width: 360)
                    }
                    .frame(minWidth: 760)
                    VStack(spacing: 16) {
                        DailyChallengeCard(onStartLesson: startLesson)
                        WeeklyChallengeCard()
                        CoffeeCard()
                    }
                }
                NavigationLink { HeatmapScreen() } label: {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("Heatmap", systemImage: "square.grid.3x3.fill")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            MiniYearHeatmap(days: store.daySeconds(), goal: settings.dailyGoalSeconds, color: settings.heatColor, weeks: 26)
                                .frame(height: 104)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("homeHeatmap")

                HStack(spacing: 16) {
                    NavigationLink { InsightsScreen() } label: {
                        shortcut(image: "PixelBrain", title: "Forecast", detail: forecastLine)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("homeInsights")
                    NavigationLink { AchievementsScreen() } label: {
                        shortcut(image: "PixelCap", title: "Achievements",
                                 detail: Lang.f("%@ of %@ unlocked", Fmt.num(AchievementInfo.all.filter { store.hasAchievement($0.key) }.count),
                                                Fmt.num(AchievementInfo.all.count)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("homeAchievements")
                }

            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(theme.bg.ignoresSafeArea())
        .navigationTitle("SlidePace")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink { PlanScreen() } label: { Image(systemName: "graduationcap") }
                    .accessibilityLabel(Text("Plan"))
                    .accessibilityIdentifier("planButton")
                NavigationLink { AchievementsScreen() } label: { Image(systemName: "trophy") }
                    .accessibilityLabel(Text("Achievements"))
                    .accessibilityIdentifier("achievementsButton")
                NavigationLink { HeatmapScreen() } label: { Image(systemName: "square.grid.3x3") }
                    .accessibilityLabel(Text("Heatmap"))
                    .accessibilityIdentifier("heatmapButton")
                NavigationLink { StatsView() } label: { Image(systemName: "chart.bar.xaxis") }
                    .accessibilityLabel(Text("Statistics"))
                    .accessibilityIdentifier("statsButton")
                NavigationLink { SettingsView() } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel(Text("Settings"))
                    .accessibilityIdentifier("settingsButton")
            }
        }
        .sheet(item: $editor) { target in
            Group {
                switch target {
                case .new:
                    SubjectEditor(isNew: true, name: "", colorIndex: store.subjects.count % Palette.count, seconds: 300) { name, color, secs in
                        store.addSubject(name: name, colorIndex: color, secondsPerSlide: secs)
                    }
                case .edit(let s):
                    SubjectEditor(isNew: false, name: s.name, colorIndex: s.colorIndex, seconds: s.secondsPerSlide) { name, color, secs in
                        var updated = store.subject(s.id) ?? s
                        updated.name = name; updated.colorIndex = color; updated.secondsPerSlide = secs
                        store.updateSubject(updated)
                    }
                }
            }
            .appEnvironment(settings)
        }
        .confirmationDialog(Text("Archive subject?"), isPresented: Binding(get: { archiving != nil }, set: { if !$0 { archiving = nil } }),
                            titleVisibility: .visible, presenting: archiving) { s in
            Button("Archive") { store.setArchived(true, for: s.id); archiving = nil }
                .accessibilityIdentifier("confirmArchiveSubject")
            Button("Cancel", role: .cancel) { archiving = nil }
        } message: { s in
            Text("\(s.name) leaves the home screen. All its study history stays, and you can bring it back in Settings.")
        }
    }

    private func startLesson(_ p: PlannedLesson) {
        guard let s = store.subject(p.subjectID) else { return }
        onStart(StartTarget(subject: s, file: p.name, pages: p.pages))
    }

    private var forecastLine: String {
        guard store.currentCommittee != nil else { return Lang.t("Set a committee to see finish dates") }
        let left = store.activeSubjects.reduce(0.0) {
            $0 + store.forecast(subjectID: $1.id, committeeID: store.currentCommitteeID, defaultHours: settings.defaultLessonHours).remaining
        }
        return left > 0 ? Lang.f("About %@ left this committee", Fmt.duration(left)) : Lang.t("Your pace, your finish dates")
    }

    private func committeeLine(_ s: Subject) -> String? {
        guard let c = store.currentCommittee else { return nil }
        let plan = store.plannedLessons(subjectID: s.id, committeeID: c.id)
        var t = "\(c.name): \(Fmt.duration(store.seconds(subjectID: s.id, committeeID: c.id)))"
        if !plan.isEmpty { t += " · \(plan.filter(\.isDone).count)/\(plan.count)" }
        return t
    }

    private func shortcut(image: String, title: LocalizedStringKey, detail: String) -> some View {
        Card {
            HStack(spacing: 14) {
                PixelArt(name: image, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
    }

    private var summaryCard: some View {
        let todaySeconds = store.seconds(in: today)
        let goal = settings.dailyGoalSeconds
        let streak = store.streak()
        return Card(tint: theme.accent) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    Metric(title: "Today", value: Fmt.duration(todaySeconds), id: "todayTotal", big: true)
                    Metric(title: "This week", value: Fmt.duration(store.seconds(in: week)), id: "weekTotal", big: true)
                    Metric(title: "Slides today", value: Fmt.num(store.slides(in: today)), id: "slidesToday", big: true)
                    HStack(alignment: .center, spacing: 8) {
                        StreakFlame(days: streak, size: 36)
                        Metric(title: "Streak", value: Lang.f("%@ days", Fmt.num(streak)), id: "streak", big: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        Capsule().fill(Color.primary.opacity(0.08))
                            .overlay(alignment: .leading) {
                                Capsule().fill(settings.heatColor)
                                    .frame(width: max(8, geo.size.width * min(1, todaySeconds / goal)))
                            }
                    }
                    .frame(height: 8)
                    Text("\(Fmt.duration(todaySeconds)) of \(Fmt.duration(goal)) daily goal")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("goalProgress")
                }
            }
        }
    }

    private var emptyState: some View {
        Card {
            VStack(spacing: 14) {
                Image(systemName: "rectangle.stack.badge.plus")
                    .font(.system(size: 42, weight: .regular))
                    .foregroundStyle(.tint)
                Text("Add your first subject").font(.title3.weight(.semibold))
                Text("Set how long one slide should take, or just run the stopwatch. SlidePace keeps every study hour.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                Button { editor = .new } label: { Text("Add subject").padding(.horizontal, 8) }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("emptyAddSubject")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }
}

struct SubjectCard: View {
    let subject: Subject
    let todaySeconds: Double
    let totalSeconds: Double
    var committee: String? = nil
    let onStart: () -> Void
    let onEdit: () -> Void
    let onArchive: () -> Void

    var body: some View {
        Button(action: onStart) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Circle().fill(subject.color).frame(width: 12, height: 12)
                    Text(subject.name)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 36)
                }
                Label {
                    if subject.preferredMode == .stopwatch {
                        Text("Stopwatch")
                    } else {
                        Text("\(Fmt.clock(subject.secondsPerSlide)) per slide")
                    }
                } icon: {
                    Image(systemName: subject.preferredMode == .stopwatch ? "stopwatch" : "timer")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(subject.color)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Today").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.duration(todaySeconds)).font(.headline.monospacedDigit()).foregroundStyle(.primary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Total").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.duration(totalSeconds)).font(.headline.monospacedDigit()).foregroundStyle(.primary)
                    }
                }
                if let committee {
                    Label(committee, systemImage: "graduationcap")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack {
                    Spacer()
                    Label("Start", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(subject.color))
                        .foregroundStyle(.white)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CardBackground(tint: subject.color))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityIdentifier("subject-\(subject.name)")
        .overlay(alignment: .topTrailing) {
            Menu {
                Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
                    .accessibilityIdentifier("editSubject")
                Button(action: onArchive) { Label("Archive", systemImage: "archivebox") }
                    .accessibilityIdentifier("archiveSubject")
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.primary.opacity(0.06)))
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .accessibilityLabel(Text("More"))
            .accessibilityIdentifier("subjectMenu-\(subject.name)")
        }
        .contextMenu {
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
            Button(action: onArchive) { Label("Archive", systemImage: "archivebox") }
        }
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
