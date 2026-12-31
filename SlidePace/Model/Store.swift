import Foundation
import Combine

struct SubjectTotal: Identifiable, Hashable {
    let id: UUID
    let name: String
    let colorIndex: Int
    let seconds: Double
    let slides: Int
    let sessions: Int
}

/// Totals for one lesson / file of a subject.
struct FileTotal: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let seconds: Double
    let slides: Int
    let lastStudied: Date
    let laps: Double
    /// Pages counted for pace (pages done, or slides) and the study time that went with them.
    let pages: Int
    let pagedSeconds: Double
    let sessions: Int
    var averageLap: Double? { slides == 0 ? nil : laps / Double(slides) }
    var secondsPerPage: Double? { pages == 0 ? nil : pagedSeconds / Double(pages) }
}

struct DayBar: Identifiable, Hashable {
    var id: String { "\(day.timeIntervalSince1970)-\(subject)" }
    let day: Date
    let subject: String
    let colorIndex: Int
    let minutes: Double
}

struct Calibration: Equatable {
    let median: Double
    let suggested: Int
    let sampleSize: Int
    let withinCurrentShare: Double
}

enum StatsRange: String, CaseIterable, Identifiable {
    case today, week, month, all
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: return Lang.t("Today")
        case .week: return Lang.t("Week")
        case .month: return Lang.t("Month")
        case .all: return Lang.t("All")
        }
    }
    func interval(now: Date = Date(), calendar: Calendar = AppCalendar.current) -> DateInterval? {
        switch self {
        case .today: return calendar.dateInterval(of: .day, for: now)
        case .week: return calendar.dateInterval(of: .weekOfYear, for: now)
        case .month: return calendar.dateInterval(of: .month, for: now)
        case .all: return nil
        }
    }
}

/// All study data. Sessions and notes are append-only: nothing here can remove or change a saved record.
/// Every record is also written to an append-only journal (ledger.jsonl), merged back in on every launch.
@MainActor
final class Store: ObservableObject {
    static let shared = Store(directory: Store.defaultDirectory, exportURL: Store.documentsExportURL, seedIfEmpty: LaunchOptions.seedDemo)

    @Published private(set) var subjects: [Subject] = []
    @Published private(set) var sessions: [StudySession] = []
    @Published private(set) var notes: [SessionNote] = []
    @Published private(set) var sync = SyncState()
    @Published var committees: [Committee] = []
    @Published var currentCommitteeID: UUID?
    @Published var lessons: [PlannedLesson] = []
    @Published var coffee: [CoffeeEntry] = []
    @Published var achievements: [UnlockedAchievement] = []
    @Published var dailyChallenges: [DailyChallenge] = []
    /// The books you read beside your lectures, and every time you sat down with one. Kept apart from study time.
    @Published var books: [Book] = []
    @Published var readings: [Reading] = []
    /// Everything he did in his kingdom (see Realm.swift). It is only ever added to.
    @Published var realm: [RealmEvent] = []
    /// Everything he said about his goals (see Goals.swift). It is only ever added to.
    @Published var goalEvents: [GoalEvent] = []
    /// Slides that were hard, and those seen again.
    @Published var hardEvents: [HardEvent] = []
    /// How many slides a file has that stands in no plan: subject → name in small letters → number (see Marks.swift).
    @Published var filePages: [String: [String: Int]] = [:]
    /// Achievements waiting to be shown as a banner.
    @Published var celebrations: [UnlockedAchievement] = []
    @Published var notice: String?
    /// A session that was running (or paused) when the app was closed. It opens again where it is now.
    @Published var resumable: LiveSnapshot?

    let directory: URL
    let exportURL: URL?
    private var dataURL: URL { directory.appendingPathComponent("data.json") }
    private var ledgerURL: URL { directory.appendingPathComponent("ledger.jsonl") }
    private var liveURL: URL { directory.appendingPathComponent("live.json") }
    private var sessionIDs = Set<UUID>()
    private var noteIDs = Set<UUID>()
    /// True while loading, so old history doesn't pop banners.
    var quiet = true
    private var bucketCache: (count: Int, hours: [Date: [UUID: Double]])?
    var earnedCache: (count: Int, hours: [Date: Double])?
    var slidesCache: (count: Int, days: [Date: Int])?
    private var sittingsCache: (count: Int, list: [StudySession])?
    var realmIDs = Set<String>()
    var realmStretches: [UUID: RealmStretch] = [:]
    var saveLater: Task<Void, Never>?
    /// The kingdom lies open: it is told at once what was done in it on the laptop.
    var newDeeds: (([RealmEvent]) -> Void)?

    struct SyncState: Codable, Equatable {
        var webhookSent: Set<UUID> = []
        var forestPushed: [UUID: [Int]] = [:]
        var forestImported: Set<Int> = []
        var forestLastPull: Date? = nil
        /// Studied on the laptop, and the laptop plants it.
        var laptopTrees: Set<UUID>? = nil
    }

    private struct Snapshot: Codable {
        var version = 3
        var subjects: [Subject]
        var sessions: [StudySession]
        var notes: [SessionNote]?
        var sync: SyncState?
        var committees: [Committee]?
        var currentCommitteeID: UUID?
        var lessons: [PlannedLesson]?
        var coffee: [CoffeeEntry]?
        var achievements: [UnlockedAchievement]?
        var dailyChallenges: [DailyChallenge]?
        var books: [Book]?
        var readings: [Reading]?
        var realm: [RealmEvent]?
        var goalEvents: [GoalEvent]?
        var hardEvents: [HardEvent]?
        var filePages: [String: [String: Int]]?
    }

    struct LedgerLine: Codable {
        var session: StudySession?
        var note: SessionNote?
        var coffee: CoffeeEntry?
        var achievement: UnlockedAchievement?
        var committee: Committee?
        var lesson: PlannedLesson?
        var book: Book?
        var reading: Reading?
        var realm: RealmEvent?
        var goalEvent: GoalEvent?
        var hard: HardEvent?
        var pages: FilePages?
    }

    nonisolated static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SlidePace", isDirectory: true)
    }
    nonisolated static var documentsExportURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SlidePace-data.json")
    }

    nonisolated static func wipeFiles(in directory: URL) {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.removeItem(at: documentsExportURL)
    }

    init(directory: URL, exportURL: URL? = nil, seedIfEmpty: Bool = false) {
        self.directory = directory
        self.exportURL = exportURL
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        load()
        if seedIfEmpty && subjects.isEmpty { seedDemo() }
        if seedIfEmpty { _ = adopt(deeds: LaunchOptions.realm) }
        recoverLiveSession()
        // history from before achievements existed counts, but quietly
        evaluateAchievements(announce: false)
        quiet = false
    }

    // MARK: Persistence

    nonisolated static func makeEncoder(pretty: Bool = false) -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return e
    }
    nonisolated static func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    private struct V1Session: Decodable { var id: UUID; var syncedAt: Date? }
    private struct V1Snapshot: Decodable { var sessions: [V1Session] }

    private func load() {
        var loaded: [StudySession] = []
        var loadedNotes: [SessionNote] = []
        if let data = try? Data(contentsOf: dataURL), let snap = try? Store.makeDecoder().decode(Snapshot.self, from: data) {
            subjects = snap.subjects
            loaded = snap.sessions
            loadedNotes = snap.notes ?? []
            sync = snap.sync ?? SyncState()
            committees = snap.committees ?? []
            currentCommitteeID = snap.currentCommitteeID
            lessons = snap.lessons ?? []
            coffee = snap.coffee ?? []
            achievements = snap.achievements ?? []
            dailyChallenges = snap.dailyChallenges ?? []
            trimChallenges()
            books = snap.books ?? []
            readings = snap.readings ?? []
            realm = snap.realm ?? []
            goalEvents = snap.goalEvents ?? []
            hardEvents = snap.hardEvents ?? []
            filePages = snap.filePages ?? [:]
            if snap.sync == nil, let v1 = try? Store.makeDecoder().decode(V1Snapshot.self, from: data) {
                sync.webhookSent = Set(v1.sessions.filter { $0.syncedAt != nil }.map(\.id))
            }
        }
        // the journal holds every record ever saved; anything missing from data.json comes back from it
        var journal: [StudySession] = []
        var journalNotes: [SessionNote] = []
        var journalCoffee: [CoffeeEntry] = [], journalAch: [UnlockedAchievement] = []
        var journalCommittees: [UUID: Committee] = [:], journalLessons: [UUID: PlannedLesson] = [:]
        var journalBooks: [UUID: Book] = [:], journalReadings: [Reading] = [], journalRealm: [RealmEvent] = [], journalGoals: [GoalEvent] = [], journalHard: [HardEvent] = []
        if let text = try? String(contentsOf: ledgerURL, encoding: .utf8) {
            let dec = Store.makeDecoder()
            for line in text.split(separator: "\n") {
                guard let l = try? dec.decode(LedgerLine.self, from: Data(line.utf8)) else { continue }
                if let s = l.session { journal.append(s) }
                if let n = l.note { journalNotes.append(n) }
                if let c = l.coffee { journalCoffee.append(c) }
                if let a = l.achievement { journalAch.append(a) }
                if let c = l.committee { journalCommittees[c.id] = c }
                if let p = l.lesson { journalLessons[p.id] = p }
                if let b = l.book { journalBooks[b.id] = b }
                if let r = l.reading { journalReadings.append(r) }
                if let e = l.realm { journalRealm.append(e) }
                if let e = l.goalEvent { journalGoals.append(e) }
                if let e = l.hard { journalHard.append(e) }
                if let p = l.pages { filePages[p.subject, default: [:]][p.name] = p.n > 0 ? p.n : nil }
            }
        }
        var seenCoffee = Set(coffee.map(\.id))
        coffee += journalCoffee.filter { seenCoffee.insert($0.id).inserted }
        coffee.sort { $0.date < $1.date }
        var seenAch = Set(achievements.map(\.id))
        achievements += journalAch.filter { seenAch.insert($0.id).inserted }
        achievements.sort { $0.date < $1.date }
        // plans: the journal has the newest version of each
        for (id, c) in journalCommittees {
            if let i = committees.firstIndex(where: { $0.id == id }) { committees[i] = c } else { committees.append(c) }
        }
        committees.sort { $0.createdAt < $1.createdAt }
        for (id, p) in journalLessons {
            if let i = lessons.firstIndex(where: { $0.id == id }) { lessons[i] = p } else { lessons.append(p) }
        }
        lessons.sort { $0.createdAt < $1.createdAt }
        for (id, b) in journalBooks {
            if let i = books.firstIndex(where: { $0.id == id }) { books[i] = b } else { books.append(b) }
        }
        books.sort { $0.added < $1.added }
        var seenReadings = Set<UUID>()
        readings = (readings + journalReadings).filter { seenReadings.insert($0.id).inserted }.sorted { $0.startedAt < $1.startedAt }
        realm = (realm + journalRealm).filter { realmIDs.insert($0.id).inserted }
        goalEvents = GoalEvent.fresh(goalEvents + journalGoals)
        hardEvents = HardSlides.fresh(hardEvents + journalHard)
        if currentCommitteeID == nil || !committees.contains(where: { $0.id == currentCommitteeID }) {
            currentCommitteeID = committees.last?.id
        }
        var seen = Set<UUID>()
        sessions = (loaded + journal).filter { seen.insert($0.id).inserted }.sorted { $0.startedAt > $1.startedAt }
        var seenNotes = Set<UUID>()
        notes = (loadedNotes + journalNotes).filter { seenNotes.insert($0.id).inserted }.sorted { $0.createdAt < $1.createdAt }
        sessionIDs = Set(sessions.map(\.id))
        noteIDs = Set(notes.map(\.id))
        // anything not yet in the journal goes in now (first launch after upgrading from v1)
        let inJournal = Set(journal.map(\.id)), notesInJournal = Set(journalNotes.map(\.id))
        let missing = sessions.filter { !inJournal.contains($0.id) }
        let missingNotes = notes.filter { !notesInJournal.contains($0.id) }
        if !missing.isEmpty || !missingNotes.isEmpty { appendToLedger(sessions: missing.reversed(), notes: missingNotes) }
    }

    func save() {
        let snap = Snapshot(subjects: subjects, sessions: sessions, notes: notes, sync: sync, committees: committees,
                            currentCommitteeID: currentCommitteeID, lessons: lessons, coffee: coffee,
                            achievements: achievements, dailyChallenges: dailyChallenges, books: books, readings: readings, realm: realm,
                            goalEvents: goalEvents.isEmpty ? nil : goalEvents, hardEvents: hardEvents.isEmpty ? nil : hardEvents, filePages: filePages.isEmpty ? nil : filePages)
        if let data = try? Store.makeEncoder().encode(snap) {
            try? data.write(to: dataURL, options: .atomic)
        }
        if let exportURL, let data = try? Exporter.json(for: sessions, subjects: subjects, notes: notes) {
            try? data.write(to: exportURL, options: .atomic)
        }
        bucketCache = nil
        slidesCache = nil
        sittingsCache = nil
    }

    private func appendToLedger(sessions newSessions: [StudySession], notes newNotes: [SessionNote]) {
        var lines = newSessions.map { LedgerLine(session: $0) }
        lines += newNotes.map { LedgerLine(note: $0) }
        appendLines(lines)
    }

    /// How long the journal is by now. It only ever grows.
    var journalSize: UInt64 { ((try? FileManager.default.attributesOfItem(atPath: ledgerURL.path))?[.size] as? NSNumber)?.uint64Value ?? 0 }
    /// Everything that was written into the journal after its first `size` bytes, the newest version of each. nil: the journal is not that long.
    func journal(since size: UInt64) -> Backup? {
        guard let h = try? FileHandle(forReadingFrom: ledgerURL), journalSize >= size else { return size == 0 ? Backup(subjects: subjects, sessions: [], notes: [], committees: [], lessons: [], coffee: [], achievements: [], dailyChallenges: [], settings: [:]) : nil }
        defer { try? h.close() }
        try? h.seek(toOffset: size)
        let text = String(decoding: (try? h.readToEnd()) ?? Data(), as: UTF8.self), dec = Store.makeDecoder()
        var b = Backup(subjects: subjects, sessions: [], notes: [], committees: [], lessons: [], coffee: [], achievements: [], dailyChallenges: [], settings: [:])
        var committees: [UUID: Committee] = [:], lessons: [UUID: PlannedLesson] = [:], books: [UUID: Book] = [:], readings: [Reading] = [], realm: [RealmEvent] = [], goals: [GoalEvent] = [], hard: [HardEvent] = []
        for line in text.split(separator: "\n") {
            guard let l = try? dec.decode(LedgerLine.self, from: Data(line.utf8)) else { continue }
            if let s = l.session { b.sessions.append(s) }
            if let n = l.note { b.notes.append(n) }
            if let c = l.coffee { b.coffee.append(c) }
            if let a = l.achievement { b.achievements.append(a) }
            if let c = l.committee { committees[c.id] = c }
            if let p = l.lesson { lessons[p.id] = p }
            if let k = l.book { books[k.id] = k }
            if let r = l.reading { readings.append(r) }
            if let e = l.realm { realm.append(e) }
            if let e = l.goalEvent { goals.append(e) }
            if let e = l.hard { hard.append(e) }
        }
        b.committees = committees.values.sorted { $0.createdAt < $1.createdAt }
        b.lessons = lessons.values.sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
        b.books = books.isEmpty ? nil : books.values.sorted { $0.added < $1.added }
        b.readings = readings.isEmpty ? nil : readings
        b.realm = realm.isEmpty ? nil : realm
        b.goalEvents = goals.isEmpty ? nil : goals
        b.hardEvents = hard.isEmpty ? nil : hard
        return b
    }

    func appendLines(_ lines: [LedgerLine]) {
        let enc = Store.makeEncoder()
        var blob = Data()
        for l in lines { if let d = try? enc.encode(l) { blob.append(d); blob.append(0x0A) } }
        guard !blob.isEmpty else { return }
        if !FileManager.default.fileExists(atPath: ledgerURL.path) {
            FileManager.default.createFile(atPath: ledgerURL.path, contents: nil)
        }
        if let h = try? FileHandle(forWritingTo: ledgerURL) {
            defer { try? h.close() }
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: blob)
        }
    }

    // MARK: Subjects

    @discardableResult
    func addSubject(name: String, colorIndex: Int, secondsPerSlide: Int) -> Subject {
        let s = Subject(name: name.trimmed, colorIndex: colorIndex, secondsPerSlide: Store.clampTarget(secondsPerSlide))
        subjects.append(s)
        save()
        return s
    }

    /// Name, colour, pace and mode can change; the study history never does.
    func updateSubject(_ subject: Subject) {
        guard let i = subjects.firstIndex(where: { $0.id == subject.id }) else { return }
        var s = subject
        s.name = s.name.trimmed
        s.secondsPerSlide = Store.clampTarget(s.secondsPerSlide)
        subjects[i] = s
        save()
    }

    func setTarget(_ seconds: Int, for subjectID: UUID) {
        guard let i = subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        subjects[i].secondsPerSlide = Store.clampTarget(seconds)
        save()
    }

    func setPreferredMode(_ mode: StudyMode, for subjectID: UUID) {
        guard let i = subjects.firstIndex(where: { $0.id == subjectID }), subjects[i].preferredMode != mode else { return }
        subjects[i].preferredMode = mode
        save()
    }

    /// Hides a subject from the home screen. Its sessions stay.
    func setArchived(_ archived: Bool, for subjectID: UUID) {
        guard let i = subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        subjects[i].archived = archived
        save()
    }

    var activeSubjects: [Subject] { subjects.filter { !$0.archived && !$0.isGeneral } }
    var archivedSubjects: [Subject] { subjects.filter { $0.archived && !$0.isGeneral } }

    /// Where study time goes when no subject was chosen. Made the first time it is needed.
    func generalSubject() -> Subject {
        if let s = subject(Subject.generalID) { return s }
        let s = Subject(id: Subject.generalID, name: Subject.generalName, colorIndex: 7, secondsPerSlide: 300, preferredMode: .countdown)
        subjects.append(s)
        save()
        return s
    }

    /// A subject's name as shown on screen.
    func displayName(_ id: UUID, fallback: String = "") -> String {
        id == Subject.generalID ? Lang.t(Subject.generalName) : subject(id)?.name ?? fallback
    }

    func subject(_ id: UUID) -> Subject? { subjects.first { $0.id == id } }

    /// The subject with this name, made if needed (used by Forest import).
    func subjectNamed(_ name: String) -> Subject {
        let clean = name.trimmed.isEmpty ? "Forest" : name.trimmed
        if let s = subjects.first(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) { return s }
        let s = Subject(name: clean, colorIndex: Palette.free(subjects), secondsPerSlide: 300, preferredMode: .stopwatch)
        subjects.append(s)
        save()
        return s
    }

    /// Adds subjects from a backup that this iPad doesn't have (with their colour, pace and mode).
    func adoptSubjects(_ list: [Subject]) -> Int {
        let fresh = list.filter { s in subject(s.id) == nil }
        guard !fresh.isEmpty else { return 0 }
        subjects.append(contentsOf: fresh)
        save()
        return fresh.count
    }

    /// Re-creates a subject with its original id (restoring from the Drive log).
    func adoptSubject(id: UUID, name: String) {
        guard subject(id) == nil else { return }
        subjects.append(Subject(id: id, name: name.isEmpty ? "Subject" : name, colorIndex: Palette.free(subjects), secondsPerSlide: 300))
        save()
    }

    nonisolated static func clampTarget(_ s: Int) -> Int { min(3600, max(15, (s / 15) * 15)) }

    // MARK: Sessions and notes (append only)

    func addSession(_ session: StudySession) { addSessions([session]) }

    func addSessions(_ list: [StudySession]) {
        var fresh: [StudySession] = []
        for s in list where !sessionIDs.contains(s.id) { sessionIDs.insert(s.id); fresh.append(s) }
        guard !fresh.isEmpty else { return }
        sessions.append(contentsOf: fresh)
        sessions.sort { $0.startedAt > $1.startedAt }
        appendToLedger(sessions: fresh, notes: [])
        save()
        evaluateAchievements(announce: !quiet && fresh.contains { $0.source == .app })
    }

    func addNote(_ text: String, to sessionID: UUID) {
        let t = text.trimmed
        guard !t.isEmpty, sessionIDs.contains(sessionID) else { return }
        addNotes([SessionNote(sessionID: sessionID, text: t)])
    }

    func addNotes(_ list: [SessionNote]) {
        var fresh: [SessionNote] = []
        for n in list where !noteIDs.contains(n.id) { noteIDs.insert(n.id); fresh.append(n) }
        guard !fresh.isEmpty else { return }
        notes.append(contentsOf: fresh)
        notes.sort { $0.createdAt < $1.createdAt }
        appendToLedger(sessions: [], notes: fresh)
        save()
    }

    func notes(for sessionID: UUID) -> [SessionNote] { notes.filter { $0.sessionID == sessionID } }
    func hasSession(_ id: UUID) -> Bool { sessionIDs.contains(id) }

    // MARK: Sync bookkeeping (kept apart from the records themselves)

    func markWebhookSent(_ ids: Set<UUID>) { sync.webhookSent.formUnion(ids); save() }
    func keepForest(_ s: SyncState) { sync = s; save() }
    func markForestPushed(_ id: UUID, plants: [Int]) { sync.forestPushed[id] = plants; save() }
    func markForestImported(_ ids: [Int], pulledAt: Date) { sync.forestImported.formUnion(ids); sync.forestLastPull = pulledAt; save() }
    func knowsForestPlant(_ id: Int) -> Bool {
        sync.forestImported.contains(id) || sync.forestPushed.values.contains { $0.contains(id) }
    }

    /// Sessions made in the app that the webhook has not received yet (Forest imports are not sent).
    var pendingSync: [StudySession] { sittings.filter { $0.source != .forest && !sync.webhookSent.contains($0.id) } }

    func recentFiles(for subjectID: UUID, limit: Int = 6) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for s in sessions where s.subjectID == subjectID {
            for f in s.fileNames where !f.isEmpty && seen.insert(f).inserted { out.append(f) }
            if out.count >= limit { break }
        }
        return out
    }

    // MARK: Live session (crash / close safety)

    func saveLive(_ snap: LiveSnapshot) {
        if let data = try? Store.makeEncoder().encode(snap) { try? data.write(to: liveURL, options: .atomic) }
    }

    func clearLive() { try? FileManager.default.removeItem(at: liveURL) }

    func recoverLiveSession() {
        guard let data = try? Data(contentsOf: liveURL) else { return }
        guard let snap = try? Store.makeDecoder().decode(LiveSnapshot.self, from: data) else { clearLive(); return }
        // saved by 4.4 or later: the session goes on (the iPad closes sleeping apps by itself, that must cost nothing)
        if snap.paused != nil, snap.mode != nil { resumable = snap; return }
        clearLive()
        guard snap.activeSeconds >= 5 else { return }
        let session = snap.asSession()
        addSession(session)
        notice = Lang.f("Recovered an unfinished session: %@ · %@", session.subjectName, Fmt.duration(session.activeSeconds))
    }

    // MARK: Statistics

    /// The sittings, each with what he said about it later. A remark is no sitting of its own.
    var sittings: [StudySession] {
        if let c = sittingsCache, c.count == sessions.count { return c.list }
        let list = StudySession.withWords(sessions)
        sittingsCache = (sessions.count, list)
        return list
    }

    func sessions(in interval: DateInterval?) -> [StudySession] {
        guard let interval else { return sittings }
        return sittings.filter { interval.contains($0.startedAt) }
    }

    func seconds(in interval: DateInterval?, subjectID: UUID? = nil) -> Double {
        sessions(in: interval).filter { subjectID == nil || $0.subjectID == subjectID }.reduce(0) { $0 + $1.activeSeconds }
    }

    /// Study time inside this calendar day, so a session that passes midnight is shared between the two days (like the heatmap).
    func todaySeconds(subjectID: UUID? = nil, now: Date = Date()) -> Double {
        let cal = AppCalendar.current, day = cal.dateInterval(of: .day, for: now)!
        var sum = 0.0
        for (hour, by) in hourBuckets(calendar: cal) where hour >= day.start && hour < day.end {
            sum += subjectID.map { by[$0] ?? 0 } ?? by.values.reduce(0, +)
        }
        return sum
    }

    /// Each subject's share of today, biggest first.
    func todayShares(now: Date = Date()) -> [SubjectTotal] {
        let cal = AppCalendar.current, day = cal.dateInterval(of: .day, for: now)!
        var map: [UUID: Double] = [:]
        for (hour, by) in hourBuckets(calendar: cal) where hour >= day.start && hour < day.end {
            for (id, v) in by { map[id, default: 0] += v }
        }
        return map.filter { $0.value >= 1 }.map { id, secs in
            SubjectTotal(id: id, name: displayName(id, fallback: sessions.first { $0.subjectID == id }?.subjectName ?? "?"), colorIndex: colorIndex(for: id), seconds: secs, slides: 0, sessions: 0)
        }.sorted { ($0.seconds, $1.name) > ($1.seconds, $0.name) }
    }

    func slides(in interval: DateInterval?) -> Int { sessions(in: interval).reduce(0) { $0 + $1.slides } }

    func colorIndex(for subjectID: UUID) -> Int { subject(subjectID)?.colorIndex ?? 0 }

    func totals(in interval: DateInterval?) -> [SubjectTotal] {
        var map: [UUID: (String, Double, Int, Int)] = [:]
        for s in sessions(in: interval) {
            var t = map[s.subjectID] ?? (displayName(s.subjectID, fallback: s.subjectName), 0, 0, 0)
            t.1 += s.activeSeconds; t.2 += s.slides; t.3 += 1
            map[s.subjectID] = t
        }
        return map.map { SubjectTotal(id: $0.key, name: $0.value.0, colorIndex: colorIndex(for: $0.key),
                                      seconds: $0.value.1, slides: $0.value.2, sessions: $0.value.3) }
            .sorted { $0.seconds > $1.seconds }
    }

    func files(for subjectID: UUID) -> [FileTotal] {
        struct Acc { var secs = 0.0; var slides = 0; var laps = 0.0; var last = Date.distantPast; var pages = 0; var pagedSecs = 0.0; var count = 0 }
        var map: [String: Acc] = [:]
        for s in StudySession.withWords(sessions) where s.subjectID == subjectID {
            let shares = s.shares
            for part in shares {
                let key = part.name.isEmpty ? Lang.t("Untitled") : part.name
                var a = map[key] ?? Acc()
                a.secs += part.seconds; a.last = max(a.last, s.startedAt)
                if shares.count == 1 { a.slides += s.slides; a.laps += s.laps.reduce(0, +) }
                a.count += 1
                if let p = part.pages, p > 0 { a.pages += p; a.pagedSecs += part.seconds }
                map[key] = a
            }
        }
        return map.map { FileTotal(name: $0.key, seconds: $0.value.secs, slides: $0.value.slides, lastStudied: $0.value.last,
                                   laps: $0.value.laps, pages: $0.value.pages, pagedSeconds: $0.value.pagedSecs, sessions: $0.value.count) }
            .sorted { $0.lastStudied > $1.lastStudied }
    }

    /// Seconds per page from recent sessions that recorded pages (this lesson first, then the subject).
    func secondsPerPage(subjectID: UUID, file: String? = nil) -> Double? {
        func rate(_ list: [StudyShare]) -> Double? {
            let paged = list.compactMap { s -> (Int, Double)? in
                guard let p = s.pages, p > 0, s.seconds > 0 else { return nil }
                return (p, s.seconds)
            }.prefix(40)
            let pages = paged.reduce(0) { $0 + $1.0 }
            guard pages >= 3 else { return nil }
            return paged.reduce(0) { $0 + $1.1 } / Double(pages)
        }
        // the second time goes faster: it says nothing about what is new, unless there is nothing else
        let l = StudySession.withWords(sessions).filter { $0.subjectID == subjectID }, first = l.filter { !$0.isAgain }.flatMap(\.shares)
        if let file, !file.isEmpty, let r = rate(first.filter { $0.name == file }) { return r }
        return rate(first) ?? rate(l.flatMap(\.shares))
    }

    /// Who gives each lecture, by the timetables of every committee so far.
    var teachers: [String: String] {
        var out: [String: String] = [:]
        for p in lessons where !p.dropped { if let who = p.lecturer, !who.isEmpty { out[PaceModel.key(p.subjectID, p.name)] = who.lowercased() } }
        return out
    }
    func teacherOf(_ file: String, subjectID: UUID) -> String { teachers[PaceModel.key(subjectID, file)] ?? "" }

    func estimate(pages: Int, subjectID: UUID, file: String?) -> Double? {
        guard pages > 0, let r = secondsPerPage(subjectID: subjectID, file: file) else { return nil }
        return r * Double(pages)
    }

    /// How long several files will take, each at its own pace.
    func estimate(parts: [StudyPart], subjectID: UUID) -> Double? {
        let l = parts.compactMap { p in p.pages.flatMap { estimate(pages: $0, subjectID: p.subject ?? subjectID, file: p.name) }.map { p.again ? $0 * revisionSpeed : $0 } }
        return l.isEmpty ? nil : l.reduce(0, +)
    }

    /// Slides of a file already done in earlier sessions.
    func pagesDone(of name: String, subjectID: UUID) -> Int {
        sessions.filter { $0.subjectID == subjectID && $0.source != .forest }.reduce(0) { sum, s in
            // a word that takes slides back counts as well
            if s.about != nil, let p = s.parts { return sum + p.filter { Store.same($0.name, name) }.reduce(0) { $0 + ($1.done ?? 0) } }
            return s.parts == nil ? sum + (s.fileName.caseInsensitiveCompare(name) == .orderedSame ? s.pagesDone ?? 0 : 0) : sum + (s.share(of: name)?.pages ?? 0)
        }
    }

    func dayBars(in interval: DateInterval, calendar: Calendar = AppCalendar.current) -> [DayBar] {
        var map: [Date: [UUID: Double]] = [:]
        for s in sessions(in: interval) {
            let day = calendar.startOfDay(for: s.startedAt)
            map[day, default: [:]][s.subjectID, default: 0] += s.activeSeconds / 60
        }
        var bars: [DayBar] = []
        for (day, subjects) in map {
            for (id, minutes) in subjects {
                let name = displayName(id, fallback: sessions.first { $0.subjectID == id }?.subjectName ?? "?")
                bars.append(DayBar(day: day, subject: name, colorIndex: colorIndex(for: id), minutes: minutes))
            }
        }
        return bars.sorted { ($0.day, $0.subject) < ($1.day, $1.subject) }
    }

    /// Study seconds per clock hour (and subject), spreading each session over the hours it covered.
    func hourBuckets(calendar: Calendar = AppCalendar.current) -> [Date: [UUID: Double]] {
        if let c = bucketCache, c.count == sessions.count { return c.hours }
        var out: [Date: [UUID: Double]] = [:]
        for s in sessions { s.spread(by: .hour, calendar: calendar) { hour, part in out[hour, default: [:]][s.subjectID, default: 0] += part } }
        bucketCache = (sessions.count, out)
        return out
    }

    /// Study seconds per clock hour for the sessions that match (not cached; for filters like a committee).
    func hourSeconds(matching keep: (StudySession) -> Bool, calendar: Calendar = AppCalendar.current) -> [Date: Double] {
        var out: [Date: Double] = [:]
        for s in sessions where keep(s) { s.spread(by: .hour, calendar: calendar) { hour, part in out[hour, default: 0] += part } }
        return out
    }

    func daySeconds(matching keep: (StudySession) -> Bool, calendar: Calendar = AppCalendar.current) -> [Date: Double] {
        var out: [Date: Double] = [:]
        for (h, v) in hourSeconds(matching: keep, calendar: calendar) { out[calendar.startOfDay(for: h), default: 0] += v }
        return out
    }

    /// Sessions that overlap a time range, oldest first.
    func sessions(overlapping range: DateInterval) -> [StudySession] {
        sittings.filter { s in
            let end = max(s.endedAt, s.startedAt.addingTimeInterval(1))
            return s.startedAt < range.end && end > range.start
        }.sorted { $0.startedAt < $1.startedAt }
    }

    /// Study seconds per day (optionally one subject).
    func daySeconds(subjectID: UUID? = nil, calendar: Calendar = AppCalendar.current) -> [Date: Double] {
        var out: [Date: Double] = [:]
        for (hour, bySubject) in hourBuckets(calendar: calendar) {
            let v = subjectID.map { bySubject[$0] ?? 0 } ?? bySubject.values.reduce(0, +)
            if v > 0 { out[calendar.startOfDay(for: hour), default: 0] += v }
        }
        return out
    }

    func hourSeconds(subjectID: UUID? = nil, calendar: Calendar = AppCalendar.current) -> [Date: Double] {
        var out: [Date: Double] = [:]
        for (hour, bySubject) in hourBuckets(calendar: calendar) {
            let v = subjectID.map { bySubject[$0] ?? 0 } ?? bySubject.values.reduce(0, +)
            if v > 0 { out[hour] = v }
        }
        return out
    }

    /// Days in a row (ending today, or yesterday if nothing yet today) with at least `minimum` seconds.
    func streak(minimum: Double = 15 * 60, now: Date = Date(), calendar: Calendar = AppCalendar.current) -> Int {
        let days = daySeconds(calendar: calendar)
        var day = calendar.startOfDay(for: now)
        if (days[day] ?? 0) < minimum { day = calendar.date(byAdding: .day, value: -1, to: day)! }
        var n = 0
        while (days[day] ?? 0) >= minimum {
            n += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return n
    }

    /// Suggests a per-slide limit from recent slides: the time that covers 3 out of 4 slides.
    func calibration(for subjectID: UUID, minimumSlides: Int = 8) -> Calibration? {
        let recent = sessions.filter { $0.subjectID == subjectID && $0.mode == .slides }.prefix(30)
        let laps = recent.flatMap { $0.laps }.filter { $0 >= 3 && $0 <= 3600 }.sorted()
        guard laps.count >= minimumSlides else { return nil }
        let median = Store.percentile(laps, 0.5)
        let p75 = Store.percentile(laps, 0.75)
        let suggested = Store.clampTarget(Int((p75 / 15).rounded()) * 15)
        let current = Double(subject(subjectID)?.secondsPerSlide ?? suggested)
        let within = Double(laps.filter { $0 <= current }.count) / Double(laps.count)
        return Calibration(median: median, suggested: suggested, sampleSize: laps.count, withinCurrentShare: within)
    }

    nonisolated static func percentile(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        let pos = p * Double(sorted.count - 1)
        let lo = Int(pos.rounded(.down)), hi = Int(pos.rounded(.up))
        return sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - Double(lo))
    }

    // MARK: Demo data (screenshots only)

    func seedDemo(now: Date = Date()) {
        var rng = UInt64(42)
        func rand() -> Double { rng = rng &* 6364136223846793005 &+ 1442695040888963407; return Double(rng >> 11) / Double(1 << 53) }
        let defs: [(String, Int, Int, [String])] = [
            ("Pathology", 2, 300, ["Inflammation – Lecture 3.pdf", "Cell injury.pdf", "Neoplasia I.pdf"]),
            ("Pharmacology", 0, 240, ["Autonomic drugs.pdf", "Antibiotics I.pdf"]),
            ("Microbiology", 1, 210, ["Virology master table.pdf", "Gram positive cocci.pdf"]),
            ("Physiology", 5, 360, ["Renal physiology.pdf"]),
        ]
        let cal = AppCalendar.current
        var made: [StudySession] = []
        let c303 = Committee(name: "Committee 303", examDate: cal.date(byAdding: .day, value: -46, to: now),
                             createdAt: cal.date(byAdding: .day, value: -120, to: now)!)
        let c304 = Committee(name: "Committee 304", examDate: cal.date(byAdding: .day, value: 12, to: now),
                             createdAt: cal.date(byAdding: .day, value: -45, to: now)!)
        committees = [c303, c304]
        currentCommitteeID = c304.id
        for (k, d) in defs.enumerated() {
            let s = Subject(name: d.0, colorIndex: d.1, secondsPerSlide: d.2, preferredMode: k == 3 ? .stopwatch : .slides)
            subjects.append(s)
            for dayOffset in (LaunchOptions.idleToday ? 1 : 0)..<420 where rand() < (dayOffset < 30 ? 0.7 : 0.38) {
                let day = cal.date(byAdding: .day, value: -dayOffset, to: now)!
                var start = cal.date(bySettingHour: 8 + Int(rand() * 12), minute: Int(rand() * 59), second: 0, of: day)!
                if start > now { start = now.addingTimeInterval(-3600 * (1 + rand())) }
                let stopwatch = rand() < 0.3
                let n = 6 + Int(rand() * 20)
                let laps = stopwatch ? [] : (0..<n).map { _ in Double(d.2) * (0.55 + rand() * 0.75) }
                let active = stopwatch ? 1800 + rand() * 5400 : laps.reduce(0, +)
                let pages: Int? = stopwatch ? Int(active / 150) : nil
                made.append(StudySession(subjectID: s.id, subjectName: s.name, fileName: d.3[Int(rand() * Double(d.3.count))],
                                         startedAt: start, endedAt: start.addingTimeInterval(active + 120),
                                         activeSeconds: active, laps: laps, targetSeconds: d.2,
                                         mode: stopwatch ? .stopwatch : .slides, pagesPlanned: pages, pagesDone: pages,
                                         source: dayOffset > 200 ? .forest : .app))
                made[made.count - 1].committeeID = dayOffset < 45 ? c304.id : dayOffset < 120 ? c303.id : nil
                if LaunchOptions.demoStops, dayOffset < 90 {
                    let n = made.count * 7919 % 97, length = 60 + Double(n * n) / 7
                    made[made.count - 1].pauses = [StudyPause(start: start.addingTimeInterval(active * 0.45), seconds: length, after: active * 0.45, reason: ["messages", "prayer", "scrolling", "coffee", "food", nil, "messages", "talk"][n % 8])]
                    made[made.count - 1].endedAt = start.addingTimeInterval(active + length)
                    made[made.count - 1].method = ["reading", "questions", "reading,flashcards", "revision"][n % 4]
                }
            }
            for (i, f) in d.3.enumerated() {
                lessons.append(PlannedLesson(subjectID: s.id, committeeID: c304.id, name: f, pages: k == 3 ? 40 : nil,
                                             createdAt: cal.date(byAdding: .minute, value: k * 10 + i, to: c304.createdAt)!,
                                             doneAt: i == 0 && k < 2 ? cal.date(byAdding: .day, value: -3, to: now) : nil))
            }
            lessons.append(PlannedLesson(subjectID: s.id, committeeID: c304.id, name: "\(d.0) – revision.pdf", pages: 25,
                                         createdAt: cal.date(byAdding: .minute, value: 90 + k, to: c304.createdAt)!))
        }
        for dayOffset in 0..<70 where rand() < 0.8 {
            let day = cal.date(byAdding: .day, value: -dayOffset, to: now)!
            for c in 0..<(1 + Int(rand() * 4)) {
                if let t = cal.date(bySettingHour: 8 + c * 3, minute: 15, second: 0, of: day), t < now { coffee.append(CoffeeEntry(date: t)) }
            }
        }
        if LaunchOptions.busyToday, let s = subjects.first {
            let start = cal.startOfDay(for: now).addingTimeInterval(5)
            made.append(StudySession(subjectID: s.id, subjectName: s.name, fileName: "", startedAt: start, endedAt: start.addingTimeInterval(11_900), activeSeconds: 11_880, laps: [], targetSeconds: 300, mode: .stopwatch, pagesPlanned: nil, pagesDone: nil, source: .app))
        }
        sync.webhookSent = Set(made.map(\.id))
        addSessions(made)
    }
}
