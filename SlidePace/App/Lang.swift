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
        String(format: t(key), arguments: args)
    }

    /// Joins pieces into one line. In Arabic each piece keeps its own direction, so an English name can't shuffle the numbers after it.
    static func line(_ parts: [String]) -> String {
        isArabic ? "\u{200F}" + parts.map { "\u{2068}" + $0 + "\u{2069}" }.joined(separator: " · ") : parts.joined(separator: " · ")
    }
}

/// Gregorian calendar in the iPad's time zone and week start (an Arabic region could otherwise switch it to Hijri).
enum AppCalendar {
    static var current: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = Calendar.current.firstWeekday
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
    var isRoot = false
    func body(content: Content) -> some View {
        let v = content
            .environment(\.locale, Lang.locale)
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
