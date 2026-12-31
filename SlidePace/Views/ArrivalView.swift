import SwiftUI

// The end of a long journey: what he studied on the way, how long it took with the rests, his speed, and how he stands against his journeys before. All of it is read from the records (Model/Trips.swift).

private enum TripInk {
    static let gold = LinearGradient(colors: [Color(red: 1, green: 0.835, blue: 0.54), Color(red: 0.914, green: 0.635, blue: 0.30)], startPoint: .top, endPoint: .bottom)
}

private func short(_ d: Date) -> String { Heat.formatter("dMMM").string(from: d) }
private func grouped(_ n: Double) -> String {
    var out = "", left = String(Int(n.rounded()))
    while left.count > 3 { out = "," + left.suffix(3) + out; left = String(left.dropLast(3)) }
    return left + out
}

/// One journey, told. `before`: the journeys he made before this one.
struct TripView: View {
    let trip: Trip
    let before: [Trip]
    let width: CGFloat
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    private var wide: Bool { width >= 640 }

    var body: some View {
        if let j = Roads.long(trip.road) {
            VStack(alignment: .leading, spacing: 18) {
                head(j)
                figures(j)
                Text(verbatim: trip.wall - trip.active >= 60 ? Lang.f("%@ of study took you %@ with the rests.", Fmt.duration(trip.active), Fmt.duration(trip.wall)) : Lang.f("%@ of study in one go.", Fmt.duration(trip.active)))
                    .font(.system(size: 18, weight: .medium)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("tripSum")
                TripDay(trip: trip)
                if wide {
                    HStack(alignment: .top, spacing: 34) { studied.frame(maxWidth: .infinity, alignment: .leading); against.frame(maxWidth: .infinity, alignment: .leading) }
                } else {
                    studied
                    against
                }
            }
            .monospacedDigit()
        }
    }

    private func head(_ j: LongRoad) -> some View {
        let full = j.stages.count, at = j.stages[max(1, min(full, trip.done ? full : max(1, trip.whole))) - 1]
        return VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: trip.done ? Lang.t("You arrived") : Lang.f("Camp %@ of %@", Fmt.num(trip.whole), Fmt.num(full))).font(.system(size: 15)).foregroundStyle(.secondary)
            Text(verbatim: (trip.done ? j.stages.last?.places.last?.name : at.camp?.name) ?? j.name).font(theme.titleFont(36))
            Text(verbatim: Lang.line([j.name, "\(grouped(j.to - j.from)) \(j.unit == "m" ? Lang.t("m") : Lang.t("km"))"] + (trip.days > 1 ? [Lang.f("in %@ {day|days}", Fmt.num(trip.days))] : []))).font(.system(size: 15)).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func figures(_ j: LongRoad) -> some View {
        let map = j.unit == "m" ? Lang.f("%@ m an hour", grouped(trip.speed)) : Lang.f("%@ km/h", grouped(trip.speed))
        let l: [(String, String)] = [(Fmt.num(trip.slides), Lang.t("slides")),
                                     (trip.rate.map { Fmt.num(Int($0.rounded())) } ?? "–", trip.kind == .again ? Lang.t("slides an hour, revising") : Lang.t("slides an hour")),
                                     (map, Lang.t("your speed on the map")),
                                     (trip.rests.n > 0 ? Fmt.duration(trip.rests.seconds) : "–", trip.rests.n > 0 ? Lang.f("in %@ {rest|rests}", Fmt.num(trip.rests.n)) : Lang.t("no rest"))]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .topLeading), count: wide ? 4 : 2), alignment: .leading, spacing: 14) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, x in
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: x.0).font(.system(size: 26, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("tripFigure-\(i)")
                    Text(verbatim: x.1).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var studied: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("What you studied").font(.system(size: 15, weight: .semibold))
            if trip.files.isEmpty { Text("No file was written down.").font(.subheadline).foregroundStyle(.secondary) }
            ForEach(Array(trip.files.prefix(6).enumerated()), id: \.offset) { _, x in
                HStack(spacing: 10) {
                    if let s = store.subject(x.subject) { ArtIcon(name: Art.subject(s), size: 24) } else { Image(systemName: "doc.text").font(.system(size: 14)).frame(width: 24, height: 24) }
                    Text(verbatim: x.name.isEmpty ? x.subjectName ?? Lang.t("No file chosen") : x.name).font(.system(size: 15)).lineLimit(1)
                    if x.again { Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).accessibilityLabel(Text("Revision")) }
                    Spacer(minLength: 6)
                    if x.slides > 0 { Text(verbatim: Lang.f("%@ {slide|slides}", Fmt.num(x.slides))).font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1) }
                    Text(verbatim: Fmt.duration(x.seconds)).font(.system(size: 15, weight: .semibold)).lineLimit(1).layoutPriority(1)
                }
                .frame(minHeight: 30)
                .accessibilityElement(children: .combine)
            }
            if trip.files.count > 6 { Text(verbatim: Lang.f("and %@ more", Fmt.num(trip.files.count - 6))).font(.subheadline).foregroundStyle(.secondary) }
        }
    }

    private var against: some View {
        let first = !before.contains(where: \.done), bars = before.filter { $0.done && $0.kind == trip.kind && $0.rate != nil }.suffix(7) + [trip], top = max(1, bars.compactMap(\.rate).max() ?? 1)
        return VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: first ? Lang.t("How it went") : Lang.t("You against yourself")).font(.system(size: 15, weight: .semibold))
            ForEach(Array(trip.weigh(before: before).enumerated()), id: \.offset) { _, x in
                let w = words(x)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: w.symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(w.color == nil ? Color.primary : .white).frame(width: 22, height: 22).background(Circle().fill(w.color ?? Color.primary.opacity(0.12)))
                    Text(verbatim: w.text).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            if first { Text("This is your first long journey. From the next one on you see here whether you are getting faster.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            if bars.count > 1 {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(bars.enumerated()), id: \.offset) { i, x in
                        VStack(spacing: 3) {
                            Text(verbatim: x.rate.map { Fmt.num(Int($0.rounded())) } ?? "").font(.system(size: 12, weight: .semibold))
                            UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 5)
                                .fill(i == bars.count - 1 ? AnyShapeStyle(TripInk.gold) : AnyShapeStyle(Color.primary.opacity(0.16)))
                                .frame(height: max(4, 48 * (x.rate ?? 0) / top))
                            Text(verbatim: short(x.from)).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                        }
                        .frame(maxWidth: 48)
                    }
                }
                .padding(.top, 4)
                .accessibilityHidden(true)
            }
        }
    }

    /// The journey it is held against, in a word.
    private func when(_ d: Date) -> String {
        let c = AppCalendar.current, n = c.dateComponents([.day], from: c.startOfDay(for: d), to: c.startOfDay(for: trip.from)).day ?? 0
        return n == 0 ? Lang.t("the one earlier today") : n == 1 ? Lang.t("yesterday") : Lang.f("the journey of %@", short(d))
    }

    private func words(_ f: Trip.Fact) -> (symbol: String, color: Color?, text: String) {
        let up = Color(red: 0.21, green: 0.70, blue: 0.48), down = Color(red: 0.89, green: 0.53, blue: 0.29), peak = Color(red: 0.87, green: 0.65, blue: 0.22)
        switch f {
        case .faster(let p, let d): return ("arrow.up", up, Lang.f("%@ faster than %@", "\(p)%", when(d)))
        case .slower(let p, let d): return ("arrow.down", down, Lang.f("%@ slower than %@", "\(p)%", when(d)))
        case .even(let d): return ("equal", nil, Lang.f("As fast as %@", when(d)))
        case .best(let n): return ("arrow.up", up, Lang.f("The fastest of your %@ journeys", Fmt.num(n)))
        case .rising: return ("arrow.up", up, Lang.t("Faster and faster, three journeys in a row"))
        case .moreRest(let s): return ("cup.and.saucer.fill", nil, Lang.f("More rest than last time: %@ in every hour", Fmt.duration(s)))
        case .lessRest(let s): return ("cup.and.saucer.fill", up, Lang.f("Less rest than last time: %@ in every hour", Fmt.duration(s)))
        case .peak(let n, let r): return ("flag.fill", peak, Lang.f("Stage %@ was your fastest: %@ slides an hour", Fmt.num(n), Fmt.num(r)))
        case .tired(let p): return ("minus", nil, Lang.f("At the end you were %@ slower than at the start. A longer rest before the last stage may help.", "\(p)%"))
        case .stops(let n, let s): return ("pause.fill", nil, Lang.f("You stopped %@ {time|times} on the way, %@ in all", Fmt.num(n), Fmt.duration(s)))
        }
    }
}

/// The day as it was: a column for every stretch of study, as wide as it was long and as high as it was fast; between them the rests.
private struct TripDay: View {
    let trip: Trip

    private struct Piece: Identifiable { var id: Int; var minutes: Double; var round: TripRound? }
    private var runs: [[Piece]] {
        var out: [[Piece]] = [], n = 0
        for (i, r) in trip.rounds.enumerated() {
            let gap = i == 0 ? .infinity : r.from.timeIntervalSince(trip.rounds[i - 1].to)
            if gap > Trip.apart { out.append([]) } else { out[out.count - 1].append(Piece(id: n, minutes: max(1, gap / 60), round: nil)); n += 1 }
            out[out.count - 1].append(Piece(id: n, minutes: max(1, r.to.timeIntervalSince(r.from) / 60), round: r)); n += 1
        }
        return out
    }
    private func rate(_ r: TripRound) -> Double { r.active > 0 ? Double(r.slides) / (r.active / 3600) : 0 }

    var body: some View {
        let l = runs, top = trip.rounds.map(rate).max() ?? 0, sums = l.map { $0.reduce(0) { $0 + $1.minutes } }, all = max(1, sums.reduce(0, +))
        GeometryReader { g in
            let room = Double(g.size.width) - 20 * Double(l.count - 1)
            HStack(spacing: 20) {
                ForEach(Array(l.enumerated()), id: \.offset) { i, run in
                    let mine = room * sums[i] / all, free = max(1, mine - 2 * Double(run.count - 1))
                    VStack(spacing: 4) {
                        HStack(alignment: .bottom, spacing: 2) { ForEach(run) { p in column(p, width: free * p.minutes / max(1, sums[i]), top: top) } }
                        HStack {
                            Text(verbatim: Fmt.time(run.first?.round?.from ?? trip.from))
                            Spacer(minLength: 2)
                            if l.count > 1, mine > 150 { Text(verbatim: short(run.first?.round?.from ?? trip.from)); Spacer(minLength: 2) }
                            if mine > 90 { Text(verbatim: Fmt.time(run.last?.round?.to ?? trip.to)) }
                        }
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(width: mine)
                }
            }
        }
        .frame(height: 124)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("The day as it was"))
    }

    @ViewBuilder private func column(_ p: Piece, width: Double, top: Double) -> some View {
        if let r = p.round {
            let a = r.stages.first?.n ?? 0, z = r.stages.last?.n ?? 0
            VStack(spacing: 4) {
                Text(verbatim: r.slides > 0 ? Fmt.num(r.slides) : "").font(.system(size: 13, weight: .semibold))
                UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 7).fill(TripInk.gold)
                    .frame(height: 62 * (top > 0 ? 0.22 + 0.78 * rate(r) / top : 0.6))
                Text(verbatim: a == z ? Fmt.num(a) : "\(a)–\(z)").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .lineLimit(1).frame(width: max(4, width))
        } else {
            Capsule().fill(Color.primary.opacity(0.18)).frame(width: max(2, width), height: 3).padding(.bottom, 20)
        }
    }
}

/// On the study page, once the last bell of the journey has rung: it lies over the picture of the last camp.
struct ArrivalView: View {
    let trip: Trip
    let before: [Trip]
    let width: CGFloat
    let onClose: () -> Void
    @State private var here = false
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        ScrollView {
            TripView(trip: trip, before: before, width: width - 60).padding(30)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { shape.fill(.ultraThinMaterial).overlay(shape.fill(RoadInk(r: 12, g: 16, b: 32).color(0.55))).overlay(shape.strokeBorder(.white.opacity(0.12))) }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.3), radius: 34, y: 18)
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) { RoundIcon(symbol: "xmark", size: 34) }
                .buttonStyle(.plain).padding(16).accessibilityLabel(Text("Only the picture")).accessibilityIdentifier("tripClose")
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .offset(y: here || calm ? 0 : 22).opacity(here ? 1 : 0)
        .onAppear { withAnimation(calm ? .easeOut(duration: 0.3) : .spring(response: 0.8, dampingFraction: 0.86)) { here = true } }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("arrival")
    }
}

/// All his long journeys, the newest first; one of them opened.
struct TripsPage: View {
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        let l = store.trips
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if l.isEmpty { Text("Here stands every long journey you make: what you studied on it, how long it took you and how fast you were.").foregroundStyle(.secondary) }
                ForEach(Array(l.enumerated().reversed()), id: \.element.id) { i, x in
                    NavigationLink { one(x, Array(l.prefix(i))) } label: { row(x) }
                        .buttonStyle(.plain).accessibilityIdentifier("trip-\(i)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .navigationTitle(Text("Your journeys")).navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("tripsSheet")
    }

    private func one(_ t: Trip, _ before: [Trip]) -> some View {
        GeometryReader { g in ScrollView { TripView(trip: t, before: before, width: g.size.width - 48).padding(24) } }
            .navigationTitle(Text(verbatim: Roads.long(t.road)?.name ?? "")).navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func row(_ x: Trip) -> some View {
        if let j = Roads.long(x.road) {
            HStack(spacing: 14) {
                RoadThumb(name: j.stages[max(1, min(j.stages.count, x.last)) - 1].pic).frame(width: 84, height: 54).clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: j.name).font(.system(size: 16, weight: .semibold))
                    Text(verbatim: Lang.line([short(x.from), x.done ? Lang.t("to the end") : Lang.f("Camp %@ of %@", Fmt.num(x.whole), Fmt.num(j.stages.count))] + (x.slides > 0 ? [Lang.f("%@ {slide|slides}", Fmt.num(x.slides))] : []))).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: Fmt.duration(x.active)).font(.system(size: 16, weight: .semibold))
                    if let r = x.rate { Text(verbatim: Lang.f("%@ an hour", Fmt.num(Int(r.rounded())))).font(.subheadline).foregroundStyle(.secondary) }
                }
                Image(systemName: "chevron.forward").font(.system(size: 13, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .monospacedDigit().padding(.vertical, 8).contentShape(Rectangle())
        }
    }
}
