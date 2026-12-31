import AppIntents
import SwiftUI
import WidgetKit

// MARK: Data

struct StudyEntry: TimelineEntry {
    let date: Date
    let m: WidgetMoment
    var kind = BeginKind.pomodoro
    var minutes = 90
}

/// The moments at which something on a widget changes by itself: a round ends, a call to prayer passes, a day is over.
private enum Moments {
    static func now(_ date: Date = Date(), preview: Bool = false) -> StudyEntry {
        if preview { return StudyEntry(date: date, m: WidgetMoment(data: .preview(date), shared: true, now: date)) }
        return entry(WidgetBridge.readSnapshot(), at: date)
    }

    private static func entry(_ data: WidgetBridge.Snapshot?, at date: Date) -> StudyEntry {
        let d = data.map { $0.coffeeDay == WidgetBridge.dayStamp(date) ? $0 : $0.nextDay(date) }
        return StudyEntry(date: date, m: WidgetMoment(data: d, shared: WidgetBridge.isAvailable, now: date))
    }

    static func ahead(_ from: Date = Date()) -> Timeline<StudyEntry> {
        let data = WidgetBridge.readSnapshot(), midnight = Calendar.current.startOfDay(for: from.addingTimeInterval(86400))
        var at: Set<Date> = [from, midnight]
        for c in data?.calls ?? [] where c.at > from && c.at < from.addingTimeInterval(86400) { at.insert(c.at.addingTimeInterval(1)) }
        if let r = data?.running, !r.paused, let end = r.end {
            for t in [end, end.addingTimeInterval(r.next)] where t > from { at.insert(t.addingTimeInterval(0.5)) }
        }
        let l = at.sorted().map { entry(data, at: $0) }
        return Timeline(entries: l, policy: .after(min(from.addingTimeInterval(30 * 60), midnight.addingTimeInterval(1))))
    }
}

struct StudyProvider: TimelineProvider {
    func placeholder(in context: Context) -> StudyEntry { Moments.now(preview: true) }
    func getSnapshot(in context: Context, completion: @escaping (StudyEntry) -> Void) { completion(Moments.now(preview: context.isPreview)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StudyEntry>) -> Void) { completion(Moments.ahead()) }
}

/// What the small start widget begins: he chooses it with a long touch.
struct StartChoice: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Start studying"
    static let description = IntentDescription("One touch, and it begins.")
    @Parameter(title: "What begins", default: .pomodoro) var kind: BeginKind
    @Parameter(title: "Minutes", default: 90, inclusiveRange: (5, 180)) var minutes: Int
    init() {}
}

struct StartProvider: AppIntentTimelineProvider {
    private func chosen(_ e: StudyEntry, _ c: StartChoice) -> StudyEntry { StudyEntry(date: e.date, m: e.m, kind: c.kind, minutes: c.minutes) }
    func placeholder(in context: Context) -> StudyEntry { Moments.now(preview: true) }
    func snapshot(for c: StartChoice, in context: Context) async -> StudyEntry { chosen(Moments.now(preview: context.isPreview), c) }
    func timeline(for c: StartChoice, in context: Context) async -> Timeline<StudyEntry> {
        let t = Moments.ahead()
        return Timeline(entries: t.entries.map { chosen($0, c) }, policy: t.policy)
    }
}

extension WidgetBridge.Snapshot {
    /// What the gallery shows: nothing of his.
    static func preview(_ now: Date) -> Self {
        var s = Self()
        s.arabic = Locale.preferredLanguages.first?.hasPrefix("ar") ?? false
        let ar = s.arabic == true
        s.coffeeDay = WidgetBridge.dayStamp(now)
        s.todaySeconds = 3.5 * 3600; s.streak = 12; s.coffeeToday = 2; s.weekSeconds = 18 * 3600
        s.heat = (0..<126).map { [0, 1, 2, 3, 4, 2, 3][$0 % 7] }
        s.lessons = [.init(id: "1", name: "Renal.pdf", subject: "Physiology", colorHex: "#38AD57", done: false), .init(id: "2", name: "Neoplasia I.pdf", subject: "Pathology", colorHex: "#F27059", done: true)]
        s.quests = [.init(id: "a", title: ar ? "ذاكر 6 س" : "Study 6 hours", standing: ar ? "3 س 30 د من 6 س" : "3h 30m of 6h", share: 0.58, image: "hourglass"),
                    .init(id: "b", title: ar ? "ذاكر 40 سلايد" : "Study 40 slides", standing: "24 / 40", share: 0.6, image: "notebook"),
                    .init(id: "c", title: ar ? "عداد كامل ساعة" : "One countdown of 1h", share: 1, done: true, image: "bell")]
        s.committee = ar ? "لجنة" : "Committee"; s.examAt = now.addingTimeInterval(12 * 86400); s.lecturesDone = 18; s.lecturesAll = 42
        s.cups = [1, 2, 0, 3, 2, 1, 2]
        s.journey = .init(name: ar ? "طريق الحرير" : "The Silk Road", stage: 3, of: 6, picture: "silk3")
        s.calls = [.init(name: ar ? "المغرب" : "Maghrib", at: now.addingTimeInterval(5400))]
        return s
    }
}

// MARK: The widgets

private struct Placed<Face: View, Back: View>: View {
    let entry: StudyEntry
    @ViewBuilder var face: Face
    @ViewBuilder var back: Back
    var body: some View {
        face
            .environment(\.layoutDirection, entry.m.arabic ? .rightToLeft : .leftToRight)
            .containerBackground(for: .widget) { back }
    }
}

private struct Paper: View { var body: some View { Color(uiColor: .secondarySystemGroupedBackground) } }

struct StartWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        let m = entry.m, to = m.running == nil ? entry.kind.url(minutes: entry.minutes) : WidgetBridge.link("session")
        switch family {
        case .accessoryCircular:
            Placed(entry: entry) {
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        Image(systemName: m.running == nil ? entry.kind.symbol : "arrow.uturn.forward").font(.system(size: 17, weight: .bold))
                        Text(verbatim: m.running == nil && (entry.kind == .pomodoro || entry.kind == .countdown) ? m.clock(entry.minutes) : m.t("Start")).font(.system(size: 12, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
            } back: { Color.clear }
            .widgetURL(to)
        case .systemMedium:
            Placed(entry: entry) { StartWideFace(m: m, minutes: entry.minutes) } back: { WidgetPainting(name: BeginKind.journey.painting(m)) }
                .widgetURL(m.running == nil ? WidgetBridge.link("home") : to)
        default:
            Placed(entry: entry) { StartSmallFace(m: m, kind: entry.kind, minutes: entry.minutes) } back: { WidgetPainting(name: entry.kind.painting(m)) }
                .widgetURL(to)
        }
    }
}

struct StartWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "SlidePaceStart", intent: StartChoice.self, provider: StartProvider()) { StartWidgetView(entry: $0) }
            .configurationDisplayName("Start studying")
            .description("One touch and a Pomodoro of an hour and a half begins. Hold it to choose something else.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

struct ChallengeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        Placed(entry: entry) { ChallengeFace(m: entry.m, room: family == .systemSmall ? .small : family == .systemLarge ? .large : .medium) } back: { Paper() }
            .widgetURL(WidgetBridge.link("home"))
    }
}

struct ChallengeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceChallenge", provider: StudyProvider()) { ChallengeWidgetView(entry: $0) }
            .configurationDisplayName("Today's challenges")
            .description("What there is to win today, and how far you are.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct CoffeeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        Placed(entry: entry) {
            if family == .systemMedium { CoffeeWideFace(m: entry.m) } else { CoffeeFace(m: entry.m) }
        } back: { Color("Cream") }
        // without the shared folder a touch opens the app, which writes it down
        .widgetURL(entry.m.shared ? nil : WidgetBridge.link("coffee"))
    }
}

struct CoffeeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceCoffee", provider: StudyProvider()) { CoffeeWidgetView(entry: $0) }
            .configurationDisplayName("Coffee")
            .description("Log a coffee with one tap.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        let m = entry.m
        switch family {
        case .accessoryRectangular:
            Placed(entry: entry) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: m.t("Today")).font(.caption.weight(.semibold))
                    Text(verbatim: m.time(m.data?.todaySeconds ?? 0)).font(.system(size: 20, weight: .bold, design: .rounded))
                    ProgressView(value: min(1, (m.data?.todaySeconds ?? 0) / max(1, m.data?.goalSeconds ?? 1)))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } back: { Color.clear }
        case .accessoryCircular:
            Placed(entry: entry) {
                Gauge(value: min(1, (m.data?.todaySeconds ?? 0) / max(1, m.data?.goalSeconds ?? 1))) { Image(systemName: "book.fill") } currentValueLabel: {
                    Text(verbatim: "\(Int((m.data?.todaySeconds ?? 0) / 3600))").font(.system(size: 17, weight: .bold, design: .rounded))
                }
                .gaugeStyle(.accessoryCircular)
            } back: { Color.clear }
        default:
            Placed(entry: entry) { TodayFace(m: m, room: family == .systemMedium ? .medium : family == .systemExtraLarge ? .huge : .large) } back: { Paper() }
                .widgetURL(WidgetBridge.link(m.running == nil ? "home" : "session"))
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceToday", provider: StudyProvider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("Today")
            .description("Today's hours, a button to begin, your coffee, the lectures and the heatmap.")
            .supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge, .accessoryRectangular, .accessoryCircular])
    }
}

struct ExamWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        let m = entry.m, n = m.examIn
        switch family {
        case .accessoryInline:
            Text(verbatim: n.map { $0 > 0 ? "\(m.t("Exam")): \($0) \(m.days($0))" : m.t("The exam is today") } ?? m.t("Exam")).containerBackground(for: .widget) { Color.clear }
        case .accessoryCircular:
            Placed(entry: entry) {
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: -1) {
                        Text(verbatim: n.map { "\(max(0, $0))" } ?? "–").font(.system(size: 22, weight: .bold, design: .rounded))
                        Text(verbatim: m.days(n ?? 0)).font(.system(size: 10, weight: .semibold))
                    }
                }
            } back: { Color.clear }
        default:
            Placed(entry: entry) { ExamFace(m: m) } back: { Paper() }
        }
    }
}

struct ExamWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceExam", provider: StudyProvider()) { ExamWidgetView(entry: $0) }
            .configurationDisplayName("Exam")
            .description("The days that are left, and the lectures behind you.")
            .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline])
    }
}

struct PrayerWidgetView: View {
    let entry: StudyEntry
    var body: some View {
        Placed(entry: entry) { PrayerFace(m: entry.m) } back: { PrayerSky() }
            .widgetURL(entry.m.running == nil ? BeginKind.prayer.url() : WidgetBridge.link("session"))
    }
}

struct PrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePacePrayer", provider: StudyProvider()) { PrayerWidgetView(entry: $0) }
            .configurationDisplayName("Next prayer")
            .description("How long it is until the next prayer. A touch studies until then.")
            .supportedFamilies([.systemSmall])
    }
}

struct HeatWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        Placed(entry: entry) { HeatFace(m: entry.m, weeks: family == .systemSmall ? 8 : 18) } back: { Paper() }
    }
}

struct HeatWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceHeat", provider: StudyProvider()) { HeatWidgetView(entry: $0) }
            .configurationDisplayName("Heatmap")
            .description("Your study heatmap and streak.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: Control Center, the Lock Screen's corners and the Action button (iPadOS 18)

@available(iOS 18.0, *)
struct StartControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "SlidePaceStartControl") {
            ControlWidgetButton(action: BeginStudyIntent(.pomodoro)) { Label("Pomodoro 1:30", systemImage: "timer") }
        }
        .displayName("Start a Pomodoro")
        .description("An hour and a half, at once.")
    }
}

@available(iOS 18.0, *)
struct CoffeeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "SlidePaceCoffeeControl") {
            ControlWidgetButton(action: AddCoffeeIntent()) { Label("Coffee", systemImage: "cup.and.saucer.fill") }
        }
        .displayName("Coffee")
        .description("Log a coffee with one tap.")
    }
}

@main
struct SlidePaceWidgets: WidgetBundle {
    var body: some Widget {
        StartWidget()
        ChallengeWidget()
        CoffeeWidget()
        TodayWidget()
        ExamWidget()
        PrayerWidget()
        HeatWidget()
        SessionCardWidget()
        if #available(iOS 18.0, *) {
            StartControl()
            CoffeeControl()
        }
    }
}
