import SwiftUI
import UIKit

/// The app's own picture, in eight dresses. The first one is what it came with; iPadOS keeps the choice by itself.
enum AppDress: String, CaseIterable, Identifiable {
    case bronze, ink, paper, plum, night, pine, wine, sand
    var id: String { rawValue }

    var title: String {
        switch self {
        case .bronze: return Lang.t("Brown and gold")
        case .ink: return Lang.t("Black and white")
        case .paper: return Lang.t("White and black")
        case .plum: return Lang.t("Plum and copper")
        case .night: return Lang.t("Navy and silver")
        case .pine: return Lang.t("Green and gold")
        case .wine: return Lang.t("Burgundy and rose")
        case .sand: return Lang.t("Sand and coffee")
        }
    }
    /// What the picture is called in the app; nil is the one it came with.
    var icon: String? { self == .bronze ? nil : "AppIcon-" + rawValue }
    /// The small one that is shown in Settings.
    var preview: String { "dress-" + rawValue }

    static func of(_ icon: String?) -> AppDress { allCases.first { $0.icon == icon } ?? .bronze }
    /// While iPadOS still says that the icon has changed, the old name is what it answers: until then this one counts.
    @MainActor private static var asked: AppDress?
    @MainActor static var now: AppDress { asked ?? of(UIApplication.shared.alternateIconName) }

    @MainActor func wear() async -> Bool {
        guard UIApplication.shared.supportsAlternateIcons else { return false }
        if UIApplication.shared.alternateIconName == icon { return true }
        Self.asked = self
        defer { if Self.asked == self { Self.asked = nil } }
        do { try await UIApplication.shared.setAlternateIconName(icon); return true } catch { return false }
    }
}

struct AppDressPicker: View {
    @State private var now = AppDress.bronze
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.theme) private var theme

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4), spacing: 18) {
            ForEach(AppDress.allCases) { d in
                let on = d == now
                Button {
                    now = d
                    // what it really wears now, whatever iPadOS answered
                    Task { if await !d.wear() { now = .now } }
                } label: {
                    VStack(spacing: 9) {
                        Image(d.preview).resizable().scaledToFit()
                            .frame(width: width == .regular ? 72 : 56, height: width == .regular ? 72 : 56)
                            .clipShape(RoundedRectangle(cornerRadius: width == .regular ? 16 : 12.5, style: .continuous))
                            .overlay { RoundedRectangle(cornerRadius: width == .regular ? 16 : 12.5, style: .continuous).strokeBorder(.gray.opacity(0.3), lineWidth: 0.5) }
                            .padding(5)
                            .overlay { if on { RoundedRectangle(cornerRadius: width == .regular ? 21 : 17.5, style: .continuous).strokeBorder(theme.accent, lineWidth: 2.5) } }
                        Text(verbatim: d.title).font(.footnote.weight(on ? .semibold : .regular)).foregroundStyle(on ? .primary : .secondary)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: d.title))
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("dress-\(d.rawValue)")
            }
        }
        .animation(.easeOut(duration: 0.18), value: now)
        .onAppear { now = AppDress.now }
    }
}
