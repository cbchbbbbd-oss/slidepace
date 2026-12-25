import SwiftUI

/// The clock of a break: calm, and it empties like the others.
struct RestDial: View {
    let rest: Rest
    let left: Double
    let diameter: CGFloat
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let share = rest.over ? 0 : rest.length > 0 ? left / rest.length : 0
        let gold = ChallengesPanel.gold, line = max(5, diameter * 0.016)
        let text = Fmt.countdown(left)
        ZStack {
            Circle().fill(theme.cardColor.opacity(scheme == .dark ? 0.70 : 0.82))
            DialMarks(progress: share, over: false, color: gold, square: theme.pixel)
            Circle().inset(by: line / 2).stroke(Color.primary.opacity(0.10), lineWidth: line)
            Circle().inset(by: line / 2).trim(from: 0, to: share)
                .stroke(gold, style: StrokeStyle(lineWidth: line, lineCap: theme.pixel ? .butt : .round)).rotationEffect(.degrees(-90))
                .animation(WorldEngine.shared.lively ? .easeOut(duration: 0.24) : nil, value: share)
            VStack(spacing: diameter * 0.012) {
                ArtIcon(name: "coffee", size: diameter * 0.17)
                Text(rest.over ? "The break is over" : "Break").font(.system(size: max(13, diameter * 0.040), weight: .semibold)).textCase(.uppercase).foregroundStyle(gold)
                    .accessibilityIdentifier("restStatus")
                SteadyClock(text: text, size: diameter * (text.count > 5 ? 0.15 : 0.20)).font(theme.numberFont(diameter * (text.count > 5 ? 0.15 : 0.20)))
                    .animation(WorldEngine.shared.lively ? .snappy(duration: 0.25) : nil, value: text)
                    .accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: text)).accessibilityIdentifier("restLabel")
                Text(rest.over ? Lang.t("Ready when you are") : Lang.f("Back at %@", Fmt.time(rest.endsAt))).font(theme.titleFont(max(15, diameter * 0.046))).foregroundStyle(.secondary)
                    .accessibilityIdentifier("restBackAt")
            }
            .padding(diameter * 0.12)
        }
        .frame(width: diameter, height: diameter)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("restDial")
    }
}

/// What you can do in a break, if you like: say how far you got, and choose what comes next.
struct RestCard: View {
    @ObservedObject var controller: SessionController
    var tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Lang.f("Round %@ is done", Fmt.num(controller.round))).font(theme.titleFont(24))
                Text(Lang.f("%@ of study. The break is not counted anywhere.", Fmt.duration(controller.engine.activeSeconds))).font(.subheadline).foregroundStyle(.secondary)
            }
            if !controller.parts.isEmpty {
                Text("How far did you get? You can also skip it.").font(.system(size: 16, weight: .medium))
                ForEach(Array(controller.parts.enumerated()), id: \.element.id) { i, _ in
                    if i > 0 { Divider() }
                    PartRow(part: part(i), index: i, tint: tint)
                }
            }
            if !controller.coming.isEmpty {
                Text("Next round").font(.system(size: 16, weight: .medium))
                FlowLayout(spacing: 8) {
                    ForEach(controller.coming) { p in
                        PickChip(title: p.name, symbol: "xmark", on: true, tint: tint) { controller.coming.removeAll { $0.id == p.id } }
                            .accessibilityLabel(Text(Lang.f("Remove %@", p.name)))
                    }
                }
            }
            AddPartMenu(subject: controller.engine.subject, taken: controller.parts + controller.coming, tint: tint) { controller.coming.append($0) }
        }
        .padding(20)
        .frame(maxWidth: 580, alignment: .leading)
        .background(CardBackground())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("restCard")
    }

    private func part(_ i: Int) -> Binding<StudyPart> {
        Binding(get: { controller.parts.indices.contains(i) ? controller.parts[i] : StudyPart(name: "") }, set: { if controller.parts.indices.contains(i) { controller.parts[i] = $0 } })
    }
}
