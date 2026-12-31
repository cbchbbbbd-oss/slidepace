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
    /// Countdown only.
    var minutes: Int? = nil
    /// Until a call to prayer.
    var aim: PrayerAim? = nil
    /// The files, each with its slides.
    var parts: [StudyPart] = []
    var ways: [StudyWay] = []
    var pomodoro: Pomodoro? = nil
    /// By your own pace.
    var forecast: PaceModel.Forecast? = nil
    /// Keep the mode and pace as this subject's own.
    var remember = true
    /// One line: what will be done when it rings.
    var intent = ""
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.scenePhase) private var scenePhase

    @State private var startingSubject: StartTarget? = nil
    @State private var pendingStart: StartRequest? = nil
    @State private var activeSession: SessionController? = nil
    @State private var incoming: IncomingFile? = nil
    @ObservedObject private var quick = QuickStart.shared
    @ObservedObject private var bell = LibraryBell.shared
    @ObservedObject private var realm = RealmBell.shared
    /// He leaves the kingdom to study: a new number brings him back to the first page.
    @State private var toStudy = false
    @State private var walk = 0
    /// A medal was tapped where it was announced.
    @State private var medals = false
    /// The library is open: which book it takes from the shelf ("": none).
    @State private var library: Door? = nil
    /// A book you sit down with: its sheet, and what it was closed with.
    @State private var opening: Book? = nil
    @State private var wanted: Book? = nil
    @State private var pendingReading: ReadingRequest? = nil
    private struct Door: Identifiable { let id = UUID(); var book: String }

    var body: some View {
        NavigationStack {
            HomeView(onStart: { startingSubject = $0 }, onRead: { opening = $0 })
        }
        .id(walk)
        .background {
            Color.clear.fullScreenCover(isPresented: $realm.open, onDismiss: {
                if pendingStart != nil { beginPendingSession() }
                if toStudy { toStudy = false; walk += 1 }
            }) {
                RealmScreen(onClose: { realm.open = false }, onStudy: { toStudy = true; realm.open = false })
                    .environmentObject(store)
                    .environmentObject(settings)
                    .appEnvironment(settings)
            }
        }
        .background {
            Color.clear.fullScreenCover(item: $library, onDismiss: { if pendingStart != nil { beginPendingSession() } else if let b = wanted { wanted = nil; opening = b } }) { d in
                LibraryScreen(open: d.book.isEmpty ? nil : d.book, onClose: { library = nil }, onReadBook: { wanted = $0; library = nil })
                    .environmentObject(store)
                    .environmentObject(settings)
                    .appEnvironment(settings)
            }
        }
        .onReceive(bell.$open) { b in
            guard let b else { return }
            // a notification can arrive while you study: the book waits on the shelf then
            Task { @MainActor in
                bell.open = nil
                if activeSession == nil, startingSubject == nil, library == nil, !realm.open { library = Door(book: b) }
            }
        }
        .achievementBanners(store, active: activeSession == nil && library == nil && !realm.open) { way in
            switch way {
            case .kingdom: realm.open = true
            case .achievements: medals = true
            }
        }
        // what he wins while he studies waits until the page is closed: it neither disturbs him nor grows old unseen
        .onChange(of: activeSession != nil || library != nil || realm.open, initial: true) { _, v in NoticeDesk.shared.covered = v }
        .sheet(isPresented: $medals) {
            NavigationStack { AchievementsScreen() }
                .environmentObject(store)
                .environmentObject(settings)
                .appEnvironment(settings)
        }
        .modifier(WorldDriver(store: store, settings: settings))
        .sheet(item: $startingSubject, onDismiss: beginPendingSession) { t in
            StartSessionSheet(subject: t.subject, file: t.file, pages: t.pages) { pendingStart = $0 }.modifier(PageSized())
                .environmentObject(store)
                .appEnvironment(settings)
        }
        .sheet(item: $opening, onDismiss: beginReading) { b in
            StartReadingSheet(book: b) { pendingReading = $0 }
                .environmentObject(store)
                .appEnvironment(settings)
        }
        .sheet(item: $incoming) { f in
            ImportScheduleSheet(file: f).environmentObject(store).environmentObject(settings).appEnvironment(settings)
        }
        .fullScreenCover(item: $activeSession, onDismiss: { if let a = bell.after { bell.after = nil; bell.open = a } }) { controller in
            SessionView(controller: controller) { activeSession = nil }
                .environmentObject(store)
                .environmentObject(settings)
                .appEnvironment(settings)
                .modifier(WorldDriver(store: store, settings: settings))
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                WidgetSync.collect(store: store)
                Task { await NoticePermission.shared.look() }
                Task { await syncEverything() }
            }
            if phase == .background {
                LibraryBell.schedule(store: store, settings: settings)
                RelaySync.shared.sendInBackground(store: store, settings: settings)
                WidgetSync.publish(store: store, settings: settings)
                BackupOutbox.writeToDocuments(store: store, settings: settings)
            }
        }
        .onOpenURL { url in
            if url.isFileURL { openFile(url) } else if url.host == "start" {
                quick.open(url, store: store, settings: settings)
            } else if url.host == "session" { SessionController.openToSave() } else { WidgetSync.handle(url, store: store) }
        }
        .onReceive(quick.$request) { r in if let r { beginNow(r) } }
        .onReceive(store.objectWillChange.debounce(for: .seconds(1.5), scheduler: RunLoop.main)) { _ in
            WidgetSync.publish(store: store, settings: settings)
        }
        // while the app is in front the laptop and the iPad tell each other at once what was changed
        .task(id: scenePhase == .active) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await RelaySync.shared.pulse(store: store, settings: settings, calm: activeSession != nil)
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .task {
            // a session that was running when the iPad closed the app opens again by itself
            if activeSession == nil, let c = SessionController.takeWaiting(store: store, settings: settings) { c.setOff(); activeSession = c }
            if activeSession == nil { SessionCardCenter.shared.end() }
            WidgetDoor.go = { QuickStart.shared.open($0, store: .shared, settings: .shared) }
            await NoticePermission.shared.look()
            WidgetSync.collect(store: store)
            WidgetSync.publish(store: store, settings: settings)
            if LaunchOptions.driveTestFolder { await DriveSync.shared.sync(store: store) }
            await syncEverything()
        }
    }

    /// A backup, a content file or a timetable opened with SlidePace (from Files, Google Drive or a chat).
    private func openFile(_ url: URL) {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else { return }
        if let b = try? Store.decodeBackup(d) {
            let r = RelaySync.shared.bringBack(b, store: store, settings: settings)
            store.notice = Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements",
                                  Fmt.num(r.sessions), Fmt.num(r.lessons), Fmt.num(r.coffee), Fmt.num(r.achievements))
        } else if ContentStore.shared.install(json: d, images: [:]) || ContentStore.shared.status != nil {
            store.evaluateAchievements(announce: true)
            store.notice = ContentStore.shared.status
        } else {
            incoming = IncomingFile(name: url.lastPathComponent, data: d)
        }
    }

    private func syncEverything() async {
        if RelaySync.shared.pending { await RelaySync.shared.send(store: store, settings: settings, force: true) }
        // what was studied on the laptop comes in first, so that the next copy to Drive holds both
        if await RelaySync.shared.collectLaptop(store: store, settings: settings) != nil { await RelaySync.shared.send(store: store, settings: settings, force: true) }
        await RelaySync.shared.fetchContent(store: store)
        await RelaySync.shared.fetchBooks(store: store)
        if let url = URL(string: settings.contentURL.trimmed), !settings.contentURL.trimmed.isEmpty {
            await ContentStore.shared.update(from: url)
            store.evaluateAchievements(announce: true)
        }
        if settings.autoSend { await SanadSync.shared.sendPending(store: store, settings: settings) }
        await ForestSync.shared.syncAll(store: store, settings: settings)
        await DriveSync.shared.sync(store: store)
    }

    /// Starts at once. A sheet that is open closes first.
    private func beginNow(_ r: StartRequest) {
        Task { @MainActor in
            quick.request = nil
            // a session that was on when the iPad closed the app goes before anything new
            if activeSession == nil, let c = SessionController.takeWaiting(store: store, settings: settings) { c.setOff(); activeSession = c }
            guard activeSession == nil else { return }
            pendingStart = r
            if startingSubject != nil { startingSubject = nil } else if realm.open { realm.open = false } else if library != nil { library = nil } else { beginPendingSession() }
        }
    }

    private func beginReading() {
        guard let p = pendingReading else { return }
        pendingReading = nil
        guard activeSession == nil else { return }
        activeSession = SessionController(reading: store.book(p.book.id) ?? p.book, from: p.page, countdown: p.minutes.map { LaunchOptions.countdownSeconds ?? $0 * 60 }, store: store, settings: settings)
        activeSession?.setOff()
    }

    private func beginPendingSession() {
        guard let p = pendingStart else { return }
        pendingStart = nil
        var s = store.subject(p.subject.id) ?? p.subject
        if p.remember, s.secondsPerSlide != p.seconds || s.preferredMode != p.mode {
            s.secondsPerSlide = p.seconds
            s.preferredMode = p.mode
            store.updateSubject(s)
        }
        var plan = p.pomodoro
        if let short = LaunchOptions.countdownSeconds { plan?.focus = Double(short); plan?.legs = nil }
        if let short = LaunchOptions.restSeconds { plan?.rest = Double(short) }
        activeSession = SessionController(subject: s, fileName: p.file, mode: p.mode, pagesPlanned: p.pages, countdown: p.aim.map { max(1, Int($0.until.timeIntervalSinceNow)) } ?? p.minutes.map { LaunchOptions.countdownSeconds ?? $0 * 60 },
                                          parts: p.parts, ways: p.ways, pomodoro: plan, forecast: p.forecast, goesPast: p.forecast != nil && settings.paceGoesPast, aim: p.aim, store: store, settings: settings)
        activeSession?.intent = p.intent
        activeSession?.setOff()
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

/// Whether the home screen has been scrolled away from its top.
private struct ScrolledKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    let onStart: (StartTarget) -> Void
    var onRead: (Book) -> Void = { _ in }
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var drive = DriveSync.shared
    @ObservedObject private var relay = RelaySync.shared
    @ObservedObject private var content = ContentStore.shared

    @State private var editor: EditorTarget? = nil
    @State private var scrolled = false

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 820
            let edge: CGFloat = geo.size.width < 520 ? 16 : 28
            let side = min(430, geo.size.width * 0.375)
            let main = wide ? geo.size.width - edge * 2 - side - 20 : geo.size.width - edge * 2
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HomeTopBar(wide: geo.size.width >= 640)
                    if let notice = store.notice {
                        NoticeBanner(text: notice) { withAnimation { store.notice = nil } }
                    }
                    if needsBackup { backupWarning }
                    if let f = LibraryBell.fresh(store: store, settings: settings) { FreshBookBanner(book: f.book, chapter: f.chapter, line: f.line) }
                    if wide {
                        // the two small cards go where they fill the shorter side, so that both sides end together whatever is folded
                        EvenColumns(main: main, side: side) {
                            VStack(alignment: .leading, spacing: 20) {
                                // only the last card of a side takes what is left
                                Group {
                                    HomeHeader(wide: main >= 700)
                                    DayClock(width: main)
                                    lectures
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                HeatCard(width: main, fills: true)
                                YearAgoCard().fixedSize(horizontal: false, vertical: true)
                            }
                            VStack(spacing: 20) {
                                challenges.fixedSize(horizontal: false, vertical: true)
                                SubjectsPanel(onStart: onStart, editor: $editor, fills: true)
                            }
                            weekly(fills: true)
                            CoffeeCard(fills: true)
                        }
                    } else {
                        HomeHeader(wide: false)
                        DayClock(width: main)
                        challenges
                        SubjectsPanel(onStart: onStart, editor: $editor)
                        lectures
                        weekly(fills: false)
                        CoffeeCard()
                        HeatCard(width: main)
                        YearAgoCard()
                    }
                    LibraryCard(onRead: onRead)
                    links(wide: wide, width: geo.size.width - edge * 2)
                }
                .padding(.horizontal, edge)
                .padding(.top, 10)
                .padding(.bottom, 28)
                .background(alignment: .top) {
                    GeometryReader { g in
                        Color.clear.preference(key: ScrolledKey.self, value: g.frame(in: .named("home")).minY < -6)
                    }
                }
            }
            .coordinateSpace(name: "home")
            .onPreferenceChange(ScrolledKey.self) { v in Task { @MainActor in if scrolled != v { withAnimation(.easeOut(duration: 0.18)) { scrolled = v } } } }
            .background(alignment: .top) { background }
            // what scrolls up fades out under the clock instead of running into it
            .overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: theme.bg.opacity(0.96), location: 0), .init(color: theme.bg.opacity(0.9), location: 0.62), .init(color: theme.bg.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: geo.safeAreaInsets.top + 14)
                    .offset(y: -geo.safeAreaInsets.top)
                    .opacity(scrolled ? 1 : 0)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle("Trace")
        .onChange(of: store.readings.count) { _, _ in store.evaluateAchievements(announce: !store.quiet) }
        .sheet(item: $editor) { target in
            Group {
                switch target {
                case .new:
                    SubjectEditor(isNew: true, name: "", colorIndex: Palette.free(store.subjects), seconds: 300) { name, color, secs, icon in
                        var s = store.addSubject(name: name, colorIndex: color, secondsPerSlide: secs)
                        if let icon { s.icon = icon; store.updateSubject(s) }
                    }
                case .edit(let s):
                    SubjectEditor(isNew: false, name: s.name, colorIndex: s.colorIndex, seconds: s.secondsPerSlide, icon: s.icon) { name, color, secs, icon in
                        var updated = store.subject(s.id) ?? s
                        updated.name = name; updated.colorIndex = color; updated.secondsPerSlide = secs; updated.icon = icon
                        store.updateSubject(updated)
                    }
                }
            }
            .appEnvironment(settings)
        }
    }

    /// The world, with the side the words are on kept calm enough to read.
    private var background: some View {
        ZStack {
            WorldBackdrop(style: .live)
            if settings.worldOn {
                LinearGradient(colors: [theme.bg.opacity(scheme == .dark ? 0.72 : 0.66), theme.bg.opacity(0.30), .clear], startPoint: .leading, endPoint: UnitPoint(x: 0.66, y: 0.5))
                    .ignoresSafeArea()
            }
        }
    }

    @ViewBuilder private var lectures: some View {
        if settings.scheduleOn { DayLecturesPanel(onStart: startLesson) }
    }

    /// Top right: what there is to win today.
    @ViewBuilder private var challenges: some View {
        VStack(spacing: 0) {
            TodayGoals(onStart: onStart)
            Divider().padding(.leading, 20)
            ChallengesPanel(onStartLesson: startLesson, onStart: onStart)
        }
        .background(CardBackground())
        LaterCard()
        if !content.activeChallenges().isEmpty { SpecialChallengesCard() }
    }

    @ViewBuilder private func weekly(fills: Bool) -> some View {
        if store.goalEvents.isEmpty {
            WeeklyChallengeCard(fills: fills, onStart: onStart)
        } else {
            VStack(spacing: 0) {
                WeeklyChallengeCard(fills: fills, onStart: onStart)
                WeekGoals(onStart: onStart)
            }
            .background(CardBackground())
        }
    }

    private var needsBackup: Bool {
        !drive.isLinked && !store.sessions.isEmpty && !relay.isConfigured
            && (BackupOutbox.lastShortcutBackup.map { Date().timeIntervalSince($0) > 3 * 86400 } ?? true)
    }

    private var backupWarning: some View {
        NavigationLink { SettingsView() } label: {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.icloud.fill").font(.title2).foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your study data is only on this iPad").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text("Set up the Google Drive backup in Settings so deleting the app never loses it.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 18).padding(.vertical, 13)
            .background(CardBackground(tint: .orange))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("backupWarning")
    }

    @ViewBuilder private func links(wide: Bool, width: CGFloat) -> some View {
        // beside each other where they fit, otherwise two and two
        let across = width >= 1080 ? 4 : width >= 560 ? 2 : 1
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: across), spacing: 18) {
            NavigationLink { StopsScreen() } label: { shortcut(image: "hourglass", title: "Where the time goes", detail: stopsLine) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("homeStops")
            NavigationLink { InsightsScreen() } label: { shortcut(image: "brain", title: "Forecast", detail: forecastLine) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("homeInsights")
            if store.currentCommittee != nil {
                NavigationLink { RevisionScreen(onStart: startLesson) } label: {
                    shortcut(image: "notebook", title: "Revise it all", detail: Lang.t("What it cost, and what it will cost again"))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("homeRevision")
            }
            NavigationLink { AchievementsScreen() } label: {
                shortcut(image: "cap", title: "Achievements",
                         detail: Lang.f("%@ of %@ unlocked", Fmt.num(AchievementInfo.all.filter { store.hasAchievement($0.key) }.count),
                                        Fmt.num(AchievementInfo.all.count)))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("homeAchievements")
        }
    }

    private var stopsLine: String {
        let s = StopInsight(sessions: store.sessions(in: StatsRange.week.interval()))
        return s.count == 0 ? Lang.t("Your stops, and what they were for") : Lang.f("%@ of stops this week", Fmt.duration(max(60, s.stopped)))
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

    private func shortcut(image: String, title: LocalizedStringKey, detail: String) -> some View {
        Card {
            HStack(spacing: 14) {
                ArtIcon(name: image, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(theme.titleFont(18)).foregroundStyle(.primary)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .frame(minHeight: 62)
        }
    }
}

/// The committee on one side, every other screen on the other.
struct HomeTopBar: View {
    @Environment(\.theme) private var theme
    let wide: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CommitteeBar()
            Spacer(minLength: 8)
            nav
        }
    }

    private var nav: some View {
        HStack(spacing: wide ? 6 : 0) {
            link("graduationcap", "Plan", "planButton") { PlanScreen() }
            link("trophy", "Achievements", "achievementsButton") { AchievementsScreen() }
            link("square.grid.3x3", "Heatmap", "heatmapButton") { HeatmapScreen() }
            link("chart.bar.xaxis", "Statistics", "statsButton") { StatsView() }
            Button { LibraryBell.shared.open = "" } label: { face("books.vertical") }
                .buttonStyle(.plain).accessibilityLabel(Text("Library")).accessibilityIdentifier("libraryButton")
            link("sparkles", "Worlds", "worldsButton") { WorldsScreen() }
            link("gearshape", "Settings", "settingsButton") { SettingsView() }
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(CardBackground(radius: theme.radius == 0 ? 0 : 24))
    }

    private func link<D: View>(_ symbol: String, _ title: LocalizedStringKey, _ id: String, @ViewBuilder to: @escaping () -> D) -> some View {
        NavigationLink { to() } label: { face(symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(title))
            .accessibilityIdentifier(id)
    }
    private func face(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 18, weight: .semibold))
            .frame(width: wide ? 44 : 38, height: 42)
            .foregroundStyle(theme.accent)
            .contentShape(Rectangle())
    }
}

/// The day, a line to get you going, and the three numbers that say how the week goes. In the open, in front of the world.
struct HomeHeader: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    let wide: Bool
    @State private var aboutStreak = false

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 24)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
        layout {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: Heat.formatter("EEEEdMMMM").string(from: Date()))
                    .font(.headline).foregroundStyle(.secondary)
                MotivationCard()
            }
            if wide { Spacer(minLength: 0) }
            HStack(alignment: .bottom, spacing: wide ? 24 : 20) {
                let rule = settings.streakRule, streak = store.streak(rule: rule), today = store.streakToday(rule: rule)
                fact(Fmt.duration(store.seconds(in: StatsRange.week.interval())), "This week", id: "weekTotal")
                fact(Fmt.num(store.slides(on: Date())), "Slides today", id: "slidesToday")
                Button { aboutStreak = true } label: {
                    HStack(alignment: .center, spacing: 9) {
                        // how far today is on its way to count
                        ZStack {
                            Circle().stroke(Color.primary.opacity(0.12), lineWidth: 3)
                            if today.share > 0.01 { Circle().trim(from: 0, to: today.share).stroke(today.done ? Palette.under : Color.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)) }
                            StreakFlame(days: streak, size: 24)
                        }
                        .frame(width: 44, height: 44)
                        fact(Lang.f("%@ days", Fmt.num(streak)), "Streak", id: "streak")
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityHint(Text(verbatim: today.text(rule)))
                .accessibilityIdentifier("openStreak")
                .sheet(isPresented: $aboutStreak) { StreakSheet().environmentObject(store).environmentObject(settings).appEnvironment(settings) }
            }
            .fixedSize(horizontal: wide, vertical: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // a soft veil under the words, so blossoms and leaves behind them never eat the small text
        .background {
            if settings.worldOn {
                // (painted, not blurred: a blur over a moving picture is worked out again for every frame)
                EllipticalGradient(stops: [.init(color: theme.bg.opacity(0.64), location: 0), .init(color: theme.bg.opacity(0.56), location: 0.5), .init(color: theme.bg.opacity(0.24), location: 0.8), .init(color: theme.bg.opacity(0), location: 1)],
                                   center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                    .padding(.horizontal, -110).padding(.vertical, -70)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }

    private func fact(_ value: String, _ title: LocalizedStringKey, id: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(theme.numberFont(21)).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier(id)
            Text(title).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

/// Every subject as a line in a ledger: its colour, pace, hours, and one tap to begin.
struct SubjectsPanel: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    let onStart: (StartTarget) -> Void
    @Binding var editor: EditorTarget?
    var fills = false

    var body: some View {
        Card(padding: 0, fills: fills) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    // one touch folds all of them, and one brings them back
                    Button { withAnimation(.snappy(duration: 0.3)) { settings.foldSubjects.toggle() } } label: {
                        HStack(spacing: 9) {
                            Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundStyle(.secondary).rotationEffect(.degrees(folded ? (Lang.isArabic ? 90 : -90) : 0))
                            Text("Subjects").font(theme.titleFont(21)).foregroundStyle(.primary)
                            if folded { Text(verbatim: Fmt.num(store.activeSubjects.count)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary) }
                        }
                        .padding(.vertical, 6).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.activeSubjects.isEmpty)
                    .accessibilityLabel(Text(folded ? "Show all subjects" : "Fold all subjects"))
                    .accessibilityIdentifier("foldSubjects")
                    Spacer(minLength: 8)
                    if !store.activeSubjects.isEmpty {
                        Button { editor = .new } label: {
                            Label("Add subject", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("addSubjectButton")
                    }
                }
                .padding(.horizontal, 20).padding(.top, folded ? 12 : 14).padding(.bottom, folded ? 12 : 6)
                if store.activeSubjects.isEmpty { empty } else if !folded {
                    ForEach(store.activeSubjects) { s in
                        Divider().padding(.leading, 20).opacity(0.7)
                        SubjectRow(subject: s,
                                   todaySeconds: store.todaySeconds(subjectID: s.id),
                                   totalSeconds: store.seconds(in: nil, subjectID: s.id),
                                   committee: committeeTime(s),
                                   onStart: { onStart(StartTarget(subject: s)) },
                                   onEdit: { editor = .edit(s) },
                                   onArchive: { store.setArchived(true, for: s.id) })
                    }
                    Color.clear.frame(height: 6)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("subjectsPanel")
    }

    private var folded: Bool { settings.foldSubjects && !store.activeSubjects.isEmpty }

    private func committeeTime(_ s: Subject) -> SubjectRow.CommitteeTime? {
        guard let c = store.currentCommittee else { return nil }
        let plan = store.plannedLessons(subjectID: s.id, committeeID: c.id)
        return .init(name: c.name, facts: [Fmt.duration(store.seconds(subjectID: s.id, committeeID: c.id))] + (plan.isEmpty ? [] : ["\(plan.filter(\.isDone).count)/\(plan.count)"]))
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add your first subject").font(.headline)
            Text("Set how long one slide should take, or just run the stopwatch. Trace keeps every study hour.")
                .font(.subheadline).foregroundStyle(.secondary)
            Button { editor = .new } label: { Label("Add subject", systemImage: "plus").padding(.horizontal, 6) }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("emptyAddSubject")
        }
        .padding(.horizontal, 20).padding(.bottom, 20)
    }
}

struct SubjectRow: View {
    /// What the current committee asked of this subject so far: time studied, lessons done.
    struct CommitteeTime {
        let name: String
        let facts: [String]
        var line: String { Lang.isArabic ? Lang.line([name] + facts) : "\(name): " + facts.joined(separator: ", ") }
    }
    let subject: Subject
    let todaySeconds: Double
    let totalSeconds: Double
    var committee: CommitteeTime? = nil
    let onStart: () -> Void
    let onEdit: () -> Void
    let onArchive: () -> Void
    @Environment(\.theme) private var theme
    @State private var asking = false

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onStart) {
                HStack(spacing: 13) {
                    ArtIcon(name: Art.subject(subject), size: 34).frame(width: 46, height: 46)
                        .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 13, style: .continuous).fill(subject.color.opacity(0.20)))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(subject.name).font(theme.titleFont(18)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
                        Text(subject.preferredMode == .stopwatch ? Lang.t("Stopwatch") : subject.preferredMode == .countdown ? Lang.t("Countdown") : Lang.f("%@ per slide", Fmt.clock(subject.secondsPerSlide)))
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        if let committee {
                            // on one line where there is room, on two in a narrow column
                            ViewThatFits(in: .horizontal) {
                                Text(committee.line).lineLimit(1)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(committee.name).lineLimit(1)
                                    Text(Lang.line(committee.facts)).lineLimit(1).minimumScaleFactor(0.8)
                                }
                            }
                            .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Fmt.duration(todaySeconds)).font(theme.numberFont(17)).foregroundStyle(todaySeconds > 0 ? .primary : .secondary).lineLimit(1)
                        Text(Lang.f("%@ in total", Fmt.duration(totalSeconds))).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    RoundIcon(symbol: "play.fill", size: 38, fill: subject.color, ink: .white)
                }
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityIdentifier("subject-\(subject.name)")
            .contextMenu {
                Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
                Button { asking = true } label: { Label("Archive", systemImage: "archivebox") }
            }
            Menu {
                Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
                    .accessibilityIdentifier("editSubject")
                Button { asking = true } label: { Label("Archive", systemImage: "archivebox") }
                    .accessibilityIdentifier("archiveSubject")
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 15, weight: .bold)).rotationEffect(.degrees(90))
                    .frame(width: 34, height: 48).foregroundStyle(.secondary).contentShape(Rectangle())
            }
            .accessibilityLabel(Text("More"))
            .accessibilityIdentifier("subjectMenu-\(subject.name)")
            // asked beside the subject it is about, not in the middle of the screen
            .confirmationDialog(Text("Archive subject?"), isPresented: $asking, titleVisibility: .visible) {
                Button("Archive", action: onArchive).accessibilityIdentifier("confirmArchiveSubject")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("\(subject.name) leaves the home screen. All its study history stays, and you can bring it back in Settings.")
            }
        }
        .padding(.leading, 20).padding(.trailing, 6)
        .fixedSize(horizontal: false, vertical: true)   // the colour bar must not stretch a short list
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
