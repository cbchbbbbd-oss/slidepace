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

    static let system = Theme(id: "system", name: "Automatic", world: "Morning by day, space by night", scheme: nil, background: nil, card: nil,
                              accent: Color("AccentColor"), heatHex: "#2EA043")

    static let all: [Theme] = [
        system,
        Theme(id: "light", name: "Morning", world: "Clouds, birds and far mountains", scheme: .light, background: c("#EDF2F6"), card: c("#FFFFFF"), accent: c("#2F6FB2"), heatHex: "#2EA043"),
        Theme(id: "dark", name: "Deep Space", world: "A sky of falling stars", scheme: .dark, background: c("#05060F"), card: c("#10132A"), accent: c("#9DB4FF"), heatHex: "#6C8CFF", face: .wide),
        Theme(id: "sakura", name: "Sakura", world: "A cherry tree over the lake", scheme: .light, background: c("#FBDCE2"), card: c("#FFF8F8"), accent: c("#B93A62"), heatHex: "#D95C89", face: .maru, radius: 24),
        Theme(id: "pixel", name: "Pixel Sakura", world: "Petals, pixel by pixel", scheme: .light, background: c("#FDCBCA"), card: c("#FFFFFF"), accent: c("#D8434A"), heatHex: "#F25F5C", face: .silkscreen, radius: 0, pixel: true),
        Theme(id: "midnight-blue", name: "The Abyss", world: "Jellyfish, light shafts and a whale", scheme: .dark, background: c("#021026"), card: c("#071C3A"), accent: c("#5CC4FF"), heatHex: "#3B9BF6", face: .wide, radius: 22),
        Theme(id: "midnight-green", name: "Firefly Forest", world: "Fireflies under the moon", scheme: .dark, background: c("#04100D"), card: c("#0A2019"), accent: c("#A8E05F"), heatHex: "#4CC38A"),
        Theme(id: "midnight-violet", name: "Aurora", world: "Northern lights on still water", scheme: .dark, background: c("#0B0620"), card: c("#181036"), accent: c("#B79CFF"), heatHex: "#7FE3B4", face: .wide, radius: 20),
        Theme(id: "ember", name: "Volcano", world: "Lava, smoke and rising embers", scheme: .dark, background: c("#120505"), card: c("#26100C"), accent: c("#FF8A3D"), heatHex: "#FF6B35", face: .narrow, radius: 8),
        Theme(id: "gold", name: "Golden Dunes", world: "A caravan under the crescent", scheme: .dark, background: c("#15100F"), card: c("#2A1D13"), accent: c("#F0B954"), heatHex: "#EAB308", face: .kufi, radius: 14),
        Theme(id: "tokyo-night", name: "Neon City", world: "Neon signs, rain and the night train", scheme: .dark, background: c("#1A1B26"), card: c("#1F2136"), accent: c("#7DCFFF"), heatHex: "#F7768E", face: .chakra, radius: 6),
        Theme(id: "dracula", name: "Dracula's Castle", world: "Bats around a full moon", scheme: .dark, background: c("#1B1828"), card: c("#2A2440"), accent: c("#FF9AD5"), heatHex: "#BD93F9", face: .cinzel, radius: 10),
        Theme(id: "nord", name: "Snowfall", world: "A warm cabin in the snow", scheme: .dark, background: c("#2E3440"), card: c("#2F3949"), accent: c("#9FD8E8"), heatHex: "#88C0D0", radius: 16),
        Theme(id: "rose-pine", name: "Lantern Lake", world: "Paper lanterns over the water", scheme: .dark, background: c("#191724"), card: c("#262138"), accent: c("#F6B79B"), heatHex: "#EB6F92", face: .instrument, radius: 20),
        Theme(id: "catppuccin", name: "Rainy Window", world: "City lights through the rain", scheme: .dark, background: c("#1E1E2E"), card: c("#27273B"), accent: c("#CBA6F7"), heatHex: "#A6E3A1", face: .maru, radius: 20),
        Theme(id: "gruvbox", name: "Autumn", world: "Maple leaves at sunset", scheme: .dark, background: c("#282828"), card: c("#33281F"), accent: c("#FABD2F"), heatHex: "#FE8019", face: .fraunces, radius: 12),
        Theme(id: "solarized", name: "Sea at Dawn", world: "A sailing boat at sunrise", scheme: .light, background: c("#FDF6E3"), card: c("#FFFDF5"), accent: c("#1F6F8B"), heatHex: "#2A9D8F", radius: 18),
        Theme(id: "paper", name: "Paper & Coffee", world: "Ink, steam and a paper plane", scheme: .light, background: c("#F5F1E8"), card: c("#FFFDF8"), accent: c("#8B5E34"), heatHex: "#8B5E34", face: .fraunces, radius: 6),
    ]

    static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? system }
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
