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
        /// "slides", "stopwatch", "countdown" or "rest"
        var mode = "stopwatch"
        /// Where you are in it: "Round 2 of 4", "Slide 12".
        var place = ""
        /// The little picture of the subject, its style, and the world behind it all.
        var icon = ""
        var pixel = false
        var world = ""
        var paused = false
        /// Since when it stands still, and what for (if you said).
        var pausedAt: Date?
        var pausedFor = ""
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
        /// Study and rest by turns: how long the break after this round is, or the round after this break (0: nothing follows by itself).
        var next: Double = 0
        /// The round after that ("Round 3 of 4").
        var nextPlace = ""
        /// At zero the clock goes on, and whether it already has.
        var goesPast = false
        var past = false
    }

    /// Texts in the language chosen inside the app.
    var words: [String: String]
    var arabic: Bool
}

/// What the buttons do. The app fills these in; the widget extension leaves them empty.
enum SessionActions {
    @MainActor static var next: (@MainActor () async -> Void)?
    /// Pause or resume. In a break: back to work.
    @MainActor static var pause: (@MainActor () async -> Void)?
    /// Five more minutes.
    @MainActor static var longer: (@MainActor () async -> Void)?
    /// The time is up, and he goes on for another quarter of an hour.
    @MainActor static var more: (@MainActor () async -> Void)?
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

struct CardLongerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "5 more minutes"
    static var isDiscoverable: Bool { false }
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        await SessionActions.longer?()
        return .result()
    }
}

struct CardMoreIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "15 more minutes"
    static var isDiscoverable: Bool { false }
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        await SessionActions.more?()
        return .result()
    }
}
