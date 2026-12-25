import SwiftUI

/// An exam block shared by all subjects (e.g. "Committee 304").
struct Committee: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var examDate: Date? = nil
    var createdAt = Date()
    /// When the current revision round (going through everything again) began.
    var revisionStartedAt: Date? = nil

    init(id: UUID = UUID(), name: String, examDate: Date? = nil, createdAt: Date = Date()) {
        self.id = id; self.name = name; self.examDate = examDate; self.createdAt = createdAt
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Committee"
        examDate = try c.decodeIfPresent(Date.self, forKey: .examDate)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        revisionStartedAt = try c.decodeIfPresent(Date.self, forKey: .revisionStartedAt)
    }

    func daysToExam(from now: Date = Date()) -> Int? {
        guard let examDate else { return nil }
        let cal = AppCalendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: examDate)).day
    }
}

/// A lesson / PDF you plan to study in a committee. Plans can change; study records cannot.
struct PlannedLesson: Identifiable, Codable, Hashable {
    var id = UUID()
    var subjectID: UUID
    var committeeID: UUID
    var name: String
    var pages: Int? = nil
    var createdAt = Date()
    var doneAt: Date? = nil
    /// Taken off the plan (kept so the history of the plan stays readable).
    var dropped = false
    // From the committee's timetable (all optional: lessons typed by hand have none of it).
    /// "2026-12-22": the day of the lecture.
    var day: String? = nil
    var start: String? = nil
    var end: String? = nil
    var lecturer: String? = nil
    var online = false
    /// The lecture was cancelled. Kept, but it no longer counts as work left.
    var cancelled = false
    /// Came from an imported timetable.
    var scheduled = false
    /// Every time you went through it again after finishing it.
    var revisedAt: [Date] = []

    var isDone: Bool { doneAt != nil }
    /// Still part of the plan.
    var counts: Bool { !dropped && !cancelled }

    init(id: UUID = UUID(), subjectID: UUID, committeeID: UUID, name: String, pages: Int? = nil,
         createdAt: Date = Date(), doneAt: Date? = nil) {
        self.id = id; self.subjectID = subjectID; self.committeeID = committeeID; self.name = name
        self.pages = pages; self.createdAt = createdAt; self.doneAt = doneAt
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        subjectID = try c.decode(UUID.self, forKey: .subjectID)
        committeeID = try c.decode(UUID.self, forKey: .committeeID)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        pages = try c.decodeIfPresent(Int.self, forKey: .pages)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        doneAt = try c.decodeIfPresent(Date.self, forKey: .doneAt)
        dropped = try c.decodeIfPresent(Bool.self, forKey: .dropped) ?? false
        day = try c.decodeIfPresent(String.self, forKey: .day)
        start = try c.decodeIfPresent(String.self, forKey: .start)
        end = try c.decodeIfPresent(String.self, forKey: .end)
        lecturer = try c.decodeIfPresent(String.self, forKey: .lecturer)
        online = try c.decodeIfPresent(Bool.self, forKey: .online) ?? false
        cancelled = try c.decodeIfPresent(Bool.self, forKey: .cancelled) ?? false
        scheduled = try c.decodeIfPresent(Bool.self, forKey: .scheduled) ?? false
        revisedAt = try c.decodeIfPresent([Date].self, forKey: .revisedAt) ?? []
    }
}

/// One of the day's challenges. Its target is counted in its own unit (minutes, lectures, slides, subjects, bells).
struct Quest: Identifiable, Codable, Hashable {
    enum Kind: String, Codable, CaseIterable {
        /// The lectures picked for today.
        case lessons
        /// Minutes of study today.
        case hours
        /// One countdown of at least this many minutes, without stopping early.
        case countdown
        /// So many countdowns to the bell.
        case bells
        /// So many different subjects, 20 minutes or more of each.
        case subjects
        /// Minutes in the morning (5 to 12).
        case early
        case slides
        init(from d: Decoder) throws { self = Kind(rawValue: try d.singleValueContainer().decode(String.self)) ?? .hours }
    }
    var kind: Kind
    var target: Int
    var id: String { kind.rawValue }

    init(_ kind: Kind, _ target: Int) { self.kind = kind; self.target = target }

    /// A finished one is recorded with the achievements (kept for ever, and in every backup), once a day.
    static let prefix = "quest:"
    var recordKey: String { Quest.prefix + kind.rawValue }

    var title: String {
        let n = Fmt.num(target)
        switch kind {
        case .lessons: return target == 1 ? Lang.t("Finish today's lecture") : target == 2 ? Lang.t("Finish 2 lectures") : Lang.f("Finish %@ lectures", n)
        case .hours: return Lang.f("Study %@", Fmt.duration(Double(target) * 60))
        case .countdown: return Lang.f("One countdown of %@", Fmt.duration(Double(target) * 60))
        case .bells: return target == 2 ? Lang.t("Reach the bell twice") : Lang.f("Reach the bell %@ times", n)
        case .subjects: return target == 2 ? Lang.t("Study 2 subjects") : Lang.f("Study %@ subjects", n)
        case .early: return Lang.f("%@ in the morning", Fmt.duration(Double(target) * 60))
        case .slides: return Lang.f("Flip %@ slides", n)
        }
    }

    var detail: String {
        switch kind {
        case .lessons: return Lang.t("Picked to fit the hours you have")
        case .hours: return Lang.t("All subjects together")
        case .countdown: return Lang.t("No stopping before the bell")
        case .bells: return Lang.t("Any length counts")
        case .subjects: return Lang.t("20 minutes or more of each")
        case .early: return Lang.t("Between 5 and 12")
        case .slides: return Lang.t("With the slide timer")
        }
    }

    var image: String { Quest.look(kind).image }
    static func look(_ k: Kind) -> (title: String, image: String) {
        switch k {
        case .lessons: return ("Lectures done", "notebook")
        case .hours: return ("Hours done", "hourglass")
        case .countdown: return ("Straight to the bell", "alarm")
        case .bells: return ("Bell after bell", "alarm")
        case .subjects: return ("Well mixed", "brain")
        case .early: return ("Early start", "sun")
        case .slides: return ("Slides flipped", "exam")
        }
    }

    /// The day's challenges. The same day always gives the same ones; `old` keeps those already handed out.
    static func pick(day: Int, hour: Int, hours: Double, lessons: Int, subjects: Int, usesSlides: Bool, old: [Quest]? = nil) -> [Quest] {
        var out: [Quest] = []
        if lessons > 0 { out.append(Quest(.lessons, lessons)) }
        out.append(Quest(.hours, max(30, Int((hours * 60).rounded()))))
        if let c = old?.first(where: { $0.kind == .countdown }) { out.append(c) } else {
            let length = [60, 90, 45, 60, 120, 60, 90][day % 7]
            out.append(Quest(.countdown, hours < 1.5 ? 25 : hours < 3 ? min(45, length) : hours < 5 ? min(90, length) : length))
        }
        var pool = [Quest(.bells, 2)]
        if subjects >= 2 { pool.append(Quest(.subjects, hours >= 4 ? min(3, subjects) : 2)) }
        if hour < 10 { pool.append(Quest(.early, 30)) }
        if usesSlides { pool.append(Quest(.slides, hours >= 5 ? 40 : 20)) }
        out.append(old?.first { ![.lessons, .hours, .countdown].contains($0.kind) } ?? pool[day % pool.count])
        return out
    }
}

/// Today's challenge: lessons picked to fit the hours you said you have, and the day's other challenges.
struct DailyChallenge: Identifiable, Codable, Hashable {
    var id: String { day }
    var day: String
    var lessonIDs: [UUID]
    var hours: Double
    var createdAt = Date()
    var quests: [Quest]? = nil
}

/// One cup of coffee (+1), or the correction of a mis-tap (−1). Never removed.
struct CoffeeEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    var date = Date()
    var delta = 1
}

/// A moment the app celebrated. Kept forever.
struct UnlockedAchievement: Identifiable, Codable, Hashable {
    var id = UUID()
    var key: String
    var date = Date()
    var detail = ""
}

struct AchievementInfo: Identifiable, Hashable {
    let key: String
    let title: String
    let detail: String
    let symbol: String
    /// Its picture (Art).
    var image: String? = nil
    var id: String { key }

    /// The app's own achievements plus any that came in a content pack.
    @MainActor static var all: [AchievementInfo] { builtIn + ContentStore.shared.extraAchievements }

    static let builtIn: [AchievementInfo] = [
        .init(key: "first-session", title: "First Blood", detail: "Saved your first study session", symbol: "flag.fill", image: "sprout"),
        .init(key: "hour-day", title: "Deep Work", detail: "Studied one hour in a single day", symbol: "clock.fill", image: "alarm"),
        .init(key: "goal-day", title: "Goal Crusher", detail: "Hit your daily goal", symbol: "target", image: "trophy"),
        .init(key: "streak-3", title: "On Fire", detail: "3-day study streak", symbol: "flame.fill", image: "flame"),
        .init(key: "streak-7", title: "Unbreakable Week", detail: "7-day study streak", symbol: "flame.fill", image: "campfire"),
        .init(key: "streak-30", title: "Iron Will", detail: "30-day study streak", symbol: "flame.fill", image: "shield"),
        .init(key: "streak-100", title: "Legend", detail: "100-day study streak", symbol: "crown.fill", image: "phoenix"),
        .init(key: "total-10", title: "Ten Hours In", detail: "10 hours studied in total", symbol: "star.fill", image: "tree"),
        .init(key: "total-100", title: "Centurion", detail: "100 hours studied in total", symbol: "star.circle.fill", image: "swords"),
        .init(key: "total-500", title: "Five Hundred", detail: "500 hours studied in total", symbol: "medal.fill", image: "castle"),
        .init(key: "total-1000", title: "The Thousand", detail: "1000 hours studied in total", symbol: "trophy.fill", image: "crown"),
        .init(key: "lesson-done", title: "Chapter Closed", detail: "Finished a planned lesson", symbol: "checkmark.seal.fill", image: "notebook"),
        .init(key: "daily-challenge", title: "Challenge Accepted", detail: "Completed today's challenge", symbol: "bolt.fill", image: "gloves"),
        .init(key: "weekly-challenge", title: "Week Conquered", detail: "Completed the weekly challenge", symbol: "calendar.badge.checkmark", image: "medal"),
        .init(key: "on-pace", title: "Sniper", detail: "10 slides in a row inside the limit", symbol: "scope", image: "target"),
        .init(key: "early-bird", title: "Early Bird", detail: "Studied before 7 in the morning", symbol: "sunrise.fill", image: "sun"),
        .init(key: "night-owl", title: "Night Owl", detail: "Studied after midnight", symbol: "moon.stars.fill", image: "owl"),
        .init(key: "marathon", title: "Marathon", detail: "A single session of 3 hours", symbol: "figure.run", image: "shoe"),
        .init(key: "coffee-first", title: "Fuel Up", detail: "Logged your first coffee", symbol: "cup.and.saucer.fill", image: "coffee"),
        .init(key: "coffee-4", title: "Caffeine Engine", detail: "4 coffees in one day", symbol: "cup.and.saucer.fill", image: "moka"),
        .init(key: "bell-1", title: "To the Bell", detail: "Finished a countdown without stopping early", symbol: "bell.fill", image: "bell"),
        .init(key: "bell-90", title: "Ninety Straight", detail: "Finished a countdown of 90 minutes or more", symbol: "hourglass", image: "hourglass"),
        .init(key: "bell-25", title: "Bell Ringer", detail: "Reached the bell 25 times", symbol: "bell.and.waves.left.and.right.fill", image: "watch"),
        .init(key: "quest-day", title: "Day Conquered", detail: "Finished every challenge of a day", symbol: "crown.fill", image: "peak"),
        .init(key: "quest-7", title: "Seven Crowns", detail: "Conquered 7 days", symbol: "crown.fill", image: "diamond"),
        .init(key: "committee-done", title: "Committee Cleared", detail: "Every planned lesson of a committee done", symbol: "graduationcap.fill", image: "cap"),
    ]

    @MainActor static func info(_ key: String) -> AchievementInfo? {
        if key.hasPrefix(Quest.prefix) {
            guard let k = Quest.Kind(rawValue: String(key.dropFirst(Quest.prefix.count))) else { return nil }
            return AchievementInfo(key: key, title: Quest.look(k).title, detail: "One of today's challenges", symbol: "bolt.fill", image: Quest.look(k).image)
        }
        if let i = all.first(where: { $0.key == key }) { return i }
        let store = Store.shared
        if let f = store.feats().first(where: { $0.info.key == key }) { return f.info }
        // a subject that is archived now
        let part = key.split(separator: "-", maxSplits: 2).map(String.init)
        guard part.count == 3, part[0] == "subject", let s = store.subjects.first(where: { $0.id.uuidString == part[2] }) else { return nil }
        return AchievementInfo(key: key, title: Lang.line([s.name, Fmt.duration((Double(part[1]) ?? 0) * 3600)]), detail: "", symbol: "star.fill", image: Art.subject(s.name))
    }
}

/// Short, hard-hitting lines for the motivation card (original lines, not quotes from real people).
enum Motivation {
    static let lines: [String] = [
        "Nobody is coming to study for you. Open the PDF.",
        "Discipline is doing it when the motivation is gone.",
        "You don't need to feel ready. You need to start.",
        "Every slide you finish is a slide you never fear again.",
        "Comfort is the enemy. Lean into the boring parts.",
        "The exam doesn't care how tired you are. Neither should you.",
        "One more page. Then one more. That's how it's done.",
        "Your future patients are counting on this hour.",
        "Do the hardest lecture first. Everything after is downhill.",
        "You've survived 100% of your hardest days. Add one more.",
        "Own the morning and the day follows.",
        "Five focused minutes beat an hour of planning to start.",
        "Don't negotiate with your phone. Put it away.",
        "Small daily wins stack into a doctor.",
        "Be the person who finishes what they planned today.",
        "Tired is a feeling. Done is a fact.",
        "Nobody remembers the hours you rested. They remember results.",
        "Show up. Sit down. Lock in.",
        "Hard now, easy later. Easy now, hard later.",
        "The PDF is not going to read itself.",
        "Consistency beats intensity. Do your hours.",
        "Outwork your excuses.",
        "If it was easy, everyone would be a doctor.",
        "Earn the coffee. Then earn the next one.",
        "Keep going. The streak is watching.",
        "You are one focused session away from a better day.",
        "Average is a choice. Choose more.",
        "Fall behind? Don't quit. Catch up.",
        "Doubt kills more dreams than failure ever will.",
        "Make today the day you didn't skip.",
        "Champions study when nobody is watching.",
        "Your only competition is who you were yesterday.",
        "Work quietly. Let your grades talk.",
        "Feel the burn of the hard chapter. That's growth.",
        "Excuses don't pass exams.",
        "Lock the door, mute the world, own the hour.",
        "The best time was earlier. The next best time is now.",
        "Don't stop when you're tired. Stop when you're done.",
        "Focus is a muscle. Train it.",
        "Be relentless. The material is finite; your effort isn't.",
    ]

    /// Built-in lines plus any that came in a content pack.
    @MainActor static var all: [String] { lines + ContentStore.shared.quotes }

    @MainActor static func line(for date: Date = Date(), offset: Int = 0) -> String {
        let all = all
        let day = AppCalendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return all[((day + offset) % all.count + all.count) % all.count]
    }
}
