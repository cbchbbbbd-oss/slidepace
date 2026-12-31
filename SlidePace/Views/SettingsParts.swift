import SwiftUI

/// The sections of Settings in the order they stand, as on the laptop.
enum SettingsPane: String, CaseIterable, Identifiable {
    case look, study, goals, library, laptop, forest, iPad
    var id: String { rawValue }
    /// The English name, which is also the key of its translation.
    var key: String {
        switch self {
        case .look: return "Look"
        case .study: return "While you study"
        case .goals: return "Goals"
        case .library: return "The library"
        case .laptop: return "The laptop"
        case .forest: return "Forest"
        case .iPad: return "This iPad"
        }
    }
    var title: String { Lang.t(key) }
    var symbol: String {
        switch self {
        case .look: return "paintpalette"
        case .study: return "timer"
        case .goals: return "target"
        case .library: return "books.vertical"
        case .laptop: return "laptopcomputer"
        case .forest: return "tree"
        case .iPad: return "ipad"
        }
    }
}

/// A row of Settings as the search knows it: its name and the other words it can be found by, all English keys.
struct SettingsRowKey {
    let key: String
    var words: [String] = []
}

/// A group of rows, with the section it stands in.
struct SettingsGroupKey {
    let pane: SettingsPane
    let key: String
    let rows: [SettingsRowKey]
}

/// What the search of Settings looks through. The words are English keys: each is found in English and in Arabic.
enum SettingsIndex {
    static let groups: [SettingsGroupKey] = [
        SettingsGroupKey(pane: .look, key: "Appearance", rows: [
            SettingsRowKey(key: "Theme", words: ["World", "Dark", "Light"]),
            SettingsRowKey(key: "App icon", words: ["Trace", "Brown and gold", "Black and white", "White and black", "Plum and copper", "Navy and silver", "Green and gold", "Burgundy and rose", "Sand and coffee"]),
            SettingsRowKey(key: "Icon style", words: ["Painted", "Pixel", "Automatic"]),
            SettingsRowKey(key: "Language", words: ["English", "Arabic", "العربية"]),
        ]),
        SettingsGroupKey(pane: .look, key: "World", rows: [
            SettingsRowKey(key: "Living world"),
            SettingsRowKey(key: "Movement"),
            SettingsRowKey(key: "While studying too"),
            SettingsRowKey(key: "Rests when you don't touch the screen"),
            SettingsRowKey(key: "Grows with today's hours"),
            SettingsRowKey(key: "The study page", words: ["Journeys", "Night sky", "The dial", "Where to?", "The timer"]),
            SettingsRowKey(key: "See the worlds full screen"),
        ]),
        SettingsGroupKey(pane: .look, key: "Heatmap", rows: [
            SettingsRowKey(key: "Heatmap", words: ["Colour"]),
        ]),
        SettingsGroupKey(pane: .study, key: "Notices", rows: [
            SettingsRowKey(key: "What drops down at the top", words: ["Notices", "All", "Only what matters", "Off", "Achievement unlocked"]),
        ]),
        SettingsGroupKey(pane: .study, key: "When a slide's time is up", rows: [
            SettingsRowKey(key: "Sound"),
            SettingsRowKey(key: "Play sound"),
            SettingsRowKey(key: "Remind me", words: ["Once", "Every minute"]),
        ]),
        SettingsGroupKey(pane: .study, key: "Studying", rows: [
            SettingsRowKey(key: "Session on the Lock Screen"),
            SettingsRowKey(key: "Floating window when I leave the app"),
            SettingsRowKey(key: "Floating window", words: ["Ring", "Flip clock", "Hourglass", "Candle", "Record player", "Moon", "Cherry tree", "Cassette"]),
            SettingsRowKey(key: "Keep the screen awake"),
            SettingsRowKey(key: "Kingdom news outside the game"),
        ]),
        SettingsGroupKey(pane: .study, key: "The bell", rows: [
            SettingsRowKey(key: "Bell rings like an alarm"),
            SettingsRowKey(key: "When the time is up"),
            SettingsRowKey(key: "How loud"),
            SettingsRowKey(key: "Listen"),
        ]),
        SettingsGroupKey(pane: .study, key: "Calm sounds", rows: [
            SettingsRowKey(key: "Under your study", words: ["Rain", "Brown noise", "The sea", "Aeroplane cabin", "Wind in trees"]),
            SettingsRowKey(key: "How loud the calm sound is"),
        ]),
        SettingsGroupKey(pane: .study, key: "Stops", rows: [
            SettingsRowKey(key: "Ask me what it was"),
            SettingsRowKey(key: "Call me back"),
            SettingsRowKey(key: "Add your own reason", words: ["Lost time", "Needed time"]),
            SettingsRowKey(key: "Where the time goes"),
        ]),
        SettingsGroupKey(pane: .goals, key: "Your goals", rows: [
            SettingsRowKey(key: "Daily goal"),
            SettingsRowKey(key: "Weekly goal"),
        ]),
        SettingsGroupKey(pane: .goals, key: "Plan and challenges", rows: [
            SettingsRowKey(key: "A lesson / PDF takes"),
            SettingsRowKey(key: "The week begins on"),
            SettingsRowKey(key: "Each day's lectures on the home screen"),
            SettingsRowKey(key: "Committees and lessons"),
        ]),
        SettingsGroupKey(pane: .library, key: "Library", rows: [
            SettingsRowKey(key: "Open the library"),
            SettingsRowKey(key: "Tell me when a chapter is written"),
            SettingsRowKey(key: "Your name"),
            SettingsRowKey(key: "Covers"),
        ]),
        SettingsGroupKey(pane: .laptop, key: "Backup to Google Drive", rows: [
            SettingsRowKey(key: "Save and test", words: ["Relay link (ends with /exec)", "Token"]),
            SettingsRowKey(key: "Last saved to Drive"),
            SettingsRowKey(key: "Save to Google Drive now"),
            SettingsRowKey(key: "Restore from Google Drive"),
            SettingsRowKey(key: "Connect a laptop", words: ["Remove link and token"]),
            SettingsRowKey(key: "Restore from a file", words: ["Share a backup file"]),
        ]),
        SettingsGroupKey(pane: .forest, key: "Forest", rows: [
            SettingsRowKey(key: "Sign in with my Forest account", words: ["Older account: email and password", "Disconnect Forest"]),
            SettingsRowKey(key: "Plant a tree for every session"),
            SettingsRowKey(key: "Bring in new Forest sessions"),
            SettingsRowKey(key: "Sync with Forest now", words: ["Bring in everything again and check it", "Today in Forest"]),
        ]),
        SettingsGroupKey(pane: .iPad, key: "One tap = next slide, from any app", rows: [
            SettingsRowKey(key: "Open Shortcuts"),
        ]),
        SettingsGroupKey(pane: .iPad, key: "Backup folder (iCloud Drive or a drive)", rows: [
            SettingsRowKey(key: "Choose a folder", words: ["Folder", "Save now", "Choose another folder"]),
        ]),
        SettingsGroupKey(pane: .iPad, key: "New achievements and challenges", rows: [
            SettingsRowKey(key: "Check for new content", words: ["Extra achievements", "Extra quotes", "Add a content file"]),
        ]),
        SettingsGroupKey(pane: .iPad, key: "Sanad", rows: [
            SettingsRowKey(key: "Send after every session", words: ["Send a test", "Secret (optional)"]),
        ]),
        SettingsGroupKey(pane: .iPad, key: "Your data", rows: [
            SettingsRowKey(key: "Save a full backup file", words: ["Restore from a backup file", "Export study log (CSV)", "Export everything (JSON)", "Sessions saved"]),
        ]),
        SettingsGroupKey(pane: .iPad, key: "Archived subjects", rows: [
            SettingsRowKey(key: "Bring back"),
        ]),
        SettingsGroupKey(pane: .iPad, key: "About", rows: [
            SettingsRowKey(key: "Pictures and thanks", words: ["Version"]),
        ]),
    ]

    /// The Arabic of a key, whatever language the app is in now.
    private static let arabicBundle = Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:))
    static func arabic(_ key: String) -> String {
        // a key without a translation comes back as the value given, never as the key itself
        let v = arabicBundle?.localizedString(forKey: key, value: "\u{0}", table: nil) ?? "\u{0}"
        return v == "\u{0}" ? "" : v
    }

    /// Lower case, without vowel signs or accents, and the letters people write either way made one.
    static func normalize(_ s: String) -> String {
        var t = s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        t.unicodeScalars.removeAll { (0x064B...0x065F).contains($0.value) || $0.value == 0x0670 || $0.value == 0x0640 }
        for (a, b) in [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ة", "ه"), ("ى", "ي")] { t = t.replacingOccurrences(of: a, with: b) }
        return t
    }

    /// The rows every word of the search is in, by their keys; nil while nothing is searched for.
    static func hits(_ query: String, translate: (String) -> String = SettingsIndex.arabic) -> Set<String>? {
        let words = normalize(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return nil }
        var out = Set<String>()
        for g in groups {
            for r in g.rows {
                let hay = normalize(([g.pane.key, g.key, r.key] + r.words).map { "\($0) \(Lang.t($0)) \(translate($0))" }.joined(separator: " "))
                if words.allSatisfy({ hay.contains($0) }) { out.insert(r.key) }
            }
        }
        return out
    }

    /// Whether a group has a row the search found.
    static func shows(group key: String, hits: Set<String>?) -> Bool {
        guard let hits else { return true }
        return groups.first { $0.key == key }?.rows.contains { hits.contains($0.key) } ?? false
    }
}

/// The list of sections at the start of Settings on a wide screen. A tap brings its groups to the top beside it.
struct SettingsSidebar: View {
    let selected: SettingsPane
    let pick: (SettingsPane) -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(SettingsPane.allCases) { p in
                    Button { pick(p) } label: {
                        Label { Text(verbatim: p.title) } icon: { Image(systemName: p.symbol).foregroundStyle(theme.accent) }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.horizontal, 12)
                            .background(p == selected ? Color.primary.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(p == selected ? .isSelected : [])
                    .accessibilityIdentifier("settingsPane-\(p.rawValue)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 20)
        }
    }
}

/// A row that takes you to one section, for the list at the start on a narrow screen.
struct SettingsPaneLink: View {
    let pane: SettingsPane
    let go: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: go) {
            Label { Text(verbatim: pane.title).foregroundStyle(.primary) } icon: { Image(systemName: pane.symbol).foregroundStyle(theme.accent) }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("settingsPane-\(pane.rawValue)")
    }
}

extension View {
    /// Headings and small print that lie on the picture itself, not on a card. The system makes them pale; over a dark rock nobody could read them.
    func overPicture() -> some View { foregroundStyle(Color(uiColor: .label).opacity(0.74)) }
}

/// A group's header; the first group of a section also carries the section's name.
struct SettingsHead: View {
    var pane: SettingsPane? = nil
    let title: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let pane {
                Text(verbatim: pane.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .label))
                    .textCase(nil)
                    .padding(.top, 12)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(title)
        }
    }
}
