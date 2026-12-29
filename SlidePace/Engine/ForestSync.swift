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

/// A plant (focus session) as Forest's server describes it. One long session grows several trees.
struct ForestPlant: Equatable {
    var id: Int
    var user_id: Int? = nil
    var start_time: String
    var end_time: String
    var tag: Int?
    var note: String?
    var is_success: Bool?
    var deleted: Bool?
    /// Trees that grew in this session, when the server says.
    var trees: Int? = nil
}

extension ForestPlant: Decodable {
    private enum Key: String, CodingKey { case id, user_id, start_time, end_time, tag, note, is_success, deleted, trees }
    private struct Anything: Decodable { init(from d: Decoder) throws {} }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Key.self)
        id = try c.decode(Int.self, forKey: .id)
        user_id = try c.decodeIfPresent(Int.self, forKey: .user_id)
        start_time = try c.decode(String.self, forKey: .start_time)
        end_time = try c.decode(String.self, forKey: .end_time)
        tag = try c.decodeIfPresent(Int.self, forKey: .tag)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        is_success = try c.decodeIfPresent(Bool.self, forKey: .is_success)
        deleted = try c.decodeIfPresent(Bool.self, forKey: .deleted)
        trees = (try? c.decodeIfPresent([Anything].self, forKey: .trees))??.count
    }
}

struct ForestTag: Decodable, Equatable {
    var tag_id: Int
    var title: String
    var deleted: Bool?
}

/// Decodes what it can: one odd record must not lose three years of history.
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from d: Decoder) throws { value = try? T(from: d) }
}

/// Forest's own totals, to check that nothing was left behind.
struct ForestProfile: Decodable, Equatable {
    var total_minutes: Int?
    var health_tree_count: Int?
    var dead_tree_count: Int?
}

/// The result of comparing Forest with SlidePace.
struct ForestCheck: Equatable {
    /// Sessions the server handed over, and how many of them are here.
    var inForest: Int
    var here: Int
    var hours: Double
    var oldest: Date?
    /// Trees that grew in those sessions: a long session grows several.
    var trees: Int? = nil
    /// What Forest counts on your profile, when it says.
    var profileTrees: Int? = nil
    var profileHours: Double? = nil

    /// Everything the server handed over is here.
    var complete: Bool { here >= inForest }

    /// How much of what your profile counts was handed over (1 = all of it). Hours tell more than trees; nil when Forest gives neither.
    var share: Double? {
        if let h = profileHours, h > 0 { return min(1, hours / h) }
        if let all = profileTrees, all > 0, let trees { return min(1, Double(trees) / Double(all)) }
        return nil
    }
    /// Forest rounds every session to whole minutes, so a little less is still everything.
    var gap: Bool { (share ?? 1) < 0.98 }
}

/// The comparison in words.
enum ForestCheckLines {
    @MainActor static func forest(_ c: ForestCheck) -> String {
        let hours = Fmt.duration(c.hours * 3600)
        guard let t = c.trees else { return Lang.f("%@ sessions · %@", Fmt.num(c.inForest), hours) }
        return Lang.f("%@ sessions · %@ trees · %@", Fmt.num(c.inForest), Fmt.num(t), hours)
    }

    @MainActor static func verdict(_ c: ForestCheck) -> String? {
        guard c.share != nil else { return nil }
        if c.gap {
            if let h = c.profileHours { return Lang.f("Forest's profile counts %@, but its server handed over %@. Nothing is lost: bring in everything again later.", Fmt.duration(h * 3600), Fmt.duration(c.hours * 3600)) }
            return Lang.f("Forest's profile counts %@ trees, but its server handed over %@. Nothing is lost: bring in everything again later.", Fmt.num(c.profileTrees ?? 0), Fmt.num(c.trees ?? 0))
        }
        if let n = c.profileTrees { return Lang.f("All of it is here. Your Forest profile counts %@ trees, because a long session grows more than one.", Fmt.num(n)) }
        return Lang.t("All of it is here. Forest's own total says the same.")
    }
}

/// Two-way link with Forest, through the same (unofficial) server the Forest browser extension uses.
/// Your Forest password is sent only to Forest; SlidePace keeps just the sign-in token, in the iPad keychain.
@MainActor
final class ForestSync: ObservableObject {
    static let shared = ForestSync()
    static let tokenAccount = "forest.token"
    static let accessAccount = "forest.access"
    static let refreshAccount = "forest.refresh"
    static let originKey = "forestAuthOrigin"
    static let emailKey = "forestEmail"
    static let sinceKey = "forestSince"
    static let fullKey = "forestLastFull"
    nonisolated static let marker = "[SlidePace]"

    @Published private(set) var email: String?
    @Published private(set) var isConnected = false
    @Published private(set) var isBusy = false
    @Published private(set) var status = ""
    @Published private(set) var lastImported = 0
    @Published private(set) var lastPushed = 0
    /// Set after a full pull.
    @Published private(set) var check: ForestCheck?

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
        isConnected = Keychain.get(ForestSync.tokenAccount) != nil || Keychain.get(ForestSync.refreshAccount) != nil
        if let o = defaults.string(forKey: ForestSync.originKey), let api = ForestSignIn.servers[o], let url = URL(string: api) { baseURL = url }
    }

    private var token: String? { Keychain.get(ForestSync.tokenAccount) }
    private var access: String? { Keychain.get(ForestSync.accessAccount) }
    /// Sessions saved from this moment on are planted in Forest (older ones may already be there).
    var connectedSince: Date? { defaults.object(forKey: ForestSync.sinceKey) as? Date }
    /// Lets the tests connect "yesterday".
    func setConnectedSince(_ d: Date) { defaults.set(d, forKey: ForestSync.sinceKey) }

    // MARK: Sign in

    enum ForestError: LocalizedError {
        case http(Int), noToken, notConnected, signInAgain
        var errorDescription: String? {
            switch self {
            case .http(let c): return c == 401 || c == 403 ? Lang.t("Forest did not accept the sign-in") : "HTTP \(c)"
            case .noToken: return Lang.t("Forest did not return a sign-in token")
            case .notConnected: return Lang.t("Connect Forest first")
            case .signInAgain: return Lang.t("Forest asks you to sign in again. Nothing is lost.")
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
            await importHistory(store: store, full: true)
        } catch {
            isBusy = false
            status = error.localizedDescription
        }
    }

    /// Finishes a sign-in made on Forest's own page.
    func finish(_ signIn: ForestSignIn, _ answer: ForestSignIn.Answer, store: Store, settings: AppSettings) async {
        guard !isBusy else { return }
        guard case .code(let code, let origin) = answer, let api = ForestSignIn.servers[origin].flatMap(URL.init(string:)) else {
            if case .older = answer { status = Lang.t("This is an older Forest account: type its password below.") } else { status = Lang.t("Forest did not accept the sign-in") }
            return
        }
        isBusy = true
        status = Lang.t("Signing in…")
        do {
            let t = try await tokens(["grant_type": "authorization_code", "code": code, "code_verifier": signIn.verifier], origin: origin)
            guard let refresh = t.refresh_token else { throw ForestError.noToken }
            Keychain.delete(ForestSync.tokenAccount)
            Keychain.set(t.access_token, for: ForestSync.accessAccount)
            Keychain.set(refresh, for: ForestSync.refreshAccount)
            defaults.set(origin, forKey: ForestSync.originKey)
            baseURL = api
            let me = try? await request("users/signin", method: "POST")
            let user = me.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            connected(as: user?["email"] as? String ?? user?["name"] as? String ?? "")
            isBusy = false
            await importHistory(store: store, full: true)
            await plantPending(store: store, settings: settings)
        } catch {
            isBusy = false
            if !isConnected { forgetTokens() }
            status = error.localizedDescription
        }
    }

    private struct Tokens: Decodable { var access_token: String; var refresh_token: String? }

    private func tokens(_ body: [String: String], origin: String) async throws -> Tokens {
        guard ForestSignIn.servers[origin] != nil, let url = URL(string: origin + "/oauth/tokens") else { throw ForestError.notConnected }
        var req = URLRequest(url: url, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await urlSession.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw ForestError.http(code) }
        guard let t = try? JSONDecoder().decode(Tokens.self, from: data) else { throw ForestError.noToken }
        return t
    }

    /// The pass Forest gives lasts a short while; this gets the next one. Only a clear "no" from Forest ends the connection.
    private func renew() async throws {
        guard let refresh = Keychain.get(ForestSync.refreshAccount) else { throw ForestError.signInAgain }
        do {
            let t = try await tokens(["grant_type": "refresh_token", "refresh_token": refresh], origin: defaults.string(forKey: ForestSync.originKey) ?? "https://auth.seekrtech.com")
            Keychain.set(t.access_token, for: ForestSync.accessAccount)
            if let r = t.refresh_token { Keychain.set(r, for: ForestSync.refreshAccount) }
        } catch ForestError.http(let c) where c == 400 || c == 401 || c == 403 {
            forgetTokens()
            isConnected = false
            throw ForestError.signInAgain
        }
    }

    private func forgetTokens() {
        for a in [ForestSync.tokenAccount, ForestSync.accessAccount, ForestSync.refreshAccount] { Keychain.delete(a) }
    }

    private func finishConnect(token: String, email: String) {
        forgetTokens()
        Keychain.set(token, for: ForestSync.tokenAccount)
        connected(as: email)
    }

    private func connected(as email: String) {
        defaults.set(email, forKey: ForestSync.emailKey)
        if defaults.object(forKey: ForestSync.sinceKey) == nil { defaults.set(Date(), forKey: ForestSync.sinceKey) }
        self.email = email
        isConnected = true
    }

    func disconnect() {
        forgetTokens()
        defaults.removeObject(forKey: ForestSync.originKey)
        defaults.removeObject(forKey: ForestSync.emailKey)
        defaults.removeObject(forKey: ForestSync.sinceKey)
        defaults.removeObject(forKey: ForestSync.fullKey)
        check = nil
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

    /// Brings in Forest sessions. `full` asks for the whole history and checks it against Forest's own numbers;
    /// otherwise only the last days are asked for (and the whole history again once a week, for trees that synced late).
    func importHistory(store: Store, full: Bool = false) async {
        guard isConnected, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        let lastFull = defaults.object(forKey: ForestSync.fullKey) as? Date
        let everything = full || store.sync.forestLastPull == nil || lastFull.map { Date().timeIntervalSince($0) > 7 * 86400 } ?? true
        status = Lang.t(everything ? "Bringing in your whole Forest history…" : "Importing from Forest…")
        do {
            let tagNames = try await tags(includeDeleted: true)
            var plants = try await plants(since: everything ? Date(timeIntervalSince1970: 1_262_304_000) : store.sync.forestLastPull!.addingTimeInterval(-3 * 86400))
            if everything {
                // asked both ways, in case the server limits one of them
                plants = ForestSync.merged(plants, (try? await self.plants(since: nil)) ?? [])
                plants = await fillGaps(plants)
            }
            // Forest and SlidePace running at the same time are one hour of study, not two
            let trees = ForestSync.grown(plants)
            for s in store.sessions where s.source != .forest && s.source != .manual && store.sync.forestPushed[s.id] == nil {
                let same = ForestSync.trees(trees, coveringHalfOf: s)
                if !same.isEmpty { store.markForestPushed(s.id, plants: same) }
            }
            let made = ForestSync.sessions(from: plants, tagNames: tagNames, store: store)
            store.addSessions(made)
            store.markForestImported(plants.map(\.id), pulledAt: Date())
            lastImported = made.count
            status = Lang.f("Imported %@ sessions from Forest", String(made.count))
            if everything {
                defaults.set(Date(), forKey: ForestSync.fullKey)
                check = compare(plants, store: store)
            }
        } catch {
            status = error.localizedDescription
        }
    }

    /// Forest's own totals for the account.
    private var profile: ForestProfile?

    nonisolated static func merged(_ a: [ForestPlant], _ b: [ForestPlant]) -> [ForestPlant] {
        var ids = Set(a.map(\.id))
        return a + b.filter { ids.insert($0.id).inserted }
    }

    /// The profile counts clearly more than the server handed over: ask again from many starting days, in case long answers are cut short.
    private func fillGaps(_ plants: [ForestPlant]) async -> [ForestPlant] {
        profile = nil
        if let user = plants.compactMap(\.user_id).first, let d = try? await request("users/\(user)", method: "GET") { profile = try? JSONDecoder().decode(ForestProfile.self, from: d) }
        var all = plants
        guard ForestSync.count(all, profile: profile).gap else { return all }
        var day = AppCalendar.current.date(from: DateComponents(year: 2014, month: 5, day: 1)) ?? .distantPast
        while day < Date(), ForestSync.count(all, profile: profile).gap {
            guard let more = try? await self.plants(since: day) else { break }
            all = ForestSync.merged(all, more)
            day = day.addingTimeInterval(91 * 86400)
        }
        return all
    }

    /// Adds up sessions, hours and trees, next to what the profile says.
    nonisolated static func count(_ plants: [ForestPlant], profile: ForestProfile?) -> ForestCheck {
        var c = ForestCheck(inForest: 0, here: 0, hours: 0)
        var trees = 0, told = false
        for p in plants where p.deleted != true {
            guard let a = parseDate(p.start_time), let b = parseDate(p.end_time), b > a else { continue }
            c.inForest += 1
            c.hours += b.timeIntervalSince(a) / 3600
            c.oldest = min(c.oldest ?? a, a)
            if p.trees != nil { told = true }
            trees += p.trees ?? 1
        }
        c.trees = told ? trees : nil
        c.profileTrees = profile?.health_tree_count.map { $0 + (profile?.dead_tree_count ?? 0) }
        c.profileHours = profile?.total_minutes.flatMap { $0 > 0 ? Double($0) / 60 : nil }
        return c
    }

    /// Counts every Forest session against what SlidePace holds.
    private func compare(_ plants: [ForestPlant], store: Store) -> ForestCheck {
        let have = Set(store.sessions.compactMap(\.forestPlantID))
        var c = ForestSync.count(plants, profile: profile)
        c.here = plants.filter { p in
            guard p.deleted != true, let a = ForestSync.parseDate(p.start_time), let b = ForestSync.parseDate(p.end_time), b > a else { return false }
            return have.contains(p.id) || store.knowsForestPlant(p.id)
        }.count
        return c
    }

    /// Turns Forest plants into sessions, skipping ones SlidePace already has or planted itself.
    static func sessions(from plants: [ForestPlant], tagNames: [Int: String], store: Store) -> [StudySession] {
        var out: [StudySession] = []
        let mine = store.sessions.filter { $0.source != .forest && $0.source != .manual }.map(span)
        for p in plants where p.deleted != true && !store.knowsForestPlant(p.id) && !(p.note ?? "").contains(marker) {
            guard let start = parseDate(p.start_time), let end = parseDate(p.end_time), end > start else { continue }
            // already counted by the timer here
            if mine.reduce(0.0, { $0 + shared((start, end), $1) }) >= end.timeIntervalSince(start) * 0.5 { continue }
            let tagName = p.tag.flatMap { tagNames[$0] } ?? ""
            let subject = store.subjectNamed(tagName.isEmpty ? "Forest" : tagName)
            out.append(StudySession(subjectID: subject.id, subjectName: subject.name, fileName: (p.note ?? "").trimmed,
                                    startedAt: start, endedAt: end, activeSeconds: end.timeIntervalSince(start), laps: [],
                                    targetSeconds: subject.secondsPerSlide, mode: .stopwatch, source: .forest,
                                    forestPlantID: p.id, withered: p.is_success == false))
        }
        return out
    }

    /// The studied time of a session, as one stretch that ends when the session ended.
    nonisolated static func span(_ s: StudySession) -> (Date, Date) { (s.endedAt.addingTimeInterval(-s.activeSeconds), s.endedAt) }
    nonisolated static func shared(_ a: (Date, Date), _ b: (Date, Date)) -> Double { max(0, min(a.1, b.1).timeIntervalSince(max(a.0, b.0))) }

    struct Tree { var id: Int; var time: (Date, Date) }

    /// Trees planted in the Forest app itself, not by SlidePace.
    nonisolated static func grown(_ plants: [ForestPlant]) -> [Tree] {
        plants.compactMap { p in
            guard p.deleted != true, !(p.note ?? "").contains(marker), let a = parseDate(p.start_time), let b = parseDate(p.end_time), b > a else { return nil }
            return Tree(id: p.id, time: (a, b))
        }
    }

    /// The trees that grew during a session, when they cover at least half of it.
    nonisolated static func trees(_ trees: [Tree], coveringHalfOf s: StudySession) -> [Int] {
        guard s.activeSeconds > 0 else { return [] }
        let mine = span(s)
        var ids: [Int] = [], sum = 0.0
        for t in trees {
            let both = shared(t.time, mine)
            if both > 0 { ids.append(t.id); sum += both }
        }
        return sum >= s.activeSeconds * 0.5 ? ids : []
    }

    nonisolated(unsafe) private static let isoFraction: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
    nonisolated(unsafe) private static let isoPlain: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f }()

    nonisolated static func parseDate(_ s: String) -> Date? {
        let a = isoFraction, b = isoPlain
        if let d = a.date(from: s) ?? b.date(from: s) { return d }
        // some records have no time zone: Forest keeps UTC
        return s.count >= 19 ? b.date(from: String(s.prefix(19)) + "Z") : nil
    }

    nonisolated static func formatDate(_ d: Date) -> String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d)
    }

    // MARK: Push (SlidePace → Forest)

    /// Plants a tree for every app session saved since Forest was connected that is long enough and not planted yet.
    /// `everything` also sends sessions from before Forest was connected, skipping times Forest already has a tree for.
    func plantPending(store: Store, settings: AppSettings, everything: Bool = false) async {
        guard isConnected, settings.forestPush || everything, !isBusy, let since = connectedSince else { return }
        let from = everything ? Date.distantPast : since
        // every session of 10 minutes or more, and the short ones of a day together once they add up to 10
        var jobs = ForestSync.together(waiting(store: store, since: from)) + shortOnes(store: store, since: from)
        guard !jobs.isEmpty else { return }
        jobs.sort { $0[0].startedAt < $1[0].startedAt }
        isBusy = true
        defer { isBusy = false }
        var planted = 0
        do {
            let tagNames = try await tags()
            // what is in Forest right now: a tree sent before the connection dropped, or one grown in Forest at the same time
            let first = jobs.flatMap { $0 }.map { ForestSync.span($0).0 }.min()!
            let there = try await plants(since: first.addingTimeInterval(-3 * 3600)).filter { $0.deleted != true }
            let trees = ForestSync.grown(there)
            let sent = there.filter { ($0.note ?? "").contains(ForestSync.marker) }
            for job in jobs {
                let last = job.last!
                if job.count == 1 || last.sitting != nil {
                    var whole = last
                    whole.activeSeconds = job.reduce(0) { $0 + $1.activeSeconds }
                    let same = ForestSync.trees(trees, coveringHalfOf: whole)
                    if !same.isEmpty { for s in job { store.markForestPushed(s.id, plants: same) }; continue }
                }
                // a sitting is one stay in the forest, under the subject that had most of it
                let main = Dictionary(grouping: job) { $0.subjectName }.max { a, b in a.value.reduce(0) { $0 + $1.activeSeconds } < b.value.reduce(0) { $0 + $1.activeSeconds } }?.key ?? last.subjectName
                let tagID = tagNames.first { $0.value.caseInsensitiveCompare(main) == .orderedSame }?.key ?? 0
                let files = job.map(\.fileName).filter { !$0.isEmpty }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                let subjects = job.map(\.subjectName).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                let note = "\(ForestSync.marker) \(subjects.joined(separator: " + "))\(files.isEmpty ? "" : " – " + files.joined(separator: ", "))"
                var ids: [Int] = []
                for (start, end) in ForestSync.chunks(end: last.endedAt, seconds: job.reduce(0) { $0 + $1.activeSeconds }) {
                    if let old = sent.first(where: { p in ForestSync.parseDate(p.start_time).map { abs($0.timeIntervalSince(start)) < 2 } ?? false }) { ids.append(old.id); continue }
                    let plant: [String: Any] = ["plant": [
                        "start_time": ForestSync.formatDate(start), "end_time": ForestSync.formatDate(end),
                        "updated_at": ForestSync.formatDate(end.addingTimeInterval(1)), "note": note, "tag": tagID,
                        "tree_type_gid": 114, "is_success": true,
                        "trees": [["is_dead": false, "phase": 4, "tree_type": 114]],
                    ]]
                    let data = try await request("plants", method: "POST", body: try JSONSerialization.data(withJSONObject: plant))
                    if let id = ForestSync.findID(in: data) { ids.append(id) }
                }
                for s in job { store.markForestPushed(s.id, plants: ids) }
                planted += 1
            }
            lastPushed += planted
            status = Lang.f("Planted %@ trees in Forest", String(planted))
        } catch {
            status = error.localizedDescription
        }
    }

    nonisolated static func findID(in data: Data) -> Int? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return o["id"] as? Int ?? (o["plant"] as? [String: Any])?["id"] as? Int
    }

    /// Forest doesn't count less than 10 minutes, so a day's short sessions of one subject wait until together they are enough for a tree.
    /// Sessions of one sitting are planted together: 3 hours stay 3 hours, however many files were studied in them.
    nonisolated static func together(_ l: [StudySession]) -> [[StudySession]] {
        var out: [[StudySession]] = [], at: [UUID: Int] = [:]
        for s in l.sorted(by: { $0.startedAt < $1.startedAt }) {
            if let id = s.sitting?.id {
                if let i = at[id] { out[i].append(s) } else { at[id] = out.count; out.append([s]) }
            } else { out.append([s]) }
        }
        return out
    }

    func shortOnes(store: Store, since: Date) -> [[StudySession]] {
        let short = store.sessions.filter { $0.sitting == nil && $0.source != .forest && $0.source != .manual && $0.endedAt >= since && store.sync.forestPushed[$0.id] == nil && !store.laptopPlants($0) && $0.activeSeconds > 0 && $0.activeSeconds < minimumMinutes * 60 }
        let groups = Dictionary(grouping: short) { "\($0.subjectName.lowercased())|\(AppSettings.dayStamp($0.endedAt))" }
        return groups.values.filter { $0.reduce(0) { $0 + $1.activeSeconds } >= minimumMinutes * 60 }.map { $0.sorted { $0.endedAt < $1.endedAt } }
    }

    /// Today's study here, and how much of it is in Forest.
    func today(store: Store, now: Date = Date()) -> (here: Double, inForest: Double) {
        let day = AppCalendar.current.startOfDay(for: now)
        let l = store.sessions.filter { $0.endedAt >= day && $0.endedAt <= now.addingTimeInterval(60) }
        return (l.reduce(0) { $0 + $1.activeSeconds }, l.filter { $0.source == .forest || store.sync.forestPushed[$0.id] != nil }.reduce(0) { $0 + $1.activeSeconds })
    }

    /// App sessions Forest doesn't have yet.
    func waiting(store: Store, since: Date) -> [StudySession] {
        let trees = store.sessions.filter { $0.source == .forest }.map { ($0.startedAt, $0.endedAt) }
        return store.sessions.filter { s in
            guard s.source != .forest, s.source != .manual, s.endedAt >= since, store.sync.forestPushed[s.id] == nil, !store.laptopPlants(s), s.sittingSeconds >= minimumMinutes * 60 else { return false }
            let start = s.endedAt.addingTimeInterval(-s.activeSeconds)
            let shared = trees.reduce(0.0) { $0 + max(0, min($1.1, s.endedAt).timeIntervalSince(max($1.0, start))) }
            return shared < s.activeSeconds * 0.5
        }
    }

    /// Forest trees last at most 2 hours, so longer sessions become several trees (studied time only).
    static func chunks(for s: StudySession) -> [(Date, Date)] { chunks(end: s.endedAt, seconds: s.activeSeconds) }
    static func chunks(end: Date, seconds: Double) -> [(Date, Date)] {
        let maxChunk = 120.0 * 60
        var out: [(Date, Date)] = []
        var remaining = seconds
        var start = end.addingTimeInterval(-seconds)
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

    private func tags(includeDeleted: Bool = false) async throws -> [Int: String] {
        let data = try await request("tags", method: "GET")
        let any = try JSONSerialization.jsonObject(with: data)
        let list = (any as? [String: Any])?["tags"] ?? any
        let tags = try JSONDecoder().decode([Lossy<ForestTag>].self, from: JSONSerialization.data(withJSONObject: list)).compactMap(\.value)
        var out: [Int: String] = [:]
        // old sessions keep the name of a tag you deleted since
        for t in tags where t.deleted != true || includeDeleted { out[t.tag_id] = t.title }
        return out
    }

    /// nil = no date at all: the server's full list.
    private func plants(since: Date?) async throws -> [ForestPlant] {
        var comps = URLComponents(url: baseURL.appendingPathComponent("plants"), resolvingAgainstBaseURL: false)!
        if let since { comps.queryItems = [URLQueryItem(name: "from_date", value: ForestSync.formatDate(since))] }
        let data = try await request(url: comps.url!, method: "GET")
        let any = try JSONSerialization.jsonObject(with: data)
        let list = (any as? [String: Any])?["plants"] ?? any
        return try JSONDecoder().decode([Lossy<ForestPlant>].self, from: JSONSerialization.data(withJSONObject: list)).compactMap(\.value)
    }

    private func request(_ path: String, method: String, body: Data? = nil, auth: Bool = true) async throws -> Data {
        try await request(url: baseURL.appendingPathComponent(path), method: method, body: body, auth: auth)
    }

    private func request(url: URL, method: String, body: Data? = nil, auth: Bool = true) async throws -> Data {
        var req = URLRequest(url: url, timeoutInterval: 90)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("chrome-extension://kjacjjdnoddnpbbcjilcajfhhbdhkpgk", forHTTPHeaderField: "Origin")
        if auth {
            if let access { req.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization") }
            else if let token { req.setValue("remember_token=\(token)", forHTTPHeaderField: "Cookie") }
            else { throw ForestError.notConnected }
        }
        req.httpBody = body
        var (data, response) = try await urlSession.data(for: req)
        var code = (response as? HTTPURLResponse)?.statusCode ?? 0
        // the pass ran out (Forest did nothing with this request): get a new one and ask once more
        if auth, code == 401 || code == 403, access != nil {
            try await renew()
            req.setValue("Bearer \(access ?? "")", forHTTPHeaderField: "Authorization")
            (data, response) = try await urlSession.data(for: req)
            code = (response as? HTTPURLResponse)?.statusCode ?? 0
        }
        // busy server: wait a little and ask again (reading only, so nothing is planted twice)
        for wait in [2.0, 6.0] where method == "GET" && (code == 429 || code >= 500) {
            try await Task.sleep(for: .seconds(LaunchOptions.isUnitTest ? 0.01 : wait))
            (data, response) = try await urlSession.data(for: req)
            code = (response as? HTTPURLResponse)?.statusCode ?? 0
        }
        guard (200..<300).contains(code) else { throw ForestError.http(code) }
        return data
    }
}
