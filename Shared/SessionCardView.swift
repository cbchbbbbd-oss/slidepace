import AppIntents
import SwiftUI

extension Color {
    init(card hex: String) {
        let v = UInt32(hex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x2F6FB2
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
    static let cardInk = Color(red: 0.031, green: 0.035, blue: 0.055)
    static let cardOver = Color(red: 1, green: 0.53, blue: 0.49)
    static let cardGold = Color(red: 1, green: 0.81, blue: 0.45)
}

private func clock(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}

private func hour(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "HH:mm"
    return f.string(from: d)
}

/// A range that is never upside down.
func cardSpan(_ a: Date, _ b: Date) -> ClosedRange<Date> { a <= b ? a...b : a...a.addingTimeInterval(1) }

/// The session outside the app: the clock that matters now, what it belongs to, and one tap for what comes next.
/// Behind it lies a strip of the world you chose.
struct SessionCardView: View {
    let words: [String: String]
    let s: SessionCardAttributes.ContentState
    /// The slide's time, the round or the break has passed since the app last spoke.
    let stale: Bool
    var isArabic = false
    /// Given by the tests; the system draws the card at the moment it is asked to.
    var now = Date()

    /// What the card shows. When the app sleeps through a bell, the system draws the card once more and it turns the page by itself.
    private enum Phase { case slide, over, count, extra, watch, rest, ready, done }
    private var turned: Bool { stale && !s.paused }
    private var phase: Phase {
        if s.finished, s.mode != "rest" { return .done }
        switch s.mode {
        case "slides": return !s.paused && (stale || now >= s.partEnd) ? .over : .slide
        case "stopwatch": return .watch
        case "rest": return s.finished || (turned && s.next <= 0) ? .ready : turned ? .count : .rest
        default: return s.goesPast && (s.past || turned) ? .extra : !turned ? .count : s.next > 0 ? .rest : .done
        }
    }
    /// The stretch of time the clock and the ring run through.
    private var span: ClosedRange<Date> {
        if s.mode == "stopwatch" { return cardSpan(s.studyStart, s.expected ?? s.studyStart) }
        let page = turned && (s.mode == "rest" || s.mode == "countdown") && s.next > 0
        return page ? cardSpan(s.partEnd, s.partEnd.addingTimeInterval(s.next)) : cardSpan(s.partStart, s.partEnd)
    }
    private var tint: Color { Color(card: s.colorHex).mix(0.28) }
    private var ink: Color {
        switch phase {
        case .over: return .cardOver
        case .done, .rest, .ready, .extra: return .cardGold
        default: return tint
        }
    }
    private func w(_ key: String) -> String { words[key] ?? key }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                medallion
                VStack(alignment: .leading, spacing: 0) {
                    small(status).foregroundStyle(s.paused ? Color.cardGold : phase == .slide || phase == .count || phase == .watch ? Color.white.opacity(0.78) : ink).frame(height: 15)
                    HStack(spacing: 8) {
                        mainClock
                            .font(.system(size: 45, weight: .medium, design: .serif))
                            .monospacedDigit()
                            .foregroundStyle(s.paused ? Color.white.opacity(0.5) : phase == .over || phase == .done ? ink : .white)
                            .lineLimit(1).minimumScaleFactor(0.5)
                            // a running clock takes all the width it gets, so its text is told which side to stand on
                            .multilineTextAlignment(isArabic ? .trailing : .leading)
                            .environment(\.layoutDirection, .leftToRight)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        buttons
                    }
                    .frame(height: 47)
                    title.frame(height: 18)
                }
            }
            .padding(.horizontal, 16).frame(height: 98)
            Rectangle().fill(.white.opacity(0.16)).frame(height: 1).padding(.horizontal, 16)
            HStack(spacing: 0) { facts }
                .padding(.horizontal, 16).frame(height: 41)
        }
        .foregroundStyle(.white)
        .environment(\.layoutDirection, isArabic ? .rightToLeft : .leftToRight)
        .background { backdrop }
    }

    // MARK: Pieces

    private var backdrop: some View {
        let ink = Color.cardInk
        return ZStack {
            ink
            GeometryReader { g in
                if let i = ArtFiles.strip(s.world) {
                    Image(uiImage: i).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                } else {
                    RadialGradient(colors: [Color(card: s.colorHex).opacity(0.75), Color(card: s.colorHex).opacity(0.10)], center: .topTrailing, startRadius: 0, endRadius: g.size.width * 0.75)
                }
            }
            // dark where the words are, open where the picture is
            LinearGradient(stops: [.init(color: ink.opacity(0.94), location: 0), .init(color: ink.opacity(0.80), location: 0.42), .init(color: ink.opacity(0.40), location: 0.74), .init(color: ink.opacity(0.30), location: 1)],
                           startPoint: .init(x: 0, y: 0.5), endPoint: .init(x: 1, y: 0.5))
            LinearGradient(stops: [.init(color: ink.opacity(0.76), location: 0), .init(color: ink.opacity(0.48), location: 0.29), .init(color: ink.opacity(0), location: 0.48)],
                           startPoint: .init(x: 0.5, y: 1), endPoint: .init(x: 0.5, y: 0))
        }
        .scaleEffect(x: isArabic ? -1 : 1)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// The subject's picture in a ring that fills with time.
    private var medallion: some View {
        ZStack {
            Circle().fill(Color.cardInk.opacity(0.55))
            Circle().strokeBorder(.white.opacity(0.16), lineWidth: 4)
            if !s.paused && (phase == .count || phase == .rest || phase == .slide || (phase == .watch && s.expected != nil)) {
                ProgressView(timerInterval: span, countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .progressViewStyle(.circular).tint(ink)
            } else {
                let share = phase == .watch ? 1 : s.paused ? min(1, max(0, 1 - s.partLeft / max(1, s.partLength))) : 1
                Circle().inset(by: 2).trim(from: 0, to: share)
                    .stroke(ink.opacity(phase == .watch ? 0.7 : 1), style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            if let i = ArtFiles.small(phase == .rest || phase == .ready ? "coffee" : s.icon.isEmpty ? "books" : s.icon, pixel: s.pixel, points: 42) {
                Image(uiImage: i).resizable().interpolation(s.pixel && i.size.width < 84 ? .none : .high).scaledToFit().frame(width: 42, height: 42)
            }
        }
        .frame(width: 70, height: 70)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private var status: Text {
        if s.paused {
            // the stop is counted too
            let what = Text(verbatim: s.pausedFor.isEmpty ? w("paused") : s.pausedFor)
            return s.pausedAt.map { what + Text(verbatim: "  ") + Text(timerInterval: cardSpan($0, $0.addingTimeInterval(24 * 3600)), countsDown: false) } ?? what
        }
        switch phase {
        case .over: return Text(verbatim: w("flip"))
        case .done: return Text(verbatim: w("done"))
        case .extra: return Text(verbatim: w("extra"))
        case .rest: return Text(verbatim: w("rest"))
        case .ready: return Text(verbatim: w("restOver"))
        default: return Text(verbatim: s.place)
        }
    }

    private func small(_ t: Text) -> some View {
        t.monospacedDigit().multilineTextAlignment(isArabic ? .trailing : .leading).font(.system(size: isArabic ? 13 : 11, weight: .bold)).tracking(isArabic ? 0 : 1.2).textCase(isArabic ? nil : .uppercase).lineLimit(1).minimumScaleFactor(0.7)
    }

    private var title: some View {
        let next = phase == .rest || phase == .ready ? (s.mode == "rest" ? s.place : s.nextPlace) : ""
        return HStack(spacing: 7) {
            Text(next.isEmpty ? s.subject : next).font(.system(size: 14, weight: .semibold)).layoutPriority(1)
            Text(next.isEmpty ? s.lesson : s.subject).font(.system(size: 13.5, weight: .regular)).foregroundStyle(.white.opacity(0.68))
            Spacer(minLength: 0)
        }
        .lineLimit(1)
    }

    private var mainClock: Text {
        if s.paused {
            if s.mode == "stopwatch" { return Text(verbatim: clock(s.studied)) }
            return Text(verbatim: s.partLeft >= 0 ? clock(s.partLeft) : "+" + clock(-s.partLeft))
        }
        switch phase {
        case .done: return Text(verbatim: clock(max(s.studied, turned ? s.partLength : 0)))
        case .ready: return Text(verbatim: "0:00")
        case .watch: return Text(timerInterval: cardSpan(s.studyStart, s.studyStart.addingTimeInterval(12 * 3600)), countsDown: false)
        case .over, .extra: return Text(verbatim: "+") + Text(timerInterval: cardSpan(s.partEnd, s.partEnd.addingTimeInterval(8 * 3600)), countsDown: false)
        case .slide, .count, .rest: return Text(timerInterval: span, countsDown: true)
        }
    }

    // MARK: Facts

    private var facts: some View {
        let list = factList
        return ForEach(list.indices, id: \.self) { i in
            if i > 0 { Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 15).padding(.trailing, 12) }
            fact(list[i].0, list[i].1)
        }
    }

    private var factList: [(String, Text)] {
        // everything you did in this session, and whether it is still growing
        let turnedPage = turned && s.mode != "slides" && s.mode != "stopwatch" && phase != .extra
        let growing = !s.paused && !turnedPage && phase != .rest && phase != .ready && phase != .done
        let full = s.studied + (s.mode == "countdown" && turnedPage ? max(0, s.partLeft) : 0)
        let today = (w("today"), growing ? moving(s.studyStart.addingTimeInterval(-s.today)) : Text(verbatim: still(s.today + full)))
        let studied = (w("studied"), growing ? moving(s.studyStart) : Text(verbatim: still(full)))
        switch phase {
        case .watch:
            let since = (w("since"), Text(verbatim: hour(s.partStart)))
            return s.expected.map { s.paused ? [since, today] : [since, (w("doneAround"), Text(verbatim: hour($0))), today] } ?? [since, today]
        case .slide, .over: return [studied, (w("slidesDone"), Text(verbatim: "\(s.slidesDone)")), today]
        case .count: return [studied, (s.next > 0 && s.mode == "countdown" ? w("restAt") : w("rings"), Text(verbatim: s.paused ? "–" : hour(span.upperBound))), today]
        case .rest: return [studied, (w("backAt"), Text(verbatim: hour(span.upperBound))), today]
        case .extra: return [studied, (w("expected"), Text(verbatim: still(s.partLength))), today]
        case .ready, .done: return [studied, (w("rang"), Text(verbatim: hour(s.partEnd))), today]
        }
    }

    private func fact(_ title: String, _ value: Text) -> some View {
        HStack(spacing: 6) {
            Text(title).foregroundStyle(.white.opacity(0.64))
            value.fontWeight(.semibold).monospacedDigit().multilineTextAlignment(.leading)
        }
        .font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func still(_ seconds: Double) -> String {
        let m = Int(max(0, seconds) / 60)
        return m < 60 ? "\(m)\(w("m"))" : m % 60 == 0 ? "\(m / 60)\(w("h"))" : "\(m / 60)\(w("h")) \(m % 60)\(w("m"))"
    }

    /// Hours and minutes since a moment, going on by themselves. (Before iPadOS 18 only a clock with seconds can do that.)
    private func moving(_ from: Date) -> Text {
        if #available(iOS 18.0, *) {
            let style = Duration.UnitsFormatStyle(allowedUnits: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .down)).locale(Locale(identifier: isArabic ? "ar@numbers=latn" : "en_US"))
            return Text(TimeDataSource<Duration>.durationOffset(to: from), format: style)
        }
        return Text(timerInterval: cardSpan(from, from.addingTimeInterval(24 * 3600)), countsDown: false)
    }

    // MARK: Buttons

    @ViewBuilder private var buttons: some View {
        switch phase {
        case .done:
            if s.mode == "countdown", s.partLength < Self.longest { disc("plus", CardMoreIntent(), label: w("more"), text: "+15") }
            // like a tap on the card: the app opens with the saving sheet
            if let u = URL(string: "slidepace://session") { Link(destination: u) { pill(w("save"), "checkmark") }.accessibilityLabel(Text(verbatim: w("save"))) }
        case .rest, .ready:
            disc("plus", CardLongerIntent(), label: w("longer"), text: "+5")
            capsule(phase == .ready ? w("start") : w("goOn"), "play.fill", CardPauseIntent())
        default:
            if s.paused {
                capsule(w("resume"), "play.fill", CardPauseIntent())
            } else {
                disc("pause.fill", CardPauseIntent(), label: w("pause"))
                if s.mode == "slides" { capsule(w("next"), "forward.end.fill", CardNextSlideIntent()) }
            }
        }
    }

    private func disc(_ symbol: String, _ intent: some AppIntent, label: String, text: String? = nil) -> some View {
        Button(intent: intent) {
            Group {
                if let text { Text(verbatim: text).font(.system(size: 15, weight: .bold).monospacedDigit()) } else { Image(systemName: symbol).font(.system(size: 17, weight: .bold)) }
            }
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Circle().fill(.white.opacity(0.17)))
            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: label))
    }

    private func capsule(_ title: String, _ symbol: String, _ intent: some AppIntent) -> some View {
        Button(intent: intent) { pill(title, symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: title))
    }

    private func pill(_ title: String, _ symbol: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold))
            Text(verbatim: title).font(.system(size: 14.5, weight: .bold)).lineLimit(1)
        }
        .foregroundStyle(Color.cardInk)
        .padding(.horizontal, 15).frame(height: 44)
        .background(Capsule().fill(phase == .done ? Color.cardGold : .white))
        .fixedSize()
    }

    /// The longest countdown there is, in seconds: beyond it nothing can be added.
    static let longest: Double = 180 * 60
}

private extension Color {
    /// A little nearer to white, so a dark subject colour still reads on the dark card.
    func mix(_ share: Double) -> Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return Color(red: Double(r) + (1 - Double(r)) * share, green: Double(g) + (1 - Double(g)) * share, blue: Double(b) + (1 - Double(b)) * share)
    }
}
