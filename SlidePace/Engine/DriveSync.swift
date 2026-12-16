import Foundation
import Combine

/// The study log as CSV: one row per session or note. Small, readable by people and by Sanad,
/// and complete enough to rebuild the app's history from it.
enum StudyLog {
    static let columns = ["id", "kind", "source", "date", "start", "end", "minutes", "active_seconds", "subject", "lesson",
                          "mode", "pages_planned", "pages_done", "slides", "target_seconds", "avg_seconds_per_slide",
                          "laps", "withered", "forest_id", "note", "ref_id", "subject_id", "committee", "committee_id"]

    static func csv(sessions: [StudySession], notes: [SessionNote], committees: [UUID: String] = [:]) -> String {
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX"); day.dateFormat = "yyyy-MM-dd"
        var rows = [columns.joined(separator: ",")]
        for s in sessions.sorted(by: { $0.startedAt < $1.startedAt }) {
            let r: [String] = [
                s.id.uuidString, "session", s.source.rawValue, day.string(from: s.startedAt),
                Fmt.iso.string(from: s.startedAt), Fmt.iso.string(from: s.endedAt),
                String(format: "%.1f", s.activeSeconds / 60), String(format: "%.1f", s.activeSeconds),
                s.subjectName, s.fileName, s.mode.rawValue,
                s.pagesPlanned.map(String.init) ?? "", s.pagesDone.map(String.init) ?? "", String(s.slides),
                String(s.targetSeconds), s.averageLap.map { String(Int($0.rounded())) } ?? "",
                s.laps.map { String(format: "%.1f", $0) }.joined(separator: "|"), s.withered ? "1" : "0",
                s.forestPlantID.map(String.init) ?? "", s.note, "", s.subjectID.uuidString,
                s.committeeID.flatMap { committees[$0] } ?? "", s.committeeID?.uuidString ?? "",
            ]
            rows.append(r.map(quote).joined(separator: ","))
        }
        for n in notes.sorted(by: { $0.createdAt < $1.createdAt }) {
            var r = Array(repeating: "", count: columns.count)
            r[0] = n.id.uuidString; r[1] = "note"; r[2] = "app"; r[3] = day.string(from: n.createdAt)
            r[4] = Fmt.iso.string(from: n.createdAt); r[19] = n.text; r[20] = n.sessionID.uuidString
            rows.append(r.map(quote).joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }

    static func quote(_ s: String) -> String {
        guard s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// RFC 4180 parser (quoted fields, doubled quotes, line breaks inside quotes).
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = ""
        var inQuotes = false
        var it = Array(text.unicodeScalars).makeIterator()
        var pending: Unicode.Scalar? = nil
        func next() -> Unicode.Scalar? { if let p = pending { pending = nil; return p }; return it.next() }
        while let c = next() {
            if inQuotes {
                if c == "\"" {
                    if let n = next() {
                        if n == "\"" { field.unicodeScalars.append("\"") } else { inQuotes = false; pending = n }
                    } else { inQuotes = false }
                } else { field.unicodeScalars.append(c) }
            } else {
                switch c {
                case "\"": inQuotes = true
                case ",": row.append(field); field = ""
                case "\n": row.append(field); field = ""; rows.append(row); row = []
                case "\r": break
                default: field.unicodeScalars.append(c)
                }
            }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }

    struct Restored {
        var sessions: [StudySession] = []
        var notes: [SessionNote] = []
        var subjects: [UUID: String] = [:]
        var committees: [UUID: String] = [:]
    }

    static func restore(from text: String) -> Restored {
        var out = Restored()
        let rows = parse(text)
        guard let header = rows.first else { return out }
        var idx: [String: Int] = [:]
        for (i, h) in header.enumerated() { idx[h] = i }
        func v(_ r: [String], _ k: String) -> String { idx[k].flatMap { $0 < r.count ? r[$0] : nil } ?? "" }
        let isoFrac = ISO8601DateFormatter(); isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        func date(_ s: String) -> Date? { Fmt.iso.date(from: s) ?? isoFrac.date(from: s) }
        for r in rows.dropFirst() where r.count > 1 {
            guard let id = UUID(uuidString: v(r, "id")) else { continue }
            if v(r, "kind") == "note" {
                guard let ref = UUID(uuidString: v(r, "ref_id")) else { continue }
                out.notes.append(SessionNote(id: id, sessionID: ref, text: v(r, "note"), createdAt: date(v(r, "start")) ?? Date()))
                continue
            }
            guard let start = date(v(r, "start")), let subjectID = UUID(uuidString: v(r, "subject_id")) else { continue }
            let end = date(v(r, "end")) ?? start
            let active = Double(v(r, "active_seconds")) ?? (Double(v(r, "minutes")) ?? 0) * 60
            let laps = v(r, "laps").split(separator: "|").compactMap { Double($0) }
            let name = v(r, "subject")
            out.subjects[subjectID] = name
            let committeeID = UUID(uuidString: v(r, "committee_id"))
            if let committeeID { out.committees[committeeID] = v(r, "committee") }
            var session = StudySession(
                id: id, subjectID: subjectID, subjectName: name, fileName: v(r, "lesson"), startedAt: start, endedAt: end,
                activeSeconds: active, laps: laps, targetSeconds: Int(v(r, "target_seconds")) ?? 300,
                mode: StudyMode(rawValue: v(r, "mode")) ?? .slides, pagesPlanned: Int(v(r, "pages_planned")),
                pagesDone: Int(v(r, "pages_done")), note: v(r, "note"),
                source: EntrySource(rawValue: v(r, "source")) ?? .app, forestPlantID: Int(v(r, "forest_id")),
                withered: v(r, "withered") == "1")
            session.committeeID = committeeID
            out.sessions.append(session)
        }
        return out
    }
}

extension Store {
    /// Puts back sessions found in the Drive log that this iPad does not have (e.g. after reinstalling).
    @discardableResult
    func restore(_ r: StudyLog.Restored) -> Int {
        for (id, name) in r.subjects where subject(id) == nil { adoptSubject(id: id, name: name) }
        for (id, name) in r.committees where committee(id) == nil { adoptCommittee(id: id, name: name) }
        let missing = r.sessions.filter { !hasSession($0.id) }
        addSessions(missing)
        addNotes(r.notes)
        return missing.count
    }
}

/// Keeps SlidePace-log.csv in a folder you choose once in the Files app (for example in Google Drive).
@MainActor
final class DriveSync: ObservableObject {
    static let shared = DriveSync()
    static let fileName = "SlidePace-log.csv"

    @Published private(set) var folderName: String?
    @Published private(set) var lastSync: Date?
    @Published private(set) var rows = 0
    @Published private(set) var restored = 0
    @Published private(set) var error: String?
    @Published private(set) var isBusy = false

    private let defaults: UserDefaults
    private let bookmarkKey = "driveBookmark"
    private let nameKey = "driveFolderName"
    /// Used by the automated tests instead of a picked folder.
    var testFolder: URL?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        folderName = defaults.string(forKey: nameKey)
        if LaunchOptions.driveTestFolder {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("DriveTest", isDirectory: true)
            if LaunchOptions.arguments.contains("-driveTestReset") { try? FileManager.default.removeItem(at: dir) }
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            testFolder = dir
            folderName = "DriveTest"
        }
    }

    var isLinked: Bool { testFolder != nil || defaults.data(forKey: bookmarkKey) != nil }

    func link(_ url: URL, store: Store) {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
            defaults.set(data, forKey: bookmarkKey)
            defaults.set(url.lastPathComponent, forKey: nameKey)
            folderName = url.lastPathComponent
            error = nil
            Task { await sync(store: store) }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func unlink() {
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: nameKey)
        folderName = nil
        lastSync = nil
    }

    private func resolveFolder() -> URL? {
        if let testFolder { return testFolder }
        guard let data = defaults.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale, let fresh = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
            defaults.set(fresh, forKey: bookmarkKey)
        }
        return url
    }

    /// Reads the log in the folder, restores anything this iPad is missing, then writes the full log back.
    func sync(store: Store) async {
        guard !isBusy, let folder = resolveFolder() else { return }
        isBusy = true
        defer { isBusy = false }
        let file = folder.appendingPathComponent(DriveSync.fileName)
        let existing = await Task.detached { DriveSync.read(file, scope: folder) }.value
        if let existing {
            let r = StudyLog.restore(from: existing)
            let n = store.restore(r)
            if n > 0 { restored += n }
        }
        let text = StudyLog.csv(sessions: store.sessions, notes: store.notes, committees: store.committeeNames)
        let count = store.sessions.count + store.notes.count
        let writeError = await Task.detached { DriveSync.write(text, to: file, scope: folder) }.value
        if let writeError {
            error = writeError
        } else {
            error = nil
            rows = count
            lastSync = Date()
        }
    }

    nonisolated static func read(_ file: URL, scope: URL) -> String? {
        let ok = scope.startAccessingSecurityScopedResource()
        defer { if ok { scope.stopAccessingSecurityScopedResource() } }
        var result: String?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &err) { url in
            result = try? String(contentsOf: url, encoding: .utf8)
        }
        return result
    }

    nonisolated static func write(_ text: String, to file: URL, scope: URL) -> String? {
        let ok = scope.startAccessingSecurityScopedResource()
        defer { if ok { scope.stopAccessingSecurityScopedResource() } }
        var failure: String?
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &err) { url in
            do { try Data(text.utf8).write(to: url, options: .atomic) } catch { failure = error.localizedDescription }
        }
        return failure ?? err?.localizedDescription
    }
}
