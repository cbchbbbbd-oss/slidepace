import AppIntents
import UniformTypeIdentifiers

/// Actions SlidePace gives the Shortcuts app. With them, an automation saves the full backup
/// to Google Drive every time you leave the app (Google Drive doesn't let apps keep a folder of their own).
enum BackupOutbox {
    static let lastKey = "lastShortcutBackup"
    static let fileName = Backup.fileName

    /// The full backup, also kept in On My iPad › SlidePace so any shortcut can pick it up.
    @MainActor static func data(store: Store = .shared, settings: AppSettings = .shared) throws -> Data {
        try store.backupData(settings: settings.backupValues())
    }

    @MainActor static func writeToDocuments(store: Store = .shared, settings: AppSettings = .shared) {
        let dir = Store.documentsExportURL.deletingLastPathComponent()
        guard let d = try? data(store: store, settings: settings) else { return }
        try? d.write(to: dir.appendingPathComponent(fileName), options: .atomic)
    }

    static var lastShortcutBackup: Date? { UserDefaults.standard.object(forKey: lastKey) as? Date }
}

struct GetBackupIntent: AppIntent {
    static let title: LocalizedStringResource = "Get SlidePace backup"
    static let description = IntentDescription("The full SlidePace backup file (sessions, plans, coffee, achievements, settings), to save in Google Drive.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let d = try BackupOutbox.data()
        UserDefaults.standard.set(Date(), forKey: BackupOutbox.lastKey)
        return .result(value: IntentFile(data: d, filename: BackupOutbox.fileName, type: .json))
    }
}

struct RestoreBackupIntent: AppIntent {
    static let title: LocalizedStringResource = "Restore SlidePace backup"
    static let description = IntentDescription("Brings back everything in a SlidePace backup file. Nothing on this iPad is removed.")

    @Parameter(title: "Backup file", supportedTypeIdentifiers: ["public.json"])
    var file: IntentFile

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let b = try? Store.decodeBackup(file.data) else {
            return .result(dialog: IntentDialog(stringLiteral: Lang.t("This is not a SlidePace backup file.")))
        }
        let fresh = Store.shared.sessions.isEmpty && Store.shared.coffee.isEmpty
        let r = Store.shared.merge(b)
        if fresh { AppSettings.shared.apply(backup: b.settings) }
        return .result(dialog: IntentDialog(stringLiteral: Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements",
                                                                  Fmt.num(r.sessions), Fmt.num(r.lessons), Fmt.num(r.coffee), Fmt.num(r.achievements))))
    }
}

struct LogCoffeeIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a coffee"
    static let description = IntentDescription("Adds one cup of coffee to today in SlidePace.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        Store.shared.addCoffee()
        return .result(dialog: IntentDialog(stringLiteral: Lang.f("Coffee logged: %@ today", Fmt.num(Store.shared.coffeeCount()))))
    }
}

struct SlidePaceShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: GetBackupIntent(), phrases: ["Back up \(.applicationName)"],
                    shortTitle: "Get backup", systemImageName: "externaldrive.badge.checkmark")
        AppShortcut(intent: RestoreBackupIntent(), phrases: ["Restore \(.applicationName)"],
                    shortTitle: "Restore backup", systemImageName: "arrow.down.doc")
        AppShortcut(intent: LogCoffeeIntent(), phrases: ["Log a coffee in \(.applicationName)"],
                    shortTitle: "Log a coffee", systemImageName: "cup.and.saucer.fill")
    }
}
