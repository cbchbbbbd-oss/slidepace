import SwiftUI
import Combine

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    enum Key {
        static let sound = "sound"
        static let repeatSeconds = "repeatSeconds"
        static let autoFloat = "autoFloat"
        static let keepAwake = "keepAwake"
        static let webhookURL = "webhookURL"
        static let webhookSecret = "webhookSecret"
        static let autoSend = "autoSend"
        static let appearance = "appearance"
        static let language = "appLanguage"
        static let heatColor = "heatColor"
        static let dailyGoalHours = "dailyGoalHours"
        static let forestPush = "forestPush"
        static let forestAutoImport = "forestAutoImport"
        static let theme = "theme"
        static let plannedHours = "plannedHours"
        static let plannedHoursDay = "plannedHoursDay"
        static let weeklyGoalHours = "weeklyGoalHours"
        static let lessonHours = "defaultLessonHours"
        static let contentURL = "contentURL"
        static let all = [sound, repeatSeconds, autoFloat, keepAwake, webhookURL, webhookSecret, autoSend,
                          appearance, language, heatColor, dailyGoalHours, forestPush, forestAutoImport,
                          theme, plannedHours, plannedHoursDay, weeklyGoalHours, lessonHours, contentURL]
    }

    private let defaults: UserDefaults

    @Published var sound: SoundOption { didSet { defaults.set(sound.rawValue, forKey: Key.sound) } }
    /// 0 = remind once when the slide time is up; otherwise remind again every N seconds while over.
    @Published var repeatSeconds: Int { didSet { defaults.set(repeatSeconds, forKey: Key.repeatSeconds) } }
    @Published var autoFloat: Bool { didSet { defaults.set(autoFloat, forKey: Key.autoFloat) } }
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
    @Published var dailyGoalHours: Int { didSet { defaults.set(dailyGoalHours, forKey: Key.dailyGoalHours) } }
    @Published var forestPush: Bool { didSet { defaults.set(forestPush, forKey: Key.forestPush) } }
    @Published var forestAutoImport: Bool { didSet { defaults.set(forestAutoImport, forKey: Key.forestAutoImport) } }
    @Published var themeID: String {
        didSet {
            defaults.set(themeID, forKey: Key.theme)
            if oldValue != themeID { heatColorHex = theme.heatHex }
        }
    }
    /// Optional https link to a content.json with extra achievements, challenges and quotes.
    @Published var contentURL: String { didSet { defaults.set(contentURL, forKey: Key.contentURL) } }
    /// Hours to study this week (the weekly challenge).
    @Published var weeklyGoalHours: Int { didSet { defaults.set(weeklyGoalHours, forKey: Key.weeklyGoalHours) } }
    /// Hours a lesson / PDF takes before the app has learned your pace.
    @Published var defaultLessonHours: Double { didSet { defaults.set(defaultLessonHours, forKey: Key.lessonHours) } }
    /// Hours you can still study today (for the daily challenge). Resets every day.
    @Published var plannedHoursToday: Double {
        didSet {
            defaults.set(plannedHoursToday, forKey: Key.plannedHours)
            defaults.set(AppSettings.dayStamp(), forKey: Key.plannedHoursDay)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sound = SoundOption(rawValue: defaults.string(forKey: Key.sound) ?? "") ?? .beep
        repeatSeconds = defaults.object(forKey: Key.repeatSeconds) as? Int ?? 0
        autoFloat = defaults.object(forKey: Key.autoFloat) as? Bool ?? true
        keepAwake = defaults.object(forKey: Key.keepAwake) as? Bool ?? true
        webhookURL = defaults.string(forKey: Key.webhookURL) ?? ""
        webhookSecret = defaults.string(forKey: Key.webhookSecret) ?? ""
        autoSend = defaults.object(forKey: Key.autoSend) as? Bool ?? true
        let lang = defaults.string(forKey: Key.language) ?? "en"
        language = lang
        heatColorHex = defaults.string(forKey: Key.heatColor) ?? Palette.heat[0]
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
        weeklyGoalHours = defaults.object(forKey: Key.weeklyGoalHours) as? Int ?? 30
        contentURL = defaults.string(forKey: Key.contentURL) ?? ""
        defaultLessonHours = defaults.object(forKey: Key.lessonHours) as? Double ?? 3
        let goal = Double(defaults.object(forKey: Key.dailyGoalHours) as? Int ?? 6)
        if defaults.string(forKey: Key.plannedHoursDay) == AppSettings.dayStamp() {
            plannedHoursToday = defaults.object(forKey: Key.plannedHours) as? Double ?? goal
        } else {
            plannedHoursToday = goal
        }
        if defaults === UserDefaults.standard { Lang.code = lang }
    }

    static let repeatChoices = [0, 30, 60, 120]

    static func dayStamp(_ d: Date = Date()) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    var theme: Theme { Theme.named(themeID) }

    var hasWebhook: Bool { URL(string: webhookURL.trimmed)?.scheme?.hasPrefix("http") == true }
    var heatColor: Color { Color(hex: heatColorHex) ?? Color(hex: Palette.heat[0])! }
    var dailyGoalSeconds: Double { Double(max(1, dailyGoalHours)) * 3600 }
}
