import Combine
import Foundation
import UIKit

/// Talks to a Google Apps Script "Drive Relay" that belongs to you (deployed as a web app in your own Google account).
/// One HTTPS POST with a secret token writes or reads a file in a folder of his Google Drive.
struct DriveRelay {
    let url: URL
    let token: String
    var session: URLSession = .shared

    struct Reply: Decodable {
        let ok: Bool
        let error: String?
        let content: String?
        let size: Int?
        let files: [Entry]?
        let updated: String?
    }
    /// A file in the folder, and when it was written last.
    struct Entry: Decodable { let name: String; let updated: String }

    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    func call(_ body: [String: Any]) async throws -> Reply {
        var req = URLRequest(url: url, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var b = body
        b["token"] = token
        req.httpBody = try JSONSerialization.data(withJSONObject: b)
        // Apps Script answers with a 302 to googleusercontent.com; URLSession follows it.
        let (data, _) = try await session.data(for: req)
        guard let r = try? JSONDecoder().decode(Reply.self, from: data) else {
            throw Failure(message: Lang.t("The relay did not answer. Check the link (it ends with /exec)."))
        }
        // success is ok == true in the body, not HTTP 200
        if !r.ok { throw Failure(message: r.error ?? "failed") }
        return r
    }

    func ping() async throws { _ = try await call(["action": "ping"]) }

    func save(folder: String, name: String, text: String, keepDaily: Bool = true) async throws {
        _ = try await call(["action": "save", "folder": folder, "name": name, "content": text, "keepDaily": keepDaily])
    }

    /// What lies in the folder, and when each file was written last: one small question instead of fetching everything to see whether it changed.
    func list(folder: String) async throws -> [String: String] {
        Dictionary((try await call(["action": "list", "folder": folder, "name": "x"]).files ?? []).map { ($0.name, $0.updated) }, uniquingKeysWith: { max($0, $1) })
    }

    func get(folder: String, name: String) async throws -> String {
        try await call(["action": "get", "folder": folder, "name": name]).content ?? ""
    }
}

/// Sends SlidePace's full backup to Google Drive through the relay, by itself:
/// after each session, when the app goes to the background, and again later if a send failed.
@MainActor
final class RelaySync: ObservableObject {
    static let shared = RelaySync()

    static let folder = "SlidePace"
    static let backupName = Backup.fileName          // SlidePace-backup.json
    static let logName = "SlidePace-log.csv"
    static let contentName = "SlidePace-content.json"
    /// What was studied on the laptop. It writes a file of its own, so neither of the two ever writes over the other.
    static let laptopName = "SlidePace-laptop.json"
    /// What is new since the last full backup, small and quick, for the laptop.
    static let quickName = "SlidePace-ipad.json"

    private static let urlKey = "relayURL"
    private static let tokenKey = "relayToken"
    private static let lastKey = "relayLastSaved"
    private static let pendingKey = "relayPending"

    @Published private(set) var urlText: String
    @Published private(set) var hasToken: Bool
    @Published private(set) var lastSaved: Date?
    @Published private(set) var isBusy = false
    @Published var status: String?
    @Published var error: String?

    let defaults: UserDefaults
    private let keychainPrefix: String
    var session: URLSession = .shared
    var pictures = OwnPictures()
    private var lastAttempt = Date.distantPast
    private var lastLook = Date.distantPast
    private static let laptopSeenKey = "relayLaptopSeen"

    // The pair (see RelayPulse.swift)
    /// Knows field by field what was said last, here or on the laptop.
    lazy var twin = Twin(url: twinURL)
    var twinURL: URL? = LaunchOptions.isUnitTest ? nil : Store.defaultDirectory.appendingPathComponent("twin.json")
    /// The library lies open: it is told at once when something was moved on the laptop, or when a book came from there.
    var placed: ([String: ShelfPlace]) -> Void = { _ in }
    var arrived: () -> Void = {}
    var listening: Set<AnyCancellable> = []
    /// He has changed something, and it was not looked at yet.
    var touched: Date?
    var owed = false
    var quickBusy = false
    var caughtUp = false
    var quickSent = Date.distantPast
    var nextSay = Date.distantPast
    var nextLook = Date.distantPast
    var failures = 0
    var seenFiles: [String: String] = [:]
    /// What came back from Drive by itself in this run, before anything was written there.
    var returned = Backup.Result()
    /// It was looked at in this run whether Drive holds something that is missing here.
    var lookedBack = false
    /// When the laptop's words came in last.
    @Published var lastHeard: Date?

    init(defaults: UserDefaults = .standard, keychainPrefix: String = "") {
        self.defaults = defaults
        self.keychainPrefix = keychainPrefix
        urlText = Keychain.get(keychainPrefix + RelaySync.urlKey) ?? ""
        hasToken = !(Keychain.get(keychainPrefix + RelaySync.tokenKey) ?? "").isEmpty
        lastSaved = defaults.object(forKey: RelaySync.lastKey) as? Date
    }

    var isConfigured: Bool { relay != nil }
    var pending: Bool { defaults.bool(forKey: RelaySync.pendingKey) }

    /// The token, read from the Keychain only when it is needed.
    var secretToken: String? { Keychain.get(keychainPrefix + RelaySync.tokenKey) }

    var relay: DriveRelay? {
        guard let token = secretToken, !token.isEmpty,
              let url = URL(string: urlText.trimmed), url.scheme == "https" || ((LaunchOptions.isUITest || LaunchOptions.isUnitTest) && url.scheme == "http")
        else { return nil }
        return DriveRelay(url: url, token: token, session: session)
    }

    /// Link and token are kept in the Keychain, never in the backup or anywhere else.
    func configure(url: String, token: String?) {
        urlText = url.trimmed
        Keychain.set(urlText, for: keychainPrefix + RelaySync.urlKey)
        if let token, !token.trimmed.isEmpty {
            Keychain.set(token.trimmed, for: keychainPrefix + RelaySync.tokenKey)
            hasToken = true
        }
        error = nil
    }

    func forget() {
        Keychain.delete(keychainPrefix + RelaySync.urlKey)
        Keychain.delete(keychainPrefix + RelaySync.tokenKey)
        defaults.removeObject(forKey: RelaySync.ownedKey)
        urlText = ""
        hasToken = false
        status = nil
        error = nil
    }

    @discardableResult
    func test() async -> Bool {
        guard let relay else { error = Lang.t("Add the relay link and the token first."); return false }
        isBusy = true
        defer { isBusy = false }
        do {
            try await relay.ping()
            error = nil
            status = Lang.t("Connected to Google Drive ✓")
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    /// Saves the full backup (and the readable log) to Google Drive › SlidePace.
    /// At most once a minute unless `force`; a failed send is retried on the next launch or foreground.
    @discardableResult
    func send(store: Store, settings: AppSettings, force: Bool = false) async -> Bool {
        guard let relay, !isBusy else { return false }
        guard force || Date().timeIntervalSince(lastAttempt) >= 60 else { return false }
        lastAttempt = Date()
        isBusy = true
        defer { isBusy = false }
        do {
            try await own(store: store, settings: settings)
            twin.scan(home(store, settings).side)
            let size = store.journalSize, backup = try store.backupData(settings: settings.backupValues().merging(["laptopSeen": String(laptopSeen), OwnPictures.key: OwnPictures.text(pictures.marks)]) { $1 }, edits: twin.words)
            try await relay.save(folder: RelaySync.folder, name: RelaySync.backupName, text: String(decoding: backup, as: UTF8.self))
            fullSize = size
            let log = StudyLog.csv(sessions: store.sessions, notes: store.notes, committees: store.committeeNames)
            try await relay.save(folder: RelaySync.folder, name: RelaySync.logName, text: log, keepDaily: false)
            await sendBooks(store: store)
            await sendPictures()
            lastSaved = Date()
            defaults.set(lastSaved, forKey: RelaySync.lastKey)
            defaults.set(store.sessions.count, forKey: RelaySync.mostKey)
            defaults.set(false, forKey: RelaySync.pendingKey)
            error = nil
            return true
        } catch {
            defaults.set(true, forKey: RelaySync.pendingKey)
            self.error = error.localizedDescription
            return false
        }
    }

    /// Brings back everything in Google Drive › SlidePace › SlidePace-backup.json. Only adds, never removes.
    func restore(store: Store, settings: AppSettings) async -> Backup.Result? {
        guard let relay else { error = Lang.t("Add the relay link and the token first."); return nil }
        isBusy = true
        defer { isBusy = false }
        do {
            let text = try await relay.get(folder: RelaySync.folder, name: RelaySync.backupName)
            guard let b = try? Store.decodeBackup(Data(text.utf8)) else {
                error = Lang.t("This is not a SlidePace backup file.")
                return nil
            }
            // what had come back by itself a moment ago counts too: he asked for his hours, and there they are
            let r = bringBack(b, store: store, settings: settings) + returned
            returned = Backup.Result()
            lookedBack = true
            defaults.set(true, forKey: RelaySync.ownedKey)
            await fetchBooks(store: store)
            await fetchPictures(OwnPictures.listed(b.settings[OwnPictures.key]))
            error = nil
            status = r.words
            return r
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    // MARK: Books

    private static let booksKey = "relayBooksSent"

    /// The pictures of the books you read: one file for each, and none of them twice.
    func sendBooks(store: Store) async {
        guard let relay else { return }
        var sent = defaults.dictionary(forKey: RelaySync.booksKey) as? [String: String] ?? [:]
        for b in store.books where b.hasPictures {
            let p = BookParcel(b)
            guard sent[b.id.uuidString] != p.mark, !p.pictures.isEmpty, let d = try? Store.makeEncoder().encode(p) else { continue }
            // no connection: the next backup tries again
            guard (try? await relay.save(folder: RelaySync.folder, name: BookParcel.name(b.id), text: String(decoding: d, as: UTF8.self), keepDaily: false)) != nil else { return }
            sent[b.id.uuidString] = p.mark
            defaults.set(sent, forKey: RelaySync.booksKey)
        }
    }

    /// Pictures that a card speaks of and this iPad doesn't have: after installing anew, or when they were chosen on the laptop.
    @discardableResult
    func fetchBooks(store: Store) async -> Int {
        guard let relay else { return 0 }
        var n = 0
        for b in store.books where b.onShelf && BookPictures.lacks(b) {
            guard let text = try? await relay.get(folder: RelaySync.folder, name: BookParcel.name(b.id)), let p = try? Store.makeDecoder().decode(BookParcel.self, from: Data(text.utf8)), p.book.id == b.id else { continue }
            for (side, d) in p.pictures where UIImage(data: d) != nil { BookPictures.write(d, b.id, side) }
            // an older parcel than the card: it is looked for again next time
            if p.mark == BookPictures.mark(b) { BookPictures.keep(b); n += 1 }
        }
        if n > 0 { store.objectWillChange.send() }
        return n
    }

    // MARK: Your own pictures

    static let ownedKey = "relayOwned", fullKey = "relayJournalSent"
    /// How many sittings the last full backup held.
    static let mostKey = "relaySessionsSent"
    private static let picturesKey = "relayPicturesSent"
    var sentPictures: [String: String] {
        get { defaults.dictionary(forKey: RelaySync.picturesKey) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: RelaySync.picturesKey) }
    }

    /// The covers you chose and the backgrounds you made: one file for each, sent once, and again when it was changed.
    func sendPictures() async {
        guard let relay else { return }
        for (name, mark) in pictures.marks.sorted(by: { $0.key < $1.key }) where sentPictures[name] != mark {
            guard let p = pictures.parcel(name), let d = try? Store.makeEncoder().encode(p) else { continue }
            do { try await relay.save(folder: RelaySync.folder, name: PictureParcel.file(name), text: String(decoding: d, as: UTF8.self), keepDaily: false) }
            catch let f as DriveRelay.Failure where f.message == "too big" { }   // it will not get smaller by trying again
            catch { return }                                                      // no connection: the next backup tries again
            sentPictures[name] = mark
        }
    }

    /// Those the backup speaks of and this iPad doesn't have, after installing anew.
    @discardableResult
    func fetchPictures(_ listed: [String: String]) async -> Int {
        guard let relay else { return 0 }
        var n = 0
        for name in listed.keys.sorted() where !pictures.has(name) {
            guard let text = try? await relay.get(folder: RelaySync.folder, name: PictureParcel.file(name)), let p = try? Store.makeDecoder().decode(PictureParcel.self, from: Data(text.utf8)), p.name == name, pictures.put(p) else { continue }
            // this is the one that was spoken of, only written down by another installation
            let own = pictures.marks[name]
            sentPictures[name] = own
            if let own { twin.settle("picture:" + name, "mark", .text(own)) }
            n += 1
        }
        return n
    }

    /// New achievements, challenges and quotes put in Google Drive › SlidePace › SlidePace-content.json.
    func fetchContent(store: Store) async {
        guard let relay else { return }
        guard let text = try? await relay.get(folder: RelaySync.folder, name: RelaySync.contentName), !text.isEmpty else { return }
        let data = Data(text.utf8)
        let before = ContentStore.shared.pack
        ContentStore.shared.install(json: data, images: [:])
        if ContentStore.shared.pack != before { store.evaluateAchievements(announce: true) }
    }

    private struct LaptopFile: Decodable {
        /// Something both devices know was changed there, and in which of its fields.
        struct Change: Decodable {
            var at: Double
            var fields: [String]?
            var lesson: PlannedLesson?
            var committee: Committee?
            var subject: Subject?
            var current: UUID?
        }
        var changes: [Change]?
    }

    /// The last change made on the laptop that has come in here. It goes along with every backup, so the laptop knows what it still has to say.
    var laptopSeen: Double { defaults.double(forKey: RelaySync.laptopSeenKey + "At") }

    /// Adds what the laptop has written since the last look. Like every restore it only adds; a lecture ticked off there is ticked off here.
    @discardableResult
    func collectLaptop(store: Store, settings: AppSettings? = nil, force: Bool = false, now: Date = Date()) async -> Backup.Result? {
        guard let relay, force || now.timeIntervalSince(lastLook) >= 60 else { return nil }
        lastLook = now
        guard let text = try? await relay.get(folder: RelaySync.folder, name: RelaySync.laptopName), !text.isEmpty else { return nil }
        let data = Data(text.utf8), mark = "3-\(data.count)-\(data.reduce(UInt64(5381)) { ($0 &* 33) ^ UInt64($1) })"
        // nothing new: nothing is written. (The number in front goes up when this app has learned to read something more in it.)
        guard defaults.string(forKey: RelaySync.laptopSeenKey) != mark, let b = try? Store.decodeBackup(data) else { return nil }
        // his own changes get their hour before the laptop's are looked at
        let side = settings.map { home(store, $0).side }
        if let side, b.edits != nil { twin.scan(side) }
        let r = store.merge(b), seen = laptopSeen
        store.hearForest(b, now: now)
        lastHeard = now
        if let e = b.edits, let side {
            defaults.set(mark, forKey: RelaySync.laptopSeenKey)
            let quiet = store.quiet
            store.quiet = true
            twin.absorb(e, side)
            store.quiet = quiet
            if r.total > 0 { store.evaluateAchievements(announce: true) }
            return r
        }
        // a laptop that still runs 1.0
        let changes = ((try? Store.makeDecoder().decode(LaptopFile.self, from: data))?.changes ?? []).filter { $0.at > seen }.sorted { $0.at < $1.at }
        for c in changes {
            let fields = Set(c.fields ?? [])
            if let l = c.lesson { store.adopt(l, fields: fields) }
            if let k = c.committee { store.adopt(k, fields: fields) }
            if let s = c.subject { store.adopt(s, fields: fields) }
            if let id = c.current { store.setCurrentCommittee(id) }
        }
        defaults.set(mark, forKey: RelaySync.laptopSeenKey)
        if let last = changes.last?.at { defaults.set(last, forKey: RelaySync.laptopSeenKey + "At") }
        if r.total > 0 { store.evaluateAchievements(announce: true) }
        return r
    }

    /// Called when the app goes to the background: finishes the send even after the app is left.
    func sendInBackground(store: Store, settings: AppSettings) {
        guard isConfigured else { return }
        let box = BackgroundTaskBox()
        box.id = UIApplication.shared.beginBackgroundTask(withName: "SlidePace Drive backup") { box.end() }
        Task { @MainActor in
            await send(store: store, settings: settings, force: true)
            box.end()
        }
    }
}

/// Holds the background-task id so either the finished send or the system's time limit can end it.
private final class BackgroundTaskBox: @unchecked Sendable {
    var id = UIBackgroundTaskIdentifier.invalid
    func end() {
        DispatchQueue.main.async { [self] in
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
}
