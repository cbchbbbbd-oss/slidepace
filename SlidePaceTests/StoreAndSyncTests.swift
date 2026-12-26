import XCTest
import SwiftUI
import AVFoundation
@testable import SlidePace

@MainActor
final class StoreTests: XCTestCase {
    var dir: URL!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("store-\(UUID().uuidString)")
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func makeStore() -> Store { Store(directory: dir, exportURL: dir.appendingPathComponent("export.json")) }

    func session(_ subject: Subject, laps: [Double], file: String = "a.pdf", start: Date = Date(),
                 pages: Int? = nil, mode: StudyMode = .slides, active: Double? = nil) -> StudySession {
        let secs = active ?? laps.reduce(0, +)
        return StudySession(subjectID: subject.id, subjectName: subject.name, fileName: file, startedAt: start,
                            endedAt: start.addingTimeInterval(secs), activeSeconds: secs,
                            laps: laps, targetSeconds: subject.secondsPerSlide, mode: mode, pagesDone: pages)
    }

    func testSubjectsPersistAndArchiveKeepsHistory() {
        let a = makeStore()
        var s = a.addSubject(name: "  Pathology ", colorIndex: 2, secondsPerSlide: 307)
        XCTAssertEqual(s.name, "Pathology")
        XCTAssertEqual(s.secondsPerSlide, 300)
        a.addSubject(name: "Pharmacology", colorIndex: 0, secondsPerSlide: 240)
        s.name = "Patho"; s.colorIndex = 4
        a.updateSubject(s)
        a.setTarget(212, for: s.id)
        a.addSession(session(s, laps: [100]))

        let b = makeStore()
        XCTAssertEqual(b.subjects.map(\.name), ["Patho", "Pharmacology"])
        XCTAssertEqual(b.subjects[0].secondsPerSlide, 210)

        b.setArchived(true, for: s.id)
        XCTAssertEqual(b.activeSubjects.map(\.name), ["Pharmacology"])
        XCTAssertEqual(b.archivedSubjects.map(\.name), ["Patho"])
        XCTAssertEqual(makeStore().sessions.count, 1, "archiving never touches the history")
        b.setArchived(false, for: s.id)
        XCTAssertEqual(makeStore().activeSubjects.count, 2)
    }

    func testSessionsAreAppendOnlyAndSurviveALostDataFile() throws {
        let st = makeStore()
        let p = st.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        let one = session(p, laps: [300, 280], file: "Inflammation.pdf")
        st.addSession(one)
        st.addSession(one)   // same record twice: kept once
        st.addSession(session(p, laps: [310]))
        st.addNote("Was actually Cell injury", to: one.id)
        st.addNote("   ", to: one.id)   // empty notes are ignored
        XCTAssertEqual(st.sessions.count, 2)
        XCTAssertEqual(st.notes(for: one.id).map(\.text), ["Was actually Cell injury"])

        // data.json lost or damaged: everything comes back from the journal
        try Data("garbage".utf8).write(to: dir.appendingPathComponent("data.json"))
        let back = makeStore()
        XCTAssertEqual(back.sessions.count, 2)
        XCTAssertEqual(back.notes.count, 1)
        XCTAssertEqual(back.sessions.first { $0.id == one.id }?.laps, [300, 280])

        try FileManager.default.removeItem(at: dir.appendingPathComponent("data.json"))
        XCTAssertEqual(makeStore().sessions.count, 2)
    }

    func testUpgradeFromVersion1Data() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let subjectID = UUID(), a = UUID(), b = UUID()
        let v1 = """
        {"version":1,"subjects":[{"id":"\(subjectID)","name":"Pathology","colorIndex":2,"secondsPerSlide":300,"createdAt":"2026-12-16T10:00:00Z"}],
         "sessions":[
          {"id":"\(a)","subjectID":"\(subjectID)","subjectName":"Pathology","fileName":"L3","startedAt":"2026-12-16T10:00:00Z","endedAt":"2026-12-16T10:30:00Z","activeSeconds":1800,"laps":[900,900],"targetSeconds":300,"syncedAt":"2026-12-16T10:31:00Z","recovered":false},
          {"id":"\(b)","subjectID":"\(subjectID)","subjectName":"Pathology","fileName":"","startedAt":"2026-12-16T11:00:00Z","endedAt":"2026-12-16T11:10:00Z","activeSeconds":600,"laps":[],"targetSeconds":300,"recovered":true}
         ]}
        """
        try Data(v1.utf8).write(to: dir.appendingPathComponent("data.json"))
        let st = makeStore()
        XCTAssertEqual(st.sessions.count, 2)
        XCTAssertEqual(st.subjects.first?.preferredMode, .slides)
        XCTAssertEqual(st.sessions.first { $0.id == b }?.source, .recovered)
        XCTAssertEqual(st.sessions.first { $0.id == a }?.mode, .slides)
        XCTAssertEqual(st.pendingSync.map(\.id), [b], "the session already sent in v1 is not sent again")
        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("ledger.jsonl").path))
    }

    func testTotalsFilesPagesAndEstimates() {
        let st = makeStore()
        let p = st.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        st.addSession(session(p, laps: [], file: "Neoplasia.pdf", pages: 20, mode: .stopwatch, active: 2400))
        st.addSession(session(p, laps: [], file: "Neoplasia.pdf", pages: 10, mode: .stopwatch, active: 1500))
        st.addSession(session(p, laps: [100, 120, 140], file: "Cell injury.pdf"))
        let neo = st.files(for: p.id).first { $0.name == "Neoplasia.pdf" }!
        XCTAssertEqual(neo.pages, 30)
        XCTAssertEqual(neo.secondsPerPage!, 130, accuracy: 0.01)
        XCTAssertEqual(st.secondsPerPage(subjectID: p.id, file: "Neoplasia.pdf")!, 130, accuracy: 0.01)
        XCTAssertEqual(st.estimate(pages: 30, subjectID: p.id, file: "Neoplasia.pdf")!, 3900, accuracy: 0.1)
        // a new lesson falls back to the subject's pace (slides count as pages)
        XCTAssertEqual(st.secondsPerPage(subjectID: p.id, file: "New.pdf")!, (2400 + 1500 + 360) / 33.0, accuracy: 0.01)
        XCTAssertEqual(st.totals(in: nil).first?.seconds ?? 0, 4260, accuracy: 0.01)
    }

    func testHeatBucketsSplitSessionsAcrossHoursAndDays() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let st = makeStore()
        let p = st.addSubject(name: "P", colorIndex: 0, secondsPerSlide: 300)
        let start = Date(timeIntervalSince1970: 1_797_465_600 - 1800)   // 23:30 the day before a midnight (UTC)
        st.addSession(StudySession(subjectID: p.id, subjectName: "P", fileName: "", startedAt: start, endedAt: start.addingTimeInterval(3600),
                                   activeSeconds: 3600, laps: [], targetSeconds: 300, mode: .stopwatch))
        let days = st.daySeconds(calendar: cal)
        XCTAssertEqual(days.count, 2)
        XCTAssertEqual(days.values.sorted(), [1800, 1800])
        XCTAssertEqual(st.hourSeconds(calendar: cal).count, 2)
        XCTAssertEqual(Heat.level(0, full: 3600), 0)
        XCTAssertEqual(Heat.level(600, full: 3600), 1)
        XCTAssertEqual(Heat.level(1500, full: 3600), 2)
        XCTAssertEqual(Heat.level(2900, full: 3600), 3)
        XCTAssertEqual(Heat.level(4000, full: 3600), 4)
    }

    func testStreak() {
        let st = makeStore()
        let p = st.addSubject(name: "P", colorIndex: 0, secondsPerSlide: 300)
        let cal = Calendar.current
        let noon = cal.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        for d in [0, 1, 2, 4] {
            st.addSession(session(p, laps: [], start: cal.date(byAdding: .day, value: -d, to: noon)!, mode: .stopwatch, active: 1800))
        }
        XCTAssertEqual(st.streak(now: noon), 3)
    }

    func testCalibrationSuggestsLimitCoveringThreeQuartersOfSlides() {
        let st = makeStore()
        let p = st.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        st.addSession(session(p, laps: [100, 110, 120, 130]))
        XCTAssertNil(st.calibration(for: p.id), "needs 8 slides")
        st.addSession(session(p, laps: [140, 150, 160, 170, 180, 190]))
        let c = st.calibration(for: p.id)!
        XCTAssertEqual(c.median, 145, accuracy: 0.001)
        XCTAssertEqual(c.suggested, 165)
    }

    func testUnfinishedSessionIsRecoveredOnNextLaunch() {
        let a = makeStore()
        let p = a.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        a.saveLive(LiveSnapshot(subjectID: p.id, subjectName: p.name, fileName: "x.pdf", startedAt: Date(), targetSeconds: 300,
                                activeSeconds: 400, lapMarks: [250], savedAt: Date()))
        let b = makeStore()
        XCTAssertEqual(b.sessions.count, 1)
        XCTAssertEqual(b.sessions[0].laps, [250, 150])
        XCTAssertTrue(b.sessions[0].recovered)
        XCTAssertNotNil(b.notice)
        XCTAssertEqual(makeStore().sessions.count, 1, "recovered only once")
    }

    func testStudyLogRoundTripRestoresEverything() {
        let st = makeStore()
        let p = st.addSubject(name: "Patho, \"general\"", colorIndex: 2, secondsPerSlide: 300)
        st.addSession(session(p, laps: [100.5, 200.3], file: "Lecture 3, part \"B\"\nnew line"))
        st.addSession(session(p, laps: [], file: "Neo", pages: 12, mode: .stopwatch, active: 1234.5))
        st.addNote("fix, \"quoted\"", to: st.sessions[0].id)
        let csv = StudyLog.csv(sessions: st.sessions, notes: st.notes)
        XCTAssertTrue(csv.hasPrefix("id,kind,source,date,start,end,minutes"))

        let other = Store(directory: dir.appendingPathComponent("other"), exportURL: nil)
        let r = StudyLog.restore(from: csv)
        XCTAssertEqual(other.restore(r), 2)
        XCTAssertEqual(other.sessions.count, 2)
        XCTAssertEqual(other.notes.first?.text, "fix, \"quoted\"")
        XCTAssertEqual(other.subjects.first?.id, p.id)
        XCTAssertEqual(other.subjects.first?.name, "Patho, \"general\"")
        let a = other.sessions.first { $0.mode == .slides }!
        XCTAssertEqual(a.laps, [100.5, 200.3])
        XCTAssertEqual(a.fileName, "Lecture 3, part \"B\"\nnew line")
        let b = other.sessions.first { $0.mode == .stopwatch }!
        XCTAssertEqual(b.pagesDone, 12)
        XCTAssertEqual(b.activeSeconds, 1234.5, accuracy: 0.05)
        XCTAssertEqual(other.restore(r), 0, "nothing restored twice")
    }

    func testDriveSyncWritesLogAndRestoresAfterReinstall() async throws {
        let folder = dir.appendingPathComponent("Drive")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let st = makeStore()
        let p = st.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        st.addSession(session(p, laps: [100, 200]))
        let drive = DriveSync(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        drive.testFolder = folder
        await drive.sync(store: st)
        let text = try String(contentsOf: folder.appendingPathComponent(DriveSync.fileName), encoding: .utf8)
        XCTAssertEqual(text.split(separator: "\n").count, 2)
        XCTAssertEqual(drive.rows, 1)

        // "reinstall": an empty store pointed at the same folder gets the history back
        let fresh = Store(directory: dir.appendingPathComponent("fresh"), exportURL: nil)
        await drive.sync(store: fresh)
        XCTAssertEqual(fresh.sessions.count, 1)
        XCTAssertEqual(fresh.sessions[0].laps, [100, 200])
        XCTAssertEqual(drive.restored, 1)
    }

    /// The hours in Google Drive are never written over by an iPad that has fewer of them, whatever has happened to it.
    func testAnEmptyOrDamagedIPadNeverEmptiesTheBackup() async throws {
        var drive: [String: String] = [:]
        StubProtocol.responder = { _, body in
            let b = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:], name = b["name"] as? String ?? ""
            if b["action"] as? String == "save" { drive[name] = b["content"] as? String; return (200, Data("{\"ok\":true}".utf8)) }
            guard let c = drive[name] else { return (200, Data("{\"ok\":false,\"error\":\"not found\"}".utf8)) }
            return (200, try! JSONSerialization.data(withJSONObject: ["ok": true, "content": c]))
        }
        defer { StubProtocol.responder = nil }
        let kept = try XCTUnwrap(UserDefaults(suiteName: "relay-\(UUID().uuidString)")), prefix = "test-\(UUID().uuidString)-", settings = AppSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: "set-\(UUID().uuidString)")))
        // the same installation, started once more: what it has noted down is still there
        func run() -> RelaySync { let r = RelaySync(defaults: kept, keychainPrefix: prefix); r.session = StubProtocol.session(); r.configure(url: "https://script.example/exec", token: "t"); return r }
        func held() throws -> Int { try Store.decodeBackup(Data(try XCTUnwrap(drive["SlidePace-backup.json"]).utf8)).sessions.count }
        let st = makeStore(), p = st.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300), first = run()
        defer { first.forget() }
        for k in 1...12 { st.addSession(session(p, laps: [100, 200], start: Date(timeIntervalSince1970: 1_796_000_000 + Double(k) * 9000))) }
        var sent = await first.send(store: st, settings: settings, force: true)
        XCTAssertTrue(sent, first.error ?? ""); XCTAssertEqual(try held(), 12)

        // everything is gone here, and the first thing the app does is to save by itself
        let empty = Store(directory: dir.appendingPathComponent("empty"), exportURL: nil), second = run()
        sent = await second.send(store: empty, settings: settings, force: true)
        XCTAssertTrue(sent, second.error ?? ""); XCTAssertEqual(empty.sessions.count, 12, "they are back before anything is written"); XCTAssertEqual(try held(), 12)
        XCTAssertTrue(empty.notice?.contains("12") == true, "and he is told")
        // he presses "Restore" after that: it does not say that nothing came
        let r = await second.restore(store: empty, settings: settings)
        XCTAssertEqual(r?.sessions, 12); XCTAssertTrue(second.status?.contains("12") == true, second.status ?? "")
        let again = await second.restore(store: empty, settings: settings)
        XCTAssertEqual(again?.sessions, 0, "the second time there is nothing left to bring")

        // a part of them is gone, and one new hour was studied since: the quick file goes over first
        let part = Store(directory: dir.appendingPathComponent("part"), exportURL: nil), third = run()
        let q = part.addSubject(name: "Pharmacology", colorIndex: 1, secondsPerSlide: 300)
        part.addSession(session(q, laps: [60], start: Date(timeIntervalSince1970: 1_796_500_000)))
        try await third.say(store: part, settings: settings)
        XCTAssertEqual(part.sessions.count, 13)
        sent = await third.send(store: part, settings: settings, force: true)
        XCTAssertTrue(sent); XCTAssertEqual(try held(), 13)

        // no connection: nothing is written, and nothing is taken for lost
        let none = Store(directory: dir.appendingPathComponent("none"), exportURL: nil), fourth = run()
        var written = 0
        StubProtocol.responder = { _, body in
            if ((try? JSONSerialization.jsonObject(with: body)) as? [String: Any])?["action"] as? String == "save" { written += 1; return (200, Data("{\"ok\":true}".utf8)) }
            return (200, Data("{\"ok\":false,\"error\":\"busy\"}".utf8))
        }
        sent = await fourth.send(store: none, settings: settings, force: true)
        XCTAssertFalse(sent); XCTAssertEqual(written, 0)
    }

    func testDemoSeedIsDeterministic() {
        let st = makeStore()
        st.seedDemo()
        XCTAssertEqual(st.subjects.map(\.name), ["Pathology", "Pharmacology", "Microbiology", "Physiology"])
        XCTAssertGreaterThan(st.sessions.count, 100)
    }
}

final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var responder: ((URLRequest, Data) -> (Int, Data))?
    nonisolated(unsafe) static var requests: [(URLRequest, Data)] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var body = request.httpBody ?? Data()
        if body.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buf = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buf, maxLength: buf.count)
                if n <= 0 { break }
                body.append(buf, count: n)
            }
            stream.close()
        }
        StubProtocol.requests.append((request, body))
        let (code, data) = StubProtocol.responder?(request, body) ?? (StubProtocol.status, Data("{}".utf8))
        let resp = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}

    static func session() -> URLSession {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: cfg)
    }
}

@MainActor
final class SanadTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var subject: Subject!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("sync-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        subject = store.addSubject(name: "Pathology", colorIndex: 2, secondsPerSlide: 300)
        StubProtocol.requests = []
        StubProtocol.status = 200
        StubProtocol.responder = nil
        SanadSync.shared.urlSession = StubProtocol.session()
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func addSession() -> StudySession {
        let s = StudySession(subjectID: subject.id, subjectName: "Pathology", fileName: "Lecture \"3\", Inflammation.pdf",
                             startedAt: Date().addingTimeInterval(-1000), endedAt: Date(), activeSeconds: 930,
                             laps: [280, 320, 330], targetSeconds: 300, pagesPlanned: 3, pagesDone: 3)
        store.addSession(s)
        return s
    }

    func testPayloadContents() throws {
        let s = addSession()
        let p = Exporter.payload(kind: "sessions", sessions: [s], store: store)
        XCTAssertEqual(p.schema, 2)
        let item = p.sessions[0]
        XCTAssertEqual(item.subject, "Pathology")
        XCTAssertEqual(item.active_minutes, 15.5)
        XCTAssertEqual(item.slides, 3)
        XCTAssertEqual(item.pages_done, 3)
        XCTAssertEqual(item.minutes_per_page, 5.2)
        XCTAssertEqual(item.mode, "slides")
        XCTAssertEqual(item.avg_seconds_per_slide, 310)
        XCTAssertEqual(item.slides_over_target, 2)
        XCTAssertTrue(p.summary_ar.contains("3 صفحة"))
    }

    func testSendPendingPostsJSONWithSecretAndRemembersIt() async throws {
        _ = addSession()
        settings.webhookURL = "https://example.com/hook"
        settings.webhookSecret = "s3cr3t"
        await SanadSync.shared.sendPending(store: store, settings: settings)
        XCTAssertEqual(StubProtocol.requests.count, 1)
        let (req, body) = StubProtocol.requests[0]
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer s3cr3t")
        let payload = try JSONDecoder().decode(SanadPayload.self, from: body)
        XCTAssertEqual(payload.sessions.first?.file, "Lecture \"3\", Inflammation.pdf")
        XCTAssertEqual(store.pendingSync.count, 0)
        await SanadSync.shared.sendPending(store: store, settings: settings)
        XCTAssertEqual(StubProtocol.requests.count, 1, "nothing left to send")
        XCTAssertEqual(Store(directory: dir, exportURL: nil).pendingSync.count, 0, "remembered after relaunch")
    }

    func testFailedSendKeepsSessionsPending() async {
        _ = addSession()
        settings.webhookURL = "https://example.com/hook"
        StubProtocol.status = 500
        await SanadSync.shared.sendPending(store: store, settings: settings)
        XCTAssertEqual(store.pendingSync.count, 1)
        XCTAssertEqual(SanadSync.shared.status, .failed("HTTP 500"))
    }

    func testForestSessionsAreNotSentToTheWebhook() {
        store.addSession(StudySession(subjectID: subject.id, subjectName: "Pathology", fileName: "", startedAt: Date(), endedAt: Date(),
                                      activeSeconds: 600, laps: [], targetSeconds: 300, mode: .stopwatch, source: .forest, forestPlantID: 9))
        XCTAssertEqual(store.pendingSync.count, 0)
    }
}

@MainActor
final class ForestTests: XCTestCase {
    var dir: URL!
    var store: Store!
    var settings: AppSettings!
    var forest: ForestSync!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("forest-\(UUID().uuidString)")
        store = Store(directory: dir, exportURL: nil)
        settings = AppSettings(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        for a in [ForestSync.tokenAccount, ForestSync.accessAccount, ForestSync.refreshAccount] { Keychain.delete(a) }
        forest = ForestSync(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        forest.urlSession = StubProtocol.session()
        forest.baseURL = URL(string: "https://forest.test/api/v1")!
        StubProtocol.requests = []
        StubProtocol.responder = { req, body in
            let path = req.url!.path
            if path.hasSuffix("/sessions") {
                let o = try? JSONSerialization.jsonObject(with: body) as? [String: [String: String]]
                return o?["session"]?["password"] == "pw" ? (200, Data(#"{"remember_token":"tok123","user_id":7}"#.utf8)) : (403, Data())
            }
            guard req.value(forHTTPHeaderField: "Cookie") == "remember_token=tok123" else { return (401, Data()) }
            if path.hasSuffix("/tags") {
                return (200, Data(#"{"tags":[{"tag_id":3,"title":"Pathology","deleted":false},{"tag_id":4,"title":"Anatomy"}]}"#.utf8))
            }
            if path.hasSuffix("/plants") && req.httpMethod == "GET" {
                return (200, Data("""
                [{"id":1,"start_time":"2024-03-01T10:00:00.000Z","end_time":"2024-03-01T10:50:00.000Z","tag":3,"note":"Neoplasia","is_success":true},
                 {"id":2,"start_time":"2025-07-02T08:00:00Z","end_time":"2025-07-02T08:25:00Z","tag":4,"note":"","is_success":false},
                 {"id":3,"start_time":"2025-07-03T08:00:00Z","end_time":"2025-07-03T08:25:00Z","tag":3,"note":"[SlidePace] Pathology","is_success":true},
                 {"id":4,"start_time":"2025-07-04T08:00:00Z","end_time":"2025-07-04T08:25:00Z","tag":0,"note":"x","deleted":true}]
                """.utf8))
            }
            if path.hasSuffix("/plants") && req.httpMethod == "POST" { return (201, Data(#"{"id":\#(100 + StubProtocol.requests.count)}"#.utf8)) }
            return (404, Data())
        }
    }
    override func tearDown() {
        for a in [ForestSync.tokenAccount, ForestSync.accessAccount, ForestSync.refreshAccount] { Keychain.delete(a) }
        try? FileManager.default.removeItem(at: dir)
    }

    func testWrongPasswordIsRefused() async {
        await forest.signIn(email: "me@x.com", password: "nope", store: store, settings: settings)
        XCTAssertFalse(forest.isConnected)
        XCTAssertTrue(store.sessions.isEmpty)
    }

    func testForestPageAnswers() {
        let r = ForestSignIn.redirect.absoluteString
        XCTAssertNil(ForestSignIn.answer(from: URL(string: "https://auth.seekrtech.com/entry?code=1")!), "still Forest's page")
        XCTAssertEqual(ForestSignIn.answer(from: URL(string: r + "?code=abc&origin=https%3A%2F%2Fauth.seekrtech.com")!), .code("abc", origin: "https://auth.seekrtech.com"))
        XCTAssertEqual(ForestSignIn.answer(from: URL(string: r + "?code=abc&origin=https%3A%2F%2Fevil.example")!), .failed, "a code goes to Forest only")
        XCTAssertEqual(ForestSignIn.answer(from: URL(string: r + "?sign_in_with_legacy=me%40x.com")!), .older(email: "me@x.com"))
        XCTAssertEqual(ForestSignIn.answer(from: URL(string: r)!), .failed)
        XCTAssertEqual(ForestSignIn.challenge("test"), "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08")
        let q = URLComponents(url: ForestSignIn().page, resolvingAgainstBaseURL: false)!.queryItems!
        XCTAssertEqual(q.first { $0.name == "scope" }?.value, "/")
        XCTAssertNotEqual(ForestSignIn().verifier, ForestSignIn().verifier)
    }

    func testSignInOnForestsPageRenewsItsPass() async {
        let old = StubProtocol.responder!, page = ForestSignIn()
        var valid = "a1", refused = false
        StubProtocol.responder = { req, body in
            if req.url!.path == "/oauth/tokens" {
                let b = (try? JSONSerialization.jsonObject(with: body) as? [String: String]) ?? [:]
                if b["grant_type"] == "authorization_code" {
                    return b["code"] == "good" && b["code_verifier"] == page.verifier ? (200, Data(#"{"access_token":"a1","refresh_token":"r1"}"#.utf8)) : (400, Data())
                }
                if refused || b["refresh_token"] != "r1" { return (403, Data()) }
                valid = "a2"
                return (200, Data(#"{"access_token":"a2"}"#.utf8))
            }
            guard req.value(forHTTPHeaderField: "Authorization") == "Bearer \(valid)" else { return (401, Data()) }
            if req.url!.path.hasSuffix("/users/signin") { return (200, Data(#"{"id":7,"email":"a@privaterelay.appleid.com"}"#.utf8)) }
            var r = req
            r.setValue("remember_token=tok123", forHTTPHeaderField: "Cookie")
            return old(r, body)
        }
        let origin = "https://auth.seekrtech.com"
        await forest.finish(page, .code("bad", origin: origin), store: store, settings: settings)
        XCTAssertFalse(forest.isConnected)
        await forest.finish(page, .code("good", origin: origin), store: store, settings: settings)
        XCTAssertTrue(forest.isConnected)
        XCTAssertEqual(forest.email, "a@privaterelay.appleid.com")
        XCTAssertEqual(store.sessions.count, 2)
        valid = "gone"                                   // the pass runs out
        await forest.importHistory(store: store)
        XCTAssertEqual(Keychain.get(ForestSync.accessAccount), "a2", "a new pass was fetched by itself")
        XCTAssertTrue(forest.isConnected)
        valid = "gone"; refused = true                   // signed out in Forest
        let since = forest.connectedSince
        await forest.importHistory(store: store)
        XCTAssertFalse(forest.isConnected)
        XCTAssertEqual(forest.connectedSince, since, "sessions made meanwhile are still sent after signing in again")
        XCTAssertEqual(store.sessions.count, 2, "nothing is lost")
    }

    func testSignInImportsHistoryOnceAndMapsTags() async {
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        XCTAssertTrue(forest.isConnected)
        XCTAssertEqual(Keychain.get(ForestSync.tokenAccount), "tok123")
        XCTAssertEqual(store.sessions.count, 2, "skips plants SlidePace planted and deleted ones")
        let patho = store.sessions.first { $0.forestPlantID == 1 }!
        XCTAssertEqual(patho.subjectName, "Pathology")
        XCTAssertEqual(patho.activeSeconds, 3000, accuracy: 0.1)
        XCTAssertEqual(patho.source, .forest)
        XCTAssertEqual(patho.fileName, "Neoplasia")
        XCTAssertTrue(store.sessions.first { $0.forestPlantID == 2 }!.withered)
        XCTAssertNotNil(store.subjects.first { $0.name == "Anatomy" })

        await forest.importHistory(store: store)
        XCTAssertEqual(store.sessions.count, 2, "no duplicates on the next sync")
    }

    private func session(_ minutes: Double, endedAgo: Double, now: Date, file: String = "") -> StudySession {
        let end = now.addingTimeInterval(-endedAgo * 60)
        return StudySession(subjectID: store.subjectNamed("Pathology").id, subjectName: "Pathology", fileName: file, startedAt: end.addingTimeInterval(-minutes * 60),
                            endedAt: end, activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch)
    }
    private var posts: [[String: Any]] {
        StubProtocol.requests.filter { $0.0.httpMethod == "POST" }.compactMap { (try? JSONSerialization.jsonObject(with: $0.1) as? [String: [String: Any]])?["plant"] }
    }

    func testShortSessionsOfADayBecomeOneTree() async {
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        let now = AppCalendar.current.startOfDay(for: Date()).addingTimeInterval(20 * 3600)
        forest.setConnectedSince(now.addingTimeInterval(-86400))
        let a = session(6, endedAgo: 60, now: now, file: "A"), b = session(3, endedAgo: 40, now: now, file: "B")
        store.addSessions([a, b])
        StubProtocol.requests = []
        await forest.plantPending(store: store, settings: settings)
        XCTAssertTrue(posts.isEmpty, "9 minutes: Forest would refuse it")
        let c = session(5, endedAgo: 10, now: now, file: "A")
        store.addSessions([c])
        await forest.plantPending(store: store, settings: settings)
        XCTAssertEqual(posts.count, 1)
        let p = posts[0], s = ForestSync.parseDate(p["start_time"] as! String)!, e = ForestSync.parseDate(p["end_time"] as! String)!
        XCTAssertEqual(e.timeIntervalSince(s), 14 * 60, accuracy: 0.1, "exactly the time that was studied")
        XCTAssertEqual(p["note"] as? String, "[SlidePace] Pathology – A, B")
        XCTAssertTrue([a, b, c].allSatisfy { store.sync.forestPushed[$0.id] != nil })
        StubProtocol.requests = []
        await forest.plantPending(store: store, settings: settings)
        XCTAssertTrue(posts.isEmpty)
    }

    func testSameHourInBothAppsCountsOnce() async {
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        let now = Date(), s = session(60, endedAgo: 5, now: now)
        forest.setConnectedSince(now.addingTimeInterval(-86400))
        store.addSessions([s])
        // Forest was running too: a tree over the same hour, and another one much earlier
        let old = StubProtocol.responder
        let same = (ForestSync.formatDate(now.addingTimeInterval(-63 * 60)), ForestSync.formatDate(now.addingTimeInterval(-4 * 60)))
        let other = (ForestSync.formatDate(now.addingTimeInterval(-300 * 60)), ForestSync.formatDate(now.addingTimeInterval(-270 * 60)))
        StubProtocol.responder = { req, body in
            guard req.httpMethod == "GET", req.url!.path.hasSuffix("/plants") else { return old!(req, body) }
            return (200, Data(#"[{"id":50,"start_time":"\#(same.0)","end_time":"\#(same.1)","tag":3},{"id":51,"start_time":"\#(other.0)","end_time":"\#(other.1)","tag":3}]"#.utf8))
        }
        let before = store.sessions.count
        StubProtocol.requests = []
        await forest.plantPending(store: store, settings: settings)
        XCTAssertTrue(posts.isEmpty, "Forest already has this hour")
        XCTAssertEqual(store.sync.forestPushed[s.id], [50])
        await forest.importHistory(store: store)
        XCTAssertEqual(store.sessions.count, before + 1, "only the other tree is new")
        XCTAssertNil(store.sessions.first { $0.forestPlantID == 50 })
        let t = forest.today(store: store, now: now)
        XCTAssertEqual(t.here, t.inForest, accuracy: 1)
    }

    func testATreeSentBeforeTheConnectionDroppedIsNotSentAgain() async {
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        let now = Date(), s = session(60, endedAgo: 0, now: now)
        store.addSessions([s])
        let old = StubProtocol.responder, times = (ForestSync.formatDate(now.addingTimeInterval(-3600)), ForestSync.formatDate(now))
        StubProtocol.responder = { req, body in
            guard req.httpMethod == "GET", req.url!.path.hasSuffix("/plants") else { return old!(req, body) }
            return (200, Data(#"[{"id":77,"start_time":"\#(times.0)","end_time":"\#(times.1)","tag":3,"note":"[SlidePace] Pathology"}]"#.utf8))
        }
        StubProtocol.requests = []
        await forest.plantPending(store: store, settings: settings)
        XCTAssertTrue(posts.isEmpty)
        XCTAssertEqual(store.sync.forestPushed[s.id], [77])
    }

    func testNewSessionsArePlantedWithTagAndSplitIntoTwoHourTrees() async throws {
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        let p = store.subjectNamed("Pathology")
        let now = Date()
        let long = StudySession(subjectID: p.id, subjectName: "Pathology", fileName: "Inflammation", startedAt: now.addingTimeInterval(-3 * 3600),
                                endedAt: now, activeSeconds: 150 * 60, laps: [], targetSeconds: 300, mode: .stopwatch)
        let short = StudySession(subjectID: p.id, subjectName: "Pathology", fileName: "", startedAt: now.addingTimeInterval(-300),
                                 endedAt: now, activeSeconds: 300, laps: [], targetSeconds: 300)
        store.addSessions([long, short])
        StubProtocol.requests = []
        await forest.plantPending(store: store, settings: settings)
        let posts = StubProtocol.requests.filter { $0.0.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 2, "150 minutes = a 120 + a 30 minute tree; the 5 minute session is too short")
        let body = try JSONSerialization.jsonObject(with: posts[0].1) as! [String: [String: Any]]
        XCTAssertEqual(body["plant"]?["tag"] as? Int, 3)
        XCTAssertTrue((body["plant"]?["note"] as? String ?? "").hasPrefix(ForestSync.marker))
        XCTAssertEqual(store.sync.forestPushed[long.id]?.count, 2)
        XCTAssertNil(store.sync.forestPushed[short.id])

        StubProtocol.requests = []
        await forest.plantPending(store: store, settings: settings)
        XCTAssertTrue(StubProtocol.requests.filter { $0.0.httpMethod == "POST" }.isEmpty, "each session is planted once")
    }

    /// Answers like Forest: a list of sessions with their trees, and the profile's own totals.
    private func serve(_ plants: [(id: Int, start: Date, minutes: Double, trees: Int)], profile: String, limit: Int = .max) {
        let old = StubProtocol.responder!
        func line(_ p: (id: Int, start: Date, minutes: Double, trees: Int)) -> String {
            let from = ForestSync.formatDate(p.start), to = ForestSync.formatDate(p.start.addingTimeInterval(p.minutes * 60))
            let trees = Array(repeating: #"{"id":1,"tree_type":3,"is_dead":false}"#, count: p.trees).joined(separator: ",")
            return #"{"id":\#(p.id),"user_id":7,"start_time":"\#(from)","end_time":"\#(to)","tag":3,"is_success":true,"trees":[\#(trees)]}"#
        }
        StubProtocol.responder = { req, body in
            let path = req.url!.path
            if path.hasSuffix("/users/7") { return (200, Data(profile.utf8)) }
            guard path.hasSuffix("/plants"), req.httpMethod == "GET" else { return old(req, body) }
            let from = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "from_date" }?.value.flatMap(ForestSync.parseDate) ?? .distantPast
            let l = plants.filter { $0.start >= from }.sorted { $0.start < $1.start }.prefix(limit)
            return (200, Data(("[" + l.map(line).joined(separator: ",") + "]").utf8))
        }
    }

    func testLongSessionsGrowSeveralTreesAndNothingIsMissing() async {
        let day = ForestSync.parseDate("2025-01-10T08:00:00Z")!
        serve([(1, day, 120, 4), (2, day.addingTimeInterval(86400), 60, 2), (3, day.addingTimeInterval(2 * 86400), 25, 1)],
              profile: #"{"id":7,"health_tree_count":7,"dead_tree_count":0,"total_minutes":205}"#)
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        let c = forest.check!
        XCTAssertEqual([c.inForest, c.here, c.trees, c.profileTrees], [3, 3, 7, 7])
        XCTAssertEqual(c.hours, 205.0 / 60, accuracy: 0.001)
        XCTAssertTrue(c.complete)
        XCTAssertFalse(c.gap, "7 trees grew in 3 sessions: nothing is missing")
        XCTAssertTrue(ForestCheckLines.forest(c).contains("3 sessions · 7 trees"))
        XCTAssertTrue(ForestCheckLines.verdict(c)!.hasPrefix("All of it is here"))
        XCTAssertEqual(StubProtocol.requests.filter { $0.0.url!.path.hasSuffix("/plants") }.count, 2, "no need to ask again")
    }

    func testAnAnswerCutShortIsCompletedPieceByPiece() async {
        // the server never hands over more than 40 sessions at once
        let day = ForestSync.parseDate("2024-10-27T08:00:00Z")!
        let all = (0..<150).map { (id: $0 + 1, start: day.addingTimeInterval(Double($0) * 3 * 86400), minutes: 60.0, trees: 2) }
        serve(all, profile: #"{"health_tree_count":300,"dead_tree_count":0,"total_minutes":9000}"#, limit: 40)
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        XCTAssertEqual(forest.check?.inForest, 150)
        XCTAssertEqual(store.sessions.count, 150, "every session arrived, once")
        XCTAssertEqual(forest.check?.gap, false)
    }

    func testARealGapIsSaidPlainly() async {
        let day = ForestSync.parseDate("2025-01-10T08:00:00Z")!
        serve([(1, day, 120, 4)], profile: #"{"health_tree_count":40,"dead_tree_count":2,"total_minutes":1200}"#)
        await forest.signIn(email: "me@x.com", password: "pw", store: store, settings: settings)
        XCTAssertEqual(forest.check?.gap, true)
        XCTAssertTrue(ForestCheckLines.verdict(forest.check!)!.contains("Nothing is lost"))
        // a profile without totals says nothing either way
        XCTAssertNil(ForestCheckLines.verdict(ForestCheck(inForest: 3, here: 3, hours: 2)))
    }

    func testTokenParsing() {
        XCTAssertEqual(ForestSync.findToken(in: Data(#"{"user":{"remember_token":"abc"}}"#.utf8)), "abc")
        XCTAssertNil(ForestSync.findToken(in: Data("[]".utf8)))
        XCTAssertNotNil(ForestSync.parseDate("2024-03-01T10:00:00.000Z"))
        XCTAssertNotNil(ForestSync.parseDate("2024-03-01T10:00:00Z"))
    }
}

@MainActor
final class SoundTests: XCTestCase {
    func testEverySoundShipsAndLoads() throws {
        for o in SoundOption.allCases where o != .none {
            let url = try XCTUnwrap(SoundPlayer.url(for: o), "\(o) missing from the app")
            let p = try AVAudioPlayer(contentsOf: url)
            XCTAssertGreaterThan(p.duration, 0.2, "\(o)")
            XCTAssertLessThan(p.duration, 2.0, "\(o)")
        }
        XCTAssertNil(SoundPlayer.url(for: .none))
    }

    func testPlayCountsRealSoundsOnly() {
        let sp = SoundPlayer()
        sp.play(.chime)
        XCTAssertEqual(sp.lastPlayed, "chime")
        XCTAssertEqual(sp.playCount, 1)
        sp.play(.none)
        XCTAssertEqual(sp.playCount, 1)
    }

    func testSettingsPersist() {
        let d = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let a = AppSettings(defaults: d)
        XCTAssertEqual(a.sound, .beep)
        XCTAssertEqual(a.language, "en")
        XCTAssertEqual(a.themeID, "system")
        XCTAssertEqual(a.dailyGoalHours, 6)
        a.sound = .knock; a.themeID = "dark"; a.heatColorHex = "#E5484D"; a.dailyGoalHours = 8
        let b = AppSettings(defaults: d)
        XCTAssertEqual(b.sound, .knock)
        XCTAssertEqual(b.themeID, "dark")
        XCTAssertEqual(b.heatColorHex, "#E5484D")
        XCTAssertEqual(b.dailyGoalSeconds, 8 * 3600)
        XCTAssertEqual(Color(hex: "#E5484D")!.hexString, "#E5484D")
    }

    func testCountsAgreeWithTheirNumber() {
        defer { Lang.code = "en" }
        Lang.code = "en"
        for (n, text) in [(0, "0 days"), (1, "1 day"), (2, "2 days"), (31, "31 days")] { XCTAssertEqual(Lang.f("%@ days", Fmt.num(n)), text) }
        XCTAssertEqual(Lang.f("%@ sessions · %@ slides", "1", "30"), "1 session · 30 slides")
        XCTAssertEqual(Lang.f("%@ per slide", "5:00"), "5:00 per slide", "other phrases are left alone")
        Lang.code = "ar"
        for (n, text) in [(0, "0 يوم"), (1, "يوم"), (2, "يومين"), (3, "3 أيام"), (10, "10 أيام"), (11, "11 يوم"), (31, "31 يوم"), (100, "100 يوم"), (103, "103 أيام")] {
            XCTAssertEqual(Lang.f("%@ days", Fmt.num(n)), text)
        }
        XCTAssertEqual(Lang.f("Exam in %@ days", "2"), "الامتحان بعد يومين")
        XCTAssertEqual(Lang.f("%@ times · last %@", "2", "24"), "مرتين · آخرها 24")
        XCTAssertEqual(Lang.f("%@ pages · %@ per page · %@ sessions", "1305", "3:32", "64"), "1305 صفحات · 3:32 للصفحة · 64 جلسة")
        XCTAssertEqual(Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements", "721", "2", "5", "1"), "رجع: 721 جلسة، درسين، 5 قهوات، إنجاز")
    }

    func testDatesOnScreenAreGregorian() {
        defer { Lang.code = "en" }
        let d = AppCalendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 10, minute: 24))!
        for code in ["en", "ar"] {
            Lang.code = code
            let s = Heat.dateTime(d)
            XCTAssertTrue(s.contains("2026") && s.contains("24") && s.contains("10:24"), s)
        }
    }

    func testArabicTranslationsAreComplete() throws {
        let ar = try XCTUnwrap(Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:)))
        for key in ["Start studying", "Stopwatch", "Heatmap", "Pages done", "Slide %@", "Done around %@", "Today's challenge",
                    "Weekly challenge", "Coffee today", "Achievements", "Forecast", "Plan", "New committee", "I finished this lesson",
                    "Backup to Google Drive", "Restore from a backup file", "First Blood", "Committee Cleared", "Exam tomorrow", "just in time for the exam"] {
            XCTAssertNotEqual(ar.localizedString(forKey: key, value: "MISSING", table: nil), "MISSING", key)
        }
    }
}
