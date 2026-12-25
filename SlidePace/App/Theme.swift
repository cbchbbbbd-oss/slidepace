import SwiftUI

/// The lettering a theme uses for titles and big numbers. Arabic always gets a proper Arabic face.
enum DisplayFace: Equatable {
    /// Apple's font, stretched or squeezed.
    case wide, narrow
    case custom(String, scale: CGFloat)

    static let bricolage = DisplayFace.custom("SPBricolage-Bold", scale: 1)
    static let fraunces = DisplayFace.custom("SPFraunces-SemiBold", scale: 1)
    static let cinzel = DisplayFace.custom("SPCinzel-Bold", scale: 0.94)
    static let kufi = DisplayFace.custom("SPReemKufi-SemiBold", scale: 1.04)
    static let maru = DisplayFace.custom("SPZenMaru-Bold", scale: 1)
    static let instrument = DisplayFace.custom("SPInstrument-Regular", scale: 1.16)
    static let chakra = DisplayFace.custom("SPChakra-SemiBold", scale: 1.02)
    static let silkscreen = DisplayFace.custom("Silkscreen-Regular", scale: 0.8)
}

/// A theme: colours, lettering, the shape of its panels, and the living world behind it.
struct Theme: Identifiable, Equatable {
    /// Where it stands when you choose one.
    enum Shelf: String, CaseIterable, Identifiable {
        case mine, cinema, mood
        var id: String { rawValue }
        var title: String { self == .mine ? "My backgrounds" : self == .cinema ? "Cinema" : "Moods" }
    }

    let id: String
    let name: String
    /// What lives behind the app in this theme.
    let world: String
    /// nil = follow the iPad's light/dark setting.
    let scheme: ColorScheme?
    let background: Color?
    let card: Color?
    let accent: Color
    let heatHex: String
    var face: DisplayFace = .bricolage
    var radius: CGFloat = 18
    /// Hard black borders, square corners and a pixel font for numbers.
    var pixel = false
    var group: Shelf = .mood
    /// Name and world in Arabic, for themes that come from a file.
    var arabic: (String, String)? = nil

    static func == (a: Theme, b: Theme) -> Bool { a.id == b.id && a.name == b.name && a.accent == b.accent && a.background == b.background && a.scheme == b.scheme }

    var title: String { Lang.isArabic ? arabic?.0 ?? Lang.t(name) : Lang.t(name) }
    var place: String { Lang.isArabic ? arabic?.1 ?? Lang.t(world) : Lang.t(world) }

    var bg: Color { background ?? Color(uiColor: .systemGroupedBackground) }
    var cardColor: Color { card ?? Color(uiColor: .secondarySystemGroupedBackground) }
    var isDark: Bool { scheme == .dark }
    /// Text on top of the accent colour: the dark worlds have light accents.
    var onAccent: Color { isDark ? bg : .white }

    /// The name of the world to show ("system" becomes the light or dark one).
    func worldID(_ scheme: ColorScheme) -> String { id == "system" ? (scheme == .dark ? "dark" : "light") : id }

    /// Big numbers, in the theme's own lettering.
    func numberFont(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        switch face {
        case .wide: return .system(size: size * 0.92, weight: weight).width(.expanded).monospacedDigit()
        case .narrow: return .system(size: size * 1.12, weight: .black).width(.compressed).monospacedDigit()
        case .custom(let n, let k): return .custom(n, fixedSize: size * k)
        }
    }

    /// Titles. Arabic text uses an Arabic display face.
    func titleFont(_ size: CGFloat) -> Font {
        if Lang.isArabic { return .custom(id == "gold" || id == "dracula" ? "SPReemKufi-SemiBold" : "SPAlexandria-SemiBold", size: size * 0.92) }
        switch face {
        case .wide: return .system(size: size * 0.92, weight: .bold).width(.expanded)
        case .narrow: return .system(size: size * 1.12, weight: .black).width(.compressed)
        case .custom(let n, let k): return .custom(n, size: size * k)
        }
    }

    private static func c(_ hex: String) -> Color { Color(hex: hex)! }

    static let system = Theme(id: "system", name: "Automatic", world: "A mountain lake by day, deep space by night", scheme: nil, background: nil, card: nil,
                              accent: Color("AccentColor"), heatHex: "#2EA043")

    /// Every theme there is: the app's own, the ones packed beside it, and yours.
    @MainActor static var all: [Theme] {
        let packed = WorldLibrary.shared.packed
        let known = Set(builtIn.map(\.id))
        return builtIn.map { t in packed.first { $0.id == t.id } ?? t } + packed.filter { !known.contains($0.id) } + WorldLibrary.shared.mine.map(\.theme)
    }

    static let builtIn: [Theme] = [
        system,
        // from real photographs
        Theme(id: "edge", name: "Edge of the World", world: "Northern lights over the last rock in the sea", scheme: .dark, background: c("#04110F"), card: c("#0A211E"), accent: c("#5FE3B2"), heatHex: "#3FC796", face: .cinzel, radius: 10, group: .cinema),
        Theme(id: "orbit", name: "Low Orbit", world: "A continent at night, photographed from the space station", scheme: .dark, background: c("#03060E"), card: c("#0B1424"), accent: c("#FFC766"), heatHex: "#F0A93B", face: .wide, radius: 20, group: .cinema),
        Theme(id: "earthrise", name: "Earthrise", world: "Home, seen from the edge of the Moon", scheme: .dark, background: c("#050506"), card: c("#15171C"), accent: c("#7FB8FF"), heatHex: "#5B9DF0", face: .wide, radius: 18, group: .cinema),
        Theme(id: "saturn", name: "Saturn", world: "The rings, as the Cassini probe saw them", scheme: .dark, background: c("#050403"), card: c("#1A150D"), accent: c("#EBCB8B"), heatHex: "#D9AE5F", face: .wide, radius: 22, group: .cinema),
        Theme(id: "voyage", name: "Storm Voyage", world: "A tall ship, rain and far lightning", scheme: .dark, background: c("#0B1016"), card: c("#17212B"), accent: c("#9CC3E0"), heatHex: "#7FA9C9", face: .cinzel, radius: 8, group: .cinema),
        Theme(id: "falls", name: "The Great Falls", world: "One man, a wall of water and a rainbow", scheme: .dark, background: c("#15100E"), card: c("#2A211C"), accent: c("#FFD08A"), heatHex: "#E8AE55", face: .bricolage, radius: 18, group: .cinema),
        Theme(id: "gate", name: "The Blue Gate", world: "Light running through a tunnel of frames", scheme: .dark, background: c("#02131A"), card: c("#08242E"), accent: c("#6FE3FF"), heatHex: "#35C3E8", face: .chakra, radius: 6, group: .cinema),
        Theme(id: "arena", name: "The Arena", world: "The Colosseum at the hour of torches", scheme: .dark, background: c("#0B1218"), card: c("#1A222A"), accent: c("#FFB454"), heatHex: "#F0932B", face: .cinzel, radius: 8, group: .cinema),
        Theme(id: "dune", name: "Desert Crossing", world: "Travellers on a burning dune", scheme: .dark, background: c("#1A0E08"), card: c("#33190D"), accent: c("#FFB27A"), heatHex: "#FF8A4C", face: .kufi, radius: 14, group: .cinema),
        Theme(id: "expedition", name: "The Expedition", world: "Twenty-two people against the snow", scheme: .light, background: c("#DCE6F2"), card: c("#F8FBFF"), accent: c("#2C5E93"), heatHex: "#3B7DBF", face: .narrow, radius: 10, group: .cinema),
        Theme(id: "valley", name: "Valley of Giants", world: "Granite walls above a sea of mist", scheme: .dark, background: c("#0B1114"), card: c("#1A2327"), accent: c("#F2B98A"), heatHex: "#E08E57", face: .fraunces, radius: 14, group: .cinema),
        Theme(id: "fisher", name: "The Golden Net", world: "A fisherman and the last light", scheme: .dark, background: c("#100D07"), card: c("#251D0E"), accent: c("#FFD15C"), heatHex: "#F2B41F", face: .fraunces, radius: 16, group: .cinema),
        Theme(id: "rays", name: "Forest of Light", world: "Sunbeams between old trees", scheme: .dark, background: c("#0E0F08"), card: c("#22241A"), accent: c("#E9D985"), heatHex: "#C8B84E", face: .fraunces, radius: 16, group: .cinema),
        Theme(id: "harbour", name: "Boats at Sunset", world: "Rowing boats asleep on the shore", scheme: .dark, background: c("#110D0D"), card: c("#272021"), accent: c("#FFB067"), heatHex: "#F08A3C", face: .instrument, radius: 18, group: .cinema),
        // moods
        Theme(id: "light", name: "Morning", world: "A white peak and its mirror", scheme: .light, background: c("#E4EEF6"), card: c("#FFFFFF"), accent: c("#2F6FB2"), heatHex: "#2EA043"),
        Theme(id: "dark", name: "Deep Space", world: "A bubble of blue gas, photographed by Hubble", scheme: .dark, background: c("#05060F"), card: c("#10132A"), accent: c("#8FC7FF"), heatHex: "#6C8CFF", face: .wide),
        Theme(id: "sakura", name: "Sakura", world: "An old cherry tree in full bloom", scheme: .light, background: c("#FBDCE2"), card: c("#FFF8F8"), accent: c("#B93A62"), heatHex: "#D95C89", face: .maru, radius: 24),
        Theme(id: "pixel", name: "Pixel Sakura", world: "Petals, pixel by pixel", scheme: .light, background: c("#FDCBCA"), card: c("#FFFFFF"), accent: c("#D8434A"), heatHex: "#F25F5C", face: .silkscreen, radius: 0, pixel: true),
        Theme(id: "midnight-blue", name: "The Abyss", world: "One jellyfish under the sunlit surface", scheme: .dark, background: c("#021026"), card: c("#071C3A"), accent: c("#5CC4FF"), heatHex: "#3B9BF6", face: .wide, radius: 22),
        Theme(id: "midnight-green", name: "Firefly Forest", world: "Fireflies and mist between the pines", scheme: .dark, background: c("#04100D"), card: c("#0A2019"), accent: c("#A8E05F"), heatHex: "#4CC38A"),
        Theme(id: "midnight-violet", name: "Aurora", world: "Curtains of light above a granite peak", scheme: .dark, background: c("#0A0A20"), card: c("#161736"), accent: c("#9FD9FF"), heatHex: "#7FE3B4", face: .wide, radius: 20),
        Theme(id: "ember", name: "Ember Canyon", world: "Glowing walls and rising sparks", scheme: .dark, background: c("#140604"), card: c("#2A110B"), accent: c("#FF8A3D"), heatHex: "#FF6B35", face: .narrow, radius: 8),
        Theme(id: "gold", name: "Golden Dunes", world: "The desert under ten thousand stars", scheme: .dark, background: c("#14101A"), card: c("#2A1D1B"), accent: c("#F0B954"), heatHex: "#EAB308", face: .kufi, radius: 14),
        Theme(id: "tokyo-night", name: "Neon City", world: "Towers, rain and lights on the water", scheme: .dark, background: c("#120F22"), card: c("#1F1B36"), accent: c("#B9A5FF"), heatHex: "#F7768E", face: .chakra, radius: 6),
        Theme(id: "dracula", name: "Dracula's Castle", world: "Bats around a full moon", scheme: .dark, background: c("#0D1220"), card: c("#1C2236"), accent: c("#FFB08A"), heatHex: "#BD93F9", face: .cinzel, radius: 10),
        Theme(id: "nord", name: "Snowfall", world: "Clouds pouring over a winter mountain", scheme: .dark, background: c("#1B2636"), card: c("#26344A"), accent: c("#9FD8E8"), heatHex: "#88C0D0", radius: 16),
        Theme(id: "rose-pine", name: "Lantern Lake", world: "Paper lanterns rising over the water", scheme: .dark, background: c("#17111F"), card: c("#2A2036"), accent: c("#F6B79B"), heatHex: "#EB6F92", face: .instrument, radius: 20),
        Theme(id: "catppuccin", name: "Rainy Window", world: "City lights through the rain", scheme: .dark, background: c("#10151F"), card: c("#1C2431"), accent: c("#FFC08A"), heatHex: "#A6E3A1", face: .maru, radius: 20),
        Theme(id: "gruvbox", name: "Autumn", world: "Red leaves in the morning sun", scheme: .dark, background: c("#1C1712"), card: c("#33281F"), accent: c("#FABD2F"), heatHex: "#FE8019", face: .fraunces, radius: 12),
        Theme(id: "solarized", name: "Turquoise Shore", world: "Waves on white sand, from above", scheme: .light, background: c("#DDEEF3"), card: c("#FBFEFF"), accent: c("#0F6E8C"), heatHex: "#2A9D8F", radius: 18),
        Theme(id: "paper", name: "Coffee House", world: "Warm bulbs on a late evening", scheme: .dark, background: c("#120E0B"), card: c("#271E17"), accent: c("#F2B56B"), heatHex: "#C98A4B", face: .fraunces, radius: 10),
    ]

    @MainActor static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? system }
}

extension Theme {
    /// A theme written in a file, or made from your own picture.
    init(card c: ThemeCard) {
        let faces: [String: DisplayFace] = ["wide": .wide, "narrow": .narrow, "fraunces": .fraunces, "cinzel": .cinzel, "kufi": .kufi, "maru": .maru, "instrument": .instrument, "chakra": .chakra, "silkscreen": .silkscreen]
        self.init(id: c.id, name: c.name, world: c.world ?? "", scheme: c.dark ? .dark : .light, background: Color(hex: c.bg) ?? .black, card: Color(hex: c.card) ?? .gray,
                  accent: Color(hex: c.accent) ?? .orange, heatHex: c.heat ?? c.accent, face: c.face.flatMap { faces[$0] } ?? .bricolage, radius: c.radius ?? 18, pixel: c.pixel ?? false,
                  group: Shelf(rawValue: c.group ?? "") ?? .mood, arabic: c.name_ar.map { ($0, c.world_ar ?? "") })
    }
}

/// How a theme is written in a file (extra.json, or your own backgrounds).
struct ThemeCard: Codable, Equatable {
    var id: String
    var name: String
    var name_ar: String?
    var world: String?
    var world_ar: String?
    var dark: Bool
    var bg: String
    var card: String
    var accent: String
    var heat: String?
    var face: String?
    var radius: Double?
    var pixel: Bool?
    var group: String?
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.system
}

private struct WorldShownKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
    /// A world is drawn behind this screen, so panels let a little of it through.
    var worldShown: Bool {
        get { self[WorldShownKey.self] }
        set { self[WorldShownKey.self] = newValue }
    }
}

extension View {
    /// Theme background behind a Form or List.
    func themedList() -> some View { modifier(ThemedList()) }
    /// Theme colour for the rows of a Form or List section.
    func themedRows() -> some View { modifier(ThemedRows()) }
    func pixelFont(_ size: CGFloat) -> some View { font(.custom("Silkscreen-Regular", size: size)) }
}

private struct ThemedList: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(WorldBackdrop(style: .quiet))
    }
}

private struct ThemedRows: ViewModifier {
    @Environment(\.theme) private var theme
    func body(content: Content) -> some View { content.listRowBackground(theme.cardColor.opacity(theme.isDark ? 0.86 : 0.9)) }
}

/// A pixel image from the app's artwork, drawn crisp.
struct PixelArt: View {
    let name: String
    var size: CGFloat = 40
    var body: some View {
        let image = ContentStore.image(named: name).map { Image(uiImage: $0) } ?? Image(name)
        return image.resizable().interpolation(.none).scaledToFit().frame(width: size, height: size)
    }
}
