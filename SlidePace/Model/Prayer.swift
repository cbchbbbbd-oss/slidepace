import BackgroundTasks
import Foundation

/// A call to prayer.
struct PrayerCall: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable { case fajr, dhuhr, asr, maghrib, isha }
    var kind: Kind
    /// "2026-12-28", there.
    var day: String
    var at: Date
    /// Noon on a Friday.
    var friday = false
    /// Out of the office's table, not worked out.
    var known = false
    var id: String { day + kind.rawValue }

    var name: String {
        if friday { return Lang.t("Friday prayer") }
        switch kind {
        case .fajr: return Lang.t("Fajr")
        case .dhuhr: return Lang.t("Dhuhr")
        case .asr: return Lang.t("Asr")
        case .maghrib: return Lang.t("Maghrib")
        case .isha: return Lang.t("Isha")
        }
    }
    var symbol: String {
        switch kind {
        case .fajr: return "sunrise"
        case .dhuhr: return "sun.max"
        case .asr: return "sun.min"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars"
        }
    }
}

/// The calls to prayer in Lefkoşa: the table of the religious affairs office when it was downloaded, and otherwise worked out from the sun, to the minute or one beside it.
/// Line for line the rules of the laptop (windows/src/model/prayer.js). All tables: day "2026-12-28" → six minutes after midnight, there: imsak, sunrise, dhuhr, asr, maghrib, isha.
enum PrayerTimes {
    typealias Table = [String: [Int]]
    static let site = URL(string: "https://www.kktcdinisleri.com/namaz-vakitleri")!
    static let zone = TimeZone(identifier: "Asia/Famagusta") ?? TimeZone(identifier: "Asia/Nicosia")!
    private static let lat = 35.1856, lon = 33.3823, fridayNoon = 12 * 60 + 30
    /// How many minutes the office's table stands beside the sun itself, for each of the six.
    private static let beside = [2.15, -4.95, 7, 6.2, 9.2, 2.1]

    private static let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    private static func sin(_ x: Double) -> Double { Foundation.sin(x * .pi / 180) }
    private static func cos(_ x: Double) -> Double { Foundation.cos(x * .pi / 180) }
    private static func mod(_ a: Double, _ b: Double) -> Double { let r = a.truncatingRemainder(dividingBy: b); return r < 0 ? r + b : r }
    /// Ten o'clock UTC on that day.
    private static func noon(_ day: String) -> Date {
        let p = day.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 10)) ?? .distantPast : .distantPast
    }
    private static func stamp(_ d: Date, _ cal: Calendar) -> String { let c = cal.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!) }

    private static func sun(_ jd: Double) -> (height: Double, late: Double) {
        let d = jd - 2451545, g = mod(357.529 + 0.98560028 * d, 360), q = mod(280.459 + 0.98564736 * d, 360), l = q + 1.915 * sin(g) + 0.02 * sin(2 * g), e = 23.439 - 0.00000036 * d
        var late = q / 15 - mod(atan2(cos(e) * sin(l), cos(l)) * 180 / .pi / 15, 24)
        late -= (late / 24).rounded() * 24
        return (asin(sin(e) * sin(l)) * 180 / .pi, late)
    }
    /// The six of a day in hours UTC, from the sun alone.
    private static func bySun(_ day: String) -> [Double] {
        let start = noon(day).timeIntervalSince1970 / 86400 - 10.0 / 24 + 2440587.5
        func middle(_ h: Double) -> Double { 12 - lon / 15 - sun(start + h / 24).late }
        func at(_ angle: Double, _ from: Double, _ side: Double) -> Double {
            var h = from
            for _ in 0..<3 {
                let s = sun(start + h / 24)
                h = 12 - lon / 15 - s.late + side * acos((-sin(angle) - sin(lat) * sin(s.height)) / (cos(lat) * cos(s.height))) * 180 / .pi / 15
            }
            return h
        }
        var shadow = 13.0
        for _ in 0..<3 {
            let s = sun(start + shadow / 24), a = atan(1 / (1 + tan(abs(lat - s.height) * .pi / 180))) * 180 / .pi
            shadow = middle(shadow) + acos((sin(a) - sin(lat) * sin(s.height)) / (cos(lat) * cos(s.height))) * 180 / .pi / 15
        }
        return [at(18, 3, -1), at(0.833, 5, -1), middle(middle(10)), shadow, at(0.833, 16, 1), at(17, 17, 1)]
    }
    /// Hours the clocks there are ahead of UTC on that day.
    private static func ahead(_ day: String) -> Int { zone.secondsFromGMT(for: noon(day)) / 3600 }

    static func isRamadan(_ day: String) -> Bool { var c = Calendar(identifier: .islamicUmmAlQura); c.timeZone = TimeZone(identifier: "UTC")!; return c.component(.month, from: noon(day)) == 9 }
    static func isFriday(_ day: String) -> Bool { utc.component(.weekday, from: noon(day)) == 6 }
    /// The next midnight there.
    static func midnight(after d: Date) -> Date { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c.date(byAdding: .day, value: 1, to: c.startOfDay(for: d)) ?? d.addingTimeInterval(86400) }
    static func dayThere(_ d: Date) -> String { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return stamp(d, c) }
    static func add(_ n: Int, to day: String) -> String { stamp(noon(day).addingTimeInterval(Double(n) * 86400), utc) }

    static func worked(_ day: String) -> [Int] { let h = Double(ahead(day)); return zip(bySun(day), beside).map { Int((($0 + h) * 60 + $1).rounded()) } }
    /// The six as they are called: from the table, or worked out. At noon on a Friday the table says when the Friday prayer is.
    static func times(of day: String, table: Table = [:]) -> [Int] {
        if let l = table[day], l.count == 6 { return l }
        var w = worked(day)
        if isFriday(day) { w[2] = max(fridayNoon, w[2]) }
        return w
    }
    /// The five calls of a day. Fajr is called an hour before sunrise, in Ramadan when the fast begins.
    static func calls(on day: String, table: Table = [:]) -> [PrayerCall] {
        let l = times(of: day, table: table), zero = noon(day).addingTimeInterval(Double(-10 - ahead(day)) * 3600)
        let minutes = [isRamadan(day) ? l[0] : l[1] - 60, l[2], l[3], l[4], l[5]]
        return zip(PrayerCall.Kind.allCases, minutes).map { k, m in PrayerCall(kind: k, day: day, at: zero.addingTimeInterval(Double(m) * 60), friday: k == .dhuhr && isFriday(day), known: table[day] != nil) }
    }
    /// The next calls from now on.
    static func coming(_ now: Date, table: Table = [:], count: Int = 5) -> [PrayerCall] {
        var out: [PrayerCall] = [], day = dayThere(now)
        for _ in 0..<4 where out.count < count { out += calls(on: day, table: table).filter { $0.at > now }; day = add(1, to: day) }
        return Array(out.prefix(count))
    }

    // MARK: The page of the office

    private static let months = ["ocak", "şubat", "mart", "nisan", "mayıs", "haziran", "temmuz", "ağustos", "eylül", "ekim", "kasım", "aralık"]
    private static func all(_ pattern: String, _ text: String) -> [[String?]] {
        guard let r = try? NSRegularExpression(pattern: pattern) else { return [] }
        let n = text as NSString
        return r.matches(in: text, range: NSRange(location: 0, length: n.length)).map { m in (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? nil : n.substring(with: m.range(at: $0)) } }
    }

    /// Reads the page: every line with a day and six times that the sun agrees with. Whatever else stands there is left alone.
    static func read(_ page: String, now: Date = Date()) -> Table {
        var text = page
        for (p, w) in [("(?is)<(script|style)\\b.*?</\\1>", " "), ("(?s)<[^>]*>", " "), ("&nbsp;|&#160;|\u{00A0}", " ")] { text = text.replacingOccurrences(of: p, with: w, options: .regularExpression) }
        text = text.lowercased(with: Locale(identifier: "tr")).replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let names = months.joined(separator: "|"), n = text as NSString
        guard let rows = try? NSRegularExpression(pattern: "(?:\\d{1,2}[:.]\\d{2}[ |,;–-]*){6}") else { return [:] }
        var out = Table(), from = 0
        for m in rows.matches(in: text, range: NSRange(location: 0, length: n.length)) {
            let begin = max(from, m.range.location - 80), before = n.substring(with: NSRange(location: begin, length: m.range.location - begin)), whole = n.substring(to: m.range.location)
            from = m.range.location + m.range.length
            let minutes = all("(\\d{1,2})[:.](\\d{2})", n.substring(with: m.range)).map { (Int($0[1] ?? "") ?? 0) * 60 + (Int($0[2] ?? "") ?? 0) }
            let full = all("(\\d{4})-(\\d{2})-(\\d{2})", before).last, short = all("(\\d{1,2})[./](\\d{1,2})[./](\\d{4})", before).last, word = all("(\\d{1,2}) (\(names))(?: (\\d{4}))?", before).last, alone = all("(?:^| )(\\d{1,2})(?= |$)", before).last, head = all("(\(names)) (\\d{4})", whole).last
            func num(_ s: String??) -> Int? { (s ?? nil).flatMap { Int($0) } }
            func month(_ s: String??) -> Int? { (s ?? nil).flatMap { months.firstIndex(of: $0) }.map { $0 + 1 } }
            let y = num(full?[1]) ?? num(short?[3]) ?? num(word?[3]) ?? num(head?[2]) ?? Int(dayThere(now).prefix(4))!
            guard let mo = num(full?[2]) ?? num(short?[2]) ?? month(word?[2]) ?? month(head?[1]), let d = num(full?[3]) ?? num(short?[1]) ?? num(word?[1]) ?? num(alone?[1]), (1...12).contains(mo), (1...31).contains(d), (2001...2199).contains(y) else { continue }
            let day = String(format: "%04d-%02d-%02d", y, mo, d)
            guard stamp(noon(day), utc) == day else { continue }
            let w = worked(day)
            if minutes.count == 6, zip(minutes, w).enumerated().allSatisfy({ i, p in abs(p.0 - p.1) <= (i == 2 && isFriday(day) ? 100 : 15) }) { out[day] = minutes }
        }
        return out
    }
    /// What is kept: the last two weeks and all that is to come.
    static func keep(_ old: Table, _ fresh: Table, now: Date = Date()) -> Table { let first = add(-14, to: dayThere(now)); return old.merging(fresh) { $1 }.filter { $0.key >= first } }
}

/// The table on this iPad. The office's page is read anew every day as soon as midnight has passed there, all by itself: at once while the app is awake, otherwise when the iPad next wakes it. If the page does not answer it is asked again every ten minutes; the times already known, and the sun beyond them, go on meanwhile.
@MainActor
final class PrayerBook: ObservableObject {
    static let shared = PrayerBook()
    private static let key = "prayerTimes", gotKey = "prayerGot"
    @Published private(set) var table: PrayerTimes.Table
    private let defaults: UserDefaults
    private var next = Date.distantPast
    /// Tests lay a page of their own here.
    var load: () async -> String? = {
        if LaunchOptions.isUnitTest || LaunchOptions.isUITest { return nil }
        var r = URLRequest(url: PrayerTimes.site, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        r.httpShouldHandleCookies = false
        guard let (d, a) = try? await URLSession.shared.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200, d.count < 4_000_000 else { return nil }
        return String(decoding: d, as: UTF8.self)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        table = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(PrayerTimes.Table.self, from: $0) } ?? [:]
    }

    func coming(_ now: Date = Date(), count: Int = 5) -> [PrayerCall] { PrayerTimes.coming(now, table: table, count: count) }

    func lookUp(now: Date = Date()) async {
        guard now >= next else { return }
        let day = PrayerTimes.dayThere(now)
        let got = Date(timeIntervalSince1970: defaults.double(forKey: Self.gotKey))
        if got <= now, PrayerTimes.dayThere(got) == day, table[day] != nil { return }
        next = now.addingTimeInterval(600)
        guard let page = await load() else { return }
        let days = PrayerTimes.read(page, now: now)
        guard !days.isEmpty else { return }
        table = PrayerTimes.keep(table, days, now: now)
        defaults.set(try? JSONEncoder().encode(table), forKey: Self.key)
        defaults.set(now.timeIntervalSince1970, forKey: Self.gotKey)
        next = .distantPast
    }

    /// Whether a prayer was called within the last five minutes before this moment, or is called just then.
    func calls(at date: Date) -> Bool { coming(date.addingTimeInterval(-300), count: 1).first.map { $0.at <= date.addingTimeInterval(1) } ?? false }

    // MARK: Every day, by itself

    /// What the iPad knows the daily question by (Info.plist has it too).
    nonisolated static let task = "slidepace.prayers"
    private var watch: Task<Void, Never>?
    /// While the app is awake it looks every minute whether a new day has begun there.
    func begin() {
        guard watch == nil, !LaunchOptions.isUnitTest, !LaunchOptions.isUITest else { return }
        watch = Task { [weak self] in
            while !Task.isCancelled {
                await self?.lookUp()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }
    /// Asks the iPad to wake the app after the next midnight there. When exactly is up to the iPad.
    nonisolated static func askForTomorrow(_ now: Date = Date()) {
        guard !LaunchOptions.isUnitTest, !LaunchOptions.isUITest else { return }
        let r = BGAppRefreshTaskRequest(identifier: task)
        r.earliestBeginDate = PrayerTimes.midnight(after: now).addingTimeInterval(60)
        try? BGTaskScheduler.shared.submit(r)
    }
}

/// The hour a session waits for.
struct PrayerAim: Codable, Hashable {
    var call: PrayerCall
    /// Minutes before it.
    var early = 0
    var until: Date { call.at.addingTimeInterval(Double(-early) * 60) }
}
