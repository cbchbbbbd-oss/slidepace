import UIKit
import UserNotifications

/// The kinds of notifications with buttons. The system only keeps the last set it was given, so they are kept together here.
@MainActor
enum Notices {
    private static var known: [String: UNNotificationCategory] = [:]
    static func know(_ c: UNNotificationCategory) {
        guard !LaunchOptions.isUnitTest else { return }
        known[c.identifier] = c
        UNUserNotificationCenter.current().setNotificationCategories(Set(known.values))
    }
}

/// Calls you back from a stop that gets long. What you are doing can be said right there, without opening the app.
@MainActor
enum CallBack {
    nonisolated static let answer = "reason."
    static let ids = ["slidepace.call-back", "slidepace.call-back.2"]
    private static let category = "slidepace.stop"

    struct Call: Equatable { var date: Date; var title: String; var body: String }

    /// When it calls: once after your limit, once more after three times as long. A stop you named gets the time you usually need for it.
    static func calls(paused: Date, reason: PauseReason?, limit: Int, usual: Double?, subject: String, studied: Double, toBell: Double?, reading: Bool = false, now: Date) -> [Call] {
        guard limit > 0 else { return [] }
        let first = max(Double(limit) * 60, (usual ?? 0) * 1.2)
        let waits = toBell.map { Lang.f("%@ to the bell. %@ is waiting.", Fmt.duration(max(60, $0)), subject) } ?? Lang.f(reading ? "%@ is waiting. %@ read so far." : "%@ is waiting. %@ studied so far.", subject, Fmt.duration(studied))
        return [first, first * 3].map { s in
            Call(date: paused.addingTimeInterval(s), title: reason.map { Lang.f("%@: %@ now", $0.title, Fmt.duration(s)) } ?? Lang.f("You stopped %@ ago", Fmt.duration(s)), body: waits)
        }.filter { $0.date.timeIntervalSince(now) > 1 }
    }

    static func set(_ c: SessionController, limit: Int, sessions: [StudySession], now: Date) {
        cancel()
        let e = c.engine
        guard !LaunchOptions.isUnitTest, let since = e.pausedAt, e.isPaused, !e.isComplete, c.rest == nil else { return }
        let reason = PauseReason.read(e.pausedFor)
        let list = calls(paused: since, reason: reason, limit: limit, usual: reason?.usual(in: sessions), subject: c.stage.subject, studied: e.activeSeconds, toBell: e.isCountdown && !e.isPast ? e.remaining : nil, reading: c.book != nil, now: now)
        guard !list.isEmpty else { return }
        let on = UNNotificationAction(identifier: "pause", title: Lang.t("Go on"), options: [])
        let likely = reason == nil ? PauseReason.likely(for: Double(limit) * 60, at: now, sessions: sessions, limit: 3) : []
        Notices.know(UNNotificationCategory(identifier: category, actions: [on] + likely.map { UNNotificationAction(identifier: answer + $0.name, title: $0.title, options: []) }, intentIdentifiers: []))
        for (id, call) in zip(ids, list) {
            let n = UNMutableNotificationContent()
            n.title = call.title
            n.body = call.body
            n.categoryIdentifier = category
            n.sound = .default
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: call.date.timeIntervalSince(now), repeats: false)))
        }
    }

    static func cancel() {
        guard !LaunchOptions.isUnitTest else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// A reason chosen on the notification.
    static func answered(_ name: String) async { await SessionController.fromOutside { $0.stopFor(name) } }
}
