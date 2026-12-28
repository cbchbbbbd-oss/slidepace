import Combine
import Foundation
import JavaScriptCore

/// How the kingdom stands: for the card on the achievements page, and for the moment after studying.
struct RealmBrief: Decodable, Equatable {
    /// Minutes of study that open the gates today, and how many there are.
    struct Gate: Decodable, Equatable { var need = 0, have = 0, uni = false, exam = false, open = true }
    /// A building that was finished: when (hours since 1970), which, and what it is called in English and in Arabic.
    struct Done: Decodable, Equatable { var h: Int; var id: String; var n: [String] }
    var founded: Bool
    var gate: Gate
    /// Coins from study: today, and since the first of December.
    var today: Int
    var total: Int
    var name: String?
    var rank: [String]?
    var share: Double?
    var coins: Int?
    var people: Int?
    var mood: Int?
    var sites: Int?
    var builders: Int?
    var done: [Done]?
    /// What the kingdom has learned, and villages that have become friends, allies or his own.
    var opened: [Done]?
}

/// The rules of the kingdom without its picture (`Realm/brain.js`): the very same that count in the kingdom itself and on the laptop. They work away from the main thread.
final class RealmBrain: @unchecked Sendable {
    static let shared = RealmBrain()
    /// What it is worked out from.
    struct Stand: Equatable { var days: String; var deeds: String; var at: Date }
    private let queue = DispatchQueue(label: "slidepace.realm", qos: .userInitiated)
    private var context: JSContext?   // only touched on the queue

    func brief(_ s: Stand) async -> RealmBrief? {
        let day = AppSettings.dayStamp(s.at), at = (s.at.timeIntervalSince1970 * 1000).rounded()
        return await withCheckedContinuation { c in
            queue.async { [self] in c.resume(returning: work(s, day: day, at: at)) }
        }
    }
    private func work(_ s: Stand, day: String, at: Double) -> RealmBrief? {
        guard let f = ready()?.objectForKeyedSubscript("SPBrain")?.objectForKeyedSubscript("brief"), let text = f.call(withArguments: [s.days, s.deeds, at, day]), text.isString,
              let d = text.toString()?.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(RealmBrief.self, from: d)
    }
    private func ready() -> JSContext? {
        if let context { return context }
        guard let u = Bundle.main.url(forResource: "brain", withExtension: "js", subdirectory: "Realm"), let s = try? String(contentsOf: u, encoding: .utf8), let c = JSContext() else { return nil }
        c.exceptionHandler = { _, e in print("realm:", e?.toString() ?? "?") }
        c.evaluateScript(s, withSourceURL: u)
        context = c
        return c
    }
}

/// What the rest of the app has to do with the kingdom: the way in, how it stands, and what a sitting has brought it.
@MainActor
final class RealmBell: ObservableObject {
    static let shared = RealmBell()
    /// The kingdom is asked for.
    @Published var open = false
    /// nil: not worked out yet.
    @Published private(set) var brief: RealmBrief?
    /// What the last sitting has brought, shown for a moment.
    @Published var news: News?
    /// He is in there. What he does goes to the laptop in one parcel every so often, not one by one.
    var inside = false
    private var known: RealmBrain.Stand?

    struct News: Equatable, Identifiable { let id = UUID(); var title: String; var text: String }

    static func stand(_ store: Store, now: Date = Date()) -> RealmBrain.Stand { RealmBrain.Stand(days: store.realmDaysJSON(now: now), deeds: store.deedsJSON, at: now) }

    /// Works out how it stands, if anything has changed since the last time.
    func look(_ store: Store, now: Date = Date()) async {
        let s = Self.stand(store, now: now)
        if let k = known, k.days == s.days, k.deeds == s.deeds, Int(k.at.timeIntervalSince1970 / 3600) == Int(now.timeIntervalSince1970 / 3600) { return }
        known = s
        let b = await RealmBrain.shared.brief(s)
        if known == s, let b { brief = b }
    }

    /// After a sitting. `was`: how everything stood before it was written down. `aloud`: he wants to hear of it here too, and not only in the kingdom itself.
    func tell(since was: RealmBrain.Stand?, store: Store, aloud: Bool, now: Date = Date()) {
        guard let was else { return }
        let s = Self.stand(store, now: now)
        known = s
        Task {
            guard let a = await RealmBrain.shared.brief(was), let b = await RealmBrain.shared.brief(s) else { return }
            brief = b
            if aloud { news = Self.news(from: a, to: b) }
        }
    }

    static func news(from a: RealmBrief, to b: RealmBrief) -> News? {
        let coins = b.total - a.total, at = Lang.isArabic ? 1 : 0
        var l: [String] = []
        if b.founded {
            let old = Set((a.done ?? []).map { "\($0.h) \($0.id)" }), fresh = (b.done ?? []).filter { !old.contains("\($0.h) \($0.id)") }
            if fresh.count > 2 { l.append(Lang.f("%@ buildings are finished", Fmt.num(fresh.count))) } else if !fresh.isEmpty { l.append(Lang.f("Finished: %@", fresh.map { $0.n.count > at ? $0.n[at] : $0.n.first ?? "" }.joined(separator: Lang.isArabic ? "، " : ", "))) }
            let knew = Set((a.opened ?? []).map { "\($0.h) \($0.id)" }), learned = (b.opened ?? []).filter { !knew.contains("\($0.h) \($0.id)") }
            if learned.count > 2 { l.append(Lang.f("%@ new things opened in the kingdom", Fmt.num(learned.count))) } else if !learned.isEmpty { l.append(Lang.f("Opened: %@", learned.map { $0.n.count > at ? $0.n[at] : $0.n.first ?? "" }.joined(separator: Lang.isArabic ? "، " : ", "))) }
            if !a.gate.open && b.gate.open { l.append(Lang.t("The gates are open")) }
        }
        guard coins > 0 || !l.isEmpty else { return nil }
        return News(title: coins > 0 ? Lang.f("Your kingdom: +%@ coins", Fmt.num(coins)) : Lang.t("Your kingdom"), text: l.isEmpty ? "" : Lang.line(l))
    }
}
