import SwiftUI
import Combine

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    enum Key {
        static let sound = "sound"
        static let repeatSeconds = "repeatSeconds"
        /// A new name on purpose: from 4.4 the floating window stays off until you turn it on, whatever older versions saved.
        static let autoFloat = "floatOnLeaving"
        static let sessionCard = "sessionCard"
        static let bellBreaksThrough = "bellBreaksThrough"
        static let countdownMinutes = "countdownMinutes"
        static let pomodoroOn = "pomodoroOn"
        static let restMinutes = "restMinutes"
        static let longRestEvery = "longRestEvery"
        static let longRestMinutes = "longRestMinutes"
        static let thoughtsDone = "thoughtsDone"
        static let rounds = "pomodoroRounds"
        static let roundsGoOn = "pomodoroGoesOn"
        static let ownWays = "ownStudyWays"
        static let sheetKind = "sheetKind"
        static let studyLook = "studyLook"
        static let roadPick = "roadPick"
        static let roadNames = "roadNames"
        static let roadClock = "roadClock"
        static let roadCorner = "roadCorner"
        static let longRest = "longRest"
        static let longHours = "longHours"
        static let longPick = "longPick"
        static let paceGoesPast = "paceGoesPast"
        static let askAfterMinutes = "askAfterMinutes"
        static let callBackMinutes = "callBackMinutes"
        static let ownReasons = "ownPauseReasons"
        static let ownerName = "ownerName"
        static let reviewOn = "reviewOn"
        static let reviewHour = "reviewHour"
        static let readBooks = "readBooks"
        static let weekStart = "weekStart"
        static let quickMode = "quickMode"
        static let keepAwake = "keepAwake"
        static let webhookURL = "webhookURL"
        static let webhookSecret = "webhookSecret"
        static let autoSend = "autoSend"
        static let appearance = "appearance"
        static let language = "appLanguage"
        static let heatColor = "heatColor"
        static let dailyGoalHours = "dailyGoalHours"
        static let classDayHours = "classDayHours"
        static let forestPush = "forestPush"
        static let forestAutoImport = "forestAutoImport"
        static let theme = "theme"
        static let plannedHours = "plannedHours"
        static let plannedHoursDay = "plannedHoursDay"
        static let weeklyGoalHours = "weeklyGoalHours"
        static let lessonHours = "defaultLessonHours"
        static let contentURL = "contentURL"
        static let worldOn = "worldOn"
        static let worldMotion = "worldMotion"
        static let worldInSession = "worldInSession"
        static let worldGrows = "worldGrows"
        static let worldRests = "worldRests"
        static let artStyle = "artStyle"
        static let scheduleOn = "scheduleOn"
        static let realmNews = "realmNews"
        static let notices = "notices"
        static let revisionSpeed = "revisionSpeed"
        static let shelf = "shelfPlaces"
        static let streakKind = "streakKind"
        static let streakMinutes = "streakMinutes"
        static let streakSlides = "streakSlides"
        static let streakRest = "streakRest"
        static let heatSpan = "heatSpan"
        static let heatSubject = "heatSubject"
        static let heatTint = "heatTint"
        static let heatPlace = "heatPlace"
        static let heatFrom = "heatFrom"
        static let heatTo = "heatTo"
        static let prayerOn = "prayerOn"
        static let prayerEarly = "prayerEarly"
        static let foldSubjects = "foldSubjects"
        static let alarm = "alarm"
        static let alarmVolume = "alarmVolume"
        static let calmSound = "calmSound"
        static let calmVolume = "calmVolume"
        static let all = [sound, repeatSeconds, autoFloat, sessionCard, bellBreaksThrough, countdownMinutes, pomodoroOn, restMinutes, longRestEvery, longRestMinutes, thoughtsDone, rounds, roundsGoOn, ownWays, sheetKind, paceGoesPast, askAfterMinutes, callBackMinutes, ownReasons, ownerName, reviewOn, reviewHour, readBooks, weekStart, quickMode, keepAwake, webhookURL, webhookSecret, autoSend,
                          appearance, language, heatColor, dailyGoalHours, classDayHours, forestPush, forestAutoImport,
                          theme, plannedHours, plannedHoursDay, weeklyGoalHours, lessonHours, contentURL,
                          worldOn, worldMotion, worldInSession, worldGrows, worldRests, artStyle, scheduleOn, realmNews, notices, revisionSpeed, shelf,
                          streakKind, streakMinutes, streakSlides, streakRest, heatSpan, heatSubject, heatTint, heatPlace, heatFrom, heatTo, prayerOn, prayerEarly, foldSubjects, alarm, alarmVolume, calmSound, calmVolume,
                          studyLook, roadPick, roadNames, roadClock, roadCorner, longHours, longPick, longRest]
    }

    private let defaults: UserDefaults

    @Published var sound: SoundOption { didSet { defaults.set(sound.rawValue, forKey: Key.sound) } }
    /// 0 = remind once when the slide time is up; otherwise remind again every N seconds while over.
    @Published var repeatSeconds: Int { didSet { defaults.set(repeatSeconds, forKey: Key.repeatSeconds) } }
    @Published var autoFloat: Bool { didSet { defaults.set(autoFloat, forKey: Key.autoFloat) } }
    /// The running session on the Lock Screen and in Notification Center.
    @Published var sessionCard: Bool { didSet { defaults.set(sessionCard, forKey: Key.sessionCard) } }
    /// The countdown's bell rings like an alarm, through silent mode and Focus (iPadOS 26 and later).
    @Published var bellBreaksThrough: Bool { didSet { defaults.set(bellBreaksThrough, forKey: Key.bellBreaksThrough) } }
    /// The length last used for a countdown.
    @Published var countdownMinutes: Int { didSet { defaults.set(countdownMinutes, forKey: Key.countdownMinutes) } }
    /// Study and rest by turns: on or off, the minutes of a break, the number of rounds (0: until you stop), and whether the next one starts by itself.
    @Published var pomodoroOn: Bool { didSet { defaults.set(pomodoroOn, forKey: Key.pomodoroOn) } }
    @Published var restMinutes: Int { didSet { defaults.set(restMinutes, forKey: Key.restMinutes) } }
    /// Every so many rounds a longer break. 0: never.
    @Published var longRestEvery: Int { didSet { defaults.set(longRestEvery, forKey: Key.longRestEvery) } }
    /// Thoughts written down while studying that are looked after (see Thought).
    @Published var thoughtsDone: String { didSet { defaults.set(thoughtsDone, forKey: Key.thoughtsDone) } }
    @Published var longRestMinutes: Int { didSet { defaults.set(longRestMinutes, forKey: Key.longRestMinutes) } }
    @Published var rounds: Int { didSet { defaults.set(rounds, forKey: Key.rounds) } }
    @Published var roundsGoOn: Bool { didSet { defaults.set(roundsGoOn, forKey: Key.roundsGoOn) } }
    /// How the last session with a length was started: countdown, pomodoro or pace.
    @Published var sheetKind: StartKind { didSet { defaults.set(sheetKind.rawValue, forKey: Key.sheetKind) } }
    /// The face of the study page, the road or constellation he picked (empty: somewhere new each time), and whether the names of the places stand there.
    @Published var studyLook: StudyLook { didSet { defaults.set(studyLook.rawValue, forKey: Key.studyLook) } }
    @Published var roadPick: String { didSet { defaults.set(roadPick, forKey: Key.roadPick) } }
    @Published var roadNames: Bool { didSet { defaults.set(roadNames, forKey: Key.roadNames) } }
    /// A day on a long journey: how many hours (0: until he stops), and which one.
    /// The time on the painted roads and in the sky: shown or not, and in which corner ("" where it begins, or tl, tr, bl, br).
    @Published var roadClock: Bool { didSet { defaults.set(roadClock, forKey: Key.roadClock) } }
    @Published var roadCorner: String { didSet { defaults.set(roadCorner, forKey: Key.roadCorner) } }
    /// Minutes of rest at each camp of a long journey.
    @Published var longRest: Int { didSet { defaults.set(longRest, forKey: Key.longRest) } }
    @Published var longHours: Int { didSet { defaults.set(longHours, forKey: Key.longHours) } }
    @Published var longPick: String { didSet { defaults.set(longPick, forKey: Key.longPick) } }
    /// By your own pace: the clock goes on after the bell.
    @Published var paceGoesPast: Bool { didSet { defaults.set(paceGoesPast, forKey: Key.paceGoesPast) } }
    /// Stops of at least this many minutes are asked about when you are back (0: never), and after this many you are called back (0: never).
    @Published var askAfterMinutes: Int { didSet { defaults.set(askAfterMinutes, forKey: Key.askAfterMinutes) } }
    @Published var callBackMinutes: Int { didSet { defaults.set(callBackMinutes, forKey: Key.callBackMinutes) } }
    /// Reasons of your own.
    @Published var ownReasons: [PauseReason] { didSet { defaults.set(try? JSONEncoder().encode(ownReasons), forKey: Key.ownReasons) } }
    /// Your name, for the books about your weeks, months and years.
    @Published var ownerName: String { didSet { defaults.set(ownerName, forKey: Key.ownerName) } }
    /// Tell me when a new book is ready.
    @Published var reviewOn: Bool { didSet { defaults.set(reviewOn, forKey: Key.reviewOn) } }
    @Published var reviewHour: Int { didSet { defaults.set(reviewHour, forKey: Key.reviewHour) } }
    /// Books you have opened.
    @Published var readBooks: Set<String> { didSet { defaults.set(readBooks.sorted(), forKey: Key.readBooks) } }
    /// The day a week begins with: 2 Monday, 1 Sunday, 7 Saturday, 0 as the iPad has it.
    @Published var weekStart: Int { didSet { defaults.set(weekStart, forKey: Key.weekStart); AppCalendar.weekStart = weekStart } }
    /// The Pomodoro with your settings, for rounds of this many minutes.
    func plan(minutes: Int) -> Pomodoro { Pomodoro(focus: Double(minutes) * 60, rest: Double(restMinutes) * 60, rounds: rounds, goesOn: roundsGoOn,
                                                   longRest: longRestEvery > 1 ? Double(longRestMinutes) * 60 : nil, every: longRestEvery > 1 ? longRestEvery : nil) }
    /// Ways of studying you added yourself.
    @Published var ownWays: [StudyWay] { didSet { defaults.set(try? JSONEncoder().encode(ownWays), forKey: Key.ownWays) } }
    /// What the big Start button starts: a countdown or the stopwatch.
    @Published var quickMode: StudyMode { didSet { defaults.set(quickMode.rawValue, forKey: Key.quickMode) } }
    @Published var keepAwake: Bool { didSet { defaults.set(keepAwake, forKey: Key.keepAwake) } }
    @Published var webhookURL: String { didSet { defaults.set(webhookURL, forKey: Key.webhookURL) } }
    @Published var webhookSecret: String { didSet { defaults.set(webhookSecret, forKey: Key.webhookSecret) } }
    @Published var autoSend: Bool { didSet { defaults.set(autoSend, forKey: Key.autoSend) } }
    @Published var language: String {
        didSet {
            defaults.set(language, forKey: Key.language)
            Lang.code = language
            // system screens (share sheet, pickers) follow from the next launch
            defaults.set([language], forKey: "AppleLanguages")
        }
    }
    @Published var heatColorHex: String { didSet { defaults.set(heatColorHex, forKey: Key.heatColor) } }
    @Published var classDayHours: Int { didSet { defaults.set(classDayHours, forKey: Key.classDayHours) } }
    @Published var dailyGoalHours: Int { didSet { defaults.set(dailyGoalHours, forKey: Key.dailyGoalHours) } }
    @Published var forestPush: Bool { didSet { defaults.set(forestPush, forKey: Key.forestPush) } }
    @Published var forestAutoImport: Bool { didSet { defaults.set(forestAutoImport, forKey: Key.forestAutoImport) } }
    @Published var themeID: String {
        didSet {
            defaults.set(themeID, forKey: Key.theme)
            if oldValue != themeID { heatColorHex = theme.heatHex }
        }
    }
    /// The living world behind the app (every theme has its own).
    @Published var worldOn: Bool { didSet { defaults.set(worldOn, forKey: Key.worldOn) } }
    @Published var worldMotion: WorldMotion { didSet { defaults.set(worldMotion.rawValue, forKey: Key.worldMotion) } }
    @Published var worldInSession: Bool { didSet { defaults.set(worldInSession, forKey: Key.worldInSession) } }
    /// The world fills up as you get closer to the day's goal.
    @Published var worldGrows: Bool { didSet { defaults.set(worldGrows, forKey: Key.worldGrows) } }
    /// Painted or pixel pictures, everywhere in the app.
    @Published var artStyle: ArtStyle { didSet { defaults.set(artStyle.rawValue, forKey: Key.artStyle) } }
    /// The movement stops after a moment without a touch, to save the battery.
    @Published var worldRests: Bool { didSet { defaults.set(worldRests, forKey: Key.worldRests) } }
    /// Each day's lectures from the committee's timetable on the home screen.
    @Published var scheduleOn: Bool { didSet { defaults.set(scheduleOn, forKey: Key.scheduleOn) } }
    /// What happens in the kingdom is told outside of it as well. Off: only inside, so that nothing takes him away from studying.
    @Published var realmNews: Bool { didSet { defaults.set(realmNews, forKey: Key.realmNews) } }
    /// What drops down at the top: everything, only what matters, or nothing. Each device has its own.
    @Published var notices: NoticeChoice { didSet { defaults.set(notices.rawValue, forKey: Key.notices) } }
    /// 0 = your own measured speed.
    @Published var revisionSpeed: Double { didSet { defaults.set(revisionSpeed, forKey: Key.revisionSpeed) } }
    /// Optional https link to a content.json with extra achievements, challenges and quotes.
    @Published var contentURL: String { didSet { defaults.set(contentURL, forKey: Key.contentURL) } }
    /// Where he put things in the library.
    @Published var shelf: [String: ShelfPlace] { didSet { defaults.set(try? JSONEncoder().encode(shelf), forKey: Key.shelf) } }
    /// What a day has to have to count for the streak: time, slides, both, or one of the two.
    @Published var streakKind: StreakRule.Kind { didSet { defaults.set(streakKind.rawValue, forKey: Key.streakKind) } }
    @Published var streakMinutes: Int { didSet { defaults.set(streakMinutes, forKey: Key.streakMinutes) } }
    @Published var streakSlides: Int { didSet { defaults.set(streakSlides, forKey: Key.streakSlides) } }
    /// His days off in the week, as "5,6" (0 is Sunday, as on the laptop).
    @Published var streakRest: String { didSet { defaults.set(streakRest, forKey: Key.streakRest) } }
    var streakRule: StreakRule { StreakRule(kind: streakKind, seconds: Double(max(1, streakMinutes)) * 60, slides: max(1, streakSlides), rest: StreakRule.restDays(streakRest)) }
    /// The heatmap on the home page: the time it shows, one subject or all, in the theme's colour or each day in the colour of its subject, and whether the choices stand there or inside the heatmap.
    @Published var heatSpan: HeatSpan { didSet { defaults.set(heatSpan.rawValue, forKey: Key.heatSpan) } }
    @Published var heatSubject: String { didSet { defaults.set(heatSubject, forKey: Key.heatSubject) } }
    @Published var heatBySubject: Bool { didSet { defaults.set(heatBySubject ? "subject" : "theme", forKey: Key.heatTint) } }
    @Published var heatOutside: Bool { didSet { defaults.set(heatOutside ? "outside" : "inside", forKey: Key.heatPlace) } }
    @Published var heatFrom: String { didSet { defaults.set(heatFrom, forKey: Key.heatFrom) } }
    @Published var heatTo: String { didSet { defaults.set(heatTo, forKey: Key.heatTo) } }
    /// Studying until the next call to prayer, and how many minutes before it.
    @Published var prayerOn: Bool { didSet { defaults.set(prayerOn, forKey: Key.prayerOn) } }
    @Published var prayerEarly: Int { didSet { defaults.set(prayerEarly, forKey: Key.prayerEarly) } }
    /// All subjects folded up on the home page. Each device for itself.
    @Published var foldSubjects: Bool { didSet { defaults.set(foldSubjects, forKey: Key.foldSubjects) } }
    /// What rings when the time is up, and how loud (10 to 100). Each device for itself.
    @Published var alarm: AlarmTune { didSet { defaults.set(alarm.rawValue, forKey: Key.alarm) } }
    @Published var alarmVolume: Int { didSet { defaults.set(alarmVolume, forKey: Key.alarmVolume) } }
    /// What sounds quietly under the study (nil: nothing), and how loud (5 to 100). Each device for itself.
    @Published var calmSound: CalmNoise.Kind? { didSet { defaults.set(calmSound?.rawValue ?? "none", forKey: Key.calmSound) } }
    @Published var calmVolume: Int { didSet { defaults.set(calmVolume, forKey: Key.calmVolume) } }
    /// Nobody has ever chosen this here: it is as it came.
    func isUntouched(_ key: String) -> Bool { defaults.object(forKey: key) == nil }
    /// Settings that came with version 5.4.
    static let later = [Key.classDayHours, Key.studyLook, Key.roadPick, Key.roadNames, Key.roadClock, Key.roadCorner, Key.longHours, Key.longPick, Key.longRest, Key.streakKind, Key.streakMinutes, Key.streakSlides, Key.streakRest, Key.longRestEvery, Key.longRestMinutes, Key.thoughtsDone, Key.heatSpan, Key.heatSubject, Key.heatTint, Key.heatPlace, Key.heatFrom, Key.heatTo, Key.prayerOn, Key.prayerEarly]
    /// Hours to study this week (the weekly challenge).
    @Published var weeklyGoalHours: Int { didSet { defaults.set(weeklyGoalHours, forKey: Key.weeklyGoalHours) } }
    /// Hours a lesson / PDF takes before the app has learned your pace.
    @Published var defaultLessonHours: Double { didSet { defaults.set(defaultLessonHours, forKey: Key.lessonHours) } }
    /// Hours you can still study today (for the daily challenge). Resets every day.
    @Published private var plannedHours: Double?
    var plannedOverride: Double? {
        defaults.string(forKey: Key.plannedHoursDay) == AppSettings.dayStamp() ? plannedHours : nil
    }
    var plannedHoursToday: Double {
        get { plannedOverride ?? Store.shared.leastHours(settings: self) }
        set {
            defaults.set(newValue, forKey: Key.plannedHours)
            defaults.set(AppSettings.dayStamp(), forKey: Key.plannedHoursDay)
            plannedHours = newValue
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sound = SoundOption(rawValue: defaults.string(forKey: Key.sound) ?? "") ?? .beep
        repeatSeconds = defaults.object(forKey: Key.repeatSeconds) as? Int ?? 0
        autoFloat = defaults.object(forKey: Key.autoFloat) as? Bool ?? false
        sessionCard = defaults.object(forKey: Key.sessionCard) as? Bool ?? true
        bellBreaksThrough = defaults.object(forKey: Key.bellBreaksThrough) as? Bool ?? true
        countdownMinutes = Countdown.clamp(defaults.object(forKey: Key.countdownMinutes) as? Int ?? 60)
        pomodoroOn = defaults.bool(forKey: Key.pomodoroOn)
        restMinutes = Pomodoro.clampRest(defaults.object(forKey: Key.restMinutes) as? Int ?? 20)
        longRestEvery = defaults.object(forKey: Key.longRestEvery) as? Int ?? 0
        thoughtsDone = defaults.string(forKey: Key.thoughtsDone) ?? ""
        longRestMinutes = defaults.object(forKey: Key.longRestMinutes) as? Int ?? 30
        rounds = Pomodoro.clampRounds(defaults.object(forKey: Key.rounds) as? Int ?? 4)
        roundsGoOn = defaults.object(forKey: Key.roundsGoOn) as? Bool ?? true
        sheetKind = defaults.string(forKey: Key.sheetKind).flatMap(StartKind.init(rawValue:)) ?? .countdown
        // the tests written for the round clock find it, unless they ask for another face
        studyLook = StudyLook(rawValue: defaults.string(forKey: Key.studyLook) ?? "") ?? (LaunchOptions.isUITest ? .dial : .road)
        roadPick = defaults.string(forKey: Key.roadPick) ?? ""
        roadNames = defaults.object(forKey: Key.roadNames) as? Bool ?? true
        roadClock = defaults.object(forKey: Key.roadClock) as? Bool ?? true
        roadCorner = defaults.string(forKey: Key.roadCorner) ?? ""
        longRest = defaults.object(forKey: Key.longRest) as? Int ?? 10
        longHours = defaults.object(forKey: Key.longHours) as? Int ?? 5
        longPick = defaults.string(forKey: Key.longPick) ?? "silk"
        paceGoesPast = defaults.object(forKey: Key.paceGoesPast) as? Bool ?? false
        askAfterMinutes = defaults.object(forKey: Key.askAfterMinutes) as? Int ?? 1
        callBackMinutes = defaults.object(forKey: Key.callBackMinutes) as? Int ?? 10
        ownReasons = defaults.data(forKey: Key.ownReasons).flatMap { try? JSONDecoder().decode([PauseReason].self, from: $0) } ?? []
        ownerName = defaults.string(forKey: Key.ownerName) ?? ArtFiles.owner
        reviewOn = defaults.object(forKey: Key.reviewOn) as? Bool ?? true
        reviewHour = defaults.object(forKey: Key.reviewHour) as? Int ?? 9
        readBooks = Set(defaults.stringArray(forKey: Key.readBooks) ?? [])
        weekStart = defaults.object(forKey: Key.weekStart) as? Int ?? 2
        AppCalendar.weekStart = defaults.object(forKey: Key.weekStart) as? Int ?? 2
        ownWays = defaults.data(forKey: Key.ownWays).flatMap { try? JSONDecoder().decode([StudyWay].self, from: $0) } ?? []
        quickMode = defaults.string(forKey: Key.quickMode) == StudyMode.stopwatch.rawValue ? .stopwatch : .countdown
        keepAwake = defaults.object(forKey: Key.keepAwake) as? Bool ?? true
        webhookURL = defaults.string(forKey: Key.webhookURL) ?? ""
        webhookSecret = defaults.string(forKey: Key.webhookSecret) ?? ""
        autoSend = defaults.object(forKey: Key.autoSend) as? Bool ?? true
        let lang = defaults.string(forKey: Key.language) ?? "en"
        language = lang
        heatColorHex = defaults.string(forKey: Key.heatColor) ?? Palette.heat[0]
        classDayHours = defaults.object(forKey: Key.classDayHours) as? Int ?? 3
        dailyGoalHours = defaults.object(forKey: Key.dailyGoalHours) as? Int ?? 6
        forestPush = defaults.object(forKey: Key.forestPush) as? Bool ?? true
        forestAutoImport = defaults.object(forKey: Key.forestAutoImport) as? Bool ?? true
        if let t = defaults.string(forKey: Key.theme) {
            themeID = t
        } else {
            // version 2 had only automatic / light / dark
            let old = defaults.string(forKey: Key.appearance) ?? "system"
            themeID = ["light", "dark"].contains(old) ? old : "system"
        }
        worldOn = defaults.object(forKey: Key.worldOn) as? Bool ?? true
        worldMotion = WorldMotion(rawValue: defaults.string(forKey: Key.worldMotion) ?? "") ?? .normal
        worldInSession = defaults.object(forKey: Key.worldInSession) as? Bool ?? true
        worldGrows = defaults.object(forKey: Key.worldGrows) as? Bool ?? true
        worldRests = defaults.object(forKey: Key.worldRests) as? Bool ?? true
        artStyle = ArtStyle(rawValue: defaults.string(forKey: Key.artStyle) ?? "") ?? .automatic
        scheduleOn = defaults.object(forKey: Key.scheduleOn) as? Bool ?? true
        realmNews = defaults.bool(forKey: Key.realmNews)
        notices = NoticeChoice(rawValue: defaults.string(forKey: Key.notices) ?? "") ?? .all
        revisionSpeed = defaults.object(forKey: Key.revisionSpeed) as? Double ?? 0
        weeklyGoalHours = defaults.object(forKey: Key.weeklyGoalHours) as? Int ?? 30
        contentURL = defaults.string(forKey: Key.contentURL) ?? ""
        shelf = defaults.data(forKey: Key.shelf).flatMap { try? JSONDecoder().decode([String: ShelfPlace].self, from: $0) } ?? [:]
        defaultLessonHours = defaults.object(forKey: Key.lessonHours) as? Double ?? 3
        streakKind = StreakRule.Kind(rawValue: defaults.string(forKey: Key.streakKind) ?? "") ?? .time
        streakMinutes = defaults.object(forKey: Key.streakMinutes) as? Int ?? 15
        streakSlides = defaults.object(forKey: Key.streakSlides) as? Int ?? 20
        streakRest = defaults.string(forKey: Key.streakRest) ?? ""
        heatSpan = HeatSpan(rawValue: defaults.string(forKey: Key.heatSpan) ?? "") ?? .year
        heatSubject = defaults.string(forKey: Key.heatSubject) ?? ""
        heatBySubject = defaults.string(forKey: Key.heatTint) == "subject"
        heatOutside = defaults.string(forKey: Key.heatPlace) != "inside"
        heatFrom = defaults.string(forKey: Key.heatFrom) ?? ""
        heatTo = defaults.string(forKey: Key.heatTo) ?? ""
        prayerOn = defaults.bool(forKey: Key.prayerOn)
        prayerEarly = defaults.object(forKey: Key.prayerEarly) as? Int ?? 0
        foldSubjects = defaults.bool(forKey: Key.foldSubjects)
        alarm = AlarmTune(rawValue: defaults.string(forKey: Key.alarm) ?? "") ?? .marimba
        alarmVolume = defaults.object(forKey: Key.alarmVolume) as? Int ?? 100
        calmSound = CalmNoise.Kind(rawValue: defaults.string(forKey: Key.calmSound) ?? "")
        calmVolume = defaults.object(forKey: Key.calmVolume) as? Int ?? 50
        plannedHours = defaults.object(forKey: Key.plannedHours) as? Double
        if defaults === UserDefaults.standard { Lang.code = lang }
    }

    static let repeatChoices = [0, 30, 60, 120]

    nonisolated static func dayStamp(_ d: Date = Date()) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    /// The start of a "2026-12-22" day here.
    nonisolated static func date(from stamp: String) -> Date? {
        let p = stamp.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return AppCalendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    var theme: Theme { Theme.named(themeID) }

    var hasWebhook: Bool { URL(string: webhookURL.trimmed)?.scheme?.hasPrefix("http") == true }
    var heatColor: Color { Color(hex: heatColorHex) ?? Color(hex: Palette.heat[0])! }
    var dailyGoalSeconds: Double { Double(max(1, dailyGoalHours)) * 3600 }
}
