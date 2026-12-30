import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var sync = SanadSync.shared
    @ObservedObject private var sound = SoundPlayer.shared
    @ObservedObject private var drive = DriveSync.shared
    @ObservedObject private var forest = ForestSync.shared
    @ObservedObject private var content = ContentStore.shared
    @State private var exports: (json: URL, csv: URL)? = nil
    @State private var pickingFolder = false
    @State private var forestEmail = ""
    @State private var forestPassword = ""
    @State private var forestPage: ForestSignIn? = nil
    @State private var shelf: Theme.Shelf?
    @State private var showOldSignIn = false
    @State private var older = 0
    @State private var pickingBackup = false
    @State private var pickingContent = false
    @ObservedObject private var relay = RelaySync.shared
    @State private var relayURL = RelaySync.shared.urlText
    @State private var relayToken = ""
    @State private var linkingLaptop = false
    @Environment(\.openURL) private var openURL
    @State private var backupFile: URL? = nil
    @State private var restoreMessage: String? = nil
    @State private var addingReason = false

    var body: some View {
        Form {
            Group {
            appearanceSection
            worldSection
            planningSection
            heatmapSection
            soundSection
            studyingSection
            stopsSection
            booksSection
            oneTapSection
            googleDriveSection
            driveSection
            contentSection
            forestSection
            sanadSection
            dataSection
            if !store.archivedSubjects.isEmpty { archivedSection }
            Section {
                NavigationLink { CreditsScreen() } label: { Label("Pictures and thanks", systemImage: "photo.artframe") }.accessibilityIdentifier("credits")
                LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0")
            }
            }
            .themedRows()
        }
        .scrollContentBackground(.hidden)
        .background(WorldBackdrop(style: .live))
        .navigationTitle(Text("Settings"))
        // on the whole form: hung on a section it opened and closed again
        .sheet(isPresented: $linkingLaptop) { LaptopLinkSheet().appEnvironment(settings) }
        .sheet(isPresented: $addingReason) { ReasonEditor(tint: settings.theme.accent) { _ in }.appEnvironment(settings) }
        .sheet(item: $forestPage) { page in
            ForestSignInSheet(signIn: page) { answer in
                if case .older(let email) = answer { forestEmail = email; showOldSignIn = true }
                Task { await forest.finish(page, answer, store: store, settings: settings) }
            }
        }
        .fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { drive.link(url, store: store) }
        }
        .overlay(alignment: .bottomLeading) {
            if LaunchOptions.isUITest {
                VStack(spacing: 0) {
                    TestProbe(id: "settingsLastSound", value: sound.lastPlayed.isEmpty ? "-" : sound.lastPlayed)
                    TestProbe(id: "settingsPlayCount", value: Fmt.num(sound.playCount))
                    TestProbe(id: "pendingCount", value: Fmt.num(store.pendingSync.count))
                    TestProbe(id: "repeatValue", value: Fmt.num(settings.repeatSeconds))
                    TestProbe(id: "driveRows", value: Fmt.num(drive.rows))
                    TestProbe(id: "driveRestored", value: Fmt.num(drive.restored))
                    TestProbe(id: "forestImported", value: Fmt.num(forest.lastImported))
                    TestProbe(id: "forestPushed", value: Fmt.num(forest.lastPushed))
                    TestProbe(id: "sessionCount", value: Fmt.num(store.sessions.count))
                    TestProbe(id: "themeValue", value: settings.themeID)
                    TestProbe(id: "heatColorValue", value: settings.heatColorHex)
                }
            }
        }
        .background(
            Color.clear.fileImporter(isPresented: $pickingBackup, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url), let b = try? Store.decodeBackup(data) {
                    restoreMessage = restoreSummary(RelaySync.shared.bringBack(b, store: store, settings: settings))
                } else {
                    restoreMessage = Lang.t("This is not a SlidePace backup file.")
                }
            }
        )
        .background(
            Color.clear.fileImporter(isPresented: $pickingContent, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                content.install(fileAt: url)
                store.evaluateAchievements(announce: true)
            }
        )
        .onAppear { refreshFiles() }
        .task(id: "\(store.sessions.count) \(forest.isConnected) \(forest.lastPushed)") { older = forest.isConnected ? forest.waiting(store: store, since: .distantPast).count : 0 }
        .onChange(of: store.sessions.count) { _, _ in refreshFiles() }
    }

    // MARK: Sections

    private var appearanceSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label("Theme", systemImage: "paintpalette").font(.subheadline.weight(.semibold))
                ShelfPicker(shelf: Binding(get: { shelf ?? settings.theme.group }, set: { shelf = $0 }))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top)], spacing: 16) {
                    if (shelf ?? settings.theme.group) == .mine { AddWorldTile { settings.themeID = $0 } }
                    ForEach(Theme.all.filter { $0.group == shelf ?? settings.theme.group }) { t in ThemeSwatch(theme: t, selected: settings.themeID == t.id) { settings.themeID = t.id } }
                }
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("themePicker")
            VStack(alignment: .leading, spacing: 12) {
                Label("Icon style", systemImage: "paintbrush").font(.subheadline.weight(.semibold))
                ArtStylePicker(style: $settings.artStyle)
                Text("One choice for every icon in the app, the achievements and the widgets too. Automatic: pixel in the pixel worlds, painted in all the others.").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
            Picker(selection: $settings.language) {
                Text(verbatim: "English").tag("en")
                Text(verbatim: "العربية").tag("ar")
            } label: { Label("Language", systemImage: "globe") }
            .accessibilityIdentifier("languagePicker")
        } header: { Text("Appearance") }
    }

    private var worldSection: some View {
        Section {
            Toggle("Living world", isOn: $settings.worldOn).accessibilityIdentifier("settingsWorld")
            if settings.worldOn {
                Picker("Movement", selection: $settings.worldMotion) { ForEach(WorldMotion.allCases) { Text($0.title).tag($0) } }
                    .accessibilityIdentifier("settingsWorldMotion")
                Toggle("While studying too", isOn: $settings.worldInSession).accessibilityIdentifier("settingsWorldSession")
                Toggle("Rests when you don't touch the screen", isOn: $settings.worldRests).accessibilityIdentifier("settingsWorldRests")
                Toggle("Grows with today's hours", isOn: $settings.worldGrows).accessibilityIdentifier("settingsWorldGrows")
            }
            NavigationLink { WorldsScreen() } label: { Label("See the worlds full screen", systemImage: "sparkles") }.accessibilityIdentifier("settingsWorlds")
        } header: { Text("World") } footer: {
            Text("Every theme has its own world. The closer you get to today's goal, the more awake it becomes: brighter, and with more in the air. To save the battery it glides to a halt after 25 seconds without a touch while you study (90 on the other screens) and moves again when you touch it. It stays still in Low Power Mode, when the iPad is hot, and when Reduce Motion is on.")
        }
    }

    private var planningSection: some View {
        Section {
            Stepper(value: $settings.weeklyGoalHours, in: 1...100) {
                LabeledContent("Weekly goal") {
                    Text(Fmt.duration(Double(settings.weeklyGoalHours) * 3600)).monospacedDigit().accessibilityIdentifier("weeklyGoalValue")
                }
            }
            .accessibilityIdentifier("settingsWeeklyGoal")
            Stepper(value: $settings.defaultLessonHours, in: 0.5...12, step: 0.5) {
                LabeledContent("A lesson / PDF takes") {
                    Text(Fmt.duration(settings.defaultLessonHours * 3600)).monospacedDigit().accessibilityIdentifier("lessonHoursValue")
                }
            }
            .accessibilityIdentifier("lessonHoursStepper")
            Picker("The week begins on", selection: $settings.weekStart) {
                Text(verbatim: Heat.weekday(2)).tag(2); Text(verbatim: Heat.weekday(1)).tag(1); Text(verbatim: Heat.weekday(7)).tag(7); Text("As on the iPad").tag(0)
            }
            .accessibilityIdentifier("settingsWeekStart")
            Toggle("Each day's lectures on the home screen", isOn: $settings.scheduleOn).accessibilityIdentifier("settingsSchedule")
            NavigationLink { PlanScreen() } label: { Label("Committees and lessons", systemImage: "graduationcap") }
                .accessibilityIdentifier("settingsPlan")
        } header: {
            Text("Plan and challenges")
        } footer: {
            Text("Until the app knows your pace, a lesson is guessed at this length. After you finish a few, it uses your real times.")
        }
    }

    private var heatmapSection: some View {
        Section {
            HStack(spacing: 10) {
                ForEach(Palette.heat, id: \.self) { hex in
                    Button { settings.heatColorHex = hex } label: {
                        Circle().fill(Color(hex: hex)!)
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(Color.primary.opacity(settings.heatColorHex == hex ? 0.9 : 0), lineWidth: 2.5).padding(-4))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("heatColor-\(hex)")
                }
                Spacer(minLength: 0)
                ColorPicker("", selection: Binding(get: { settings.heatColor }, set: { settings.heatColorHex = $0.hexString }), supportsOpacity: false)
                    .labelsHidden()
                    .accessibilityIdentifier("heatColorPicker")
            }
            .padding(.vertical, 4)
            HStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { l in
                    RoundedRectangle(cornerRadius: 4).fill(Heat.color(l, base: settings.heatColor)).frame(height: 18)
                }
            }
            Stepper(value: $settings.dailyGoalHours, in: 1...14) {
                LabeledContent("Daily goal") { Text(Fmt.duration(settings.dailyGoalSeconds)).monospacedDigit().accessibilityIdentifier("goalValue") }
            }
            .accessibilityIdentifier("goalStepper")
        } header: {
            Text("Heatmap")
        } footer: {
            Text("Squares get darker the more you study. A full-colour day means you reached your daily goal.")
        }
    }

    private var soundSection: some View {
        Section {
            Picker(selection: $settings.sound) {
                ForEach(SoundOption.allCases) { o in Text(o.title).tag(o) }
            } label: {
                Label("Sound", systemImage: "bell")
            }
            .accessibilityIdentifier("soundPicker")
            .onChange(of: settings.sound) { _, new in sound.play(new) }

            Button {
                sound.play(settings.sound)
            } label: {
                Label("Play sound", systemImage: "play.circle")
            }
            .disabled(settings.sound == .none)
            .accessibilityIdentifier("previewSound")

            Picker(selection: $settings.repeatSeconds) {
                Text("Once").tag(0)
                Text("Every 30 seconds").tag(30)
                Text("Every minute").tag(60)
                Text("Every 2 minutes").tag(120)
            } label: {
                Label("Remind me", systemImage: "repeat")
            }
            .accessibilityIdentifier("repeatPicker")
        } header: {
            Text("When a slide's time is up")
        } footer: {
            Text("You can also mute a single session from the speaker button on the timer screen.")
        }
    }

    private var cardLine: String {
        switch SessionCardCenter.shared.support {
        case .card: return Lang.t("Time, slides and buttons in Notification Center while you study.")
        case .switchedOff: return Lang.t("Turned off for SlidePace in the iPad's Settings › Apps › SlidePace › Live Activities.")
        case .notification: return Lang.t("Shown as a quiet notification (this installation has no widgets).")
        }
    }

    private var studyingSection: some View {
        Section {
            Toggle(isOn: $settings.sessionCard) {
                SwitchLabel(title: "Session on the Lock Screen", symbol: "lock.ipad", detail: cardLine)
            }
            .accessibilityIdentifier("sessionCardToggle")
            Toggle(isOn: $settings.autoFloat) {
                SwitchLabel(title: "Floating window when I leave the app", symbol: "pip",
                            detail: settings.autoFloat ? Lang.t("On: a small window stays over other apps. It uses more battery.") : Lang.t("Off: nothing follows you. The timer keeps running."))
            }
            .accessibilityIdentifier("autoFloatToggle")
            if BellAlarm.isPossible {
                Toggle(isOn: $settings.bellBreaksThrough) {
                    SwitchLabel(title: "Bell rings like an alarm", symbol: "alarm", detail: Lang.t("The end of a countdown is heard in silent mode and Focus too."))
                }
                .accessibilityIdentifier("bellAlarmToggle")
                .onChange(of: settings.bellBreaksThrough) { _, on in if on { Task { await BellAlarm.ask() } } }
            }
            NoticesOffRow()
            Picker(selection: $settings.alarm) {
                ForEach(AlarmTune.allCases) { t in Text(t.title).tag(t) }
            } label: {
                Label("When the time is up", systemImage: "music.note")
            }
            .accessibilityIdentifier("alarmPicker")
            .onChange(of: settings.alarm) { _, t in sound.ring(t) }
            HStack(spacing: 14) {
                Label("How loud", systemImage: "speaker.wave.2")
                Slider(value: Binding(get: { Double(settings.alarmVolume) }, set: { settings.alarmVolume = Int($0) }), in: 10...100, step: 5) { Text("How loud") } onEditingChanged: { on in if !on { sound.ring() } }
                    .accessibilityIdentifier("alarmVolume")
            }
            Button { sound.ring() } label: { Label("Listen", systemImage: "bell.and.waves.left.and.right") }
                .accessibilityIdentifier("previewBell")
            Toggle(isOn: $settings.keepAwake) {
                Label("Keep the screen awake", systemImage: "sun.max")
            }
            .accessibilityIdentifier("keepAwakeToggle")
            Toggle(isOn: $settings.realmNews) {
                SwitchLabel(title: "Kingdom news outside the game", symbol: "crown", detail: Lang.t("Off: you hear of it only inside the kingdom."))
            }
            .accessibilityIdentifier("realmNewsToggle")
        } header: {
            Text("Studying")
        } footer: {
            Text("Swipe down from the top of the screen while you study: the card shows the time left, the slides done and today's hours, with buttons for the next slide and pause. You can still float the timer once by hand with the button next to the speaker.")
        }
    }

    /// Every stop is counted. What it was for is asked, if you like.
    private var stopsSection: some View {
        Section {
            Picker(selection: $settings.askAfterMinutes) {
                ForEach([1, 3, 5, 10], id: \.self) { n in Text(Lang.f("Stops of %@ or more", Fmt.duration(Double(n) * 60))).tag(n) }
                Text("Never").tag(0)
            } label: { Label("Ask me what it was", systemImage: "questionmark.bubble") }
            .accessibilityIdentifier("askAfter")
            Picker(selection: $settings.callBackMinutes) {
                ForEach([5, 10, 15, 20, 30, 45], id: \.self) { n in Text(Lang.f("After %@", Fmt.duration(Double(n) * 60))).tag(n) }
                Text("Never").tag(0)
            } label: { Label("Call me back", systemImage: "bell.and.waves.left.and.right") }
            .accessibilityIdentifier("callBack")
            ForEach(settings.ownReasons) { r in
                HStack(spacing: 12) {
                    Image(systemName: r.symbol).foregroundStyle(r.lost ? StopTint.lost : StopTint.needed).frame(width: 26)
                    Text(verbatim: r.name)
                    Spacer()
                    Text(r.lost ? "Lost time" : "Needed time").font(.subheadline).foregroundStyle(.secondary)
                    Button { settings.ownReasons.removeAll { $0.id == r.id } } label: { Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(.secondary).frame(width: 30, height: 30).contentShape(Rectangle()) }
                        .buttonStyle(.borderless).accessibilityLabel(Text(Lang.f("Remove %@", r.name))).accessibilityIdentifier("reasonRemove-\(r.name)")
                }
            }
            Button { addingReason = true } label: { Label("Add your own reason", systemImage: "plus") }.accessibilityIdentifier("reasonNew")
            NavigationLink { StopsScreen() } label: { Label("Where the time goes", systemImage: "hourglass") }.accessibilityIdentifier("settingsStops")
        } header: { Text("Stops") } footer: {
            Text("When you pause, the stop is counted on its own: how long, when, and what for if you say it. It is never part of your study time. If a stop gets long, you are called back.")
        }
    }

    /// The library: a book for every month.
    private var booksSection: some View {
        Section {
            Button { LibraryBell.shared.open = "" } label: { Label("Open the library", systemImage: "books.vertical") }.accessibilityIdentifier("settingsLibrary")
            Toggle(isOn: $settings.reviewOn) { SwitchLabel(title: "Tell me when a chapter is written", symbol: "book.closed", detail: Lang.t("Every Monday for the week that ended, and on the first when a book is finished.")) }
                .accessibilityIdentifier("reviewToggle")
            if settings.reviewOn {
                Picker(selection: $settings.reviewHour) { ForEach(6...22, id: \.self) { h in Text(verbatim: "\(h):00").tag(h) } } label: { Label("At", systemImage: "clock") }.accessibilityIdentifier("reviewHour")
            }
            HStack(spacing: 12) {
                Label("Your name", systemImage: "signature")
                Spacer(minLength: 12)
                TextField("As it should stand in your books", text: $settings.ownerName).multilineTextAlignment(.trailing).submitLabel(.done).accessibilityIdentifier("ownerName")
            }
            NavigationLink { CoversScreen() } label: { Label("Covers", systemImage: "book.closed.fill") }.accessibilityIdentifier("settingsCovers")
        } header: { Text("Library") } footer: { Text("Every month is a book and every week a chapter in it. The first one is December 2026.") }
    }

    private var driveSection: some View {
        Section {
            if drive.isLinked {
                LabeledContent {
                    Text(drive.folderName ?? "–").accessibilityIdentifier("driveFolder")
                } label: {
                    Label("Folder", systemImage: "folder")
                }
                if let last = drive.lastSync {
                    LabeledContent("Last saved") {
                        Text("\(Text(last, format: .dateTime.hour().minute())) · \(Fmt.num(drive.rows)) entries")
                    }
                }
                if drive.restored > 0 {
                    Label(Lang.f("Restored %@ sessions from the log", Fmt.num(drive.restored)), systemImage: "arrow.down.doc")
                        .foregroundStyle(Palette.under)
                }
                if drive.lastRestore.total > 0 {
                    Text(restoreSummary(drive.lastRestore)).font(.footnote).foregroundStyle(Palette.under)
                        .accessibilityIdentifier("restoreSummary")
                }
                Button {
                    Task { await drive.sync(store: store) }
                } label: { Label("Save now", systemImage: "arrow.triangle.2.circlepath") }
                .disabled(drive.isBusy)
                .accessibilityIdentifier("driveSyncButton")
                Button { pickingFolder = true } label: { Label("Choose another folder", systemImage: "folder.badge.gearshape") }
                Button(role: .destructive) { drive.unlink() } label: { Label("Stop saving to this folder", systemImage: "xmark.circle") }
            } else {
                Button { pickingFolder = true } label: { Label("Choose a folder", systemImage: "folder.badge.plus") }
                    .accessibilityIdentifier("driveChooseButton")
            }
            if let err = drive.error {
                Text(err).font(.footnote).foregroundStyle(Palette.over)
            }
        } header: {
            Text("Backup folder (iCloud Drive or a drive)")
        } footer: {
            Text("For folders the Files picker can choose (iCloud Drive, a USB drive, a Mac server). SlidePace keeps SlidePace-log.csv and SlidePace-backup.json there, plus your content folder. Not for On My iPad › SlidePace, which is deleted with the app.")
        }
    }

    private var oneTapSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("1. Shortcuts app › + › add the action “Next slide” (SlidePace) › name it Next slide.")
                Text("2. Settings › Accessibility › Touch › AssistiveTouch › on.")
                Text("3. Custom Actions › Single-Tap › Next slide. (Double-Tap › Undo last slide, Long Press › Pause or resume.)")
                Text("4. Idle Opacity low, and drag the button next to the floating timer.").foregroundStyle(.secondary)
            }
            .font(.footnote)
            Button { openURL(URL(string: "shortcuts://")!) } label: { Label("Open Shortcuts", systemImage: "square.2.layers.3d") }
                .accessibilityIdentifier("openShortcutsSlide")
        } header: {
            Text("One tap = next slide, from any app")
        } footer: {
            Text("The AssistiveTouch button stays on the screen over every app. One tap counts the slide straight away, even while you read in another app. You can also say “Hey Siri, next slide in SlidePace”.")
        }
    }

    private var googleDriveSection: some View {
        Section {
            TextField("Relay link (ends with /exec)", text: $relayURL)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .accessibilityIdentifier("relayURLField")
            SecureField(relay.hasToken ? Lang.t("Token saved, type to replace it") : Lang.t("Token"), text: $relayToken)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .accessibilityIdentifier("relayTokenField")
            Button {
                relay.configure(url: relayURL, token: relayToken)
                relayToken = ""
                Task { await relay.test() }
            } label: { Label("Save and test", systemImage: "checkmark.shield") }
            .disabled(relayURL.trimmed.isEmpty || (relayToken.trimmed.isEmpty && !relay.hasToken))
            .accessibilityIdentifier("relaySaveTest")
            LabeledContent("Last saved to Drive") {
                Text(relay.lastSaved.map { Heat.formatter("dMMMjm").string(from: $0) } ?? Lang.t("Never"))
                    .accessibilityIdentifier("relayLastSaved")
            }
            Button {
                Task { await relay.send(store: store, settings: settings, force: true) }
            } label: { Label("Save to Google Drive now", systemImage: "icloud.and.arrow.up") }
            .disabled(!relay.isConfigured || relay.isBusy)
            .accessibilityIdentifier("relaySendNow")
            Button {
                Task { _ = await relay.restore(store: store, settings: settings) }
            } label: { Label("Restore from Google Drive", systemImage: "arrow.down.doc") }
            .disabled(!relay.isConfigured || relay.isBusy)
            .accessibilityIdentifier("relayRestore")
            if relay.isBusy { ProgressView() }
            if let s = relay.status {
                Text(s).font(.footnote).foregroundStyle(Palette.under).accessibilityIdentifier("relayStatus")
            }
            if let e = relay.error {
                Text(e).font(.footnote).foregroundStyle(Palette.over).accessibilityIdentifier("relayError")
            }
            if relay.isConfigured {
                Button { linkingLaptop = true } label: { Label("Connect a laptop", systemImage: "laptopcomputer") }
                    .accessibilityIdentifier("relayLaptop")
                Button(role: .destructive) { relay.forget(); relayURL = "" } label: { Label("Remove link and token", systemImage: "xmark.circle") }
                    .accessibilityIdentifier("relayForget")
            }
            if let backupFile {
                ShareLink(item: backupFile) { Label("Share a backup file", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("shareBackupNow")
            }
            Button { pickingBackup = true } label: { Label("Restore from a file", systemImage: "doc") }
                .accessibilityIdentifier("restoreFromDrive")
            if let restoreMessage {
                Text(restoreMessage).font(.footnote).foregroundStyle(Palette.under)
            }
        } header: {
            Text("Backup to Google Drive")
        } footer: {
            Text("Uses the Drive Relay script in your own Google account. SlidePace saves SlidePace-backup.json and SlidePace-log.csv in Google Drive › SlidePace after every session and whenever you leave the app, plus one dated copy a day in SlidePace › history. Your own covers and backgrounds go along, except films of more than 6 MB. After reinstalling: paste the link and token again, then Restore from Google Drive. The token stays in this iPad's Keychain and is never put in the backup.")
        }
    }

    private var contentSection: some View {
        Section {
            LabeledContent("Extra achievements") {
                Text(Fmt.num(content.extraAchievements.count)).accessibilityIdentifier("contentCount")
            }
            LabeledContent("Extra quotes") { Text(Fmt.num(content.quotes.count)) }
            TextField("Content link (optional, https://…/content.json)", text: $settings.contentURL)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .accessibilityIdentifier("contentURLField")
            Button { pickingContent = true } label: { Label("Add a content file", systemImage: "doc.badge.plus") }
                .accessibilityIdentifier("addContentFile")
            Button {
                Task {
                    if let url = URL(string: settings.contentURL.trimmed), !settings.contentURL.trimmed.isEmpty {
                        await content.update(from: url)
                    }
                    await drive.sync(store: store)
                    store.evaluateAchievements(announce: true)
                }
            } label: { Label("Check for new content", systemImage: "sparkles") }
            .accessibilityIdentifier("checkContent")
            if let s = content.status {
                Text(s).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("contentStatus")
            }
        } header: {
            Text("New achievements and challenges")
        } footer: {
            Text("New achievements, challenges, quotes and pictures arrive without a new version of the app: they are read from a folder named SlidePace-content inside your backup folder (or from the link above) every time the app opens.")
        }
    }

    private var forestSection: some View {
        Section {
            if forest.isConnected {
                LabeledContent {
                    Text(forest.email?.isEmpty == false ? forest.email! : Lang.t("Connected")).accessibilityIdentifier("forestAccount")
                } label: {
                    Label("Forest", systemImage: "tree")
                }
                Toggle("Plant a tree for every session", isOn: $settings.forestPush)
                    .accessibilityIdentifier("forestPushToggle")
                Toggle("Bring in new Forest sessions", isOn: $settings.forestAutoImport)
                    .accessibilityIdentifier("forestImportToggle")
                Button {
                    Task { await forest.syncAll(store: store, settings: settings) }
                } label: { Label("Sync with Forest now", systemImage: "arrow.triangle.2.circlepath") }
                .disabled(forest.isBusy)
                .accessibilityIdentifier("forestSyncButton")
                Button {
                    Task { await forest.importHistory(store: store, full: true) }
                } label: { Label("Bring in everything again and check it", systemImage: "checkmark.shield") }
                .disabled(forest.isBusy)
                .accessibilityIdentifier("forestFullButton")
                if older > 0 {
                    Button {
                        Task { await forest.plantPending(store: store, settings: settings, everything: true) }
                    } label: { Label(Lang.f("Send %@ SlidePace sessions Forest doesn't have", Fmt.num(older)), systemImage: "arrow.up.circle") }
                    .disabled(forest.isBusy)
                    .accessibilityIdentifier("forestSendAll")
                }
                let today = forest.today(store: store)
                LabeledContent("Today in Forest") {
                    Text(Lang.f("%@ of %@", Fmt.duration(today.inForest), Fmt.duration(today.here))).monospacedDigit()
                        .foregroundStyle(today.here - today.inForest < 60 ? Palette.under : .secondary)
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("forestToday")
                if let c = forest.check {
                    LabeledContent("In Forest") { Text(verbatim: ForestCheckLines.forest(c)).monospacedDigit() }
                    LabeledContent("Here") {
                        HStack(spacing: 6) {
                            Image(systemName: c.complete ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            Text(Lang.f("%@ sessions", Fmt.num(c.here))).monospacedDigit()
                        }
                        .foregroundStyle(c.complete ? Palette.under : Palette.over)
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("forestCheck")
                    if let d = c.oldest { LabeledContent("Oldest session") { Text(verbatim: Heat.formatter("dMMMyyyy").string(from: d)) } }
                    if let line = ForestCheckLines.verdict(c) {
                        Text(verbatim: line).font(.footnote).foregroundStyle(c.gap ? Color.orange : Color.secondary)
                            .accessibilityIdentifier("forestVerdict")
                    }
                }
                Button(role: .destructive) { forest.disconnect() } label: { Label("Disconnect Forest", systemImage: "xmark.circle") }
                    .accessibilityIdentifier("forestDisconnect")
            } else {
                Button {
                    forestPage = ForestSignIn()
                } label: { Label("Sign in with my Forest account", systemImage: "person.crop.circle.badge.checkmark").fontWeight(.semibold) }
                .disabled(forest.isBusy)
                .accessibilityIdentifier("forestSignIn")
                DisclosureGroup(isExpanded: $showOldSignIn) {
                    TextField("Forest email", text: $forestEmail)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("forestEmailField")
                    SecureField("Forest password", text: $forestPassword)
                        .accessibilityIdentifier("forestPasswordField")
                    Button {
                        let e = forestEmail, p = forestPassword
                        forestPassword = ""
                        Task { await forest.signIn(email: e, password: p, store: store, settings: settings) }
                    } label: { Label("Connect and import my history", systemImage: "link") }
                    .disabled(forestEmail.trimmed.isEmpty || forestPassword.isEmpty || forest.isBusy)
                    .accessibilityIdentifier("forestConnectButton")
                } label: {
                    Text("Older account: email and password").accessibilityIdentifier("forestOldSignIn")
                }
            }
            if forest.isBusy { ProgressView() }
            if !forest.status.isEmpty {
                Text(forest.status).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("forestStatus")
            }
        } header: {
            Text("Forest")
        } footer: {
            Text("Brings in all your Forest history, and plants a tree in Forest with the same time and length as soon as a session ends (tagged with the subject name when you have a Forest tag with that name). Forest needs at least 10 minutes, so short sessions of a subject are added together. If there was no internet, they are sent the next time the app opens. If Forest was running at the same time, that time is counted once. You sign in on Forest's own page (Apple or email), so SlidePace never sees your password; it keeps only the pass Forest gives it, in this iPad's Keychain. Forest has no official link, so this uses the same connection as the Forest browser extension and may stop working if Forest changes it.")
        }
    }

    private var sanadSection: some View {
        Section {
            TextField("https://…", text: $settings.webhookURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("webhookField")
            SecureField("Secret (optional)", text: $settings.webhookSecret)
                .accessibilityIdentifier("secretField")
            Toggle("Send after every session", isOn: $settings.autoSend)
                .accessibilityIdentifier("autoSendToggle")
            Button {
                Task { await sync.sendTest(store: store, settings: settings) }
            } label: {
                Label("Send a test", systemImage: "paperplane")
            }
            .disabled(!settings.hasWebhook || sync.status == .sending)
            .accessibilityIdentifier("sendTestButton")
            Button {
                Task { await sync.sendPending(store: store, settings: settings) }
            } label: {
                Label("Send unsent sessions (\(Fmt.num(store.pendingSync.count)))", systemImage: "arrow.up.circle")
            }
            .disabled(!settings.hasWebhook || store.pendingSync.isEmpty || sync.status == .sending)
            .accessibilityIdentifier("sendPendingButton")
            if !sync.statusText.isEmpty {
                Text(sync.statusText)
                    .font(.footnote)
                    .foregroundStyle(statusColor)
                    .accessibilityIdentifier("webhookStatus")
            }
        } header: {
            Text("Sanad")
        } footer: {
            Text("Each finished session is sent as JSON (subject, lesson, minutes, pages, time per page and per slide) to this link, for example an n8n webhook your agent reads. The secret is sent as a Bearer token.")
        }
    }

    private func refreshFiles() {
        exports = Exporter.writeFiles(store: store)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("export", isDirectory: true)
            .appendingPathComponent(Backup.fileName)
        if let d = try? BackupOutbox.data(store: store, settings: settings), (try? d.write(to: url, options: .atomic)) != nil {
            backupFile = url
        }
    }

    private func restoreSummary(_ r: Backup.Result) -> String {
        Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements",
               Fmt.num(r.sessions), Fmt.num(r.lessons), Fmt.num(r.coffee), Fmt.num(r.achievements))
    }

    private var dataSection: some View {
        Section {
            if let backupFile {
                ShareLink(item: backupFile) { Label("Save a full backup file", systemImage: "externaldrive.badge.checkmark") }
                    .accessibilityIdentifier("exportBackup")
            }
            Button { pickingBackup = true } label: { Label("Restore from a backup file", systemImage: "arrow.down.doc") }
                .accessibilityIdentifier("restoreBackupButton")
            if let restoreMessage {
                Text(restoreMessage).font(.footnote).foregroundStyle(Palette.under).accessibilityIdentifier("restoreMessage")
            }
            if let exports {
                ShareLink(item: exports.csv) { Label("Export study log (CSV)", systemImage: "tablecells") }
                    .accessibilityIdentifier("exportCSV")
                ShareLink(item: exports.json) { Label("Export everything (JSON)", systemImage: "curlybraces") }
                    .accessibilityIdentifier("exportJSON")
            }
            LabeledContent("Sessions saved", value: Fmt.num(store.sittings.count))
            LabeledContent("Notes", value: Fmt.num(store.notes.count))
        } header: {
            Text("Your data")
        } footer: {
            Text("Saved sessions are permanent: they cannot be changed or deleted, only given notes. A full copy is also kept in the Files app: On My iPad › SlidePace.")
        }
    }

    private var archivedSection: some View {
        Section {
            ForEach(store.archivedSubjects) { s in
                HStack {
                    Circle().fill(s.color).frame(width: 10, height: 10)
                    Text(s.name)
                    Spacer()
                    Button("Bring back") { store.setArchived(false, for: s.id) }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("unarchive-\(s.name)")
                }
            }
        } header: { Text("Archived subjects") }
    }

    private var statusColor: Color {
        switch sync.status {
        case .delivered: return Palette.under
        case .failed: return Palette.over
        default: return .secondary
        }
    }
}

/// A theme as a postcard of its world.
struct ThemeSwatch: View {
    let theme: Theme
    let selected: Bool
    var prefix = "theme"
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let id = theme.worldID(scheme)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    theme.background ?? Color(uiColor: .systemGroupedBackground)
                    if let i = WorldLibrary.shared.postcard(id) { Image(uiImage: i).resizable().scaledToFill() }
                }
                .frame(height: 96)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: min(14, theme.radius), style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: min(14, theme.radius), style: .continuous)
                    .strokeBorder(selected ? Color.primary : Color.primary.opacity(0.15), lineWidth: selected ? 3 : 1))
                HStack(spacing: 5) {
                    if selected { Image(systemName: "checkmark.circle.fill").font(.footnote) }
                    Text(verbatim: theme.title).font(theme.titleFont(15)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .foregroundStyle(.primary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityIdentifier("\(prefix)-\(theme.id)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A switch's symbol, its name, and one line about what it does. The symbol stands beside the name, as in every other row.
private struct SwitchLabel: View {
    let title: LocalizedStringKey
    let symbol: String
    let detail: String
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol)
        }
    }
}
