import AppIntents
import SwiftUI

// What the widgets look like. Every face is drawn from one moment, so the tests can draw it as well.

// MARK: Pieces

private let coffeeInk = Color(red: 0.74, green: 0.47, blue: 0.27)
private let wonInk = Color(red: 0.20, green: 0.70, blue: 0.42)

private extension Font {
    static func big(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
}

/// One of the app's little pictures, in the style chosen in the app.
struct WidgetArt: View {
    let name: String
    let m: WidgetMoment
    var size: CGFloat
    var body: some View {
        let pixel = m.data?.pixel ?? false
        Group {
            if let i = ArtFiles.small(name, pixel: pixel, points: size) {
                Image(uiImage: i).resizable().interpolation(pixel && i.size.width < size * 2 ? .none : .high).scaledToFit()
            } else {
                Image(systemName: "star.fill").resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A painting to the edges, darkened where the words stand.
struct WidgetPainting: View {
    let name: String
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.12, green: 0.17, blue: 0.29), Color(red: 0.04, green: 0.05, blue: 0.10)], startPoint: .top, endPoint: .bottom)
            if let i = ArtFiles.road(name) {
                GeometryReader { g in
                    Image(uiImage: i).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                }
            }
            LinearGradient(colors: [.black.opacity(0.30), .black.opacity(0.16), .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
        }
    }
}

private struct ShareRing: View {
    let share: Double
    let color: Color
    var width: CGFloat = 8
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: width)
            Circle().trim(from: 0, to: min(1, max(0, share))).stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .padding(width / 2)
    }
}

private struct ShareBar: View {
    let share: Double
    let color: Color
    var height: CGFloat = 5
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.18))
                Capsule().fill(color).frame(width: max(share > 0 ? height : 0, g.size.width * min(1, max(0, share))))
            }
        }
        .frame(height: height)
    }
}

/// The clock of the session that is on. It moves by itself.
private struct RunningClock: View {
    let r: WidgetBridge.Running
    let now: Date
    var size: CGFloat
    var body: some View {
        Group {
            if r.paused {
                Text(verbatim: stands)
            } else if let end = r.end {
                Text(timerInterval: cardSpan(min(r.start, now), end), countsDown: true)
            } else {
                Text(timerInterval: cardSpan(r.start, r.start.addingTimeInterval(24 * 3600)), countsDown: false)
            }
        }
        .font(.big(size).monospacedDigit())
        .lineLimit(1).minimumScaleFactor(0.5)
        .multilineTextAlignment(.leading)
    }
    private var stands: String {
        let s = max(0, Int(r.stands.rounded()))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}

private func state(_ r: WidgetBridge.Running, _ m: WidgetMoment) -> String {
    m.t(r.paused ? "Paused" : r.mode == "rest" ? "Break" : "Studying")
}

/// Before the app has told the widget anything.
struct WidgetHello: View {
    let m: WidgetMoment
    var body: some View {
        VStack(spacing: 8) {
            WidgetArt(name: "books", m: m, size: 44)
            Text(verbatim: m.t("Open Trace once")).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: Start

extension BeginKind {
    var symbol: String {
        switch self {
        case .pomodoro: return "timer"
        case .countdown: return "hourglass"
        case .lecture: return "book.fill"
        case .prayer: return "moon.stars.fill"
        case .journey: return "map.fill"
        case .stopwatch: return "stopwatch.fill"
        }
    }
    func title(_ m: WidgetMoment) -> String {
        switch self {
        case .pomodoro: return m.t("Pomodoro")
        case .countdown: return m.t("Countdown")
        case .lecture: return m.t("Next lecture")
        case .prayer: return m.call.map { m.f("Until %@", $0.name) } ?? m.t("Next prayer")
        case .journey: return m.data?.journey?.name ?? m.t("A long journey")
        case .stopwatch: return m.t("Stopwatch")
        }
    }
    /// The large word beneath it.
    func large(_ m: WidgetMoment, minutes: Int) -> String {
        switch self {
        case .pomodoro, .countdown: return m.clock(minutes)
        case .lecture: return m.lecture.map { $0.name.replacingOccurrences(of: #"\.(pdf|pptx?|key)$"#, with: "", options: [.regularExpression, .caseInsensitive]) } ?? m.t("Nothing is waiting")
        case .prayer: return m.call.map { m.hour($0.at) } ?? "–"
        case .journey: return m.data?.journey.map { m.f("Stage %@ of %@", "\($0.stage)", "\($0.of)") } ?? m.t("Start")
        case .stopwatch: return "0:00"
        }
    }
    func painting(_ m: WidgetMoment) -> String {
        switch self {
        case .pomodoro, .journey: return m.data?.journey?.picture ?? "alps"
        case .countdown: return "fjord"
        case .lecture: return "terraces"
        case .prayer: return "dunes"
        case .stopwatch: return "coast"
        }
    }
}

/// One thing to begin, on its painting. While a session is on it shows the clock, and a touch goes back to it.
struct StartSmallFace: View {
    let m: WidgetMoment
    var kind: BeginKind = .pomodoro
    var minutes = 90
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: m.running == nil ? kind.symbol : "circle.fill").font(.system(size: m.running == nil ? 15 : 9, weight: .bold))
                    .foregroundStyle(m.running.map { Color(card: $0.colorHex) } ?? .white)
                    .frame(width: 32, height: 32).background(.black.opacity(0.32), in: Circle())
                Spacer(minLength: 0)
                if m.running == nil {
                    Image(systemName: "play.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
                        .frame(width: 34, height: 34).background(.white, in: Circle())
                }
            }
            Spacer(minLength: 0)
            if let r = m.running {
                Text(verbatim: r.title).font(.footnote.weight(.semibold)).lineLimit(1)
                RunningClock(r: r, now: m.now, size: 32)
                Text(verbatim: r.place.isEmpty ? state(r, m) : r.place).font(.caption2.weight(.medium)).opacity(0.8).lineLimit(1)
            } else {
                Text(verbatim: kind.title(m)).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(verbatim: kind.large(m, minutes: minutes)).font(.big(kind == .lecture || kind == .journey ? 19 : 36)).lineLimit(2).minimumScaleFactor(0.6)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct GlassTile: View {
    let symbol: String
    let title: String
    let large: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                Text(verbatim: title).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .opacity(0.9)
            Spacer(minLength: 1)
            // a number is large; a name is read, on two lines when it is long
            Text(verbatim: large).font(.big(large.count > 11 ? 12.5 : 17)).lineLimit(large.count > 11 ? 2 : 1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.black.opacity(0.34), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.7))
    }
}

private struct CupTile: View {
    let m: WidgetMoment
    var body: some View {
        let tile = GlassTile(symbol: "cup.and.saucer.fill", title: m.t("Coffee"), large: "\(m.data?.coffeeToday ?? 0)  +")
        if m.shared { Button(intent: AddCoffeeIntent()) { tile }.buttonStyle(.plain) } else { Link(destination: WidgetBridge.link("coffee")) { tile } }
    }
}

/// Today on one side, four things to begin on the other.
struct StartWideFace: View {
    let m: WidgetMoment
    var minutes = 90
    var body: some View {
        HStack(spacing: 14) {
            if let r = m.running { on(r) } else { today }
            VStack(spacing: 8) {
                if let r = m.running {
                    Button(intent: CardPauseIntent()) {
                        GlassTile(symbol: r.paused || r.mode == "rest" ? "play.fill" : "pause.fill", title: state(r, m), large: m.t(r.paused || r.mode == "rest" ? "Go on" : "Pause"))
                    }
                    .buttonStyle(.plain)
                    CupTile(m: m)
                } else {
                    HStack(spacing: 8) { tile(.pomodoro); tile(m.lecture == nil ? .journey : .lecture) }
                    HStack(spacing: 8) { tile(m.call == nil ? .countdown : .prayer); CupTile(m: m) }
                }
            }
            .frame(maxWidth: m.running == nil ? .infinity : 130)
        }
        .foregroundStyle(.white)
    }

    private func tile(_ k: BeginKind) -> some View {
        Link(destination: k.url(minutes: k == .countdown ? 60 : minutes)) { GlassTile(symbol: k.symbol, title: k.title(m), large: k.large(m, minutes: k == .countdown ? 60 : minutes)) }
    }

    private var today: some View {
        let done = m.data?.todaySeconds ?? 0, goal = m.data?.goalSeconds ?? 0
        return VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: m.t("Today")).font(.caption.weight(.semibold)).opacity(0.85)
            Text(verbatim: m.time(done)).font(.big(25)).lineLimit(1).minimumScaleFactor(0.6)
            if goal > 0 {
                Text(verbatim: m.f("of %@", m.time(goal))).font(.caption2.weight(.medium)).opacity(0.8)
                ShareBar(share: done / goal, color: .white).padding(.top, 3)
            }
            Spacer(minLength: 0)
            if let s = m.data?.streak, s > 0 {
                HStack(spacing: 5) {
                    WidgetArt(name: "flame", m: m, size: 20)
                    Text(verbatim: "\(s)").font(.big(15))
                }
            }
        }
        .frame(width: 92, alignment: .leading)
    }

    private func on(_ r: WidgetBridge.Running) -> some View {
        Link(destination: WidgetBridge.link("session")) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle().fill(Color(card: r.colorHex)).frame(width: 9, height: 9)
                    Text(verbatim: r.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                RunningClock(r: r, now: m.now, size: 44)
                Spacer(minLength: 0)
                Text(verbatim: r.place.isEmpty ? state(r, m) : r.place).font(.caption.weight(.medium)).opacity(0.85).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

// MARK: The day's challenges

private struct QuestLine: View {
    let q: WidgetBridge.Quest
    let m: WidgetMoment
    var body: some View {
        HStack(spacing: 10) {
            WidgetArt(name: q.image, m: m, size: 26).saturation(q.done ? 1 : 0.85)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(verbatim: q.title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).strikethrough(q.done, color: .secondary)
                    Spacer(minLength: 4)
                    if q.done { Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(wonInk) }
                    else { Text(verbatim: q.standing).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1) }
                }
                ShareBar(share: q.done ? 1 : q.share, color: q.done ? wonInk : Color(card: m.data?.accentHex ?? "#5B6BF2"), height: 4)
            }
        }
    }
}

struct LessonLine: View {
    let lesson: WidgetBridge.Lesson
    let m: WidgetMoment
    var body: some View {
        let row = HStack(spacing: 8) {
            Image(systemName: lesson.done ? "checkmark.circle.fill" : "circle").font(.system(size: 17))
                .foregroundStyle(lesson.done ? wonInk : Color(card: lesson.colorHex))
            Text(verbatim: lesson.name).font(.footnote.weight(.medium)).strikethrough(lesson.done, color: .secondary).lineLimit(1)
            Spacer(minLength: 0)
            Text(verbatim: lesson.subject).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .contentShape(Rectangle())
        if m.shared { Button(intent: ToggleLessonIntent(lessonID: lesson.id)) { row }.buttonStyle(.plain) }
        else { Link(destination: WidgetBridge.link("lesson/\(lesson.id)")) { row } }
    }
}

private struct QuestHead: View {
    let m: WidgetMoment
    var body: some View {
        let l = m.data?.quests ?? []
        HStack {
            Text(verbatim: m.t("Today's challenges")).font(.subheadline.weight(.bold)).lineLimit(1)
            Spacer(minLength: 4)
            if !l.isEmpty { Text(verbatim: m.f("%@ of %@", "\(l.filter(\.done).count)", "\(l.count)")).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary) }
        }
    }
}

struct ChallengeFace: View {
    enum Room { case small, medium, large }
    let m: WidgetMoment
    var room = Room.medium
    var body: some View {
        let l = m.data?.quests ?? [], won = l.filter(\.done).count, next = l.first { !$0.done }
        if m.data == nil {
            WidgetHello(m: m)
        } else if room == .small {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    ShareRing(share: l.isEmpty ? 0 : Double(won) / Double(l.count), color: wonInk, width: 7)
                    if !l.isEmpty, next == nil { WidgetArt(name: "crown", m: m, size: 30) } else { Text(verbatim: "\(won)/\(l.count)").font(.big(17)) }
                }
                .frame(width: 66, height: 66)
                Spacer(minLength: 0)
                Text(verbatim: next?.title ?? m.t(l.isEmpty ? "Today's challenges" : "All of them won")).font(.footnote.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.85)
                if let next, !next.standing.isEmpty { Text(verbatim: next.standing).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            let lessons = Array((m.data?.lessons ?? []).prefix(room == .large ? 4 : 0))
            VStack(alignment: .leading, spacing: room == .large ? 11 : 8) {
                QuestHead(m: m)
                // what is still open comes first
                ForEach((l.filter { !$0.done } + l.filter(\.done)).prefix(room == .large ? 5 : 3)) { QuestLine(q: $0, m: m) }
                if l.isEmpty { Text(verbatim: m.t("The day is yours.")).font(.footnote).foregroundStyle(.secondary) }
                if !lessons.isEmpty {
                    Divider()
                    ForEach(lessons) { LessonLine(lesson: $0, m: m) }
                }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: Coffee

/// The whole of it is one button. Seven cups stand for the last seven days.
struct CoffeeFace: View {
    let m: WidgetMoment
    var body: some View {
        let n = m.data?.coffeeToday ?? 0
        let face = VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                WidgetArt(name: "coffee", m: m, size: 46)
                Spacer(minLength: 0)
                Image(systemName: "plus").font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 32, height: 32).background(coffeeInk, in: Circle())
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\(n)").font(.big(38)).contentTransition(.numericText(value: Double(n)))
                Text(verbatim: m.t("Today's coffee")).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            week
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        if m.shared { Button(intent: AddCoffeeIntent()) { face }.buttonStyle(.plain) } else { face }
    }

    private var week: some View {
        let l = m.data?.cups ?? [], top = Double(max(3, l.max() ?? 0))
        return HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                Capsule().fill(coffeeInk.opacity(c == 0 ? 0.18 : i == l.count - 1 ? 1 : 0.55)).frame(height: c == 0 ? 4 : max(4, 18 * Double(c) / top))
            }
        }
        .frame(height: 18, alignment: .bottom)
    }
}

/// The same with a second button, for a cup too many.
struct CoffeeWideFace: View {
    let m: WidgetMoment
    var body: some View {
        HStack(spacing: 18) {
            CoffeeFace(m: m)
            VStack(spacing: 8) {
                Text(verbatim: m.data?.lastCup.flatMap { Calendar.current.isDate($0, inSameDayAs: m.now) ? m.f("Last one at %@", m.hour($0)) : nil } ?? m.t("Tap for a cup"))
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Spacer(minLength: 0)
                if m.shared, (m.data?.coffeeToday ?? 0) > 0 {
                    Button(intent: LessCoffeeIntent()) {
                        Label { Text(verbatim: m.t("One less")) } icon: { Image(systemName: "minus") }
                            .font(.caption.weight(.semibold)).foregroundStyle(coffeeInk)
                            .frame(maxWidth: .infinity, minHeight: 38).background(coffeeInk.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: 118)
        }
    }
}

// MARK: Exam and prayer

struct ExamFace: View {
    let m: WidgetMoment
    var body: some View {
        if m.data == nil {
            WidgetHello(m: m)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    WidgetArt(name: "exam", m: m, size: 30)
                    Text(verbatim: m.data?.committee ?? m.t("Exam")).font(.footnote.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                if let n = m.examIn, n > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "\(n)").font(.big(46)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(verbatim: m.days(n)).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    }
                } else {
                    Text(verbatim: m.t(m.examIn == 0 ? "The exam is today" : "No exam date yet")).font(.subheadline.weight(.bold))
                }
                if let all = m.data?.lecturesAll, all > 0 {
                    let done = m.data?.lecturesDone ?? 0
                    Text(verbatim: m.f("%@ of %@ lectures", "\(done)", "\(all)")).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    ShareBar(share: Double(done) / Double(all), color: Color(card: m.data?.accentHex ?? "#5B6BF2")).padding(.top, 3)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

/// A calm evening sky behind the next call.
struct PrayerSky: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.09, green: 0.13, blue: 0.30), Color(red: 0.20, green: 0.24, blue: 0.45), Color(red: 0.55, green: 0.42, blue: 0.46)], startPoint: .top, endPoint: .bottom)
    }
}

/// A touch studies until then.
struct PrayerFace: View {
    let m: WidgetMoment
    var body: some View {
        if let c = m.call {
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Image(systemName: "moon.stars.fill").font(.system(size: 17, weight: .semibold))
                    Spacer(minLength: 0)
                    Text(verbatim: m.hour(c.at)).font(.footnote.weight(.semibold).monospacedDigit()).opacity(0.85)
                }
                Spacer(minLength: 0)
                Text(verbatim: c.name).font(.big(22)).lineLimit(1).minimumScaleFactor(0.7)
                Text(timerInterval: cardSpan(m.now, c.at), countsDown: true).font(.big(20).monospacedDigit()).opacity(0.9).lineLimit(1).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                Text(verbatim: m.t("Study until then")).font(.caption2.weight(.semibold)).opacity(0.8).padding(.top, 2)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else if m.data != nil {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "moon.stars.fill").font(.system(size: 17, weight: .semibold))
                Spacer(minLength: 0)
                Text(verbatim: m.t("Prayer times are off in the settings")).font(.footnote.weight(.semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            WidgetHello(m: m).foregroundStyle(.white)
        }
    }
}

// MARK: The heatmap

struct HeatGrid: View {
    let levels: [Int]
    let color: Color
    var weeks = 18
    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 2.5
            let cell = max(1, min((geo.size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks), (geo.size.height - gap * 6) / 7))
            let start = max(0, levels.count / 7 - weeks)
            HStack(alignment: .top, spacing: gap) {
                ForEach(0..<weeks, id: \.self) { w in
                    VStack(spacing: gap) {
                        ForEach(0..<7, id: \.self) { d in
                            let i = (start + w) * 7 + d, l = i < levels.count ? levels[i] : -1
                            RoundedRectangle(cornerRadius: cell * 0.28, style: .continuous).fill(fill(l)).frame(width: cell, height: cell)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func fill(_ l: Int) -> Color { l < 0 ? .clear : l == 0 ? Color.primary.opacity(0.08) : color.opacity([0, 0.3, 0.5, 0.75, 1][min(4, l)]) }
}

struct HeatFace: View {
    let m: WidgetMoment
    var weeks = 18
    var body: some View {
        if let d = m.data {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    Text(verbatim: m.t(weeks < 10 ? "in a row" : "Heatmap")).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    WidgetArt(name: d.streak >= 7 ? "cat" : "flame", m: m, size: 20).saturation(d.streak > 0 ? 1 : 0)
                    Text(verbatim: "\(d.streak)").font(.big(15))
                }
                HeatGrid(levels: d.heat, color: Color(card: d.heatHex), weeks: weeks).environment(\.layoutDirection, .leftToRight)
            }
        } else {
            WidgetHello(m: m)
        }
    }
}

// MARK: Today

struct TodayHead: View {
    let m: WidgetMoment
    var ring: CGFloat = 62
    var body: some View {
        let done = m.data?.todaySeconds ?? 0, goal = max(1, m.data?.goalSeconds ?? 1), tint = Color(card: m.data?.heatHex ?? "#2EA043")
        HStack(spacing: 12) {
            ZStack {
                ShareRing(share: done / goal, color: tint, width: ring * 0.12)
                Text(verbatim: "\(Int(min(9.99, done / goal) * 100))%").font(.big(ring * 0.24)).minimumScaleFactor(0.7).lineLimit(1).padding(ring * 0.16)
            }
            .frame(width: ring, height: ring)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: m.t("Today")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(verbatim: m.time(done)).font(.big(ring * 0.38)).lineLimit(1).minimumScaleFactor(0.6)
                Text(verbatim: done >= goal ? m.t("Goal reached") : m.f("To the goal: %@", m.time(goal - done))).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
    }
}

private struct CupButton: View {
    let m: WidgetMoment
    var body: some View {
        let label = HStack(spacing: 5) {
            WidgetArt(name: "coffee", m: m, size: 26)
            Text(verbatim: "\(m.data?.coffeeToday ?? 0)").font(.big(17))
            Image(systemName: "plus").font(.system(size: 10, weight: .heavy)).foregroundStyle(coffeeInk)
        }
        .padding(.horizontal, 10).padding(.vertical, 6).background(coffeeInk.opacity(0.13), in: Capsule())
        if m.shared { Button(intent: AddCoffeeIntent()) { label }.buttonStyle(.plain) } else { Link(destination: WidgetBridge.link("coffee")) { label } }
    }
}

private struct BeginButton: View {
    let m: WidgetMoment
    var kind = BeginKind.pomodoro
    var minutes = 90
    var body: some View {
        let accent = Color(card: m.data?.accentHex ?? "#5B6BF2")
        Link(destination: m.running == nil ? kind.url(minutes: minutes) : WidgetBridge.link("session")) {
            HStack(spacing: 7) {
                Image(systemName: m.running == nil ? kind.symbol : "arrow.uturn.forward").font(.system(size: 13, weight: .bold))
                if let r = m.running { RunningClock(r: r, now: m.now, size: 16).frame(maxWidth: 74) }
                else { Text(verbatim: "\(kind.title(m)) \(kind == .pomodoro || kind == .countdown ? kind.large(m, minutes: minutes) : "")").font(.footnote.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 36).background(accent, in: Capsule())
        }
    }
}

struct TodayFace: View {
    enum Room { case medium, large, huge }
    let m: WidgetMoment
    var room = Room.medium
    var body: some View {
        if let d = m.data {
            switch room {
            case .medium:
                VStack(spacing: 10) {
                    HStack { TodayHead(m: m); Spacer(minLength: 4); CupButton(m: m) }
                    HStack(spacing: 8) { BeginButton(m: m); if m.running == nil { BeginButton(m: m, kind: m.lecture == nil ? .stopwatch : .lecture) } }
                }
            case .large:
                VStack(alignment: .leading, spacing: 11) {
                    HStack { TodayHead(m: m); Spacer(minLength: 4); CupButton(m: m) }
                    BeginButton(m: m)
                    Divider()
                    if d.lessons.isEmpty { ForEach((d.quests ?? []).prefix(4)) { QuestLine(q: $0, m: m) } } else { ForEach(d.lessons.prefix(4)) { LessonLine(lesson: $0, m: m) } }
                    Spacer(minLength: 0)
                    HeatGrid(levels: d.heat, color: Color(card: d.heatHex)).environment(\.layoutDirection, .leftToRight).frame(height: 84)
                }
            case .huge:
                HStack(alignment: .top, spacing: 26) {
                    VStack(alignment: .leading, spacing: 13) {
                        TodayHead(m: m, ring: 84)
                        HStack(spacing: 8) { BeginButton(m: m); CupButton(m: m) }
                        if m.running == nil { HStack(spacing: 8) { BeginButton(m: m, kind: .journey); BeginButton(m: m, kind: m.call == nil ? .countdown : .prayer, minutes: 60) } }
                        Spacer(minLength: 0)
                        HeatGrid(levels: d.heat, color: Color(card: d.heatHex)).environment(\.layoutDirection, .leftToRight).frame(height: 104)
                    }
                    .frame(maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 11) {
                        QuestHead(m: m)
                        ForEach((d.quests ?? []).prefix(4)) { QuestLine(q: $0, m: m) }
                        Divider()
                        ForEach(d.lessons.prefix(4)) { LessonLine(lesson: $0, m: m) }
                        Spacer(minLength: 0)
                        if let n = m.examIn, n > 0 {
                            HStack(spacing: 8) {
                                WidgetArt(name: "exam", m: m, size: 24)
                                Text(verbatim: d.committee ?? m.t("Exam")).font(.footnote.weight(.semibold)).lineLimit(1)
                                Spacer(minLength: 0)
                                Text(verbatim: "\(n) \(m.days(n))").font(.footnote.weight(.bold).monospacedDigit())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        } else {
            WidgetHello(m: m)
        }
    }
}

extension WidgetBridge {
    static func link(_ to: String) -> URL { URL(string: "\(scheme)://\(to)") ?? URL(fileURLWithPath: "/") }
}
