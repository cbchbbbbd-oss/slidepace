import SwiftUI

/// A complete copy of everything SlidePace knows: every session, note, subject, committee, lesson plan,
/// coffee, achievement and setting. Written next to the study log in your backup folder and merged
/// back in (nothing is ever removed) after reinstalling.
struct Backup: Codable {
    var app = "SlidePace"
    var version = 3
    var savedAt = Date()
    var subjects: [Subject]
    var sessions: [StudySession]
    var notes: [SessionNote]
    var committees: [Committee]
    var currentCommitteeID: UUID?
    var lessons: [PlannedLesson]
    var coffee: [CoffeeEntry]
    var achievements: [UnlockedAchievement]
    var dailyChallenges: [DailyChallenge]
    /// Your choices in Settings (never passwords or the webhook secret).
    var settings: [String: String]
    /// Extra achievements, challenges and pictures you added.
    var content: ContentPack? = nil
    /// The books you read, and every time you sat down with one. Their pictures lie beside this file, one file for each book.
    var books: [Book]? = nil
    var readings: [Reading]? = nil
    /// What he did in his kingdom.
    var realm: [RealmEvent]? = nil
    var goalEvents: [GoalEvent]? = nil
    var hardEvents: [HardEvent]? = nil
    /// Everything that can change, field by field, with the hour it was said (see `Twin`). 1: whoever wrote this knows about it.
    var twin: Int? = nil
    var edits: TwinWords? = nil
    /// What stands in Forest already, so that the iPad and the laptop never plant the same study twice.
    var forest: ForestWord? = nil

    static let fileName = "SlidePace-backup.json"

    /// What a restore brought back.
    struct Result: Equatable {
        var sessions = 0, notes = 0, subjects = 0, committees = 0, lessons = 0, coffee = 0, achievements = 0, books = 0, readings = 0, realm = 0
        var goals = 0, hard = 0
        var total: Int { sessions + notes + subjects + committees + lessons + coffee + achievements + books + readings + realm + goals + hard }

        static func + (a: Result, b: Result) -> Result {
            Result(sessions: a.sessions + b.sessions, notes: a.notes + b.notes, subjects: a.subjects + b.subjects, committees: a.committees + b.committees, lessons: a.lessons + b.lessons,
                   coffee: a.coffee + b.coffee, achievements: a.achievements + b.achievements, books: a.books + b.books, readings: a.readings + b.readings, realm: a.realm + b.realm, goals: a.goals + b.goals, hard: a.hard + b.hard)
        }
        /// In words, for whoever has been waiting for it.
        var words: String {
            Lang.f("Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements", Fmt.num(sessions), Fmt.num(lessons), Fmt.num(coffee), Fmt.num(achievements))
        }
    }
}

/// Each device plants by itself. `on`: the laptop is signed in and plants what is studied on it. `planted`: session → its trees.
struct ForestWord: Codable, Equatable {
    var on: Bool? = nil
    var planted: [String: [Int]] = [:]
}

extension Store {
    /// For the laptop: which sessions of the last two weeks stand in Forest.
    func forestWord(now: Date = Date()) -> ForestWord {
        var w = ForestWord()
        for s in sessions where now.timeIntervalSince(s.endedAt) < 14 * 86400 { if let l = sync.forestPushed[s.id] { w.planted[s.id.uuidString] = l } }
        return w
    }

    /// From the laptop: what it has planted, and what it is about to plant itself.
    func hearForest(_ b: Backup, now: Date = Date()) {
        guard let w = b.forest else { return }
        var s = sync
        for (k, l) in w.planted { if let id = UUID(uuidString: k), s.forestPushed[id] == nil { s.forestPushed[id] = l } }
        let left = Set(b.sessions.filter { w.on == true && now.timeIntervalSince($0.endedAt) < 3 * 86400 && s.forestPushed[$0.id] == nil }.map(\.id))
        s.laptopTrees = left.isEmpty ? nil : left
        if s != sync { keepForest(s) }
    }

    /// Studied on the laptop, which plants it at once. Only what still is not there after an hour (a day for the short ones, which wait for each other) is planted from here.
    func laptopPlants(_ s: StudySession, now: Date = Date()) -> Bool {
        sync.laptopTrees?.contains(s.id) == true && now.timeIntervalSince(s.endedAt) < (s.sittingSeconds >= 600 ? 3600 : 86400)
    }
}

extension AppSettings {
    /// Settings worth carrying to a fresh install.
    func backupValues() -> [String: String] {
        [Key.sound: sound.rawValue, Key.repeatSeconds: String(repeatSeconds), Key.autoFloat: autoFloat ? "1" : "0",
         Key.sessionCard: sessionCard ? "1" : "0", Key.bellBreaksThrough: bellBreaksThrough ? "1" : "0",
         Key.countdownMinutes: String(countdownMinutes), Key.quickMode: quickMode.rawValue,
         Key.keepAwake: keepAwake ? "1" : "0", Key.webhookURL: webhookURL, Key.autoSend: autoSend ? "1" : "0",
         Key.language: language, Key.heatColor: heatColorHex, Key.dailyGoalHours: String(dailyGoalHours),
         Key.theme: themeID, Key.weeklyGoalHours: String(weeklyGoalHours), Key.lessonHours: String(defaultLessonHours),
         Key.forestPush: forestPush ? "1" : "0", Key.forestAutoImport: forestAutoImport ? "1" : "0", Key.contentURL: contentURL,
         Key.worldOn: worldOn ? "1" : "0", Key.worldMotion: worldMotion.rawValue, Key.worldInSession: worldInSession ? "1" : "0",
         Key.worldGrows: worldGrows ? "1" : "0", Key.worldRests: worldRests ? "1" : "0", Key.artStyle: artStyle.rawValue,
         Key.pomodoroOn: pomodoroOn ? "1" : "0", Key.restMinutes: String(restMinutes), Key.rounds: String(rounds), Key.roundsGoOn: roundsGoOn ? "1" : "0",
         Key.sheetKind: sheetKind.rawValue, Key.paceGoesPast: paceGoesPast ? "1" : "0",
         Key.askAfterMinutes: String(askAfterMinutes), Key.callBackMinutes: String(callBackMinutes), Key.ownerName: ownerName, Key.reviewOn: reviewOn ? "1" : "0",
         Key.reviewHour: String(reviewHour), Key.weekStart: String(weekStart), Key.readBooks: readBooks.sorted().joined(separator: ","),
         Key.ownReasons: Self.written(ownReasons),
         Key.ownWays: Self.written(ownWays), Key.scheduleOn: scheduleOn ? "1" : "0", Key.realmNews: realmNews ? "1" : "0", Key.revisionSpeed: String(revisionSpeed)].merging(laterValues) { a, _ in a }
    }

    /// What came with version 5.4 (in a dictionary of its own: one long one takes the compiler too much time).
    private var laterValues: [String: String] {
        [Key.classDayHours: String(classDayHours), Key.streakKind: streakKind.rawValue, Key.streakMinutes: String(streakMinutes), Key.streakSlides: String(streakSlides), Key.streakRest: streakRest,
         Key.longRestEvery: String(longRestEvery), Key.longRestMinutes: String(longRestMinutes), Key.thoughtsDone: thoughtsDone,
         Key.heatSpan: heatSpan.rawValue, Key.heatSubject: heatSubject, Key.heatTint: heatBySubject ? "subject" : "theme", Key.heatPlace: heatOutside ? "outside" : "inside", Key.heatFrom: heatFrom, Key.heatTo: heatTo,
         Key.prayerOn: prayerOn ? "1" : "0", Key.prayerEarly: String(prayerEarly), Key.alarm: alarm.rawValue, Key.alarmVolume: String(alarmVolume),
         Key.calmSound: calmSound?.rawValue ?? "none", Key.calmVolume: String(calmVolume)].merging(roadValues) { a, _ in a }
    }

    /// The study page.
    private var roadValues: [String: String] {
        [Key.studyLook: studyLook.rawValue, Key.roadPick: roadPick, Key.roadNames: roadNames ? "1" : "0", Key.roadClock: roadClock ? "1" : "0", Key.roadCorner: roadCorner, Key.longRest: String(longRest), Key.longHours: String(longHours), Key.longPick: longPick]
    }

    private func applyLater(_ v: [String: String]) {
        if let n = v[Key.classDayHours].flatMap(Int.init), (1...16).contains(n) { classDayHours = n }
        if let k = v[Key.streakKind].flatMap(StreakRule.Kind.init(rawValue:)) { streakKind = k }
        if let n = v[Key.streakMinutes].flatMap(Int.init), n > 0 { streakMinutes = n }
        if let n = v[Key.streakSlides].flatMap(Int.init), n > 0 { streakSlides = n }
        if let n = v[Key.longRestEvery].flatMap(Int.init), Pomodoro.everys.contains(n) { longRestEvery = n }
        if let n = v[Key.longRestMinutes].flatMap(Int.init), (5...120).contains(n) { longRestMinutes = n }
        if let s = v[Key.thoughtsDone] { thoughtsDone = Thought.done(s).sorted().joined(separator: ",") }
        if let s = v[Key.streakRest] { streakRest = StreakRule.restDays(s).map(String.init).joined(separator: ",") }
        if let k = v[Key.heatSpan].flatMap(HeatSpan.init(rawValue:)) { heatSpan = k }
        if let s = v[Key.heatSubject] { heatSubject = s }
        if let s = v[Key.heatTint] { heatBySubject = s == "subject" }
        if let s = v[Key.heatPlace] { heatOutside = s != "inside" }
        if let s = v[Key.heatFrom] { heatFrom = s }
        if let s = v[Key.heatTo] { heatTo = s }
        if let b = v[Key.prayerOn] { prayerOn = b == "1" }
        if let n = v[Key.prayerEarly].flatMap(Int.init), (0...60).contains(n) { prayerEarly = n }
        if let a = v[Key.alarm].flatMap(AlarmTune.init(rawValue:)) { alarm = a }
        if let n = v[Key.alarmVolume].flatMap(Int.init), (5...100).contains(n) { alarmVolume = n }
        if let s = v[Key.calmSound] { calmSound = CalmNoise.Kind(rawValue: s) }
        if let n = v[Key.calmVolume].flatMap(Int.init), (5...100).contains(n) { calmVolume = n }
        if let l = v[Key.studyLook].flatMap(StudyLook.init(rawValue:)) { studyLook = l }
        if let s = v[Key.roadPick] { roadPick = s }
        if let b = v[Key.roadNames] { roadNames = b == "1" }
        if let b = v[Key.roadClock] { roadClock = b == "1" }
        if let s = v[Key.roadCorner], ["", "tl", "tr", "bl", "br"].contains(s) { roadCorner = s }
        if let n = v[Key.longRest].flatMap(Int.init), (1...60).contains(n) { longRest = n }
        if let n = v[Key.longHours].flatMap(Int.init), Roads.days.contains(n) { longHours = n }
        if let s = v[Key.longPick] { longPick = s }
    }

    /// A list as text, always written the same way: without sorted keys the same list looks different every time, and the laptop would be told of a change that never was.
    private static func written<T: Encodable>(_ list: [T]) -> String {
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        return (try? e.encode(list)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
    }

    func apply(backup v: [String: String]) {
        applyLater(v)
        if let s = v[Key.sound].flatMap(SoundOption.init(rawValue:)) { sound = s }
        if let n = v[Key.repeatSeconds].flatMap(Int.init) { repeatSeconds = n }
        if let b = v[Key.autoFloat] { autoFloat = b == "1" }
        if let b = v[Key.sessionCard] { sessionCard = b == "1" }
        if let b = v[Key.bellBreaksThrough] { bellBreaksThrough = b == "1" }
        if let n = v[Key.countdownMinutes].flatMap(Int.init) { countdownMinutes = Countdown.clamp(n) }
        if let b = v[Key.pomodoroOn] { pomodoroOn = b == "1" }
        if let n = v[Key.restMinutes].flatMap(Int.init) { restMinutes = Pomodoro.clampRest(n) }
        if let n = v[Key.rounds].flatMap(Int.init) { rounds = Pomodoro.clampRounds(n) }
        if let b = v[Key.roundsGoOn] { roundsGoOn = b == "1" }
        if let k = v[Key.sheetKind].flatMap(StartKind.init(rawValue:)) { sheetKind = k }
        if let b = v[Key.paceGoesPast] { paceGoesPast = b == "1" }
        if let n = v[Key.askAfterMinutes].flatMap(Int.init) { askAfterMinutes = n }
        if let n = v[Key.callBackMinutes].flatMap(Int.init) { callBackMinutes = n }
        if let n = v[Key.ownerName], !n.isEmpty { ownerName = n }
        if let b = v[Key.reviewOn] { reviewOn = b == "1" }
        if let n = v[Key.reviewHour].flatMap(Int.init), (0...23).contains(n) { reviewHour = n }
        if let n = v[Key.weekStart].flatMap(Int.init), (0...7).contains(n) { weekStart = n }
        if let l = v[Key.readBooks] { readBooks.formUnion(l.split(separator: ",").map(String.init)) }
        if let l = v[Key.ownReasons].flatMap({ try? JSONDecoder().decode([PauseReason].self, from: Data($0.utf8)) }) { ownReasons += l.filter { w in !ownReasons.contains { $0.id == w.id } } }
        if let l = v[Key.ownWays].flatMap({ try? JSONDecoder().decode([StudyWay].self, from: Data($0.utf8)) }) { ownWays += l.filter { w in !ownWays.contains { $0.id == w.id } } }
        if let m = v[Key.quickMode] { quickMode = m == StudyMode.stopwatch.rawValue ? .stopwatch : .countdown }
        if let b = v[Key.keepAwake] { keepAwake = b == "1" }
        if let u = v[Key.webhookURL], webhookURL.isEmpty { webhookURL = u }
        if let b = v[Key.autoSend] { autoSend = b == "1" }
        if let t = v[Key.theme], Theme.all.contains(where: { $0.id == t }) { themeID = t }
        if let h = v[Key.heatColor], Color(hex: h) != nil { heatColorHex = h }
        if let n = v[Key.dailyGoalHours].flatMap(Int.init) { dailyGoalHours = n }
        if let n = v[Key.weeklyGoalHours].flatMap(Int.init) { weeklyGoalHours = n }
        if let n = v[Key.lessonHours].flatMap(Double.init) { defaultLessonHours = n }
        if let b = v[Key.forestPush] { forestPush = b == "1" }
        if let b = v[Key.forestAutoImport] { forestAutoImport = b == "1" }
        if let u = v[Key.contentURL], contentURL.isEmpty { contentURL = u }
        if let b = v[Key.worldOn] { worldOn = b == "1" }
        if let m = v[Key.worldMotion].flatMap(WorldMotion.init(rawValue:)) { worldMotion = m }
        if let b = v[Key.worldInSession] { worldInSession = b == "1" }
        if let b = v[Key.worldGrows] { worldGrows = b == "1" }
        if let b = v[Key.worldRests] { worldRests = b == "1" }
        if let a = v[Key.artStyle].flatMap(ArtStyle.init(rawValue:)) { artStyle = a }
        if let b = v[Key.scheduleOn] { scheduleOn = b == "1" }
        if let b = v[Key.realmNews] { realmNews = b == "1" }
        if let n = v[Key.revisionSpeed].flatMap(Double.init) { revisionSpeed = n }
        if let l = v[Key.language], ["en", "ar"].contains(l), l != language { language = l }
    }
}

extension Store {
    func makeBackup(settings: [String: String], edits: TwinWords? = nil) -> Backup {
        Backup(subjects: subjects, sessions: sessions, notes: notes, committees: committees, currentCommitteeID: currentCommitteeID,
               lessons: lessons, coffee: coffee, achievements: achievements, dailyChallenges: dailyChallenges, settings: settings,
               content: ContentStore.shared.packWithImages(), books: books.isEmpty ? nil : books, readings: readings.isEmpty ? nil : readings, realm: realm.isEmpty ? nil : realm,
               goalEvents: goalEvents.isEmpty ? nil : goalEvents, hardEvents: hardEvents.isEmpty ? nil : hardEvents, twin: edits == nil ? nil : 1, edits: edits, forest: forestWord())
    }

    func backupData(settings: [String: String], edits: TwinWords? = nil) throws -> Data {
        let e = Store.makeEncoder(pretty: true)
        return try e.encode(makeBackup(settings: settings, edits: edits))
    }

    nonisolated static func decodeBackup(_ data: Data) throws -> Backup {
        try makeDecoder().decode(Backup.self, from: data)
    }

    /// Adds everything from the backup that this iPad doesn't have. Never removes or overwrites a record.
    @discardableResult
    func merge(_ b: Backup) -> Backup.Result {
        var r = Backup.Result()
        let wasQuiet = quiet
        quiet = true
        defer { quiet = wasQuiet }
        // extra achievements come back first, so they count when the history is checked
        if let c = b.content, ContentStore.shared.pack == ContentPack(), let d = try? JSONEncoder().encode(c) {
            ContentStore.shared.install(json: d, images: [:])
        }
        r.subjects = adoptSubjects(b.subjects)
        let knownCommittees = Set(committees.map(\.id))
        let newCommittees = b.committees.filter { !knownCommittees.contains($0.id) }
        if !newCommittees.isEmpty {
            committees.append(contentsOf: newCommittees)
            committees.sort { $0.createdAt < $1.createdAt }
            appendLines(newCommittees.map { LedgerLine(committee: $0) })
            r.committees = newCommittees.count
        }
        // a fresh install takes the committee you were on
        if knownCommittees.isEmpty, let id = b.currentCommitteeID, committees.contains(where: { $0.id == id }) {
            currentCommitteeID = id
        }
        let knownLessons = Set(lessons.map(\.id))
        let newLessons = b.lessons.filter { !knownLessons.contains($0.id) }
        if !newLessons.isEmpty {
            lessons.append(contentsOf: newLessons)
            lessons.sort { $0.createdAt < $1.createdAt }
            appendLines(newLessons.map { LedgerLine(lesson: $0) })
            r.lessons = newLessons.count
        }
        let knownCoffee = Set(coffee.map(\.id))
        let newCoffee = b.coffee.filter { !knownCoffee.contains($0.id) }
        if !newCoffee.isEmpty {
            coffee.append(contentsOf: newCoffee)
            coffee.sort { $0.date < $1.date }
            appendLines(newCoffee.map { LedgerLine(coffee: $0) })
            r.coffee = newCoffee.count
        }
        let knownAch = Set(achievements.map(\.id))
        let newAch = b.achievements.filter { a in !knownAch.contains(a.id) && !achievements.contains { $0.key == a.key && $0.detail == a.detail } }
        if !newAch.isEmpty {
            achievements.append(contentsOf: newAch)
            achievements.sort { $0.date < $1.date }
            appendLines(newAch.map { LedgerLine(achievement: $0) })
            r.achievements = newAch.count
        }
        var challenges: [String: DailyChallenge] = [:]
        for c in dailyChallenges + b.dailyChallenges {
            if let old = challenges[c.day], old.createdAt >= c.createdAt { continue }
            challenges[c.day] = c
        }
        dailyChallenges = challenges.values.sorted { $0.day < $1.day }
        trimChallenges()
        let before = sessions.count, notesBefore = notes.count
        addSessions(b.sessions)
        addNotes(b.notes)
        r.books = adopt(books: b.books ?? [])
        let readBefore = readings.count
        addReadings(b.readings ?? [])
        r.readings = readings.count - readBefore
        r.realm = adopt(deeds: b.realm ?? [])
        r.goals = adopt(goals: b.goalEvents ?? [])
        r.hard = adopt(hard: b.hardEvents ?? [])
        r.sessions = sessions.count - before
        r.notes = notes.count - notesBefore
        save()
        return r
    }
}
