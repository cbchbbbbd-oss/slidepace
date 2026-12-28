import Combine
import Foundation
import UIKit

/// The iPad and the laptop as a pair. While the app is in front it says at once what was changed here, and asks every few seconds whether the laptop has said something.
/// Both write files of their own in Google Drive › SlidePace; neither ever writes over the other's.
extension RelaySync {
    func home(_ store: Store, _ settings: AppSettings) -> TwinHome {
        let h = TwinHome(store: store, settings: settings, pictures: pictures, placed: { [weak self] in self?.placed($0) })
        if !caughtUp { caughtUp = true; h.catchUp(twin) }
        return h
    }

    /// How much of the journal is in the last full backup. What came after it goes into the small file.
    var fullSize: UInt64? {
        get { (defaults.object(forKey: RelaySync.fullKey) as? NSNumber)?.uint64Value }
        set { defaults.set(newValue.map { NSNumber(value: $0) }, forKey: RelaySync.fullKey) }
    }

    /// Notices that something was changed; what it was is found out later.
    func listen(store: Store, settings: AppSettings) {
        guard listening.isEmpty else { return }
        store.objectWillChange.sink { [weak self] _ in self?.touched = Date() }.store(in: &listening)
        settings.objectWillChange.sink { [weak self] _ in self?.touched = Date() }.store(in: &listening)
        touched = Date()
    }

    /// Before this installation writes anything for the first time, everything that already lies in Drive comes in. So a fresh installation can never empty the backup.
    /// The same when there is less here than the last backup held. What was studied never becomes less: something was lost here, and what lies in Drive is the better one of the two.
    func own(store: Store, settings: AppSettings) async throws {
        guard let relay else { return }
        let lost = !lookedBack && (store.sessions.isEmpty || store.sessions.count < defaults.integer(forKey: RelaySync.mostKey))
        guard lost || !defaults.bool(forKey: RelaySync.ownedKey) else { return }
        if lost || lastSaved == nil {
            for name in [RelaySync.backupName, RelaySync.quickName] {
                let text: String
                do { text = try await relay.get(folder: RelaySync.folder, name: name) } catch let f as DriveRelay.Failure where f.message == "not found" { continue }
                guard let b = try? Store.decodeBackup(Data(text.utf8)) else { continue }
                returned = returned + bringBack(b, store: store, settings: settings)
                await fetchPictures(OwnPictures.listed(b.settings[OwnPictures.key]))
            }
            await fetchBooks(store: store)
            lookedBack = true
            // he sees that they are there again, wherever he is
            if returned.sessions > 0 { status = returned.words; store.notice = returned.words }
        }
        defaults.set(true, forKey: RelaySync.ownedKey)
    }

    /// Every word about what can change, as it is at this moment. It belongs into every complete copy, whichever door it leaves through.
    func words(store: Store, settings: AppSettings) -> TwinWords {
        twin.scan(home(store, settings).side)
        return twin.words
    }

    /// The one door for every complete copy that comes in: from Drive, from Files, from a shortcut. It only adds. What can change comes back too, each field with the hour it was said.
    @discardableResult
    func bringBack(_ b: Backup, store: Store, settings: AppSettings) -> Backup.Result {
        let fresh = store.sessions.isEmpty && store.coffee.isEmpty
        let r = store.merge(b)
        if fresh { settings.apply(backup: b.settings) }
        if let e = b.edits {
            let quiet = store.quiet
            store.quiet = true
            twin.absorb(e, home(store, settings).side)
            store.quiet = quiet
        }
        return r
    }

    /// The small file: every record since the last full backup, and every word that was ever said about what can change.
    func quickData(store: Store) -> Data? {
        guard let full = fullSize, var b = store.journal(since: full) else { return nil }
        b.twin = 1
        b.edits = twin.words
        b.forest = store.forestWord()
        return try? Store.makeEncoder().encode(b)
    }

    /// Called every few seconds while the app is in front. `calm`: he is studying, nothing here is looked at, and the battery comes first.
    func pulse(store: Store, settings: AppSettings, calm: Bool = false, now: Date = Date()) async {
        guard relay != nil, !isBusy, !quickBusy else { return }
        quickBusy = true
        defer { quickBusy = false }
        listen(store: store, settings: settings)
        if let t = touched, now.timeIntervalSince(t) >= 1 {
            touched = nil
            let size = store.journalSize
            twin.scan(home(store, settings).side, now: now.timeIntervalSince1970 * 1000)
            if size != journalSaid { owed = true }
        }
        // whoever noticed it: as long as it has not arrived over there it is still to be said
        if twin.owes { owed = true }
        do {
            if owed, now >= nextSay { try await say(store: store, settings: settings, now: now) }
            if now >= nextLook { try await look(store: store, settings: settings, calm: calm, now: now) }
            failures = 0
        } catch {
            failures += 1
            let wait = min(600, 20 * pow(2, Double(min(failures, 6))))
            nextLook = now.addingTimeInterval(wait)
            nextSay = nextLook
        }
    }

    /// Tells the laptop what is new here.
    func say(store: Store, settings: AppSettings, now: Date = Date()) async throws {
        guard let relay else { return }
        try await own(store: store, settings: settings)
        // pictures first: a word about a picture is only said when the picture is there
        await sendBooks(store: store)
        await sendPictures()
        let size = store.journalSize, said = twin.said
        guard let d = quickData(store: store) else {
            // there is no full backup yet that this could be an addition to
            if await send(store: store, settings: settings, force: true) { owed = false; journalSaid = size; twin.passedOn(said) }
            return
        }
        try await relay.save(folder: RelaySync.folder, name: RelaySync.quickName, text: String(decoding: d, as: UTF8.self), keepDaily: false)
        owed = false
        journalSaid = size
        twin.passedOn(said)
        quickSent = now
        // in the kingdom he does one thing after the other: they go over together
        nextSay = now.addingTimeInterval(RealmBell.shared.inside ? 20 : 4)
        // he is at it: the laptop may answer soon
        nextLook = min(nextLook, now.addingTimeInterval(8))
    }

    /// Asks what has been written in the folder since the last time, and fetches only that.
    func look(store: Store, settings: AppSettings, calm: Bool = false, now: Date = Date()) async throws {
        guard let relay else { return }
        try await own(store: store, settings: settings)
        let files = try await relay.list(folder: RelaySync.folder)
        if let at = files[RelaySync.laptopName], at != seenFiles[RelaySync.laptopName] {
            let r = await collectLaptop(store: store, settings: settings, force: true, now: now)
            seenFiles[RelaySync.laptopName] = at
            if let r { if r.books > 0 || r.readings > 0 { arrived() }; touched = touched ?? now }
        }
        if await fetchBooks(store: store) > 0 { arrived() }
        if await fetchWaiting(files: files, store: store, settings: settings) > 0 { arrived() }
        if let at = files[RelaySync.contentName], at != seenFiles[RelaySync.contentName] { await fetchContent(store: store); seenFiles[RelaySync.contentName] = at }
        let lively = lastHeard.map { now.timeIntervalSince($0) < 300 } ?? false || now.timeIntervalSince(quickSent) < 180
        nextLook = now.addingTimeInterval(calm ? 90 : lively ? 12 : 30)
    }

    /// Pictures the laptop has spoken of. They are laid in their places; what had to wait for them (a background as the theme) is done with the next look at the twin.
    func fetchWaiting(files: [String: String], store: Store, settings: AppSettings) async -> Int {
        guard let relay else { return 0 }
        var n = 0
        let mine = pictures.marks
        for (what, fields) in twin.known where what.hasPrefix("picture:") {
            guard let w = fields["mark"], w.at > 0, let mark = w.value.string else { continue }
            let name = String(what.dropFirst(8)), file = PictureParcel.file(name)
            guard mine[name] != mark, let at = files[file], seenFiles[file] != at else { continue }
            guard let text = try? await relay.get(folder: RelaySync.folder, name: file), let p = try? Store.makeDecoder().decode(PictureParcel.self, from: Data(text.utf8)), p.name == name else { continue }
            seenFiles[file] = at
            // the parcel is older than the word: the new one is still on its way
            if let m = p.mark, m != mark, let sent = Self.moment(at), sent < w.at - 120_000 { continue }
            guard pictures.put(p) else { continue }
            let own = pictures.marks[name]
            twin.settle(what, "mark", own.map { TwinValue.text($0) } ?? .none)
            sentPictures[name] = own
            n += 1
        }
        if n > 0 { twin.scan(home(store, settings).side); store.objectWillChange.send() }
        return n
    }

    /// "2026-12-26T02:55:10.934Z" in milliseconds since 1970.
    nonisolated static func moment(_ text: String) -> Double? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: text) { return d.timeIntervalSince1970 * 1000 }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: text).map { $0.timeIntervalSince1970 * 1000 }
    }

    private static let saidKey = "relayJournalSaid"
    /// How long the journal was when the laptop was told last.
    var journalSaid: UInt64 {
        get { (defaults.object(forKey: RelaySync.saidKey) as? NSNumber)?.uint64Value ?? 0 }
        set { defaults.set(NSNumber(value: newValue), forKey: RelaySync.saidKey) }
    }
}
