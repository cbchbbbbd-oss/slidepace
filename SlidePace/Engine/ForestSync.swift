import Foundation
import Security
import Combine

enum Keychain {
    static let service = "io.github.mohammedalsaifm4.slidepace"

    static func set(_ value: String, for account: String) {
        delete(account)
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: account, kSecValueData as String: Data(value.utf8),
                                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        SecItemAdd(q as CFDictionary, nil)
    }

    static func get(_ account: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: account, kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func delete(_ account: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: account]
        SecItemDelete(q as CFDictionary)
    }
}

/// A plant (focus session) as Forest's server describes it.
struct ForestPlant: Decodable, Equatable {
    var id: Int
    var start_time: String
    var end_time: String
    var tag: Int?
    var note: String?
    var is_success: Bool?
    var deleted: Bool?
}

struct ForestTag: Decodable, Equatable {
    var tag_id: Int
    var title: String
    var deleted: Bool?
}

/// Two-way link with Forest, through the same (unofficial) server the Forest browser extension uses.
/// Your Forest password is sent only to Forest; SlidePace keeps just the sign-in token, in the iPad keychain.
@MainActor
final class ForestSync: ObservableObject {
    static let shared = ForestSync()
    static let tokenAccount = "forest.token"
    static let emailKey = "forestEmail"
    static let sinceKey = "forestSince"
    static let marker = "[SlidePace]"

    @Published private(set) var email: String?
    @Published private(set) var isConnected = false
    @Published private(set) var isBusy = false
    @Published private(set) var status = ""
    @Published private(set) var lastImported = 0
    @Published private(set) var lastPushed = 0

    var baseURL: URL
    var urlSession: URLSession
    /// Forest only counts sessions of 10 minutes or more.
    var minimumMinutes: Double
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        baseURL = URL(string: LaunchOptions.value(after: "-forestBase") ?? "https://c88fef96.forestapp.cc/api/v1")!
        minimumMinutes = Double(LaunchOptions.value(after: "-forestMinMinutes") ?? "") ?? 10
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        urlSession = URLSession(configuration: cfg)
        email = defaults.string(forKey: ForestSync.emailKey)
        isConnected = Keychain.get(ForestSync.tokenAccount) != nil
    }

    private var token: String? { Keychain.get(ForestSync.tokenAccount) }
    /// Sessions saved from this moment on are planted in Forest (older ones may already be there).
    var connectedSince: Date? { defaults.object(forKey: ForestSync.sinceKey) as? Date }

    // MARK: Sign in

    enum ForestError: LocalizedError {
        case http(Int), noToken, notConnected
        var errorDescription: String? {
            switch self {
            case .http(let c): return c == 401 || c == 403 ? Lang.t("Forest did not accept the sign-in") : "HTTP \(c)"
            case .noToken: return Lang.t("Forest did not return a sign-in token")
            case .notConnected: return Lang.t("Connect Forest first")
            }
        }
    }

    func signIn(email: String, password: String, store: Store, settings: AppSettings) async {
        guard !isBusy else { return }
        isBusy = true
        status = Lang.t("Signing in…")
        do {
            let body = try JSONSerialization.data(withJSONObject: ["session": ["email": email.trimmed, "password": password]])
            let data = try await request("sessions", method: "POST", body: body, auth: false)
            guard let token = ForestSync.findToken(in: data) else { throw ForestError.noToken }
            finishConnect(token: token, email: email.trimmed)
            isBusy = false
            await importHistory(store: store)
        } catch {
            isBusy = false
            status = error.localizedDescription
        }
    }

    /// Alternative to the password: the remember_token from the Forest browser extension.
    func connect(token: String, store: Store) async {
        let t = token.trimmed
        guard !t.isEmpty else { return }
        finishConnect(token: t, email: email ?? "")
        do {
            _ = try await tags()
            await importHistory(store: store)
        } catch {
            disconnect()
            status = error.localizedDescription
        }
    }

    private func finishConnect(token: String, email: String) {
        Keychain.set(token, for: ForestSync.tokenAccount)
        defaults.set(email, forKey: ForestSync.emailKey)
        if defaults.object(forKey: ForestSync.sinceKey) == nil { defaults.set(Date(), forKey: ForestSync.sinceKey) }
        self.email = email
        isConnected = true
    }

    func disconnect() {
        Keychain.delete(ForestSync.tokenAccount)
        defaults.removeObject(forKey: ForestSync.emailKey)
        defaults.removeObject(forKey: ForestSync.sinceKey)
        email = nil
        isConnected = false
    }

    nonisolated static func findToken(in data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        func search(_ o: Any) -> String? {
            if let d = o as? [String: Any] {
                if let t = d["remember_token"] as? String, !t.isEmpty { return t }
                for v in d.values { if let t = search(v) { return t } }
            }
            return nil
        }
        return search(obj)
    }

    // MARK: Pull (Forest → SlidePace)

    func importHistory(store: Store) async {
        guard isConnected, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        status = Lang.t("Importing from Forest…")
        do {
            let tagNames = try await tags()
            let from = store.sync.forestLastPull.map { $0.addingTimeInterval(-3 * 86400) } ?? Date(timeIntervalSince1970: 1_262_304_000)
            let plants = try await plants(since: from)
            let made = ForestSync.sessions(from: plants, tagNames: tagNames, store: store)
            store.addSessions(made)
            store.markForestImported(plants.map(\.id), pulledAt: Date())
            lastImported = made.count
            status = Lang.f("Imported %@ sessions from Forest", String(made.count))
        } catch {
            status = error.localizedDescription
        }
    }

    /// Turns Forest plants into sessions, skipping ones SlidePace already has or planted itself.
    static func sessions(from plants: [ForestPlant], tagNames: [Int: String], store: Store) -> [StudySession] {
        var out: [StudySession] = []
        for p in plants where p.deleted != true && !store.knowsForestPlant(p.id) && !(p.note ?? "").contains(marker) {
            guard let start = parseDate(p.start_time), let end = parseDate(p.end_time), end > start else { continue }
            let tagName = p.tag.flatMap { tagNames[$0] } ?? ""
            let subject = store.subjectNamed(tagName.isEmpty ? "Forest" : tagName)
            out.append(StudySession(subjectID: subject.id, subjectName: subject.name, fileName: (p.note ?? "").trimmed,
                                    startedAt: start, endedAt: end, activeSeconds: end.timeIntervalSince(start), laps: [],
                                    targetSeconds: subject.secondsPerSlide, mode: .stopwatch, source: .forest,
                                    forestPlantID: p.id, withered: p.is_success == false))
        }
        return out
    }

    nonisolated static func parseDate(_ s: String) -> Date? {
        let a = ISO8601DateFormatter(); a.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let b = ISO8601DateFormatter(); b.formatOptions = [.withInternetDateTime]
        return a.date(from: s) ?? b.date(from: s)
    }

    nonisolated static func formatDate(_ d: Date) -> String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d)
    }

    // MARK: Push (SlidePace → Forest)

    /// Plants a tree for every app session saved since Forest was connected that is long enough and not planted yet.
    func plantPending(store: Store, settings: AppSettings) async {
        guard isConnected, settings.forestPush, !isBusy, let since = connectedSince else { return }
        let pending = store.sessions.filter {
            $0.source != .forest && $0.endedAt >= since && store.sync.forestPushed[$0.id] == nil
                && $0.activeSeconds >= minimumMinutes * 60
        }
        guard !pending.isEmpty else { return }
        isBusy = true
        defer { isBusy = false }
        var planted = 0
        do {
            let tagNames = try await tags()
            for s in pending.sorted(by: { $0.startedAt < $1.startedAt }) {
                let tagID = tagNames.first { $0.value.caseInsensitiveCompare(s.subjectName) == .orderedSame }?.key ?? 0
                var ids: [Int] = []
                for (start, end) in ForestSync.chunks(for: s) {
                    let note = "\(ForestSync.marker) \(s.subjectName)\(s.fileName.isEmpty ? "" : " – " + s.fileName)"
                    let plant: [String: Any] = ["plant": [
                        "start_time": ForestSync.formatDate(start), "end_time": ForestSync.formatDate(end),
                        "updated_at": ForestSync.formatDate(end.addingTimeInterval(1)), "note": note, "tag": tagID,
                        "tree_type_gid": 114, "is_success": true,
                        "trees": [["is_dead": false, "phase": 4, "tree_type": 114]],
                    ]]
                    let data = try await request("plants", method: "POST", body: try JSONSerialization.data(withJSONObject: plant))
                    if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let id = obj["id"] as? Int { ids.append(id) }
                }
                store.markForestPushed(s.id, plants: ids)
                planted += 1
            }
            lastPushed += planted
            status = Lang.f("Planted %@ trees in Forest", String(planted))
        } catch {
            status = error.localizedDescription
        }
    }

    /// Forest trees last at most 2 hours, so longer sessions become several trees (studied time only).
    static func chunks(for s: StudySession) -> [(Date, Date)] {
        let maxChunk = 120.0 * 60
        var out: [(Date, Date)] = []
        var remaining = s.activeSeconds
        var start = s.endedAt.addingTimeInterval(-s.activeSeconds)
        while remaining > 1 {
            let len = min(maxChunk, remaining)
            out.append((start, start.addingTimeInterval(len)))
            start = start.addingTimeInterval(len)
            remaining -= len
        }
        return out
    }

    func syncAll(store: Store, settings: AppSettings) async {
        if settings.forestAutoImport { await importHistory(store: store) }
        await plantPending(store: store, settings: settings)
    }

    // MARK: HTTP

    private func tags() async throws -> [Int: String] {
        let data = try await request("tags", method: "GET")
        let any = try JSONSerialization.jsonObject(with: data)
        let list = (any as? [String: Any])?["tags"] ?? any
        let tags = try JSONDecoder().decode([ForestTag].self, from: JSONSerialization.data(withJSONObject: list))
        var out: [Int: String] = [:]
        for t in tags where t.deleted != true { out[t.tag_id] = t.title }
        return out
    }

    private func plants(since: Date) async throws -> [ForestPlant] {
        var comps = URLComponents(url: baseURL.appendingPathComponent("plants"), resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "from_date", value: ForestSync.formatDate(since))]
        let data = try await request(url: comps.url!, method: "GET")
        let any = try JSONSerialization.jsonObject(with: data)
        let list = (any as? [String: Any])?["plants"] ?? any
        return try JSONDecoder().decode([ForestPlant].self, from: JSONSerialization.data(withJSONObject: list))
    }

    private func request(_ path: String, method: String, body: Data? = nil, auth: Bool = true) async throws -> Data {
        try await request(url: baseURL.appendingPathComponent(path), method: method, body: body, auth: auth)
    }

    private func request(url: URL, method: String, body: Data? = nil, auth: Bool = true) async throws -> Data {
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("chrome-extension://kjacjjdnoddnpbbcjilcajfhhbdhkpgk", forHTTPHeaderField: "Origin")
        if auth {
            guard let token else { throw ForestError.notConnected }
            req.setValue("remember_token=\(token)", forHTTPHeaderField: "Cookie")
        }
        req.httpBody = body
        let (data, response) = try await urlSession.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw ForestError.http(code) }
        return data
    }
}
