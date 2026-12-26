import WidgetKit
import SwiftUI
import AppIntents

// MARK: Data

struct StudyEntry: TimelineEntry {
    let date: Date
    let data: WidgetBridge.Snapshot?
    /// false when the signing gives no App Group: buttons then open the app to record the tap.
    let shared: Bool
}

struct StudyProvider: TimelineProvider {
    func placeholder(in context: Context) -> StudyEntry { StudyEntry(date: Date(), data: .preview, shared: true) }

    func getSnapshot(in context: Context, completion: @escaping (StudyEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StudyEntry>) -> Void) {
        let now = Date()
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86400))
        let next = min(now.addingTimeInterval(30 * 60), midnight)
        completion(Timeline(entries: [current()], policy: .after(next)))
    }

    private func current() -> StudyEntry {
        var data = WidgetBridge.readSnapshot()
        // a new day: today's numbers start from zero until the app updates them
        if var d = data, d.coffeeDay != WidgetBridge.dayStamp() {
            d.coffeeToday = 0; d.todaySeconds = 0; d.subjects = []; d.lessons = []; d.achievementsToday = []
            data = d
        }
        return StudyEntry(date: Date(), data: data, shared: WidgetBridge.isAvailable)
    }
}

extension WidgetBridge.Snapshot {
    static var preview: Self {
        var s = Self()
        s.todaySeconds = 3.5 * 3600; s.streak = 12; s.coffeeToday = 2; s.weekSeconds = 18 * 3600
        s.heat = (0..<126).map { [0, 1, 2, 3, 4, 2, 3][$0 % 7] }
        s.lessons = [.init(id: "1", name: "Renal.pdf", subject: "Physiology", colorHex: "#38AD57", done: false),
                     .init(id: "2", name: "Neoplasia I.pdf", subject: "Pathology", colorHex: "#F27059", done: true)]
        s.committee = "Committee 304"; s.examInDays = 12
        return s
    }
}

// MARK: Buttons (run inside the widget, no app needed)

struct AddCoffeeIntent: AppIntent {
    static var title: LocalizedStringResource = "Log a coffee"
    static var description = IntentDescription("Adds one cup of coffee to today in SlidePace.")

    func perform() async throws -> some IntentResult {
        WidgetBridge.append(.init(kind: "coffee"))
        if var s = WidgetBridge.readSnapshot() {
            if s.coffeeDay != WidgetBridge.dayStamp() { s.coffeeToday = 0; s.coffeeDay = WidgetBridge.dayStamp() }
            s.coffeeToday += 1
            WidgetBridge.write(s)
        }
        return .result()
    }
}

struct ToggleLessonIntent: AppIntent {
    static var title: LocalizedStringResource = "Mark a lesson done"
    static var isDiscoverable = false

    @Parameter(title: "Lesson") var lessonID: String

    init() {}
    init(lessonID: String) { self.lessonID = lessonID }

    func perform() async throws -> some IntentResult {
        var s = WidgetBridge.readSnapshot()
        let done = !(s?.lessons.first { $0.id == lessonID }?.done ?? false)
        WidgetBridge.append(.init(kind: "lesson", lessonID: lessonID, done: done))
        if let i = s?.lessons.firstIndex(where: { $0.id == lessonID }) {
            s?.lessons[i].done = done
            if let s { WidgetBridge.write(s) }
        }
        return .result()
    }
}

// MARK: Pieces

private extension Color {
    init(hexString: String) {
        var s = hexString; if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt32(s, radix: 16) ?? 0x888888
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

private func duration(_ seconds: Double) -> String {
    let m = Int(seconds / 60); return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
}

/// One of the app's little pictures, in the style chosen in the app.
struct ArtImage: View {
    let name: String
    let entry: StudyEntry
    var size: CGFloat
    var body: some View {
        let pixel = entry.data?.pixel ?? false
        Group {
            if let i = ArtFiles.small(name, pixel: pixel, points: size) {
                Image(uiImage: i).resizable().interpolation(pixel && i.size.width < size * 2 ? .none : .high).scaledToFit()
            } else {
                Image(systemName: "star.fill").resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
    }
}

struct CoffeeButton: View {
    let entry: StudyEntry
    var big = false
    var body: some View {
        let label = HStack(spacing: 6) {
            ArtImage(name: "coffee", entry: entry, size: big ? 48 : 32)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(entry.data?.coffeeToday ?? 0)").font(.system(size: big ? 30 : 22, weight: .bold, design: .rounded))
                Text("+ coffee").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
        if entry.shared {
            Button(intent: AddCoffeeIntent()) { label }.buttonStyle(.plain)
        } else {
            Link(destination: URL(string: "slidepace://coffee")!) { label }
        }
    }
}

struct LessonRow: View {
    let entry: StudyEntry
    let lesson: WidgetBridge.Lesson
    var body: some View {
        let row = HStack(spacing: 6) {
            Image(systemName: lesson.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(lesson.done ? Color.green : Color(hexString: lesson.colorHex))
            Text(lesson.name).font(.caption.weight(.semibold)).strikethrough(lesson.done).lineLimit(1)
            Spacer(minLength: 0)
            Text(lesson.subject).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        if entry.shared {
            Button(intent: ToggleLessonIntent(lessonID: lesson.id)) { row }.buttonStyle(.plain)
        } else {
            Link(destination: URL(string: "slidepace://lesson/\(lesson.id)")!) { row }
        }
    }
}

struct MiniHeat: View {
    let levels: [Int]
    let color: Color
    var weeks = 18
    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 2
            let cell = min((geo.size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks), (geo.size.height - gap * 6) / 7)
            let start = max(0, levels.count / 7 - weeks)
            HStack(alignment: .top, spacing: gap) {
                ForEach(0..<weeks, id: \.self) { w in
                    VStack(spacing: gap) {
                        ForEach(0..<7, id: \.self) { d in
                            let i = (start + w) * 7 + d
                            let l = i < levels.count ? levels[i] : -1
                            RoundedRectangle(cornerRadius: cell * 0.25)
                                .fill(l < 0 ? Color.clear : l == 0 ? Color.primary.opacity(0.08) : color.opacity([0, 0.3, 0.5, 0.75, 1][min(4, l)]))
                                .frame(width: cell, height: cell)
                        }
                    }
                }
            }
        }
    }
}

struct TodayNumbers: View {
    let entry: StudyEntry
    let data: WidgetBridge.Snapshot
    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Text(duration(data.todaySeconds)).font(.system(size: 22, weight: .bold, design: .rounded))
                ProgressView(value: min(1, data.todaySeconds / max(1, data.goalSeconds))).tint(Color(hexString: data.heatHex))
            }
            HStack(spacing: 3) {
                ArtImage(name: data.streak >= 7 ? "cat" : "flame", entry: entry, size: 26)
                    .saturation(data.streak > 0 ? 1 : 0)
                Text("\(data.streak)").font(.system(size: 20, weight: .bold, design: .rounded))
            }
        }
    }
}

private struct OpenApp: View {
    let entry: StudyEntry
    var body: some View {
        VStack(spacing: 6) {
            ArtImage(name: "alarm", entry: entry, size: 40)
            Text("Open SlidePace once").font(.caption.weight(.semibold)).multilineTextAlignment(.center)
        }
    }
}

// MARK: Widgets

struct CoffeeWidgetView: View {
    let entry: StudyEntry
    var body: some View {
        VStack(spacing: 8) {
            CoffeeButton(entry: entry, big: true)
            Text("Tap to log a cup").font(.caption2).foregroundStyle(.secondary)
        }
        .containerBackground(for: .widget) { Color(hexString: "#FFF7EE") }
    }
}

struct CoffeeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceCoffee", provider: StudyProvider()) { CoffeeWidgetView(entry: $0) }
            .configurationDisplayName("Coffee")
            .description("Log a coffee with one tap.")
            .supportedFamilies([.systemSmall])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        Group {
            if let d = entry.data {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        TodayNumbers(entry: entry, data: d)
                        Spacer()
                        CoffeeButton(entry: entry)
                    }
                    if let c = d.committee {
                        Text(d.examInDays.map { "\(c) · exam in \($0)d" } ?? c).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    let lessons = Array(d.lessons.prefix(family == .systemLarge ? 5 : 2))
                    if lessons.isEmpty {
                        Text("No lessons in today's challenge").font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(lessons) { LessonRow(entry: entry, lesson: $0) }
                    }
                    if family == .systemLarge {
                        MiniHeat(levels: d.heat, color: Color(hexString: d.heatHex)).frame(height: 70)
                        if !d.achievementsToday.isEmpty {
                            HStack(spacing: 6) {
                                ArtImage(name: "medal", entry: entry, size: 20)
                                Text(d.achievementsToday.joined(separator: " · ")).font(.caption2.weight(.semibold)).lineLimit(2)
                            }
                        }
                        ForEach(d.subjects.prefix(4)) { s in
                            HStack {
                                Circle().fill(Color(hexString: s.colorHex)).frame(width: 7, height: 7)
                                Text(s.name).font(.caption2)
                                Spacer()
                                Text(duration(s.seconds)).font(.caption2.monospacedDigit())
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else {
                OpenApp(entry: entry)
            }
        }
        .containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SlidePaceToday", provider: StudyProvider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("Today")
            .description("Today's hours, streak, coffee and the lessons of today's challenge.")
            .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct HeatWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StudyEntry
    var body: some View {
        Group {
            if let d = entry.data {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Heatmap").font(.caption.weight(.bold))
                        Spacer()
                        ArtImage(name: "flame", entry: entry, size: 16)
                        Text("\(d.streak)").font(.caption.weight(.bold))
                    }
                    MiniHeat(levels: d.heat, color: Color(hexString: d.heatHex), weeks: family == .systemSmall ? 8 : 18)
                }
            } else {
                OpenApp(entry: entry)
            }
        }
        .containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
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

@main
struct SlidePaceWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        CoffeeWidget()
        HeatWidget()
        SessionCardWidget()
    }
}
