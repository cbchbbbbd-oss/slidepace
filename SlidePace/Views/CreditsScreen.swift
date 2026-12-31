import SwiftUI

/// Whose photographs and drawings the app is made of, and under which terms.
struct CreditsScreen: View {
    struct Work: Identifiable { let title, by, terms: String; var id: String { title + by } }

    static let worlds: [Work] = [
        .init(title: "Edge of the World", by: "“Odin”, Brendon Porter, Ryan Gorley and others", terms: "CC BY-SA 4.0"),
        .init(title: "Low Orbit · Earthrise · Deep Space", by: "NASA, ESA, the Hubble Heritage Team; Blue Marble by NASA Earth Observatory", terms: "Public domain"),
        .init(title: "Saturn · Desert Crossing · The Arena · Dracula's Castle · Neon City", by: "Budgie Backgrounds", terms: "CC0"),
        .init(title: "Storm Voyage", by: "acedexplorerabl", terms: "CC BY-SA 4.0"),
        .init(title: "The Great Falls", by: "Jared Erondu", terms: "CC0"),
        .init(title: "The Blue Gate", by: "Tony Webster", terms: "Unsplash"),
        .init(title: "The Expedition", by: "Aatlas", terms: "CC0"),
        .init(title: "Valley of Giants", by: "Aniket Deole", terms: "Unsplash"),
        .init(title: "The Golden Net", by: "Quangpraha", terms: "CC0"),
        .init(title: "Forest of Light", by: "Eric Li", terms: "CC0"),
        .init(title: "Boats at Sunset", by: "“Evening Glow”, Ian Hex", terms: "LGPL 3"),
        .init(title: "Morning", by: "William Beckwith", terms: "CC BY-SA 4.0"),
        .init(title: "Sakura · Pixel Sakura", by: "“Scarlet Tree”, axo1otl", terms: "CC BY-SA 4.0"),
        .init(title: "The Abyss", by: "NG", terms: "Unsplash"),
        .init(title: "Firefly Forest", by: "“Path”, Risto Saukonpää", terms: "LGPL 3"),
        .init(title: "Aurora", by: "Ian Beckley", terms: "Unsplash"),
        .init(title: "Ember Canyon", by: "Ashim D'Silva", terms: "Unsplash"),
        .init(title: "Golden Dunes", by: "Jared Evans", terms: "Unsplash"),
        .init(title: "Snowfall", by: "ezspain", terms: "CC BY-SA 4.0"),
        .init(title: "Lantern Lake", by: "Paul Carmona", terms: "Unsplash"),
        .init(title: "Rainy Window", by: "Matthias Ripp", terms: "CC0"),
        .init(title: "Autumn", by: "gregor", terms: "CC BY-SA 4.0"),
        .init(title: "Turquoise Shore", by: "Nattu Adnan", terms: "Unsplash"),
        .init(title: "Coffee House", by: "Kari Shea", terms: "CC0"),
    ]
    static let rest: [Work] = [
        .init(title: "Painted icons", by: "Fluent Emoji, Microsoft", terms: "MIT"),
        .init(title: "Lettering", by: "Silkscreen, Bricolage Grotesque, Fraunces, Cinzel, Reem Kufi, Zen Maru Gothic, Alexandria, Instrument Serif, Chakra Petch, EB Garamond, Libre Caslon, Playfair Display, UnifrakturCook, Amiri", terms: "SIL OFL 1.1"),
        .init(title: "The sound of paper", by: "“RPG Audio”, Kenney", terms: "CC0"),
        .init(title: "The library", by: "Drawn with three.js, its authors; words divided by hyphen, Yevhen Tiurin, with the patterns of Gerard D.C. Kuiken", terms: "MIT, ISC"),
        .init(title: "The kingdom", by: "Drawn with three.js, its authors; many of its houses, trees, animals and people began as free models by Quaternius; sounds by Kenney, rubberduck and the friends of OpenGameArt", terms: "MIT, CC0"),
    ]

    @Environment(\.theme) private var theme

    var body: some View {
        List {
            Group {
                Section {
                    ForEach(CreditsScreen.worlds, content: row)
                } header: { Text("The worlds") } footer: {
                    Text("Every picture was changed for Trace: cut, coloured, and set in motion. Pictures under CC BY-SA 4.0 stay under it in their new form.")
                }
                Section { ForEach(CreditsScreen.rest, content: row) } header: { Text("Icons, lettering, sound") }
            }
            .themedRows()
        }
        .scrollContentBackground(.hidden)
        .background(WorldBackdrop(style: .list))
        .navigationTitle(Text("Pictures and thanks"))
    }

    private func row(_ w: Work) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: w.title.components(separatedBy: " · ").map(Lang.t).joined(separator: " · ")).font(.headline)
                Text(verbatim: w.by).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(verbatim: w.terms).font(.caption.weight(.semibold)).foregroundStyle(theme.accent)
        }
        .accessibilityElement(children: .combine)
    }
}
