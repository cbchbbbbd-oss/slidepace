import SwiftUI

/// What stands on a widget, at one moment. The words are in the language chosen inside the app, not in the iPad's.
struct WidgetMoment {
    var data: WidgetBridge.Snapshot?
    /// false when the signing gives no App Group: a touch then opens the app, which writes it down.
    var shared = true
    var now = Date()

    var arabic: Bool { data?.arabic ?? (Locale.preferredLanguages.first?.hasPrefix("ar") ?? false) }
    var running: WidgetBridge.Running? { data?.running?.at(now) }
    /// The next call to prayer.
    var call: WidgetBridge.Call? { data?.calls?.first { $0.at > now } }
    /// The next lecture that is not done.
    var lecture: WidgetBridge.Lesson? { data?.lessons.first { !$0.done } }
    /// Days to the exam as they stand at this moment, not when the app was open last.
    var examIn: Int? {
        guard let e = data?.examAt else { return data?.examInDays }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: e)).day
    }

    func t(_ s: String) -> String { arabic ? Self.words[s] ?? s : s }
    func f(_ s: String, _ given: String...) -> String {
        var out = t(s)
        for g in given { if let r = out.range(of: "%@") { out.replaceSubrange(r, with: g) } }
        return out
    }

    /// "1h 20m"
    func time(_ seconds: Double) -> String {
        let m = max(0, Int(seconds / 60)), h = m / 60, r = m % 60
        if arabic { return h == 0 ? "\(r) د" : r == 0 ? "\(h) س" : "\(h) س \(r) د" }
        return h == 0 ? "\(r)m" : r == 0 ? "\(h)h" : "\(h)h \(r)m"
    }
    /// "1:30"
    func clock(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }
    func hour(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }
    /// "in 12 days", as Arabic counts them.
    func days(_ n: Int) -> String {
        if !arabic { return n == 1 ? "day" : "days" }
        return n == 1 ? "يوم" : n == 2 ? "يومين" : n % 100 >= 3 && n % 100 <= 10 ? "أيام" : "يوم"
    }

    private static let words: [String: String] = [
        "Pomodoro": "بومودورو", "Countdown": "عداد", "Stopwatch": "ساعة إيقاف", "Start": "ابدأ", "Start studying": "ابدأ المذاكرة", "Until %@": "حتى %@",
        "Next lecture": "المحاضرة الجاية", "A long journey": "رحلة طويلة", "Stage %@ of %@": "مرحلة %@ من %@", "Today": "اليوم", "of %@": "من %@",
        "Pause": "وقف", "Go on": "كمل", "Paused": "موقفة", "Break": "استراحة", "Studying": "تذاكر الآن", "Back to it": "ارجع لها",
        "Coffee": "قهوة", "Today's coffee": "قهوة اليوم", "Tap for a cup": "اضغط وتزيد", "Last one at %@": "آخر كوب %@", "One less": "أنقص واحد",
        "Today's challenges": "تحديات اليوم", "%@ of %@": "%@ من %@", "All of them won": "كملتها كلها", "The day is yours.": "اليوم لك.",
        "Exam": "الاختبار", "The exam is today": "الاختبار اليوم", "No exam date yet": "ما حددت موعد الاختبار", "%@ of %@ lectures": "%@ من %@ محاضرة",
        "Prayer times are off in the settings": "أوقات الصلاة مقفلة من الإعدادات", "Next prayer": "الصلاة الجاية", "Study until then": "ذاكر حتى الأذان", "Heatmap": "الخريطة الحرارية", "This week": "هذا الأسبوع", "in a row": "أيام متتالية",
        "Open Trace once": "افتح Trace مرة وحدة", "Lectures": "المحاضرات", "Nothing is waiting": "ما في شي ينتظرك", "left": "باقي", "To the goal: %@": "باقي على هدفك %@",
        "Goal reached": "وصلت هدفك"
    ]
}
