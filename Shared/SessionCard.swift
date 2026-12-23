import ActivityKit
import AppIntents
import SwiftUI

/// The running session as it appears on the Lock Screen and in Notification Center.
/// Its clocks move by themselves: the app hands over dates and can go to sleep.
struct SessionCardAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var subject = ""
        var lesson = ""
        var colorHex = "#2F6FB2"
        /// "slides", "stopwatch" or "countdown"
        var mode = "stopwatch"
        var paused = false
        /// The countdown reached zero.
        var finished = false
        /// Now minus the time studied, so a clock counting up from here shows the study time.
        var studyStart = Date()
        var studied: Double = 0
        /// The slide's time, or the whole countdown.
        var partStart = Date()
        var partEnd = Date()
        var partLeft: Double = 0
        var partLength: Double = 0
        var slidesDone = 0
        /// Studied today before this session.
        var today: Double = 0
        /// Stopwatch with planned pages: when they should be done.
        var expected: Date?
    }

    /// Texts in the language chosen inside the app.
    var words: [String: String]
    var arabic: Bool
}

/// What the buttons do. The app fills these in; the widget extension leaves them empty.
enum SessionActions {
    @MainActor static var next: (@MainActor () async -> Void)?
    @MainActor static var pause: (@MainActor () async -> Void)?
}

// These run inside the app without opening it.

struct CardNextSlideIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Next slide"
    static var isDiscoverable: Bool { false }
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        await SessionActions.next?()
        return .result()
    }
}

struct CardPauseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pause or resume"
    static var isDiscoverable: Bool { false }
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        await SessionActions.pause?()
        return .result()
    }
}
