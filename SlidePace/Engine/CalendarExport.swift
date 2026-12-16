import EventKit
import Foundation

/// Puts today's challenge into the iPad calendar (any account added there, Google Calendar included).
@MainActor
enum CalendarExport {
    struct Block: Equatable {
        var title: String
        var start: Date
        var end: Date
        var notes: String
    }

    /// Back-to-back blocks from the next quarter hour, with a 10 minute break between lessons.
    static func blocks(store: Store, challenge: DailyChallenge, defaultHours: Double, now: Date = Date()) -> [Block] {
        let cal = AppCalendar.current
        let m = cal.component(.minute, from: now)
        var t = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
        t = t.addingTimeInterval(Double((15 - m % 15) % 15) * 60)
        var out: [Block] = []
        let lessons = challenge.lessonIDs.compactMap { store.lesson($0) }.filter { !$0.isDone }
        if lessons.isEmpty {
            out.append(Block(title: "SlidePace · " + Lang.t("Study"), start: t, end: t.addingTimeInterval(max(0.5, challenge.hours) * 3600),
                             notes: Lang.t("Today's challenge")))
            return out
        }
        for p in lessons {
            let e = store.estimate(for: p, defaultHours: defaultHours)
            let mins = max(15, (e.remaining / 60 / 15).rounded(.up) * 15)
            let subject = store.subject(p.subjectID)?.name ?? ""
            let end = t.addingTimeInterval(mins * 60)
            out.append(Block(title: "\(subject) · \(p.name)", start: t, end: end,
                             notes: Lang.t("Today's challenge") + (store.currentCommittee.map { " · \($0.name)" } ?? "")))
            t = end.addingTimeInterval(10 * 60)
        }
        return out
    }

    /// Returns how many events were added, or nil when calendar access was refused.
    static func add(_ blocks: [Block]) async -> Int? {
        if LaunchOptions.isUITest { return blocks.count }
        let store = EKEventStore()
        let granted = (try? await store.requestWriteOnlyAccessToEvents()) ?? false
        guard granted else { return nil }
        var n = 0
        for b in blocks {
            let ev = EKEvent(eventStore: store)
            ev.calendar = store.defaultCalendarForNewEvents
            ev.title = b.title
            ev.startDate = b.start
            ev.endDate = b.end
            ev.notes = b.notes
            if (try? store.save(ev, span: .thisEvent, commit: false)) != nil { n += 1 }
        }
        try? store.commit()
        return n
    }
}
