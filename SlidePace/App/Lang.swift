import SwiftUI

/// In-app language (English by default, Arabic optional), independent of the iPad's language.
enum Lang {
    nonisolated(unsafe) static var code: String = {
        UserDefaults.standard.string(forKey: "appLanguage") ?? "en"
    }()
    nonisolated(unsafe) private static var cache: [String: Bundle] = [:]

    static var isArabic: Bool { code == "ar" }
    static var locale: Locale { Locale(identifier: isArabic ? "ar@numbers=latn" : "en_US") }
    static var direction: LayoutDirection { isArabic ? .rightToLeft : .leftToRight }

    static var bundle: Bundle {
        if let b = cache[code] { return b }
        let b = Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        cache[code] = b
        return b
    }

    /// Localized text for code that is not a SwiftUI `Text`.
    static func t(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func f(_ key: String, _ args: CVarArg...) -> String {
        let form = code == "en" ? englishForms[key] ?? t(key) : t(key)
        let s = String(format: form, arguments: args)
        return form.contains("{") ? agree(s) : s
    }

    /// Makes each noun go with the number before it. A phrase holds the forms in braces:
    /// Arabic "%@ {يوم|يومين|أيام|يوم}" for 1 | 2 | 3 to 10 | the rest (1 and 2 are said by the word alone), English "%@ {day|days}".
    static func agree(_ s: String) -> String {
        var out = "", rest = Substring(s)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let head = String(rest[..<open])
            let forms = rest[rest.index(after: open)..<close].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            rest = rest[rest.index(after: close)...]
            // the number stands right before the braces
            var end = head.endIndex
            while end > head.startIndex, head[head.index(before: end)] == " " { end = head.index(before: end) }
            var start = end
            while start > head.startIndex, head[head.index(before: start)].isNumber { start = head.index(before: start) }
            // the digits after a point are no count of their own: 2.5 takes the form of "the rest"
            let part = start > head.startIndex && ".\u{066B}".contains(head[head.index(before: start)]) && head[..<head.index(before: start)].last?.isNumber == true
            let n = part ? 0 : Int(head[start..<end]) ?? 0
            if forms.count == 4 {
                out += n == 1 || n == 2 ? String(head[..<start]) + forms[n - 1] : head + forms[(3...10).contains(n % 100) ? 2 : 3]
            } else {
                out += head + (n == 1 ? forms[0] : forms[forms.count - 1])
            }
        }
        return out + String(rest)
    }

    /// English phrases that can be about one thing. (The Arabic forms are in its own file.)
    private static let englishForms: [String: String] = [
        "%@ studied · avg %@": "%@ studied, avg %@",
        "%@ times · last %@": "%@ {time|times}, last %@",
        "Recovered an unfinished session: %@ · %@": "Recovered an unfinished session: %@, %@",
        "%@ · %@ entries": "%@, %@ entries",
        "%@ lessons · %@ timed": "%@ lessons, %@ timed",
        "%@ · %@ slides": "%@, %@ slides",
        "%@ days": "%@ {day|days}",
        "Done in %@ days, on %@": "Done in %@ {day|days}, on %@",
        "%@ days before the exam": "%@ {day|days} before the exam",
        "%@ sessions · %@ slides": "%@ {session|sessions}, %@ {slide|slides}",
        "%@ sessions · %@": "%@ {session|sessions}, %@",
        "%@ sessions · %@ trees · %@": "%@ {session|sessions}, %@ {tree|trees}, %@",
        "%@ sessions": "%@ {session|sessions}",
        "Forest's profile counts %@ trees, but its server handed over %@. Nothing is lost: bring in everything again later.":
            "Forest's profile counts %@ {tree|trees}, but its server handed over %@. Nothing is lost: bring in everything again later.",
        "All of it is here. Your Forest profile counts %@ trees, because a long session grows more than one.":
            "All of it is here. Your Forest profile counts %@ {tree|trees}, because a long session grows more than one.",
        "%@ slides": "%@ {slide|slides}",
        "%@ slides · avg %@": "%@ {slide|slides}, avg %@",
        "%@ slides done": "%@ {slide|slides} done",
        "%@ slides done before": "%@ {slide|slides} done before",
        "%@ slides in %@ files": "%@ {slide|slides} in %@ {file|files}",
        "%@ slides, about %@ each": "%@ {slide|slides}, about %@ each",
        "From %@ and %@ slides of %@.": "From %@ and %@ {slide|slides} of %@.",
        "%@ rounds before this one are saved": "%@ {round before this one is|rounds before this one are} saved",
        "%@ pages": "%@ {page|pages}",
        "%@ pages planned": "%@ {page|pages} planned",
        "%@ pages · %@ per page · %@ sessions": "%@ {page|pages}, %@ per page, %@ {session|sessions}",
        "%@ lessons": "%@ {lesson|lessons}",
        "%@ lectures added · %@ changed · %@ already there": "%@ {lecture|lectures} added, %@ changed, %@ already there",
        "%@ cups": "%@ {cup|cups}",
        "%@ cups in total": "%@ {cup|cups} in total",
        "Delivered (%@) · %@ sessions": "Delivered (%@), %@ {session|sessions}",
        "%@ stops": "%@ {stop|stops}",
        "%@ stops, while you were studying": "%@ {stop|stops}, while you were studying",
        "%@ stops, %@ for each hour studied": "%@ {stop|stops}, %@ for each hour studied",
        "in %@ stops, %@ for each hour studied": "in %@ {stop|stops}, %@ for each hour studied",
        "It slipped away in %@ stops.": "It slipped away in %@ {stop|stops}.",
        "%@ of %@ slides": "%@ of %@ {slide|slides}",
        "%@ is done: %@ slides in %@": "%@ is done: %@ {slide|slides} in %@",
        "%@ lectures": "%@ {lecture|lectures}",
        "%@ subjects": "%@ {subject|subjects}",
        "On %@ days.": "On %@ {day|days}.",
        "%@ slides passed under the lamp.": "%@ {slide|slides} passed under the lamp.",
        "%@ in %@ sittings, %@ of the %@": "%@ in %@ {sitting|sittings}, %@ of the %@",
        "from %@ until %@, in %@ sittings": "from %@ until %@, in %@ {sitting|sittings}",
        "In all, %@ were studied in %@ sittings, on %@ of %@ days.": "In all, %@ were studied in %@ {sitting|sittings}, on %@ of %@ {day|days}.",
        "That is %@ a day, over %@ days of study.": "That is %@ a day, over %@ {day|days} of study.",
        "The exam of committee %@ is in %@ days.": "The exam of committee %@ is in %@ {day|days}.",
        "To the %@ days that reached the goal. You know who you are.": "To the %@ {day that reached the goal. You know which one you are|days that reached the goal. You know who you are}.",
        "As long as %@ football matches.": "As long as %@ football {match|matches}.",
        "Study on %@ of %@ days. The darker, the longer.": "Study on %@ of %@ {day|days}. The darker, the longer.",
        "Restored %@ sessions from the log": "Restored %@ {session|sessions} from the log",
        "Imported %@ sessions from Forest": "Imported %@ {session|sessions} from Forest",
        "Send %@ SlidePace sessions Forest doesn't have": "Send %@ SlidePace {session|sessions} Forest doesn't have",
        "Brought back: %@ sessions, %@ lessons, %@ coffees, %@ achievements":
            "Brought back: %@ {session|sessions}, %@ {lesson|lessons}, %@ {coffee|coffees}, %@ {achievement|achievements}",
        "%@ people": "%@ {person|people}",
        "%@ coins": "%@ {coin|coins}",
        "%@ coins from your study since 1 December": "%@ {coin|coins} from your study since 1 December",
        "%@ of %@ builders at work": "%@ of %@ {builder|builders} at work",
        "Your kingdom: +%@ coins": "Your kingdom: +%@ {coin|coins}",
    ]

    /// What stands between two pieces of one line.
    static var comma: String { isArabic ? "، " : ", " }

    /// Joins pieces into one line. In Arabic each piece keeps its own direction, so an English name can't shuffle the numbers after it.
    static func line(_ parts: [String]) -> String {
        isArabic ? "\u{200F}" + parts.map { "\u{2068}" + $0 + "\u{2069}" }.joined(separator: comma) : parts.joined(separator: comma)
    }
}

/// Gregorian calendar in the iPad's time zone and week start (an Arabic region could otherwise switch it to Hijri).
enum AppCalendar {
    /// Set by the settings: the day a week begins with (0: as the iPad has it).
    nonisolated(unsafe) static var weekStart = 2
    static var current: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = (1...7).contains(weekStart) ? weekStart : Calendar.current.firstWeekday
        c.locale = Lang.locale
        return c
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    var title: LocalizedStringKey {
        switch self {
        case .system: return "Automatic"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

/// Language, layout direction and light/dark, applied to the window and to every sheet.
struct AppEnvironment: ViewModifier {
    @ObservedObject var settings: AppSettings
    /// Your own backgrounds bring their own colours, which can change while you adjust them.
    @ObservedObject private var library = WorldLibrary.shared
    var isRoot = false

    init(settings: AppSettings, isRoot: Bool = false) { self.settings = settings; self.isRoot = isRoot }

    func body(content: Content) -> some View {
        let v = content
            .environment(\.locale, Lang.locale)
            .environment(\.calendar, AppCalendar.current)
            .environment(\.layoutDirection, Lang.direction)
            .environment(\.theme, settings.theme)
            .preferredColorScheme(settings.theme.scheme)
            .tint(settings.theme.accent)
        if isRoot {
            v.id(settings.language)   // rebuild every screen when the language changes
        } else {
            v
        }
    }
}

extension View {
    func appEnvironment(_ settings: AppSettings, root: Bool = false) -> some View {
        modifier(AppEnvironment(settings: settings, isRoot: root))
    }
}
