import Foundation
import UserNotifications

/// Rings when a book is ready: every Monday for the week that ended, on the first of a month, and on New Year's Day.
/// The words hold real numbers, so they are written anew each time you leave the app.
@MainActor
final class ReviewBell: ObservableObject {
    static let shared = ReviewBell()
    nonisolated static let prefix = "slidepace.review."

    /// The book a notification was tapped for.
    @Published var open: ReviewPeriod?

    struct Ring: Equatable { var id: String; var date: Date; var title: String; var body: String; var book: String }

    /// The books that will be ready next, and what the notification says about each.
    static func rings(store: Store, settings: AppSettings, now: Date = Date()) -> [Ring] {
        guard settings.reviewOn else { return [] }
        let cal = ReviewPeriod.calendar, name = settings.ownerName.trimmed
        return ReviewPeriod.Kind.allCases.enumerated().flatMap { n, kind -> [Ring] in
            let on = ReviewPeriod(kind, containing: now)
            // before nine on a Monday the book of last week has not been announced yet
            return [on.previous, on].compactMap { p -> Ring? in
                // a few minutes apart, when a Monday is also the first of a month
                guard !settings.readBooks.contains(p.id), let date = cal.date(bySettingHour: settings.reviewHour, minute: n * 5, second: 0, of: p.end.addingTimeInterval(3600)), date > now else { return nil }
                let r = store.review(p, now: now)
                guard !r.isEmpty else { return nil }
                let title = p.kind == .week ? Lang.t("Your week is ready to read") : Lang.f("Your %@ is ready to read", p.title)
                return Ring(id: prefix + p.id, date: date, title: name.isEmpty ? title : Lang.f("%@, %@", name, Lang.lowered(title)), body: line(r), book: p.id)
            }
        }
    }

    /// "31h 40m, most of it Pathology. Tuesday was the best day. Open the book."
    static func line(_ r: Review) -> String {
        var t = [r.subjects.count > 1 ? Lang.f("%@, most of it %@.", Fmt.duration(r.seconds), r.subjects[0].name) : Lang.f("%@ of study.", Fmt.duration(r.seconds))]
        if let b = r.best, r.studied > 1 { t.append(Lang.f("%@ was the best day.", r.day(b.date))) }
        t.append(Lang.t("Open the book."))
        return t.joined(separator: " ")
    }

    static func schedule(store: Store, settings: AppSettings, now: Date = Date()) {
        guard !LaunchOptions.isUnitTest, !LaunchOptions.isUITest else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ReviewPeriod.Kind.allCases.flatMap { k in let p = ReviewPeriod(k, containing: now); return [p.previous.id, p.id, p.next.id].map { prefix + $0 } })
        for r in rings(store: store, settings: settings) {
            let n = UNMutableNotificationContent()
            n.title = r.title
            n.body = r.body
            n.sound = .default
            n.userInfo = ["book": r.book]
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: r.date)
            center.add(UNNotificationRequest(identifier: r.id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }

    static func opened(_ response: UNNotificationResponse) async {
        guard response.notification.request.identifier.hasPrefix(prefix), response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let id = response.notification.request.content.userInfo["book"] as? String, let p = ReviewPeriod(id: id) else { return }
        shared.open = p
    }
}

extension Lang {
    /// "Your week" → "your week", inside a sentence.
    static func lowered(_ s: String) -> String { isArabic ? s : s.prefix(1).lowercased() + s.dropFirst() }
}
