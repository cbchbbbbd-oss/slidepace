import SwiftUI

/// A colour theme for the whole app. Named themes use the published palettes of popular editor themes.
struct Theme: Identifiable, Equatable {
    let id: String
    let name: String
    /// nil = follow the iPad's light/dark setting.
    let scheme: ColorScheme?
    let background: Color?
    let card: Color?
    let accent: Color
    let heatHex: String
    /// Hard black borders, square corners and a pixel font for numbers.
    var pixel = false

    var bg: Color { background ?? Color(uiColor: .systemGroupedBackground) }
    var cardColor: Color { card ?? Color(uiColor: .secondarySystemGroupedBackground) }
    var isDark: Bool { scheme == .dark }

    func numberFont(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        pixel ? .custom("Silkscreen-Regular", size: size * 0.82) : .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    private static func c(_ hex: String) -> Color { Color(hex: hex)! }

    static let system = Theme(id: "system", name: "Automatic", scheme: nil, background: nil, card: nil,
                              accent: Color("AccentColor"), heatHex: "#2EA043")

    static let all: [Theme] = [
        system,
        Theme(id: "light", name: "Light", scheme: .light, background: nil, card: nil, accent: Color("AccentColor"), heatHex: "#2EA043"),
        Theme(id: "dark", name: "Dark", scheme: .dark, background: nil, card: nil, accent: Color("AccentColor"), heatHex: "#2EA043"),
        Theme(id: "midnight-green", name: "Midnight Green", scheme: .dark, background: Theme.c("#000000"), card: Theme.c("#0D1510"), accent: Theme.c("#22C55E"), heatHex: "#22C55E"),
        Theme(id: "midnight-blue", name: "Midnight Blue", scheme: .dark, background: Theme.c("#000000"), card: Theme.c("#0B1222"), accent: Theme.c("#3B82F6"), heatHex: "#3B82F6"),
        Theme(id: "midnight-violet", name: "Midnight Violet", scheme: .dark, background: Theme.c("#000000"), card: Theme.c("#140F20"), accent: Theme.c("#A855F7"), heatHex: "#A855F7"),
        Theme(id: "ember", name: "Ember", scheme: .dark, background: Theme.c("#000000"), card: Theme.c("#1A0F0B"), accent: Theme.c("#FF6B35"), heatHex: "#FF6B35"),
        Theme(id: "gold", name: "Gold Rush", scheme: .dark, background: Theme.c("#000000"), card: Theme.c("#16130A"), accent: Theme.c("#EAB308"), heatHex: "#EAB308"),
        Theme(id: "dracula", name: "Dracula", scheme: .dark, background: Theme.c("#282A36"), card: Theme.c("#343746"), accent: Theme.c("#BD93F9"), heatHex: "#50FA7B"),
        Theme(id: "nord", name: "Nord", scheme: .dark, background: Theme.c("#2E3440"), card: Theme.c("#3B4252"), accent: Theme.c("#88C0D0"), heatHex: "#A3BE8C"),
        Theme(id: "catppuccin", name: "Catppuccin Mocha", scheme: .dark, background: Theme.c("#1E1E2E"), card: Theme.c("#313244"), accent: Theme.c("#CBA6F7"), heatHex: "#A6E3A1"),
        Theme(id: "tokyo-night", name: "Tokyo Night", scheme: .dark, background: Theme.c("#1A1B26"), card: Theme.c("#24283B"), accent: Theme.c("#7AA2F7"), heatHex: "#9ECE6A"),
        Theme(id: "gruvbox", name: "Gruvbox", scheme: .dark, background: Theme.c("#282828"), card: Theme.c("#3C3836"), accent: Theme.c("#FABD2F"), heatHex: "#B8BB26"),
        Theme(id: "rose-pine", name: "Rosé Pine", scheme: .dark, background: Theme.c("#191724"), card: Theme.c("#1F1D2E"), accent: Theme.c("#EBBCBA"), heatHex: "#C4A7E7"),
        Theme(id: "solarized", name: "Solarized Light", scheme: .light, background: Theme.c("#FDF6E3"), card: Theme.c("#EEE8D5"), accent: Theme.c("#268BD2"), heatHex: "#859900"),
        Theme(id: "paper", name: "Paper & Coffee", scheme: .light, background: Theme.c("#F5F1E8"), card: Theme.c("#FFFFFF"), accent: Theme.c("#8B5E34"), heatHex: "#8B5E34"),
        Theme(id: "pixel", name: "Pixel Pomodoro", scheme: .light, background: Theme.c("#FDCBCA"), card: Theme.c("#FFFFFF"), accent: Theme.c("#F25F5C"), heatHex: "#F25F5C", pixel: true),
    ]

    static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? system }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.system
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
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
    @Environment(\.theme) private var theme
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(theme.bg.ignoresSafeArea())
    }
}

private struct ThemedRows: ViewModifier {
    @Environment(\.theme) private var theme
    func body(content: Content) -> some View { content.listRowBackground(theme.cardColor) }
}

/// A pixel image from the app's artwork, drawn crisp.
struct PixelArt: View {
    let name: String
    var size: CGFloat = 40
    var body: some View {
        Group {
            if let ui = ContentStore.image(named: name) { Image(uiImage: ui).resizable() } else { Image(name).resizable() }
        }
        .interpolation(.none).scaledToFit().frame(width: size, height: size)
    }
}
