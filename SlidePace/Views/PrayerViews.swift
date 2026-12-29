import SwiftUI

// Studying until the next call to prayer.

/// Which call: the next one that is far enough away, or the one he touched.
@MainActor
enum PrayerChoice {
    static let least = 10.0 * 60

    static func list(now: Date = Date(), settings: AppSettings = .shared, book: PrayerBook = .shared) -> [PrayerCall] {
        let early = Double(settings.prayerEarly) * 60
        return Array(book.coming(now, count: 6).filter { $0.at.timeIntervalSince(now) - early > 60 }.prefix(5))
    }

    static func call(_ own: String?, in list: [PrayerCall], now: Date = Date(), settings: AppSettings = .shared) -> PrayerCall? {
        let early = Double(settings.prayerEarly) * 60
        return list.first { $0.id == own } ?? list.first { $0.at.timeIntervalSince(now) - early >= least } ?? list.first
    }

    static func aim(_ own: String?, now: Date = Date(), settings: AppSettings = .shared) -> PrayerAim? {
        guard var c = call(own, in: list(now: now, settings: settings), now: now, settings: settings) else { return nil }
        // a test does not wait for the evening
        if let short = LaunchOptions.countdownSeconds { c.at = now.addingTimeInterval(Double(short)); return PrayerAim(call: c, early: 0) }
        return PrayerAim(call: c, early: settings.prayerEarly)
    }
}

struct PrayerPanel: View {
    /// The call he touched (its id).
    @Binding var own: String?
    var tint: Color
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var book = PrayerBook.shared
    @ObservedObject private var clock = MinuteClock.shared
    @Environment(\.theme) private var theme

    var body: some View {
        let now = clock.now, list = PrayerChoice.list(now: now, settings: settings, book: book), early = settings.prayerEarly
        VStack(spacing: 12) {
            if let c = PrayerChoice.call(own, in: list, now: now, settings: settings) {
                let until = c.at.addingTimeInterval(Double(-early) * 60)
                VStack(spacing: 1) {
                    BigDuration(seconds: max(60, (until.timeIntervalSince(now) / 60).rounded(.up) * 60), size: 46).contentTransition(.numericText()).accessibilityIdentifier("prayerLeft")
                    Text(verbatim: early > 0 ? Lang.f("Stops at %@, %@ minutes before the adhan of %@", Fmt.time(until), Fmt.num(early), c.name) : Lang.f("Stops at %@, with the adhan of %@", Fmt.time(until), c.name))
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).accessibilityIdentifier("prayerNote")
                }
                HStack(spacing: 7) { ForEach(list) { x in face(x, on: x.id == c.id, now: now) } }
                Picker("Stop", selection: $settings.prayerEarly) {
                    Text("with the adhan").tag(0)
                    ForEach([5, 10, 15], id: \.self) { n in Text(verbatim: Lang.f("%@ min before", Fmt.num(n))).tag(n) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("prayerEarly")
            }
        }
        .task { await PrayerBook.shared.lookUp() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("prayerPanel")
    }

    private func face(_ c: PrayerCall, on: Bool, now: Date) -> some View {
        let shape = theme.pixel ? AnyShape(Rectangle()) : AnyShape(RoundedRectangle(cornerRadius: min(13, theme.radius), style: .continuous))
        return Button { withAnimation(.snappy(duration: 0.2)) { own = c.id } } label: {
            VStack(spacing: 3) {
                Image(systemName: c.symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(on ? tint : .secondary).frame(height: 20)
                Text(verbatim: c.name).font(.system(size: 14, weight: .semibold))
                Text(verbatim: Fmt.time(c.at)).font(.system(size: 13).monospacedDigit()).foregroundStyle(.secondary)
                Text(verbatim: c.day == PrayerTimes.dayThere(now) ? " " : Lang.t("tomorrow")).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.top, 9).padding(.bottom, 4).padding(.horizontal, 3)
            .frame(maxWidth: .infinity)
            .background(shape.fill(on ? tint.opacity(0.22) : Color.primary.opacity(0.06)))
            .overlay(shape.stroke(on ? tint : .clear, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("call-\(c.kind.rawValue)")
    }
}
