import XCTest
@testable import SlidePace

/// The laptop app counts by itself. What it makes of a term of made-up studying (written down by `windows/test/golden.mjs`)
/// must be exactly what this app makes of the same records: hours, forecasts, stops, achievements and the day's challenges.
@MainActor
final class LaptopTests: XCTestCase {
    private var dir: URL!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("laptop-\(UUID().uuidString)")
        AppCalendar.weekStart = 2
        AppSettings.shared.dailyGoalHours = 6
        AppSettings.shared.classDayHours = 3
        AppSettings.shared.weeklyGoalHours = 30
        AppSettings.shared.defaultLessonHours = 2
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    func testTheLaptopCountsTheSame() throws {
        try XCTSkipIf(TimeZone.current.secondsFromGMT() != 0, "the numbers were written down in London's time")
        let language = Lang.code
        Lang.code = "en"
        defer { Lang.code = language }
        let all = try fixture(), want = try XCTUnwrap(all["expect"] as? [String: Any])
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: try XCTUnwrap(all["now"] as? String))), today = AppSettings.dayStamp(now)
        let store = Store(directory: dir)
        store.merge(try Store.decodeBackup(JSONSerialization.data(withJSONObject: try XCTUnwrap(all["backup"]))))
        let c = try XCTUnwrap(store.committee(store.currentCommitteeID))

        var seen = Set<String>()
        /// Compares one value: numbers to a thousandth, words exactly, lists one by one.
        func same(_ key: String, _ mine: Any?, line: UInt = #line) {
            seen.insert(key)
            guard let w = want[key] else { return XCTFail("the laptop says nothing about \(key)", line: line) }
            XCTAssertTrue(Self.equal(mine, w), "\(key): the iPad says \(mine ?? "nothing"), the laptop \(w)", line: line)
        }

        same("today", store.todaySeconds(now: now)); same("week", store.weekSeconds(now: now)); same("all", store.seconds(in: nil)); same("streak", store.streak(now: now))
        same("longest", store.longestStreak(days: store.daySeconds())); same("cups", store.coffeeCount(on: now)); same("daysToExam", c.daysToExam(from: now)); same("best", store.bestHours().map(\.hour))
        same("awardToday", store.todayAwardSeconds(now: now)); same("awardWeek", store.weekAwardSeconds(now: now)); same("miss", store.forecastMiss()?.share)

        let model = PaceModel(sessions: store.sessions, now: now, teachers: store.teachers)
        for s in store.subjects {
            let k = s.name + ".", f = store.forecast(subjectID: s.id, committeeID: c.id, defaultHours: 2, now: now), cal = store.calibration(for: s.id)
            same(k + "seconds", store.seconds(in: nil, subjectID: s.id)); same(k + "today", store.todaySeconds(subjectID: s.id, now: now)); same(k + "perPage", store.secondsPerPage(subjectID: s.id))
            same(k + "pace", store.dailyPace(subjectID: s.id, now: now)); same(k + "committee", store.seconds(subjectID: s.id, committeeID: c.id))
            same(k + "left", f.lessonsLeft); same(k + "done", f.lessonsDone); same(k + "remaining", f.remaining); same(k + "needed", f.neededPerDay); same(k + "finish", f.finishDate?.timeIntervalSince1970)
            same(k + "calibration", cal.map { [$0.median, Double($0.suggested), Double($0.sampleSize)] })
            same(k + "files", store.files(for: s.id).sorted { $0.name < $1.name }.flatMap { [$0.name, $0.seconds, $0.slides] as [Any] }); same(k + "recent", store.recentFiles(for: s.id))
            for (n, parts, ways) in [("one", [StudyPart(name: "Cell injury", pages: 40)], []), ("two", [StudyPart(name: "Neoplasia", pages: 25), StudyPart(name: "New lecture", pages: 33)], [StudyWay(.questions)])] as [(String, [StudyPart], [StudyWay])] {
                same(k + "expects." + n, model.forecast(subject: s.id, parts: parts, ways: ways, fallback: Double(s.secondsPerSlide)).map { [$0.seconds, $0.low, $0.high, Double($0.slides), $0.learned, Double($0.seen)] })
            }
        }
        for p in store.lessons {
            let e = store.estimate(for: p, defaultHours: 2), cost = store.cost(of: p), k = p.name + "."
            same(k + "studied", e.studied); same(k + "total", e.total); same(k + "remaining", e.remaining); same(k + "basis", e.basis.rawValue); same(k + "cost", [cost.seconds, Double(cost.pages ?? -1), Double(cost.sessions)])
        }

        let r = store.revisionPlan(committeeID: c.id, speed: nil, defaultHours: 2)
        same("revision", [Double(r.lessons), Double(r.pages), r.first, r.again, r.spent, Double(r.guessed)]); same("revision.rows", r.rows.flatMap { [$0.name, $0.again, $0.measured] as [Any] })
        same("piles", store.piles(before: today).flatMap { [store.subject($0.id)?.name ?? "?", $0.lessons.count] as [Any] }); same("nextLecture", store.nextLectureDay(after: today))

        let i = StopInsight(sessions: store.sessions)
        same("stops", [i.studied, i.stopped, Double(i.count), i.lost, i.needed, i.longestRun, i.usualRun ?? -1, Double(i.goodRound ?? -1)]); same("stops.worst", i.worstHours.map { [Double($0.from), $0.share] })
        same("stops.reasons", i.groups.flatMap { [$0.id, $0.seconds, $0.count] as [Any] }); same("stops.hours", i.hours)
        same("left.a", PaceModel.left(expected: 240, done: 5, of: 20, after: 1500)); same("left.b", PaceModel.left(expected: 300, done: 0, of: 20, after: 0)); same("left.c", PaceModel.left(expected: 180, done: 30, of: 45, after: 9000))

        for f in store.feats(now: now) { same("feat." + f.info.key, f.value) }
        store.evaluateAchievements(announce: false, now: now)
        same("awards", Set(store.achievements.map(\.key)).filter { k in !["quest", "daily", "weekly"].contains { k.hasPrefix($0) } }.sorted())
        let ch = store.makeDailyChallenge(hours: 6, defaultHours: 2, now: now), quests = ch.quests ?? []
        same("challenge.lectures", ch.lessonIDs.map { store.lesson($0)?.name ?? "?" }); same("challenge.quests", quests.flatMap { [$0.kind.rawValue, $0.target] as [Any] }); same("challenge.progress", quests.map { store.progress($0, in: ch, now: now) })

        let S = try XCTUnwrap(all["backup"] as? [String: Any])["subjects"] as? [[String: Any]] ?? [], ids = S.compactMap { ($0["id"] as? String).flatMap(UUID.init(uuidString:)) }
        // What a day, a week and a year ago ask of him.
        func flat(_ list: [Quest]) -> [Any] {
            list.flatMap { q -> [Any] in
                let name = q.of.flatMap { store.subject($0)?.name } ?? ""
                return [q.id, q.target, name, q.each ?? 0, q.at ?? 0]
            }
        }
        let luck = (0..<24).map { Quest.luck(739970 + $0, $0 * 7) }
        same("quests.luck", luck)
        XCTAssertEqual(luck, try XCTUnwrap(want["quests.luck"] as? [NSNumber]).map(\.uint32Value))
        let full = Quest.Standing(day: 0, hour: 8, hours: 6, subjects: 5, pages: 32.4, left: ids[1], asked: true, book: true, pile: 9, given: 2, lessons: 2, before: 240)
        let short = Quest.Standing(day: 0, hour: 13, hours: 2, subjects: 1, pile: 1, before: 30)
        var draws: [Any] = [], weeks: [Any] = []
        for i in 0..<60 {
            var day = i % 3 == 0 ? short : full
            day.day = 739900 + i
            draws += flat(Quest.pick(day, lately: i % 2 == 0 ? [] : [.bells, .evening, .pile]))
            var week = full
            week.hours = Double(5 + i); week.before = 700; week.day = 739900 + i * 7
            weeks += flat(Quest.pickWeek(week, have: i % 2 == 0 ? [] : [Quest(.beatSelf, 1)], count: 5 + i % 6))
        }
        same("quests.days", draws)
        same("quests.weeks", weeks)
        let g = store.standing(now: now, hours: 6, span: 1), left = g.left.flatMap { store.subject($0)?.name } ?? ""
        same("quests.standing", [g.day, g.hour, g.subjects, (g.pages * 1e6).rounded() / 1e6, left, g.asked, g.book, g.pile, g.given] as [Any])
        same("quests.least", (0..<14).map { store.leastHours(at: now.addingTimeInterval(Double($0 - 9) * 86400)) })
        same("quests.yearAgo", store.yearAgo(now: now).flatMap { [$0.span.rawValue, $0.from.timeIntervalSince1970, $0.then, $0.now, $0.taken, $0.won] as [Any] })

        let counted: Set<Quest.Kind> = [.subjects, .sittings, .both, .bells, .days, .mornings, .evenings, .stretches, .wins, .finish, .pile, .same]
        let kinds = Quest.Kind.allCases.filter { $0 != .lessons }.map { k in
            Quest(k, counted.contains(k) ? 2 : 45, of: k == .subject ? ids[2] : nil,
                  each: [.days, .subjects, .stretches].contains(k) ? 60 : nil, at: k == .half ? 16 : nil)
        }
        func sample(_ day: String) -> (progress: [Any], titles: [String]) {
            let record = DailyChallenge(day: day, lessonIDs: [], hours: 6, createdAt: now, quests: kinds)
            let progress = kinds.flatMap { [$0.id, (store.progress($0, in: record, now: now) * 1000).rounded() / 1000] as [Any] }
            let titles = kinds.flatMap { [$0.title(in: store, challenge: record), $0.detail, $0.recordKey(in: record)] }
            return (progress, titles)
        }
        let d = sample("2026-12-29"), week = sample("week:2026-12-28"), month = sample("month:2026-12-01")
        same("quests.progress.2026-12-29", d.progress)
        same("quests.titles.2026-12-29", d.titles)
        same("quests.progress.week:2026-12-28", week.progress)
        same("quests.titles.week:2026-12-28", week.titles)
        same("quests.progress.month:2026-12-01", month.progress)
        same("quests.titles.month:2026-12-01", month.titles)

        let w = Store(directory: dir.appendingPathComponent("week"))
        w.merge(try Store.decodeBackup(JSONSerialization.data(withJSONObject: try XCTUnwrap(all["backup"]))))
        w.fixWeek(hours: 33, now: now)
        w.oneMore(now: now)
        for span in QuestSpan.allCases { w.takeOn(span, now: now) }
        w.fixWeek(hours: 50, now: now)
        let kept = w.dailyChallenges.sorted { $0.day < $1.day }.flatMap { c in ([c.day, c.hours] as [Any]) + flat(c.quests ?? []) }
        same("quests.kept", kept)
        same("quests.won", w.achievements.filter { $0.key.hasPrefix(Quest.prefix) }.map { $0.key + " " + $0.detail }.sorted())

        // files that are finished, the slides of a file and of a day, his own rule for the streak, the days of the heatmap, and the calls to prayer
        store.setPages("Loose file", subjectID: ids[0], 23); store.setPages("Sepsis", subjectID: ids[2], 61); same("pages.loose", store.knownPages("loose FILE", subjectID: ids[0]))
        for s in store.subjects where want["marks." + s.name] != nil {
            same("marks." + s.name, store.filesFor(s.id).flatMap { [$0.name, $0.done, $0.pages ?? -1, $0.before, $0.left ?? -1, $0.at?.timeIntervalSince1970 ?? -1] as [Any] })
            same("parts." + s.name, ["Cell injury", "Kinetics", "Loose file", "Never seen"].map { store.partFor($0, subjectID: s.id).pages ?? -1 })
        }
        let back = (0..<30).map { now.addingTimeInterval(Double(-$0) * 86400) }, tops = store.dayTops()
        same("slides.days", back.map { store.slides(on: $0) }); same("tops", back.map { tops[AppCalendar.current.startOfDay(for: $0)].map { store.subject($0)?.name ?? "?" } ?? "" })
        for (k, m, n) in [(StreakRule.Kind.time, 90, 20), (.slides, 90, 20), (.both, 60, 12), (.either, 240, 30)] {
            let r = StreakRule(kind: k, seconds: Double(m) * 60, slides: n), t = store.streakToday(rule: r, now: now)
            same("rule." + k.rawValue, [store.streak(rule: r, now: now), store.longestRun(rule: r), t.done, t.share, t.needsSeconds, t.needsSlides, t.slides] as [Any])
        }
        for (k, m, rest) in [("friday", 90.0, [5]), ("weekend", 240, [0, 6])] {
            let r = StreakRule(kind: .time, seconds: m * 60, slides: 20, rest: rest)
            same("off." + k, [store.streak(rule: r, now: now), store.longestRun(rule: r)])
        }
        for k in HeatSpan.allCases { let r = k.range(now: now, from: "2026-12-20", to: "2026-11-03"); same("span." + k.rawValue, [r.start.timeIntervalSince1970, r.end.timeIntervalSince1970]) }
        same("like", ["Cell_injury (2) final", "Lec 3 - Kinetics of drugs", "neoplasia", "Something else"].map { store.lectureLike($0)?.name ?? "" })
        same("fits", [("Heart failure II", "Heart Failure 2", ""), ("Heart failure", "Heart failure II", ""), ("Oesophageal tumours", "Tumors of the esophagus", ""), ("Lecture 4", "Lecture 5", ""), ("Dr Kaya Asthma", "Asthma", "Prof. Kaya"), ("Gastritis and ulcers", "Peptic ulcer", "")]
            .map { NameWords.fits($0.0, $0.1, lecturer: $0.2) })
        same("calls", (0..<74).flatMap { PrayerTimes.calls(on: AppSettings.dayStamp(now.addingTimeInterval(Double($0 * 5 - 300) * 86400))).map { $0.at.timeIntervalSince1970 } })
        same("calls.next", PrayerTimes.coming(now, count: 6).flatMap { [$0.day, $0.kind.rawValue, $0.friday] as [Any] })

        XCTAssertEqual(Set(want.keys).subtracting(seen).sorted(), [], "never compared")
        XCTAssertGreaterThan(seen.count, 200)
    }

    /// Old records, the lecturers and what was said about a record later: the numbers are those of `windows/src/model/pace.js` for the same five records.
    func testTheLaptopKnowsTheSamePaceOfALecturer() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-29T18:30:00Z")), subject = UUID()
        func study(_ daysAgo: Double, _ file: String, _ slides: Int?, minutes: Double) -> StudySession {
            let start = now.addingTimeInterval(-daysAgo * 86400)
            return StudySession(subjectID: subject, subjectName: "Pathology", fileName: file, startedAt: start, endedAt: start.addingTimeInterval(minutes * 60), activeSeconds: minutes * 60, laps: [], targetSeconds: 300, mode: .stopwatch, pagesDone: slides)
        }
        let kinetics = study(2, "Kinetics", nil, minutes: 60)
        var word = study(2, "Kinetics", 30, minutes: 0)
        word.about = kinetics.id
        let teachers = ["Shock": "kaya", "Edema": "demir", "Neoplasia": "demir", "Necrosis": "kaya"].reduce(into: [String: String]()) { $0[PaceModel.key(subject, $1.key)] = $1.value }
        let m = PaceModel(sessions: [study(400, "Shock", 20, minutes: 200), study(30, "Edema", 24, minutes: 60), study(3, "Neoplasia", 10, minutes: 50), kinetics, word], now: now, teachers: teachers)
        XCTAssertEqual(m.seen.count, 4); XCTAssertEqual(m.learned(subject: subject), 22200, accuracy: 0.01)
        for (file, log) in [("", 5.121362033), ("Necrosis", 5.489572403), ("neoplasia", 5.485346939), ("Unknown", 5.121362033)] {
            let p = m.pace(subject: subject, file: file, fallback: 300)
            XCTAssertEqual(p.log, log, accuracy: 0.000001, file); XCTAssertEqual(p.spread, 0.459962118, accuracy: 0.000001, file)
        }
    }

    /// The very file the laptop writes in Google Drive, after an evening on which everything was done there that can be done.
    /// This app understands every word of it, and takes all of it over.
    func testTheFileOfTheLaptopIsUnderstood() async throws {
        let all = try fixture(), file = try XCTUnwrap(all["laptop"] as? [String: Any]), data = try JSONSerialization.data(withJSONObject: file), b = try Store.decodeBackup(data)
        // written down again it still says everything it said before
        let again = try XCTUnwrap(JSONSerialization.jsonObject(with: Store.makeEncoder().encode(b)) as? [String: Any])
        XCTAssertEqual(Self.lost(file.filter { $0.key != "changes" }, again), [])

        let store = Store(directory: dir)
        store.merge(try Store.decodeBackup(JSONSerialization.data(withJSONObject: try XCTUnwrap(all["backup"]))))
        let studied = store.seconds(in: nil), known = Set(store.lessons.map(\.id)), subjects = Set(store.subjects.map(\.id))
        StubProtocol.requests = []
        StubProtocol.responder = { _, _ in (200, try! JSONSerialization.data(withJSONObject: ["ok": true, "content": String(decoding: data, as: UTF8.self)])) }
        defer { StubProtocol.responder = nil }
        let relay = RelaySync(defaults: UserDefaults(suiteName: "relay-\(UUID().uuidString)")!, keychainPrefix: "test-\(UUID().uuidString)-")
        relay.session = StubProtocol.session()
        relay.configure(url: "https://script.example/exec", token: "t")
        defer { relay.forget() }
        let came = await relay.collectLaptop(store: store, force: true), r = try XCTUnwrap(came)
        XCTAssertGreaterThan(b.sessions.count, 6)
        XCTAssertEqual(r.sessions, b.sessions.count); XCTAssertEqual(r.notes, b.notes.count); XCTAssertEqual(r.coffee, b.coffee.count); XCTAssertEqual(r.committees, 1); XCTAssertEqual(r.books, 1); XCTAssertEqual(r.readings, 2); XCTAssertEqual(r.realm, 2); XCTAssertEqual(store.realm.map(\.id), ["gold-f", "gold-h"])
        XCTAssertEqual(r.lessons, b.lessons.filter { !known.contains($0.id) }.count); XCTAssertEqual(r.subjects, b.subjects.filter { !subjects.contains($0.id) }.count)
        XCTAssertEqual(store.seconds(in: nil), studied + b.sessions.reduce(0) { $0 + $1.activeSeconds }, accuracy: 0.5)
        // what was changed there is changed here, field by field
        let changes = try XCTUnwrap(file["changes"] as? [[String: Any]])
        XCTAssertGreaterThan(changes.count, 4)
        func here(_ kind: String, _ id: UUID) throws -> [String: Any] {
            let e = Store.makeEncoder(), d: Data
            switch kind {
            case "lesson": d = try e.encode(try XCTUnwrap(store.lesson(id)))
            case "subject": d = try e.encode(try XCTUnwrap(store.subject(id)))
            default: d = try e.encode(try XCTUnwrap(store.committee(id)))
            }
            return try XCTUnwrap(JSONSerialization.jsonObject(with: d) as? [String: Any])
        }
        for c in changes {
            let fields = c["fields"] as? [String] ?? []
            for kind in ["lesson", "subject", "committee"] {
                guard let there = c[kind] as? [String: Any], let id = (there["id"] as? String).flatMap({ UUID(uuidString: $0) }) else { continue }
                XCTAssertEqual(Self.lost(there.filter { fields.contains($0.key) }, try here(kind, id)), [], "\(kind) \(there["name"] ?? "?")")
            }
            if let id = c["current"] as? String { XCTAssertEqual(store.currentCommitteeID?.uuidString, id) }
        }
        // the other way round: a backup of this app, for a test of the laptop (windows/test/files/ipad.json)
        let mine = XCTAttachment(data: try store.backupData(settings: AppSettings.shared.backupValues()), uniformTypeIdentifier: "public.json")
        mine.name = "ipad-backup"; mine.lifetime = .keepAlways; add(mine)
    }

    private func fixture() throws -> [String: Any] {
        let b = Bundle(for: Self.self), url = try XCTUnwrap(b.url(forResource: "laptop", withExtension: "json") ?? b.url(forResource: "laptop", withExtension: "json", subdirectory: "Fixtures"))
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    /// The square on the iPad holds the link and the token, and a camera can read it.
    func testTheSquareForTheLaptop() throws {
        let id = String(repeating: "aB3_-xY9", count: 9), token = String(repeating: "made-up.", count: 5)
        XCTAssertEqual(LaptopLink.line(url: "https://script.google.com/macros/s/" + id + "/exec", token: token), "SP1|\(id)|\(token)")
        XCTAssertEqual(LaptopLink.line(url: "http://127.0.0.1:8765/relay", token: "t"), "SP1|http://127.0.0.1:8765/relay|t", "any other link goes over whole")
        let line = LaptopLink.line(url: "https://script.google.com/macros/s/" + id + "/exec", token: token), square = try XCTUnwrap(LaptopLink.square(line))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let seen = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 700), format: f).image { c in
            UIColor.gray.setFill(); c.fill(CGRect(x: 0, y: 0, width: 900, height: 700))
            UIColor.white.setFill(); c.fill(CGRect(x: 200, y: 100, width: 500, height: 500))
            square.draw(in: CGRect(x: 236, y: 136, width: 428, height: 428))
        }
        let eye = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        XCTAssertEqual(eye.features(in: try XCTUnwrap(CIImage(image: seen))).compactMap { ($0 as? CIQRCodeFeature)?.messageString }, [line])
    }

    /// What `b` leaves out of `a`, or says differently. No, nothing, none and "" may be left out.
    private static func lost(_ a: Any, _ b: Any?, at path: String = "") -> [String] {
        if let x = a as? [String: Any] {
            guard let y = b as? [String: Any] else { return x.isEmpty ? [] : ["\(path): all of it"] }
            return x.flatMap { lost($0.value, y[$0.key], at: path + "." + $0.key) }
        }
        if let x = a as? [Any] {
            guard let y = b as? [Any], x.count == y.count else { return x.isEmpty && b == nil ? [] : ["\(path): \(x.count) became \((b as? [Any])?.count ?? 0)"] }
            return zip(x, y).enumerated().flatMap { lost($0.element.0, $0.element.1, at: "\(path)[\($0.offset)]") }
        }
        if b == nil, a is NSNull || a as? String == "" || (a as? NSNumber)?.doubleValue == 0 { return [] }
        return equal(b, a) ? [] : ["\(path): \(a) became \(b ?? "nothing")"]
    }

    private static func equal(_ a: Any?, _ b: Any) -> Bool {
        guard let a else { return b is NSNull }
        if let x = a as? [Any], let y = b as? [Any] { return x.count == y.count && zip(x, y).allSatisfy { equal($0, $1) } }
        if let x = a as? String { return x == b as? String }
        guard let x = (a as? NSNumber)?.doubleValue, let y = (b as? NSNumber)?.doubleValue else { return false }
        return abs(x - y) <= max(0.002, abs(y) * 1e-7)
    }
}
