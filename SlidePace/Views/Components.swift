import SwiftUI

/// − 5:00 + control used for "time per slide" everywhere (15 second steps).
struct PaceAdjuster: View {
    @Binding var seconds: Int
    var idPrefix: String
    var tint: Color = .accentColor
    var large = false

    var body: some View {
        HStack(spacing: large ? 18 : 12) {
            stepButton("minus", delta: -15).accessibilityIdentifier("\(idPrefix)Minus")
                .accessibilityLabel(Text("Less time"))
                .disabled(seconds <= 15)
            Text(Fmt.clock(seconds))
                .font(.system(size: large ? 30 : 20, weight: .semibold).monospacedDigit())
                .frame(minWidth: large ? 96 : 64)
                .contentTransition(.numericText())
                .accessibilityIdentifier("\(idPrefix)Value")
            stepButton("plus", delta: 15).accessibilityIdentifier("\(idPrefix)Plus")
                .accessibilityLabel(Text("More time"))
                .disabled(seconds >= 3600)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func stepButton(_ symbol: String, delta: Int) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { seconds = Store.clampTarget(seconds + delta) }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: large ? 18 : 14, weight: .bold))
                .frame(width: large ? 44 : 34, height: large ? 44 : 34)
                .background(Circle().fill(tint.opacity(0.14)))
                .foregroundStyle(tint)
        }
        .buttonStyle(.borderless)
    }
}

struct Metric: View {
    let title: LocalizedStringKey
    let value: String
    var id: String? = nil
    var big = false
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(value)
                .font(theme.numberFont(big ? 27 : 20))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityIdentifier(id ?? "")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A panel. `tint` is what the panel is about (a subject, coffee): it shows as a coloured spine, not as a wash of colour.
struct Card<Content: View>: View {
    var tint: Color? = nil
    var padding: CGFloat = 20
    /// As high as the place it is given.
    var fills = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fills ? .infinity : nil, alignment: .leading)
            .background(CardBackground(tint: tint))
    }
}

/// The surface behind every panel. Its shape belongs to the theme: soft, sharp, papery, or square with hard pixel edges.
struct CardBackground: View {
    var tint: Color? = nil
    var radius: CGFloat? = nil
    @Environment(\.theme) private var theme
    @Environment(\.worldShown) private var worldShown
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        if theme.pixel {
            Rectangle().fill(theme.cardColor)
                .overlay(alignment: .leading) { if let tint { Rectangle().fill(tint).frame(width: 9).padding(.vertical, 3).padding(.leading, 3) } }
                .overlay(Rectangle().strokeBorder(Color.black, lineWidth: 3))
                .background(Rectangle().fill(Color.black).offset(x: 4, y: 4))
        } else {
            let shape = RoundedRectangle(cornerRadius: radius ?? theme.radius, style: .continuous)
            shape.fill(theme.cardColor.opacity(worldShown ? (dark ? 0.80 : 0.86) : 1))
                .overlay(alignment: .leading) {
                    if let tint { Rectangle().fill(tint).frame(width: 4) }
                }
                .clipShape(shape)
                .overlay(shape.strokeBorder(dark ? Color.white.opacity(0.10) : Color.black.opacity(0.07), lineWidth: 1))
        }
    }
}

/// A round button used in panels.
struct RoundIcon: View {
    let symbol: String
    var size: CGFloat = 40
    var fill: Color = Color.primary.opacity(0.08)
    var ink: Color = .primary
    @Environment(\.theme) private var theme
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .bold))
            .frame(width: size, height: size)
            .background(theme.pixel ? AnyShape(Rectangle()).fill(fill) : AnyShape(Circle()).fill(fill))
            .foregroundStyle(ink)
            .contentShape(Rectangle())
    }
}

/// "3h 12m" with large figures and small units.
struct BigDuration: View {
    let seconds: Double
    var size: CGFloat = 76
    @Environment(\.theme) private var theme
    var body: some View {
        let s = Fmt.duration(seconds)
        s.reduce(Text(verbatim: "")) { t, ch in
            t + Text(verbatim: String(ch)).font(ch.isNumber ? theme.numberFont(size) : ch == " " ? .system(size: size * 0.3) : theme.titleFont(size * 0.40))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityLabel(Text(verbatim: s))
    }
}

/// Behind the button at the foot of a sheet: what scrolls under it blurs away instead of running through it.
struct SheetFade: View {
    var body: some View {
        Rectangle().fill(.regularMaterial)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom))
            .ignoresSafeArea()
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension View {
    /// The one thing a sheet is there for, as a broad button at its foot.
    func sheetFoot(_ title: LocalizedStringKey, symbol: String, tint: Color, id: String, shown: Bool = true, ready: Bool = true, action: @escaping () -> Void) -> some View {
        modifier(SheetFoot(title: title, symbol: symbol, tint: tint, id: id, shown: shown, ready: ready, action: action))
    }
}

/// While he writes on an iPad that lies on its long side, the keyboard leaves little room, and a button above it would cover the very field he goes to next.
/// So long it stands up in the bar.
private struct SheetFoot: ViewModifier {
    let title: LocalizedStringKey
    let symbol: String
    let tint: Color
    let id: String
    let shown: Bool
    let ready: Bool
    let action: () -> Void
    @State private var tight = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if shown && !tight {
                    Button(action: action) {
                        Label(title, systemImage: symbol).font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(tint)
                    .disabled(!ready)
                    .accessibilityIdentifier(id)
                    .padding(20)
                    .background(SheetFade())
                }
            }
            .toolbar {
                if shown && tight {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(action: action) { Text(title).fontWeight(.semibold) }.tint(tint).disabled(!ready).accessibilityIdentifier(id)
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                guard let keys = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                // the small floating keyboard takes no room, and neither does the row above a real one
                say(keys.height > 200 && keys.width > 700 && keys.minY < 700)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in say(false) }
    }

    private func say(_ now: Bool) { if tight != now { withAnimation(.easeOut(duration: 0.2)) { tight = now } } }
}

/// As tall as what is in it, and scrolling only when there is less room than that.
struct SnugScroll<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var tall: CGFloat = 0

    var body: some View {
        ScrollView {
            content.background(GeometryReader { g in Color.clear.preference(key: SnugHeight.self, value: g.size.height) })
        }
        .scrollBounceBehavior(.basedOnSize)
        .onPreferenceChange(SnugHeight.self) { h in Task { @MainActor in if abs(tall - h) > 0.5 { tall = h } } }
        .frame(maxHeight: tall > 0 ? tall : nil)
    }
}

private struct SnugHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A clock whose figures never jump sideways, in any lettering.
struct SteadyClock: View {
    let text: String
    let size: CGFloat
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, ch in
                Text(verbatim: String(ch))
                    .contentTransition(.numericText())
                    .frame(width: ch.isNumber ? size * 0.66 : size * 0.32)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.4)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A title in the theme's lettering.
struct PanelTitle<Trailing: View>: View {
    let title: LocalizedStringKey
    var size: CGFloat = 21
    @ViewBuilder var trailing: Trailing
    @Environment(\.theme) private var theme
    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(title).font(theme.titleFont(size)).foregroundStyle(.primary)
            Spacer(minLength: 8)
            trailing
        }
    }
}

struct NoticeBanner: View {
    let text: String
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.counterclockwise.circle.fill").foregroundStyle(.tint)
            Text(text).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) { Image(systemName: "xmark").font(.footnote.weight(.bold)) }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Close"))
                .accessibilityIdentifier("closeNotice")
        }
        .padding(14)
        .background(CardBackground(tint: .accentColor))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recoveredNotice")
    }
}

/// Tiny always-present labels the automated tests read. Invisible in normal use.
struct TestProbe: View {
    let id: String
    let value: String
    var body: some View {
        Text(value)
            .font(.system(size: 3))
            .opacity(LaunchOptions.isUITest ? 0.02 : 0)
            .frame(width: 2, height: 2)
            .accessibilityIdentifier(id)
            .accessibilityHidden(!LaunchOptions.isUITest)
    }
}
