import SwiftUI

@main
struct SlidePaceApp: App {
    @StateObject private var store: Store
    @StateObject private var settings: AppSettings

    init() {
        LaunchOptions.applyAtLaunch()
        _store = StateObject(wrappedValue: Store.shared)
        _settings = StateObject(wrappedValue: AppSettings.shared)
        SessionController.connectOutside()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(settings)
                .appEnvironment(settings, root: true)
                .task { PrayerBook.shared.begin() }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in PrayerBook.askForTomorrow() }
        }
        .backgroundTask(.appRefresh(PrayerBook.task)) {
            PrayerBook.askForTomorrow()
            await PrayerBook.shared.lookUp()
        }
    }
}

/// Switches used by the automated tests. They do nothing in normal use.
enum LaunchOptions {
    static var arguments: [String] { ProcessInfo.processInfo.arguments }
    static var isUITest: Bool { arguments.contains("-uitest") }
    static var resetData: Bool { arguments.contains("-resetData") }
    static var seedDemo: Bool { arguments.contains("-seedDemo") }
    static var driveTestFolder: Bool { arguments.contains("-driveTestFolder") }
    /// The system's own notifications and alarms are used in a test too, and it answers the questions about them.
    static var realNotices: Bool { arguments.contains("-realNotices") }
    /// Makes every countdown this short, so a test can wait for the bell.
    static var countdownSeconds: Int? { value(after: "-countdownSeconds").flatMap(Int.init) }
    /// The same for the breaks of a Pomodoro.
    static var restSeconds: Int? { value(after: "-restSeconds").flatMap(Int.init) }
    /// Stops this long are asked about, so a test needn't wait for a minute.
    static var askAfterSeconds: Double? { value(after: "-askAfterSeconds").flatMap(Double.init) }
    /// The demo history has nothing in it for today.
    static var idleToday: Bool { arguments.contains("-idleToday") }
    /// The demo history has more than three hours for today, so the gates of the kingdom are open.
    static var busyToday: Bool { arguments.contains("-busyToday") }
    /// The demo history has stops in it.
    static var demoStops: Bool { arguments.contains("-demoStops") }
    /// A kingdom that is there already, as the test wrote it down.
    static var realm: [RealmEvent] {
        guard isUITest, let t = ProcessInfo.processInfo.environment["SP_REALM"] else { return [] }
        return (try? JSONDecoder().decode([RealmEvent].self, from: Data(t.utf8))) ?? []
    }
    static func value(after flag: String) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }
    /// The variable is there for the app under a UI test too; that one should behave like the real thing.
    static var isUnitTest: Bool { !isUITest && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    @MainActor static func applyAtLaunch() {
        guard resetData else { return }
        Store.wipeFiles(in: Store.defaultDirectory)
        try? FileManager.default.removeItem(at: WorldLibrary.defaultDirectory)
        for key in AppSettings.Key.all + ["AppleLanguages", "driveBookmark", "driveFolderName", ForestSync.emailKey, ForestSync.sinceKey, ForestSync.fullKey, ForestSync.originKey, BackupOutbox.lastKey, "lectureFolds", "lecturesOldestFirst", "challengeLessons"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for key in ["relayURL", "relayToken"] { Keychain.delete(key) }
        for key in ["relayLastSaved", "relayPending"] { UserDefaults.standard.removeObject(forKey: key) }
        for a in [ForestSync.tokenAccount, ForestSync.accessAccount, ForestSync.refreshAccount] { Keychain.delete(a) }
    }
}
