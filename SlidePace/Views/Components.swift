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
                .font(.system(size: large ? 30 : 20, weight: .semibold, design: .rounded).monospacedDigit())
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
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text(value)
                .font(theme.numberFont(big ? 30 : 22))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier(id ?? "")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Card<Content: View>: View {
    var tint: Color? = nil
    var padding: CGFloat = 18
    @ViewBuilder var content: Content
    @Environment(\.theme) private var theme

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CardBackground(tint: tint))
    }
}

/// The surface behind every card: rounded and soft, or square with a hard border in the pixel theme.
struct CardBackground: View {
    var tint: Color? = nil
    var radius: CGFloat = 22
    @Environment(\.theme) private var theme

    var body: some View {
        if theme.pixel {
            Rectangle().fill(theme.cardColor)
                .overlay(Rectangle().fill((tint ?? .clear).opacity(0.10)))
                .overlay(Rectangle().strokeBorder(Color.black, lineWidth: 3))
                .background(Rectangle().fill(Color.black).offset(x: 4, y: 4))
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(theme.cardColor)
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(LinearGradient(colors: [(tint ?? .clear).opacity(theme.isDark && theme.background != nil ? 0.22 : 0.16), .clear],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(theme.background != nil && theme.isDark ? Color.white.opacity(0.06) : .clear, lineWidth: 1)
                )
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
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.accentColor.opacity(0.12)))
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
