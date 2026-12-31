import SwiftUI

/// A whole day on one road: which journey, how long, and when he walks and when he rests. The plan itself comes from `Roads.dayPlan`.
struct JourneyPanel: View {
    /// From the first stage, although a camp waits for him.
    @Binding var anew: Bool
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var minute = MinuteClock.shared

    /// One stretch of the day and the rest after it (0: he has arrived).
    private struct Leg: Identifiable {
        var id: Int
        var road: Road
        var stages: Int
        var from: Date
        var to: Date
        var rest: Double
    }

    /// The day as it is chosen now.
    static func plan(_ store: Store, _ settings: AppSettings, anew: Bool) -> Pomodoro {
        let id = Roads.long(settings.longPick)?.id ?? Roads.longs.first?.id ?? "", camp = store.longAt(id).stage
        var p = Roads.dayPlan(settings.longHours, id, at: anew ? 0 : camp, rest: settings.longRest)
        if anew, camp > 0 { p.anew = true }
        return p
    }

    private var journey: LongRoad? { Roads.long(settings.longPick) ?? Roads.longs.first }

    private func legs(_ j: LongRoad, _ plan: Pomodoro, from at: Int) -> [Leg] {
        // without an end the first six are shown
        let rounds = plan.rounds > 0 ? plan.rounds : 6
        var now = minute.now, l: [Leg] = [], s = at
        for i in 0..<rounds {
            let end = now.addingTimeInterval(plan.focus(of: i + 1)), rest = i + 1 < rounds || plan.rounds == 0 ? plan.rest(after: i + 1) : 0
            // two stages in one stretch: the picture is the one he rests in
            s += plan.stages(of: i + 1)
            l.append(Leg(id: i, road: j.stages[(s - 1) % j.stages.count], stages: plan.stages(of: i + 1), from: now, to: end, rest: rest))
            now = end.addingTimeInterval(rest)
        }
        return l
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let j = journey {
                let plan = Self.plan(store, settings, anew: anew), camp = store.longAt(j.id).stage, at = anew ? 0 : camp, day = legs(j, plan, from: at)
                LongOnes(picked: j.id) { settings.longPick = $0; anew = false }
                Picker("Journey", selection: $settings.longHours) {
                    ForEach(Roads.days, id: \.self) { h in Text(verbatim: h > 0 ? Lang.f("%@ h", Fmt.num(h)) : Lang.t("No end")).tag(h) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("longHours")
                let rests = Pomodoro.rests, k = rests.firstIndex(of: settings.longRest) ?? rests.lastIndex { $0 < settings.longRest } ?? 0
                HStack(spacing: 14) {
                    Text("Rest at each camp").font(.system(size: 16, weight: .medium))
                    Spacer(minLength: 8)
                    step("minus", "Shorter break", on: k > 0, id: "longRestLess") { settings.longRest = rests[k - 1] }
                    Text(Fmt.duration(Double(settings.longRest) * 60)).font(.system(size: 17, weight: .semibold).monospacedDigit()).frame(minWidth: 72).accessibilityIdentifier("longRest")
                    step("plus", "Longer break", on: k < rests.count - 1, id: "longRestMore") { settings.longRest = rests[k + 1] }
                }
                ViewThatFits(in: .horizontal) {
                    row(day).frame(minWidth: CGFloat(day.count) * 88)
                    ScrollView(.horizontal, showsIndicators: false) { row(day).frame(width: CGFloat(day.count) * 100) }
                }
                Text(verbatim: note(j, plan, day, from: at)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("journeyNote")
                if camp > 0 {
                    Button { withAnimation(.snappy(duration: 0.25)) { anew.toggle() } } label: { Text(verbatim: anew ? Lang.f("Go on from camp %@", Fmt.num(camp)) : Lang.t("From the beginning")).font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.borderless).accessibilityIdentifier("journeyAnew")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journeyPanel")
    }

    private func step(_ symbol: String, _ label: LocalizedStringKey, on: Bool, id: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { RoundIcon(symbol: symbol, size: 36, fill: Color.primary.opacity(0.07), ink: .primary) }
            .buttonStyle(.borderless).disabled(!on).opacity(on ? 1 : 0.35).accessibilityLabel(Text(label)).accessibilityIdentifier(id)
    }

    private func row(_ day: [Leg]) -> some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(day) { d in
                VStack(alignment: .leading, spacing: 1) {
                    RoadThumb(name: d.road.pic).frame(height: 54).padding(.bottom, 5)
                    Text(verbatim: Fmt.time(d.from)).font(.system(size: 13, weight: .semibold).monospacedDigit())
                    Text(verbatim: d.road.camp?.name ?? "").font(.system(size: 12)).lineLimit(1)
                    if d.stages > 1 { Text(verbatim: Lang.f("%@ stages", Fmt.num(d.stages))).font(.system(size: 12, weight: .medium)).lineLimit(1) }
                    Text(verbatim: d.rest > 0 ? Lang.f("rest %@", Fmt.duration(d.rest)) : Lang.f("there at %@", Fmt.time(d.to))).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func note(_ j: LongRoad, _ plan: Pomodoro, _ day: [Leg], from at: Int) -> String {
        let walk = plan.study.map { Lang.f("%@ on the way, done at %@.", Fmt.duration($0), Fmt.time(day.last?.to ?? minute.now)) } ?? Lang.f("You walk %@ at a time and rest where the road rests.", Fmt.duration(plan.focus))
        let speed = Fmt.num(j.speed(settings.longHours))
        let end = plan.rounds == 0 ? Lang.t("It goes on until you stop.") : j.unit == "m" ? Lang.f("Your speed: %@ m higher every hour.", speed) : Lang.f("Your speed: %@ km every hour.", speed)
        let on = at > 0 ? Lang.f("You set off from camp %@, where you stopped.", Fmt.num(at)) : Lang.t("Stop when you like: next time you go on from your last camp.")
        return [walk, end, on].joined(separator: " ")
    }
}

/// The day on a long journey, from the sheet "Where to?": what he studies, and he sets off.
struct JourneyStart: View {
    /// Closes the sheet it stands in.
    let onLeave: () -> Void
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.theme) private var theme
    @State private var subject: Subject?
    @State private var anew = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                JourneyPanel(anew: $anew)
                if !store.activeSubjects.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Subject").font(.headline)
                        FlowLayout(spacing: 8) {
                            ForEach(store.activeSubjects) { s in
                                PickChip(title: s.name, symbol: "book.closed", on: subject?.id == s.id, tint: s.color) { subject = subject?.id == s.id ? nil : s }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: start) { Label("Start studying", systemImage: "safari").font(.headline).frame(maxWidth: .infinity, minHeight: 34) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(subject?.color ?? theme.accent)
                .accessibilityIdentifier("journeyStart")
                .padding(20)
                .background(SheetFade())
        }
        .navigationTitle(Text("Journey"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The sheet has to be gone before the study page can come.
    private func start() {
        let plan = JourneyPanel.plan(store, settings, anew: anew), subject = subject
        onLeave()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { QuickStart.shared.countdown(minutes: Int(plan.focus(of: 1) / 60), subject: subject, pomodoro: plan) }
    }
}
