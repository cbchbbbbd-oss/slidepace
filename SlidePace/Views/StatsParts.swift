import SwiftUI

/// What the numbers turn by, as on the laptop: a day, a week, a month, a committee, or everything.
enum StatsKind: String, CaseIterable, Identifiable {
    case day, week, month, committee, all
    var id: String { rawValue }
    var title: String {
        switch self {
        case .day: return Lang.t("Day")
        case .week: return Lang.t("Week")
        case .month: return Lang.t("Month")
        case .committee: return Lang.t("Committee")
        case .all: return Lang.t("All")
        }
    }
    /// How many leaves back the same leaf a year ago lies; a committee and everything have none.
    var yearBack: Int? {
        switch self {
        case .day: return -364
        case .week: return -52
        case .month: return -12
        case .committee, .all: return nil
        }
    }
    /// The page of stops that goes with it (a committee shows them all).
    var stopsRange: StatsRange {
        switch self {
        case .day: return .today
        case .week: return .week
        case .month: return .month
        case .committee, .all: return .all
        }
    }
}

/// One leaf held against another: the one before it, or the same one a year ago.
struct StatsAgainst: Equatable {
    enum Kind { case before, yearAgo }
    let kind: Kind
    /// Seconds studied in this leaf more than in the other one (less when below zero).
    let difference: Double

    func text(_ leaf: StatsKind) -> String {
        let d = Fmt.duration(abs(difference)), more = difference > 0, same = abs(difference) < 60
        if kind == .yearAgo { return same ? Lang.t("As much as a year ago") : Lang.f(more ? "%@ more than a year ago" : "%@ less than a year ago", d) }
        switch leaf {
        case .day: return same ? Lang.t("As much as the day before") : Lang.f(more ? "%@ more than the day before" : "%@ less than the day before", d)
        case .week: return same ? Lang.t("As much as the week before") : Lang.f(more ? "%@ more than the week before" : "%@ less than the week before", d)
        default: return same ? Lang.t("As much as the month before") : Lang.f(more ? "%@ more than the month before" : "%@ less than the month before", d)
        }
    }
}

/// One day of a leaf and what was studied on it.
struct StatsDay: Identifiable {
    let day: Date
    let sessions: [StudySession]
    var id: Date { day }
}

/// The four numbers of a leaf.
struct StatsFigures: Equatable {
    var seconds: Double = 0
    var slides = 0
    var sessions = 0
    var longest: Double = 0
    /// Days of the leaf with at least a minute of study.
    var studyDays = 0
    var best: Date? = nil
    var bestSeconds: Double = 0
    var perStudyDay: Double? { studyDays > 0 ? seconds / Double(studyDays) : nil }
}

/// The rules of the Statistics page. They only read the sessions and take the time as an argument,
/// so the same sessions give the same numbers here and on the laptop (`windows/src/ui/stats.jsx`).
enum StatsMath {
    /// A time belongs to a leaf from its first moment up to, not including, the next leaf.
    static func inside(_ r: DateInterval, _ d: Date) -> Bool { d >= r.start && d < r.end }

    /// The leaf that lies `k` steps from now; a committee and everything are no stretch of time.
    static func leaf(_ kind: StatsKind, now: Date, k: Int, calendar: Calendar) -> DateInterval? {
        let today = calendar.startOfDay(for: now)
        switch kind {
        case .day:
            return calendar.date(byAdding: .day, value: k, to: today).flatMap { calendar.dateInterval(of: .day, for: $0) }
        case .week:
            return calendar.date(byAdding: .day, value: 7 * k, to: today).flatMap { calendar.dateInterval(of: .weekOfYear, for: $0) }
        case .month:
            guard let m = calendar.dateInterval(of: .month, for: now) else { return nil }
            return calendar.date(byAdding: .month, value: k, to: m.start).flatMap { calendar.dateInterval(of: .month, for: $0) }
        case .committee, .all:
            return nil
        }
    }

    /// The committees in their order in time: by the exam, or else by the first session for it.
    static func inOrder(_ committees: [Committee], sessions: [StudySession]) -> [Committee] {
        var first: [UUID: Date] = [:]
        for s in sessions { if let c = s.committeeID, first[c].map({ s.startedAt < $0 }) ?? true { first[c] = s.startedAt } }
        func when(_ c: Committee) -> Date { c.examDate ?? first[c.id] ?? .distantFuture }
        return committees.enumerated().sorted { (when($0.element), $0.offset) < (when($1.element), $1.offset) }.map(\.element)
    }

    /// Which committee `k` steps from the current one is shown; the first when none is current.
    static func committeeAt(_ order: [Committee], current: UUID?, k: Int) -> Int? {
        guard !order.isEmpty else { return nil }
        let here = order.firstIndex { $0.id == current } ?? 0
        return min(order.count - 1, max(0, here + k))
    }

    /// The sessions of a leaf: those that began in it, or those studied for the committee.
    static func sessions(_ all: [StudySession], kind: StatsKind, range: DateInterval?, committee: UUID?, subject: UUID? = nil) -> [StudySession] {
        all.filter { s in
            guard subject == nil || s.subjectID == subject else { return false }
            if kind == .committee { return committee != nil && s.committeeID == committee }
            return range.map { inside($0, s.startedAt) } ?? true
        }
    }

    /// Seconds a day, each session on the day it began: how a committee counts its days.
    static func days(of l: [StudySession], calendar: Calendar) -> [Date: Double] {
        var m: [Date: Double] = [:]
        for s in l { m[calendar.startOfDay(for: s.startedAt), default: 0] += s.activeSeconds }
        return m
    }

    /// The numbers of a leaf. `days` is the time of each day; only the days inside `range` count (all of them without one).
    static func figures(_ l: [StudySession], days: [Date: Double], range: DateInterval?) -> StatsFigures {
        var f = StatsFigures()
        f.seconds = l.reduce(0) { $0 + $1.activeSeconds }
        f.slides = l.reduce(0) { $0 + $1.slides }
        f.sessions = l.count
        f.longest = l.map(\.activeSeconds).max() ?? 0
        let mine = days.filter { d in range.map { inside($0, d.key) } ?? true }
        f.studyDays = mine.filter { $0.value >= 60 }.count
        // the longest day; of two as long, the earlier
        if let b = mine.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }) { f.best = b.key; f.bestSeconds = b.value }
        return f
    }

    /// This leaf against the one before and the same one a year ago. A leaf that is not over yet is held against
    /// the same stretch of the other one, up to this hour; a leaf with less than a minute is no measure.
    static func against(_ all: [StudySession], kind: StatsKind, now: Date, k: Int, seconds: Double, calendar: Calendar, subject: UUID? = nil) -> [StatsAgainst] {
        guard let back = kind.yearBack, let here = leaf(kind, now: now, k: k, calendar: calendar) else { return [] }
        func one(_ d: Int, _ which: StatsAgainst.Kind) -> StatsAgainst? {
            guard let x = leaf(kind, now: now, k: k + d, calendar: calendar) else { return nil }
            let end = k == 0 ? min(x.end, x.start.addingTimeInterval(now.timeIntervalSince(here.start))) : x.end
            let v = all.filter { (subject == nil || $0.subjectID == subject) && $0.startedAt >= x.start && $0.startedAt < end }.reduce(0) { $0 + $1.activeSeconds }
            return v < 60 ? nil : StatsAgainst(kind: which, difference: seconds - v)
        }
        return [one(-1, .before), one(back, .yearAgo)].compactMap { $0 }
    }

    /// The subjects of a leaf, the most studied first; of two as long, by name.
    static func totals(_ l: [StudySession], name: (StudySession) -> String, colorIndex: (UUID) -> Int) -> [SubjectTotal] {
        var map: [UUID: (String, Double, Int, Int)] = [:]
        for s in l {
            var t = map[s.subjectID] ?? (name(s), 0, 0, 0)
            t.1 += s.activeSeconds; t.2 += s.slides; t.3 += 1
            map[s.subjectID] = t
        }
        return map.map { SubjectTotal(id: $0.key, name: $0.value.0, colorIndex: colorIndex($0.key), seconds: $0.value.1, slides: $0.value.2, sessions: $0.value.3) }
            .sorted { $0.seconds > $1.seconds || ($0.seconds == $1.seconds && $0.name < $1.name) }
    }

    /// The days of a leaf with their sessions, the newest first, each day's sessions the latest first.
    static func byDay(_ l: [StudySession], calendar: Calendar) -> [StatsDay] {
        Dictionary(grouping: l) { calendar.startOfDay(for: $0.startedAt) }
            .map { StatsDay(day: $0.key, sessions: $0.value.sorted { $0.startedAt > $1.startedAt }) }
            .sorted { $0.day > $1.day }
    }

    /// What the leaf is called above its numbers.
    static func name(_ kind: StatsKind, range: DateInterval?, committee: Committee?, first: Date, calendar: Calendar) -> String {
        switch kind {
        case .day: return range.map { Heat.formatter("EEEEdMMMM").string(from: $0.start) } ?? "–"
        case .week:
            guard let r = range, let last = calendar.date(byAdding: .day, value: -1, to: r.end) else { return "–" }
            return [Heat.formatter("dMMM").string(from: r.start), Heat.formatter("dMMM").string(from: last)].joined(separator: " – ")
        case .month: return range.map { Heat.formatter("MMMMyyyy").string(from: $0.start) } ?? "–"
        case .committee: return committee?.name ?? "–"
        case .all: return Lang.f("Since %@", Heat.formatter("dMMMMyyyy").string(from: first))
        }
    }
}

/// The name of the leaf between the arrows that turn it, and the way back to now.
struct StatsTurn: View {
    let name: String
    let turns: Bool
    let back: Bool
    let on: Bool
    let away: Bool
    let move: (Int) -> Void
    let home: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            if turns {
                Button { move(-1) } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }
                    .disabled(!back)
                    .accessibilityLabel(Text("Before"))
                    .accessibilityIdentifier("rangeBefore")
            }
            Text(verbatim: name)
                .font(.headline.monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityIdentifier("rangeName")
            if turns {
                Button { move(1) } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 44) }
                    .disabled(!on)
                    .accessibilityLabel(Text("After"))
                    .accessibilityIdentifier("rangeAfter")
            }
            Spacer(minLength: 8)
            if away {
                Button("Back to now", action: home).accessibilityIdentifier("rangeNow")
            }
        }
        .buttonStyle(.borderless)
        .frame(minHeight: 44)
    }
}

/// One day of the leaf: its time in the line, its sessions inside when it is open.
struct StatsDayFold: View {
    @EnvironmentObject private var store: Store
    let day: Date
    let sessions: [StudySession]
    @Binding var open: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            ForEach(sessions) { s in
                NavigationLink { SessionDetailView(sessionID: s.id) } label: {
                    SessionRow(session: s, colorIndex: store.colorIndex(for: s.subjectID), noteCount: store.notes(for: s.id).count)
                }
            }
        } label: {
            HStack {
                Text(verbatim: Heat.formatter("EEEEdMMMM").string(from: day))
                Spacer(minLength: 8)
                Text(Fmt.duration(sessions.reduce(0) { $0 + $1.activeSeconds })).monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
        }
        .accessibilityIdentifier("statsDay-\(Int(day.timeIntervalSince1970))")
    }
}
