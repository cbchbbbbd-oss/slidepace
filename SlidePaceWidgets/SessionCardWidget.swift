import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

private extension Color {
    init(card hex: String) {
        let v = UInt32(hex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x2F6FB2
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
    static let cardInk = Color(red: 0.045, green: 0.055, blue: 0.085)
    static let cardOver = Color(red: 1, green: 0.42, blue: 0.38)
    static let cardGold = Color(red: 1, green: 0.79, blue: 0.33)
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
private func span(_ a: Date, _ b: Date) -> ClosedRange<Date> { a <= b ? a...b : a...a.addingTimeInterval(1) }

/// The card: what you study, the clock that matters now, and one tap for the next slide or a pause.
struct SessionCardView: View {
    let words: [String: String]
    let s: SessionCardAttributes.ContentState
    /// The slide's time (or the countdown) has passed since the app last spoke.
    let stale: Bool
    var isArabic = false

    private var tint: Color { Color(card: s.colorHex) }
    private var done: Bool { s.finished || (s.mode == "countdown" && stale && !s.paused) }
    private var over: Bool { s.mode == "slides" && !s.paused && (stale || Date() >= s.partEnd) }
    private var ink: Color { done ? Color.cardGold : over ? Color.cardOver : Color.white }
    private func w(_ key: String) -> String { words[key] ?? key }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle().fill(tint).frame(width: 9, height: 9).alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                Text(s.subject).font(.system(size: 17, weight: .bold)).lineLimit(1)
                if !s.lesson.isEmpty { Text(s.lesson).font(.system(size: 14, weight: .medium)).foregroundStyle(.white.opacity(0.62)).lineLimit(1) }
                Spacer(minLength: 6)
                Text(status).font(.system(size: 13, weight: .semibold)).foregroundStyle(done ? Color.cardGold : over ? Color.cardOver : Color.white.opacity(0.75)).lineLimit(1).layoutPriority(1)
            }
            HStack(alignment: .center, spacing: 10) {
                mainClock
                    .font(.system(size: 44, weight: .bold).width(.expanded))
                    .monospacedDigit()
                    .foregroundStyle(s.paused && !done ? Color.white.opacity(0.5) : ink)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, .leftToRight)
                if !done { buttons }
            }
            .frame(height: 46)
            bar
            HStack(alignment: .top, spacing: 10) { facts }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18).padding(.vertical, 14)
        .environment(\.layoutDirection, isArabic ? .rightToLeft : .leftToRight)
    }

    private var status: String {
        if done { return w("done") }
        if s.paused { return w("paused") }
        switch s.mode {
        case "slides": return over ? w("flip") : w("slide") + " \(s.slidesDone + 1)"
        case "countdown": return w("countdown")
        default: return w("stopwatch")
        }
    }

    private var mainClock: Text {
        if done { return Text(verbatim: clock(s.partLength)) }
        switch s.mode {
        case "stopwatch":
            return s.paused ? Text(verbatim: clock(s.studied)) : Text(timerInterval: span(s.studyStart, s.studyStart.addingTimeInterval(12 * 3600)), countsDown: false)
        case "slides" where over:
            return Text(verbatim: "+") + Text(timerInterval: span(s.partEnd, s.partEnd.addingTimeInterval(8 * 3600)), countsDown: false)
        default:
            if s.paused { return Text(verbatim: s.partLeft >= 0 ? clock(s.partLeft) : "+" + clock(-s.partLeft)) }
            return Text(timerInterval: span(s.partStart, s.partEnd), countsDown: true)
        }
    }

    @ViewBuilder private var bar: some View {
        if s.mode == "stopwatch" {
            Capsule().fill(tint).frame(height: 4).opacity(s.paused ? 0.35 : 1)
        } else if s.paused || done || over {
            ProgressView(value: done || over ? 1 : min(1, max(0, 1 - s.partLeft / max(1, s.partLength)))).tint(done ? Color.cardGold : over ? Color.cardOver : tint)
        } else {
            ProgressView(timerInterval: span(s.partStart, s.partEnd), countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() }).tint(tint)
        }
    }

    @ViewBuilder private var facts: some View {
        if s.mode != "stopwatch" {
            fact(w("studied"), s.paused || done ? Text(verbatim: clock(done ? s.partLength : s.studied)) : Text(timerInterval: span(s.studyStart, s.studyStart.addingTimeInterval(12 * 3600)), countsDown: false))
        } else if let e = s.expected, !s.paused {
            fact(w("doneAround"), Text(verbatim: hour(e)))
        } else {
            fact(w("since"), Text(verbatim: hour(s.partStart)))
        }
        if s.mode == "slides" { fact(w("slidesDone"), Text(verbatim: "\(s.slidesDone)")) }
        if s.mode == "countdown" { fact(done ? w("rang") : w("rings"), Text(verbatim: s.paused && !done ? "–" : hour(s.partEnd))) }
        let start = s.studyStart.addingTimeInterval(-s.today)
        fact(w("today"), s.paused || done ? Text(verbatim: clock(s.today + (done ? s.partLength : s.studied))) : Text(timerInterval: span(start, start.addingTimeInterval(24 * 3600)), countsDown: false))
    }

    private func fact(_ title: String, _ value: Text) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            value.font(.system(size: 16, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                .multilineTextAlignment(isArabic ? .trailing : .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var buttons: some View {
        Button(intent: CardPauseIntent()) {
            Image(systemName: s.paused ? "play.fill" : "pause.fill").font(.system(size: 17, weight: .bold))
                .frame(width: s.mode == "slides" ? 44 : 92, height: 44)
                .background(Capsule().fill(s.mode == "slides" ? Color.white.opacity(0.16) : tint))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: s.paused ? w("resume") : w("pause")))
        if s.mode == "slides" && !s.paused {
            Button(intent: CardNextSlideIntent()) {
                Label { Text(verbatim: w("next")).font(.system(size: 15, weight: .bold)) } icon: { Image(systemName: "forward.end.fill").font(.system(size: 13, weight: .bold)) }
                    .padding(.horizontal, 16).frame(height: 44)
                    .background(Capsule().fill(over ? Color.cardOver : tint))
            }
            .buttonStyle(.plain)
        }
    }
}

struct SessionCardWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SessionCardAttributes.self) { context in
            SessionCardView(words: context.attributes.words, s: context.state, stale: context.isStale, isArabic: context.attributes.arabic)
                .activityBackgroundTint(Color.cardInk.opacity(0.86))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "slidepace://session"))
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    SessionCardView(words: context.attributes.words, s: s, stale: context.isStale, isArabic: context.attributes.arabic)
                }
            } compactLeading: {
                Circle().fill(Color(card: s.colorHex)).frame(width: 12, height: 12)
            } compactTrailing: {
                small(s).frame(maxWidth: 52)
            } minimal: {
                Image(systemName: s.mode == "stopwatch" ? "stopwatch" : "hourglass").foregroundStyle(Color(card: s.colorHex))
            }
            .widgetURL(URL(string: "slidepace://session"))
        }
    }

    private func small(_ s: SessionCardAttributes.ContentState) -> Text {
        if s.paused { return Text(Image(systemName: "pause.fill")) }
        return s.mode == "stopwatch" ? Text(timerInterval: span(s.studyStart, s.studyStart.addingTimeInterval(12 * 3600)), countsDown: false)
            : Text(timerInterval: span(s.partStart, s.partEnd), countsDown: true)
    }
}
