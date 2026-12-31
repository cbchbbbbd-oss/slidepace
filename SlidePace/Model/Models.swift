import SwiftUI
import UIKit

enum StudyMode: String, Codable, CaseIterable, Identifiable {
    /// Counts down a time per slide; tap for the next slide.
    case slides
    /// Counts up from zero until you stop.
    case stopwatch
    /// One length for the whole sitting (up to 3 hours). Runs down to zero, then the bell rings.
    case countdown
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .slides: return "Slide timer"
        case .stopwatch: return "Stopwatch"
        case .countdown: return "Countdown"
        }
    }
    var symbol: String {
        switch self {
        case .slides: return "rectangle.stack"
        case .stopwatch: return "stopwatch"
        case .countdown: return "hourglass"
        }
    }
    /// A mode added in a later version reads as a slide session instead of making the whole file unreadable.
    init(from d: Decoder) throws { self = StudyMode(rawValue: try d.singleValueContainer().decode(String.self)) ?? .slides }
}

/// The lengths a countdown can have.
enum Countdown {
    static let step = 5
    static let range = 5...180
    static let presets = [25, 45, 60, 90, 120, 180]
    static func clamp(_ minutes: Int) -> Int {
        min(range.upperBound, max(range.lowerBound, Int((Double(minutes) / Double(step)).rounded()) * step))
    }
    /// The smallest length that covers this many seconds.
    static func covering(_ seconds: Double) -> Int { clamp(Int((seconds / 60 / Double(step)).rounded(.up)) * step) }
}

/// How you were studying (optional): the countdown can belong to a lesson, a subject, or just a way of studying.
enum StudyMethod: String, Codable, CaseIterable, Identifiable {
    case reading, questions, flashcards, revision, video, writing
    var id: String { rawValue }
    var title: String {
        switch self {
        case .reading: return "Reading"
        case .questions: return "Questions"
        case .flashcards: return "Flashcards"
        case .revision: return "Revision"
        case .video: return "Video lecture"
        case .writing: return "Writing notes"
        }
    }
    var symbol: String {
        switch self {
        case .reading: return "book"
        case .questions: return "checklist"
        case .flashcards: return "rectangle.on.rectangle.angled"
        case .revision: return "arrow.triangle.2.circlepath"
        case .video: return "play.rectangle"
        case .writing: return "pencil.line"
        }
    }
}

enum EntrySource: String, Codable {
    case app, recovered, forest
    /// Study time you added by hand when finishing a lesson.
    case manual
}

struct Subject: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var colorIndex: Int
    var secondsPerSlide: Int
    var createdAt = Date()
    var archived = false
    var preferredMode: StudyMode = .slides
    /// The picture you chose for it (nil: the one that suits its name).
    var icon: String? = nil
    /// A colour that is not in the palette, as the cloth of a book has it. It is never written down.
    var tint: String? = nil
    private enum CodingKeys: String, CodingKey { case id, name, colorIndex, secondsPerSlide, createdAt, archived, preferredMode, icon }

    var color: Color { Color(uiColor: uiColor) }
    var uiColor: UIColor { tint.flatMap(Palette.cloth) ?? Palette.uiColor(colorIndex) }

    /// Study time with no subject chosen. The id is the same on every iPad, so a restore never makes a second one.
    static let generalID = UUID(uuidString: "5C1DE9AC-0000-4000-8000-000000000001")!
    static let generalName = "General study"
    var isGeneral: Bool { id == Subject.generalID }
    /// It stands for a book you read, not for something you study.
    var isBook: Bool { tint != nil }

    init(id: UUID = UUID(), name: String, colorIndex: Int, secondsPerSlide: Int, createdAt: Date = Date(),
         archived: Bool = false, preferredMode: StudyMode = .slides) {
        self.id = id; self.name = name; self.colorIndex = colorIndex; self.secondsPerSlide = secondsPerSlide
        self.createdAt = createdAt; self.archived = archived; self.preferredMode = preferredMode
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        colorIndex = try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0
        secondsPerSlide = try c.decodeIfPresent(Int.self, forKey: .secondsPerSlide) ?? 300
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        preferredMode = try c.decodeIfPresent(StudyMode.self, forKey: .preferredMode) ?? .slides
        icon = try c.decodeIfPresent(String.self, forKey: .icon)
    }
}

/// One study session. Once saved it is never changed or removed; corrections are added as notes.
struct StudySession: Identifiable, Codable, Hashable {
    var id = UUID()
    var subjectID: UUID
    var subjectName: String
    /// Lesson or file name.
    var fileName: String
    var startedAt: Date
    var endedAt: Date
    var activeSeconds: Double
    var laps: [Double]
    var targetSeconds: Int
    var mode: StudyMode = .slides
    var pagesPlanned: Int? = nil
    var pagesDone: Int? = nil
    var note: String = ""
    var source: EntrySource = .app
    var forestPlantID: Int? = nil
    var withered = false
    /// The committee (exam block) this was studied for.
    var committeeID: UUID? = nil
    /// How it was studied: one or more ways (`StudyWay`), kept as text so new ones never break old files.
    var method: String? = nil
    /// The files, when there was more than one (`fileName` then holds all their names).
    var parts: [StudyPart]? = nil
    /// How long the app expected this to take, when it ran by your own pace.
    var expectedSeconds: Int? = nil
    /// Every stop in it.
    var pauses: [StudyPause]? = nil
    /// It was one stretch of a longer sitting (another subject came before or after it, on the same clock).
    var sitting: Sitting? = nil
    /// Said about another record after that one was written down: its slides are the ones that came on top of it.
    var about: UUID? = nil
    /// The roads he was on while he studied, and how much of each: "fjord:1,abyss:0.42" (see Roads).
    var road: String? = nil

    /// The subject's name as shown on screen.
    var shownSubject: String { subjectID == Subject.generalID ? Lang.t(Subject.generalName) : subjectName }

    /// A countdown that reached zero.
    var finishedCountdown: Bool { mode == .countdown && activeSeconds >= Double(targetSeconds) - 1 }
    /// A countdown stopped before the bell: its time counts everywhere, but it earns no awards.
    var stoppedEarly: Bool { mode == .countdown && !finishedCountdown }
    var countsForAwards: Bool { !stoppedEarly }

    var slides: Int { laps.count }
    var averageLap: Double? { laps.isEmpty ? nil : laps.reduce(0, +) / Double(laps.count) }
    var overTargetCount: Int { laps.filter { $0 > Double(targetSeconds) }.count }
    var recovered: Bool { source == .recovered }
    /// Pages for pace estimates: pages done, else slides in slide mode.
    var pagesForPace: Int? { pagesDone ?? (mode == .slides && !laps.isEmpty ? laps.count : nil) }

    init(id: UUID = UUID(), subjectID: UUID, subjectName: String, fileName: String, startedAt: Date, endedAt: Date,
         activeSeconds: Double, laps: [Double], targetSeconds: Int, mode: StudyMode = .slides,
         pagesPlanned: Int? = nil, pagesDone: Int? = nil, note: String = "", source: EntrySource = .app,
         forestPlantID: Int? = nil, withered: Bool = false) {
        self.id = id; self.subjectID = subjectID; self.subjectName = subjectName; self.fileName = fileName
        self.startedAt = startedAt; self.endedAt = endedAt; self.activeSeconds = activeSeconds; self.laps = laps
        self.targetSeconds = targetSeconds; self.mode = mode; self.pagesPlanned = pagesPlanned; self.pagesDone = pagesDone
        self.note = note; self.source = source; self.forestPlantID = forestPlantID; self.withered = withered
    }

    enum CodingKeys: String, CodingKey {
        case id, subjectID, subjectName, fileName, startedAt, endedAt, activeSeconds, laps, targetSeconds
        case mode, pagesPlanned, pagesDone, note, source, forestPlantID, withered, recovered, committeeID, method, parts, expectedSeconds, pauses, sitting, about, road
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        subjectID = try c.decode(UUID.self, forKey: .subjectID)
        subjectName = try c.decodeIfPresent(String.self, forKey: .subjectName) ?? ""
        fileName = try c.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        endedAt = try c.decodeIfPresent(Date.self, forKey: .endedAt) ?? startedAt
        activeSeconds = try c.decodeIfPresent(Double.self, forKey: .activeSeconds) ?? 0
        laps = try c.decodeIfPresent([Double].self, forKey: .laps) ?? []
        targetSeconds = try c.decodeIfPresent(Int.self, forKey: .targetSeconds) ?? 300
        mode = try c.decodeIfPresent(StudyMode.self, forKey: .mode) ?? .slides
        pagesPlanned = try c.decodeIfPresent(Int.self, forKey: .pagesPlanned)
        pagesDone = try c.decodeIfPresent(Int.self, forKey: .pagesDone)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        let oldRecovered = try c.decodeIfPresent(Bool.self, forKey: .recovered) ?? false
        source = try c.decodeIfPresent(EntrySource.self, forKey: .source) ?? (oldRecovered ? .recovered : .app)
        forestPlantID = try c.decodeIfPresent(Int.self, forKey: .forestPlantID)
        withered = try c.decodeIfPresent(Bool.self, forKey: .withered) ?? false
        committeeID = try c.decodeIfPresent(UUID.self, forKey: .committeeID)
        method = try c.decodeIfPresent(String.self, forKey: .method)
        parts = try c.decodeIfPresent([StudyPart].self, forKey: .parts)
        expectedSeconds = try c.decodeIfPresent(Int.self, forKey: .expectedSeconds)
        pauses = try c.decodeIfPresent([StudyPause].self, forKey: .pauses)
        sitting = try c.decodeIfPresent(Sitting.self, forKey: .sitting)
        about = try c.decodeIfPresent(UUID.self, forKey: .about)
        road = try c.decodeIfPresent(String.self, forKey: .road)
    }

    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(subjectID, forKey: .subjectID)
        try c.encode(subjectName, forKey: .subjectName)
        try c.encode(fileName, forKey: .fileName)
        try c.encode(startedAt, forKey: .startedAt)
        try c.encode(endedAt, forKey: .endedAt)
        try c.encode(activeSeconds, forKey: .activeSeconds)
        try c.encode(laps, forKey: .laps)
        try c.encode(targetSeconds, forKey: .targetSeconds)
        try c.encode(mode, forKey: .mode)
        try c.encodeIfPresent(pagesPlanned, forKey: .pagesPlanned)
        try c.encodeIfPresent(pagesDone, forKey: .pagesDone)
        try c.encode(note, forKey: .note)
        try c.encode(source, forKey: .source)
        try c.encodeIfPresent(forestPlantID, forKey: .forestPlantID)
        try c.encode(withered, forKey: .withered)
        try c.encodeIfPresent(committeeID, forKey: .committeeID)
        try c.encodeIfPresent(method, forKey: .method)
        try c.encodeIfPresent(parts, forKey: .parts)
        try c.encodeIfPresent(expectedSeconds, forKey: .expectedSeconds)
        try c.encodeIfPresent(pauses, forKey: .pauses)
        try c.encodeIfPresent(sitting, forKey: .sitting)
        try c.encodeIfPresent(about, forKey: .about)
        try c.encodeIfPresent(road, forKey: .road)
    }
}

/// A note added later to a saved session (the only way to correct it).
struct SessionNote: Identifiable, Codable, Hashable {
    var id = UUID()
    var sessionID: UUID
    var text: String
    var createdAt = Date()
}

/// Written while a session is running, so study time survives if the app is closed.
struct LiveSnapshot: Codable, Equatable {
    var subjectID: UUID
    var subjectName: String
    var fileName: String
    var startedAt: Date
    var targetSeconds: Int
    var activeSeconds: Double
    var lapMarks: [Double]
    var savedAt: Date
    var mode: StudyMode? = nil
    var pagesPlanned: Int? = nil
    var committeeID: UUID? = nil
    /// Countdown only: the length already reached before it was made longer.
    var reachedTarget: Int? = nil
    var paused: Bool? = nil
    var method: String? = nil
    var parts: [StudyPart]? = nil
    /// When a countdown reached its bell.
    var completedAt: Date? = nil
    /// Study and rest by turns: the plan, the round, and the break if there is one.
    var pomodoro: Pomodoro? = nil
    var round: Int? = nil
    var rest: Rest? = nil
    var byItself: Bool? = nil
    /// By your own pace: what was expected, whether the clock goes on after it, and the slides done so far.
    var expected: Int? = nil
    var goesPast: Bool? = nil
    /// What was studied when, the stops so far, and since when it is standing still.
    var legs: [StudyLeg]? = nil
    var pauses: [StudyPause]? = nil
    var pausedAt: Date? = nil
    var pausedFor: String? = nil
    var jots: [Jot]? = nil
    /// The one line he wrote before the start: what will be done when it rings.
    var intent: String? = nil
    /// Slides counted while no file was on.
    var loose: Int? = nil
    /// The book that is being read, and the page it was opened at.
    var book: UUID? = nil
    var fromPage: Int? = nil
    /// The call to prayer it runs until.
    var aim: PrayerAim? = nil
    /// The roads the light goes along, in their order.
    var road: [String]? = nil
    /// How many stages of a long journey this round walks.
    var stages: Int? = nil

    func asSession() -> StudySession {
        let m = mode ?? .slides
        var laps: [Double] = []
        if m == .slides {
            var previous = 0.0
            for mark in lapMarks { laps.append(mark - previous); previous = mark }
            let tail = activeSeconds - previous
            if tail >= 5 { laps.append(tail) }
        }
        let length = m == .countdown && activeSeconds < Double(targetSeconds) - 1 ? reachedTarget ?? targetSeconds : targetSeconds
        var s = StudySession(subjectID: subjectID, subjectName: subjectName, fileName: fileName,
                             startedAt: startedAt, endedAt: completedAt ?? savedAt, activeSeconds: activeSeconds,
                             laps: laps, targetSeconds: length, mode: m, pagesPlanned: pagesPlanned,
                             source: .recovered)
        s.committeeID = committeeID
        s.method = method
        s.fill(with: parts ?? [])
        s.expectedSeconds = expected
        s.pauses = pauses
        s.note = (jots ?? []).map(\.line).joined(separator: "\n")
        return s
    }
}

enum Palette {
    static let rgb: [(Double, Double, Double)] = [
        (0.36, 0.42, 0.95), // indigo
        (0.05, 0.64, 0.60), // teal
        (0.95, 0.44, 0.35), // coral
        (0.93, 0.62, 0.10), // amber
        (0.60, 0.38, 0.92), // violet
        (0.22, 0.68, 0.34), // green
        (0.92, 0.32, 0.55), // rose
        (0.16, 0.58, 0.93), // sky
        (0.66, 0.44, 0.29), // clay
        (0.54, 0.62, 0.15), // olive
        (0.45, 0.53, 0.66), // slate
        (0.76, 0.31, 0.80), // orchid
    ]
    static var count: Int { rgb.count }
    static func wrap(_ i: Int) -> Int { ((i % count) + count) % count }
    /// For a new subject: the colour that is worn least.
    static func free(_ subjects: [Subject]) -> Int {
        var n = Array(repeating: 0, count: count)
        for s in subjects where s.id != Subject.generalID { n[wrap(s.colorIndex)] += s.archived ? 1 : 100 }
        return n.firstIndex(of: n.min() ?? 0) ?? 0
    }
    static func color(_ i: Int) -> Color { let c = rgb[wrap(i)]; return Color(red: c.0, green: c.1, blue: c.2) }
    static func uiColor(_ i: Int) -> UIColor { let c = rgb[wrap(i)]; return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1) }
    /// The colour of a book's cloth, light enough to write and draw with on a dark screen.
    static func cloth(_ hex: String) -> UIColor? {
        guard let c = Color(hex: hex) else { return nil }
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(c).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return UIColor(hue: h, saturation: min(0.72, s), brightness: max(0.74, b), alpha: 1)
    }
    static let over = Color(red: 0.94, green: 0.30, blue: 0.27)
    static let overUI = UIColor(red: 0.94, green: 0.30, blue: 0.27, alpha: 1)
    static let under = Color(red: 0.20, green: 0.66, blue: 0.40)
    /// Heatmap colours to choose from (any other colour can be picked too).
    static let heat: [String] = ["#2EA043", "#E5484D", "#3E63DD", "#8E4EC6", "#F76B15", "#12A594", "#D6409F", "#0090FF"]
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    var hexString: String {
        let c = UIColor(self).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        func x(_ v: CGFloat) -> Int { Int((min(1, max(0, v)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", x(r), x(g), x(b))
    }
}

enum Fmt {
    /// 4:05 or 1:02:05. Always western digits.
    static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
    static func clock(_ seconds: Int) -> String { clock(Double(seconds)) }

    /// Remaining time, rounded up so a fresh 5 minute slide shows 5:00.
    static func countdown(_ remaining: Double) -> String { clock(max(0, remaining).rounded(.up)) }

    /// 2h 15m, 45m (localized units, western digits).
    static func duration(_ seconds: Double) -> String {
        let minutes = Int((max(0, seconds) / 60).rounded(.down))
        let h = minutes / 60, m = minutes % 60
        let hu = Lang.t("unit.hours"), mu = Lang.t("unit.minutes")
        if h == 0 { return "\(m)\(mu)" }
        if m == 0 { return "\(h)\(hu)" }
        return "\(h)\(hu) \(m)\(mu)"
    }

    static func num(_ n: Int) -> String { String(n) }

    static func time(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }

    static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = .current
        return f
    }()
}

enum SoundOption: String, CaseIterable, Identifiable, Codable {
    case beep, tone, chime, knock, none
    var id: String { rawValue }
    var fileName: String? { self == .none ? nil : "\(rawValue).wav" }
    var title: LocalizedStringKey {
        switch self {
        case .beep: return "Beep"
        case .tone: return "Toot"
        case .chime: return "Chime"
        case .knock: return "Knock"
        case .none: return "No sound"
        }
    }
}

/// What rings when the time is up. The laptop has the same ones (windows/src/ui/sound.js).
enum AlarmTune: String, CaseIterable, Identifiable {
    case marimba, kalimba, harp, orbit, pulse, wood, birds, bell
    /// Drops of water and no tune: what sounds at the hour of prayer. He cannot choose it, and it cannot be chosen away.
    case call
    static let allCases: [AlarmTune] = [.marimba, .kalimba, .harp, .orbit, .pulse, .wood, .birds, .bell]
    var id: String { rawValue }
    /// Without ".wav".
    var resource: String { self == .bell || self == .call ? rawValue : "alarm-" + rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .marimba: return "Marimba"
        case .kalimba: return "Kalimba"
        case .harp: return "Harp"
        case .orbit: return "Orbit"
        case .pulse: return "Clear tones"
        case .wood: return "Wood blocks"
        case .birds: return "Birds"
        case .bell: return "The old bell"
        case .call: return "The adhan"
        }
    }
    /// The one he has chosen, for whoever only needs the name of the file.
    static var chosen: AlarmTune { AlarmTune(rawValue: UserDefaults.standard.string(forKey: AppSettings.Key.alarm) ?? "") ?? .marimba }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
