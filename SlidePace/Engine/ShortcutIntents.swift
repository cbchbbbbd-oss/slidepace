import AppIntents
import UniformTypeIdentifiers

/// Actions SlidePace gives the Shortcuts app. With them, an automation saves the full backup
/// to Google Drive every time you leave the app (Google Drive doesn't let apps keep a folder of their own).
enum BackupOutbox {
    static let lastKey = "lastShortcutBackup"
    static let fileName = Backup.fileName

    /// The full backup, also kept in On My iPad › SlidePace so any shortcut can pick it up.
    @MainActor static func data(store: Store = .shared, settings: AppSettings = .shared) throws -> Data {
        try store.backupData(settings: settings.backupValues(), edits: RelaySync.shared.words(store: store, settings: settings))
    }

    @MainActor static func writeToDocuments(store: Store = .shared, settings: AppSettings = .shared) {
        let dir = Store.documentsExportURL.deletingLastPathComponent()
        guard let d = try? data(store: store, settings: settings) else { return }
        try? d.write(to: dir.appendingPathComponent(fileName), options: .atomic)
    }

    static var lastShortcutBackup: Date? { UserDefaults.standard.object(forKey: lastKey) as? Date }
}

struct GetBackupIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Trace backup"
    static let description = IntentDescription("The full Trace backup file (sessions, plans, coffee, achievements, settings), to save in Google Drive.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let d = try BackupOutbox.data()
        UserDefaults.standard.set(Date(), forKey: BackupOutbox.lastKey)
        return .result(value: IntentFile(data: d, filename: BackupOutbox.fileName, type: .json))
    }
}

struct RestoreBackupIntent: AppIntent {
    static let title: LocalizedStringResource = "Restore Trace backup"
    static let description = IntentDescription("Brings back everything in a Trace backup file. Nothing on this iPad is removed.")

    @Parameter(title: "Backup file", supportedTypeIdentifiers: ["public.json"])
    var file: IntentFile

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let b = try? Store.decodeBackup(file.data) else {
            return .result(dialog: IntentDialog(stringLiteral: Lang.t("This is not a Trace backup file.")))
        }
        let r = RelaySync.shared.bringBack(b, store: .shared, settings: .shared)
        return .result(dialog: IntentDialog(stringLiteral: Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements",
                                                                  Fmt.num(r.sessions), Fmt.num(r.lessons), Fmt.num(r.coffee), Fmt.num(r.achievements))))
    }
}

struct LogCoffeeIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a coffee"
    static let description = IntentDescription("Adds one cup of coffee to today in Trace.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        Store.shared.addCoffee()
        return .result(dialog: IntentDialog(stringLiteral: Lang.f("Coffee logged: %@ today", Fmt.num(Store.shared.coffeeCount()))))
    }
}

// MARK: One tap from anywhere (AssistiveTouch, Siri, a keyboard shortcut)

enum SessionIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noSession
    var localizedStringResource: LocalizedStringResource { "Start a session in Trace first." }
}

struct NextSlideIntent: AppIntent {
    static let title: LocalizedStringResource = "Next slide"
    static let description = IntentDescription("Counts the slide and starts the next one in the running Trace session. With the stopwatch or a countdown it pauses or resumes.")

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let c = SessionController.current else { throw SessionIntentError.noSession }
        if c.engine.hasSlides { c.nextSlide() } else { c.togglePause() }
        return .result()
    }
}

struct UndoSlideIntent: AppIntent {
    static let title: LocalizedStringResource = "Undo last slide"

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let c = SessionController.current else { throw SessionIntentError.noSession }
        c.undo()
        return .result()
    }
}

struct PauseResumeIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause or resume Trace"

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let c = SessionController.current else { throw SessionIntentError.noSession }
        c.togglePause()
        return .result()
    }
}

/// Studying begins at once, without choosing a subject.
struct StartCountdownIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a study countdown"
    static let description = IntentDescription("Opens Trace and starts a countdown right away. Choose the subject when you save it.")
    static let openAppWhenRun = true

    @Parameter(title: "Minutes", default: 60, inclusiveRange: (5, 180))
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickStart.shared.countdown(minutes: minutes)
        return .result()
    }
}

struct SlidePaceShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NextSlideIntent(), phrases: ["Next slide in \(.applicationName)", "\(.applicationName) next slide"],
                    shortTitle: "Next slide", systemImageName: "forward.end.fill")
        AppShortcut(intent: UndoSlideIntent(), phrases: ["Undo slide in \(.applicationName)"],
                    shortTitle: "Undo slide", systemImageName: "arrow.uturn.backward")
        AppShortcut(intent: PauseResumeIntent(), phrases: ["Pause \(.applicationName)"],
                    shortTitle: "Pause or resume", systemImageName: "playpause.fill")
        AppShortcut(intent: StartCountdownIntent(), phrases: ["Start studying in \(.applicationName)", "Start a countdown in \(.applicationName)"],
                    shortTitle: "Start a countdown", systemImageName: "hourglass")
        AppShortcut(intent: BeginStudyIntent(), phrases: ["Start a Pomodoro in \(.applicationName)", "\(.applicationName) Pomodoro"],
                    shortTitle: "Start a Pomodoro", systemImageName: "timer")
        AppShortcut(intent: GetBackupIntent(), phrases: ["Back up \(.applicationName)"],
                    shortTitle: "Get backup", systemImageName: "externaldrive.badge.checkmark")
        AppShortcut(intent: RestoreBackupIntent(), phrases: ["Restore \(.applicationName)"],
                    shortTitle: "Restore backup", systemImageName: "arrow.down.doc")
        AppShortcut(intent: LogCoffeeIntent(), phrases: ["Log a coffee in \(.applicationName)"],
                    shortTitle: "Log a coffee", systemImageName: "cup.and.saucer.fill")
    }
}
