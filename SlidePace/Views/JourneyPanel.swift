import SwiftUI

/// A whole day on one road: which journey, how long, and when he walks and when he rests. The plan itself is `Roads.dayPlan(settings.longHours, settings.longPick)`.
struct JourneyPanel: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var minute = MinuteClock.shared

    /// One stretch of the day and the rest after it (0: he has arrived).
    private struct Leg: Identifiable {
        var id: Int
        var road: Road
        var from: Date
        var to: Date
        var rest: Double
    }

    private var journey: LongRoad? { Roads.long(settings.longPick) ?? Roads.longs.first }

    private func legs(_ j: LongRoad, _ plan: Pomodoro, from at: Int) -> [Leg] {
        // without an end the first six are shown
        let rounds = plan.rounds > 0 ? plan.rounds : 6
        var now = minute.now, l: [Leg] = []
        for i in 0..<rounds {
            let end = now.addingTimeInterval(plan.focus), rest = i + 1 < rounds || plan.rounds == 0 ? plan.rest(after: i + 1) : 0
            l.append(Leg(id: i, road: j.stages[(at + i) % j.stages.count], from: now, to: end, rest: rest))
            now = end.addingTimeInterval(rest)
        }
        return l
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let j = journey {
                let plan = Roads.dayPlan(settings.longHours, j.id), at = store.longAt(j.id).stage, day = legs(j, plan, from: at)
                LongOnes(picked: j.id) { settings.longPick = $0 }
                Picker("Journey", selection: $settings.longHours) {
                    ForEach(Roads.days, id: \.self) { h in Text(verbatim: h > 0 ? Lang.f("%@ h", Fmt.num(h)) : Lang.t("No end")).tag(h) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("longHours")
                ViewThatFits(in: .horizontal) {
                    row(day).frame(minWidth: CGFloat(day.count) * 88)
                    ScrollView(.horizontal, showsIndicators: false) { row(day).frame(width: CGFloat(day.count) * 100) }
                }
                Text(verbatim: note(plan, day, from: at)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("journeyNote")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journeyPanel")
    }

    private func row(_ day: [Leg]) -> some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(day) { d in
                VStack(alignment: .leading, spacing: 1) {
                    RoadThumb(name: d.road.pic).frame(height: 54).padding(.bottom, 5)
                    Text(verbatim: Fmt.time(d.from)).font(.system(size: 13, weight: .semibold).monospacedDigit())
                    Text(verbatim: d.road.camp?.name ?? "").font(.system(size: 12)).lineLimit(1)
                    Text(verbatim: d.rest > 0 ? Lang.f("rest %@", Fmt.duration(d.rest)) : Lang.f("there at %@", Fmt.time(d.to))).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func note(_ plan: Pomodoro, _ day: [Leg], from at: Int) -> String {
        let walk = Lang.f("You walk %@ at a time and rest where the road rests.", Fmt.duration(plan.focus))
        let end = plan.rounds > 0 ? Lang.f("%@ of study, done at %@.", Fmt.duration(plan.focus * Double(plan.rounds)), Fmt.time(day.last?.to ?? minute.now)) : Lang.t("It goes on until you stop.")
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                JourneyPanel()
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
        let plan = Roads.dayPlan(settings.longHours, Roads.long(settings.longPick)?.id ?? Roads.longs.first?.id ?? ""), subject = subject
        onLeave()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { QuickStart.shared.countdown(minutes: Int(plan.focus / 60), subject: subject, pomodoro: plan) }
    }
}
