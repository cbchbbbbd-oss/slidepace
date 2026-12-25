import ActivityKit
import SwiftUI
import WidgetKit

/// The session's card in the system: Lock Screen and Notification Center on iPad.
struct SessionCardWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SessionCardAttributes.self) { context in
            SessionCardView(words: context.attributes.words, s: context.state, stale: context.isStale, isArabic: context.attributes.arabic)
                .activityBackgroundTint(Color.cardInk)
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
                Image(systemName: s.mode == "stopwatch" ? "stopwatch" : s.mode == "rest" ? "cup.and.saucer" : "hourglass").foregroundStyle(Color(card: s.colorHex))
            }
            .widgetURL(URL(string: "slidepace://session"))
        }
    }

    private func small(_ s: SessionCardAttributes.ContentState) -> Text {
        if s.paused { return Text(Image(systemName: "pause.fill")) }
        return s.mode == "stopwatch" ? Text(timerInterval: cardSpan(s.studyStart, s.studyStart.addingTimeInterval(12 * 3600)), countsDown: false)
            : Text(timerInterval: cardSpan(s.partStart, s.partEnd), countsDown: true)
    }
}
