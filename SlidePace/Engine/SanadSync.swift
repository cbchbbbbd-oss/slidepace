import Foundation
import Combine

/// One study session in the format sent to Sanad (and used in exports).
struct SanadSession: Codable, Equatable {
    var id: String
    var subject: String
    var file: String
    var mode: String
    var started_at: String
    var ended_at: String
    var active_minutes: Double
    var slides: Int
    var pages_planned: Int?
    var pages_done: Int?
    var minutes_per_page: Double?
    var avg_seconds_per_slide: Int?
    var target_seconds_per_slide: Int
    var slides_over_target: Int
    var laps_seconds: [Int]
    var note: String
    var source: String
    var recovered: Bool
    /// Countdown sessions: the length chosen, and whether it reached the bell.
    var planned_minutes: Int? = nil
    var completed: Bool? = nil
    var method: String? = nil
    /// Several files in one session: each with its slides and its share of the time.
    var files: [File]? = nil
    /// How long the app expected it to take, when it ran by your own pace.
    var expected_minutes: Double? = nil
    /// Every stop: when, how long, what for.
    var pauses: [Pause]? = nil
    /// Several subjects on one clock share this.
    var sitting_id: String? = nil

    struct Pause: Codable, Equatable {
        var start: String
        var minutes: Double
        var reason: String?
    }

    struct File: Codable, Equatable {
        var name: String
        var slides_planned: Int?
        var slides_done: Int?
        var finished: Bool
        var active_minutes: Double
    }

    init(_ s: StudySession) {
        id = s.id.uuidString
        subject = s.subjectName
        file = s.fileName
        mode = s.mode.rawValue
        started_at = Fmt.iso.string(from: s.startedAt)
        ended_at = Fmt.iso.string(from: s.endedAt)
        active_minutes = (s.activeSeconds / 6).rounded() / 10
        slides = s.slides
        pages_planned = s.pagesPlanned
        pages_done = s.pagesDone
        minutes_per_page = s.pagesForPace.flatMap { $0 > 0 ? ((s.activeSeconds / 60 / Double($0)) * 10).rounded() / 10 : nil }
        avg_seconds_per_slide = s.averageLap.map { Int($0.rounded()) }
        target_seconds_per_slide = s.targetSeconds
        slides_over_target = s.overTargetCount
        laps_seconds = s.laps.map { Int($0.rounded()) }
        note = s.note
        source = s.source.rawValue
        recovered = s.recovered
        if s.mode == .countdown {
            planned_minutes = s.targetSeconds / 60
            completed = s.finishedCountdown
        }
        method = s.method
        pauses = s.pauses.map { $0.map { Pause(start: Fmt.iso.string(from: $0.start), minutes: ($0.seconds / 6).rounded() / 10, reason: $0.reason) } }
        sitting_id = s.sitting?.id.uuidString
        expected_minutes = s.expectedSeconds.map { (Double($0) / 6).rounded() / 10 }
        if let parts = s.parts {
            files = zip(parts, s.shares).map { p, share in File(name: p.name, slides_planned: p.pages, slides_done: p.done, finished: p.finished, active_minutes: (share.seconds / 6).rounded() / 10) }
        }
    }

    /// One Arabic line Sanad can repeat as is.
    var summaryArabic: String {
        var line = "ذاكرت \(subject)"
        if !file.isEmpty { line += " (\(file))" }
        line += " لمدة \(Int(active_minutes.rounded())) دقيقة"
        if let planned = planned_minutes { line += completed == true ? "، كمّل عداد \(planned) دقيقة للجرس" : "، وقف قبل الجرس (العداد \(planned) دقيقة)" }
        if let p = pages_done { line += "، \(p) صفحة" }
        if slides > 0 { line += "، \(slides) سلايد" }
        if let avg = avg_seconds_per_slide { line += "، متوسط \(Fmt.clock(avg)) للسلايد (الحد \(Fmt.clock(target_seconds_per_slide)))" }
        if let mpp = minutes_per_page { line += "، \(mpp) دقيقة للصفحة" }
        return line + "."
    }
}

struct SanadNote: Codable, Equatable {
    var session_id: String
    var text: String
    var added_at: String
}

struct SanadPayload: Codable, Equatable {
    var app = "SlidePace"
    var schema = 2
    var kind: String          // "sessions" or "test"
    var sent_at: String
    var device = "iPad"
    var sessions: [SanadSession]
    var summary_ar: String
    var today_minutes_by_subject: [String: Double]
    var plan: SanadPlan? = nil
}

/// Today's challenge as sent to Sanad (kind "plan").
struct SanadPlan: Codable, Equatable {
    struct Item: Codable, Equatable {
        var subject: String
        var lesson: String
        var pages: Int?
        var estimated_hours: Double
        var studied_hours: Double
    }
    var day: String
    var committee: String?
    var exam_in_days: Int?
    var available_hours: Double
    var items: [Item]
    var week_hours: Double
    var weekly_goal_hours: Int
    var prompt: String
}

enum Exporter {
    @MainActor static func payload(kind: String, sessions: [StudySession], store: Store, now: Date = Date()) -> SanadPayload {
        let items = sessions.sorted { $0.startedAt < $1.startedAt }.map(SanadSession.init)
        var today: [String: Double] = [:]
        for t in store.totals(in: StatsRange.today.interval(now: now)) { today[t.name] = (t.seconds / 6).rounded() / 10 }
        let summary = kind == "test" ? "اختبار اتصال من SlidePace ✓" : items.map(\.summaryArabic).joined(separator: "\n")
        return SanadPayload(kind: kind, sent_at: Fmt.iso.string(from: now), sessions: items, summary_ar: summary,
                            today_minutes_by_subject: today)
    }

    struct Export: Codable {
        var app = "SlidePace"
        var schema = 2
        var exported_at: String
        var subjects: [ExportSubject]
        var sessions: [SanadSession]
        var notes: [SanadNote]
    }
    struct ExportSubject: Codable {
        var name: String
        var seconds_per_slide: Int
        var archived: Bool
    }

    static func json(for sessions: [StudySession], subjects: [Subject], notes: [SessionNote] = [], now: Date = Date()) throws -> Data {
        let export = Export(exported_at: Fmt.iso.string(from: now),
                            subjects: subjects.map { ExportSubject(name: $0.name, seconds_per_slide: $0.secondsPerSlide, archived: $0.archived) },
                            sessions: StudySession.withWords(sessions).sorted { $0.startedAt < $1.startedAt }.map(SanadSession.init),
                            notes: notes.map { SanadNote(session_id: $0.sessionID.uuidString, text: $0.text, added_at: Fmt.iso.string(from: $0.createdAt)) })
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try e.encode(export)
    }

    /// Writes the study log (CSV) and a full JSON copy to a temporary folder for sharing.
    @MainActor static func writeFiles(store: Store) -> (json: URL, csv: URL)? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let stamp = f.string(from: Date())
        let j = dir.appendingPathComponent("SlidePace-\(stamp).json")
        let c = dir.appendingPathComponent("SlidePace-log-\(stamp).csv")
        do {
            try json(for: store.sessions, subjects: store.subjects, notes: store.notes).write(to: j, options: .atomic)
            try Data(StudyLog.csv(sessions: store.sessions, notes: store.notes, committees: store.committeeNames).utf8).write(to: c, options: .atomic)
            return (j, c)
        } catch { return nil }
    }
}

/// Sends finished sessions to a webhook (n8n, a small server, or Sanad's own endpoint).
@MainActor
final class SanadSync: ObservableObject {
    static let shared = SanadSync()

    enum Status: Equatable {
        case idle, sending
        case delivered(Int, Int)   // http status, sessions sent
        case failed(String)
    }

    @Published private(set) var status: Status = .idle
    var urlSession: URLSession = .shared

    var statusText: String {
        switch status {
        case .idle: return ""
        case .sending: return Lang.t("Sending…")
        case .delivered(let code, let n): return Lang.f("Delivered (%@) · %@ sessions", String(code), String(n))
        case .failed(let msg): return Lang.f("Failed: %@", msg)
        }
    }

    func sendTest(store: Store, settings: AppSettings) async {
        await send(Exporter.payload(kind: "test", sessions: [], store: store), settings: settings, count: 0)
    }

    /// Sends today's challenge so Sanad can turn it into tasks.
    @discardableResult
    func sendPlan(store: Store, settings: AppSettings, now: Date = Date()) async -> Bool {
        let c = store.todaysChallenge(now: now)
            ?? store.makeDailyChallenge(hours: settings.plannedHoursToday, defaultHours: settings.defaultLessonHours, now: now)
        var payload = Exporter.payload(kind: "plan", sessions: [], store: store, now: now)
        let items = c.lessonIDs.compactMap { store.lesson($0) }.map { p -> SanadPlan.Item in
            let e = store.estimate(for: p, defaultHours: settings.defaultLessonHours)
            return .init(subject: store.subject(p.subjectID)?.name ?? "", lesson: p.name, pages: p.pages,
                         estimated_hours: (e.remaining / 360).rounded() / 10, studied_hours: (e.studied / 360).rounded() / 10)
        }
        payload.plan = SanadPlan(day: c.day, committee: store.currentCommittee?.name, exam_in_days: store.currentCommittee?.daysToExam(from: now),
                                 available_hours: c.hours, items: items, week_hours: (store.weekSeconds(now: now) / 360).rounded() / 10,
                                 weekly_goal_hours: settings.weeklyGoalHours,
                                 prompt: store.planningPrompt(defaultHours: settings.defaultLessonHours, availableToday: c.hours, now: now))
        var ar = "تحدي اليوم (\(c.day))"
        if let n = store.currentCommittee?.name { ar += " — \(n)" }
        ar += ": "
        ar += items.isEmpty ? "ذاكر \(String(format: "%.1f", c.hours)) ساعة."
            : items.map { "\($0.subject): \($0.lesson) (~\(String(format: "%.1f", $0.estimated_hours)) س)" }.joined(separator: "، ")
        payload.summary_ar = ar
        return await send(payload, settings: settings, count: 0)
    }

    func sendPending(store: Store, settings: AppSettings) async {
        guard settings.hasWebhook, status != .sending else { return }
        let pending = store.pendingSync
        guard !pending.isEmpty else { return }
        if await send(Exporter.payload(kind: "sessions", sessions: pending, store: store), settings: settings, count: pending.count) {
            store.markWebhookSent(Set(pending.map(\.id)))
        }
    }

    @discardableResult
    func send(_ payload: SanadPayload, settings: AppSettings, count: Int) async -> Bool {
        guard let url = URL(string: settings.webhookURL.trimmed), url.scheme?.hasPrefix("http") == true else {
            status = .failed(Lang.t("Add a valid link first"))
            return false
        }
        status = .sending
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("SlidePace/2", forHTTPHeaderField: "User-Agent")
        let secret = settings.webhookSecret.trimmed
        if !secret.isEmpty { req.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization") }
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        req.httpBody = try? enc.encode(payload)
        do {
            let (_, response) = try await urlSession.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if (200..<300).contains(code) {
                status = .delivered(code, count)
                return true
            }
            status = .failed("HTTP \(code)")
        } catch {
            status = .failed(error.localizedDescription)
        }
        return false
    }
}
