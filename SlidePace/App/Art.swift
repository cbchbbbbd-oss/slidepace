import SwiftUI

/// How the app's little pictures are drawn. One setting changes every one of them, the achievements too.
enum ArtStyle: String, CaseIterable, Identifiable {
    case automatic, painted, pixel
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .automatic: return "Automatic"
        case .painted: return "Painted"
        case .pixel: return "Pixel"
        }
    }
}

/// The pictures themselves, by name, each in both styles.
@MainActor
enum Art {
    private static var cache: [String: UIImage] = [:]

    /// Names used by older versions (in content files and widgets).
    static let old = ["PixelSprout": "sprout", "PixelAlarm": "alarm", "PixelMedal": "medal", "PixelFlame": "flame", "FireCat": "cat", "PixelTree": "tree", "PixelNotebook": "notebook",
                      "PixelHourglass": "hourglass", "PixelSun": "sun", "PixelMoon": "moon", "PixelBrain": "brain", "PixelCoffee": "coffee", "PixelCap": "cap", "PixelExam": "exam"]

    static func pixel(_ style: ArtStyle, theme: Theme) -> Bool { style == .pixel || (style == .automatic && theme.pixel) }

    /// The picture in the wanted style; the other style if that one is missing; or a picture from a content file.
    static func image(_ name: String, pixel: Bool) -> UIImage? {
        let n = old[name] ?? name, key = "\(pixel ? "pixel" : "painted")/\(n)"
        if let i = cache[key] { return i }
        let found = ArtFiles.image(n, pixel: pixel) ?? ContentStore.image(named: name)
        cache[key] = found
        return found
    }

    static var names: [String] {
        let all = ["painted", "pixel"].flatMap { s in (try? FileManager.default.contentsOfDirectory(atPath: ArtFiles.folder?.appendingPathComponent(s).path ?? "")) ?? [] }
        return Set(all.map { ($0 as NSString).deletingPathExtension }).sorted()
    }

    /// A picture that suits a subject, by its name.
    static func subject(_ name: String) -> String {
        let n = name.lowercased()
        let words: [(String, [String])] = [
            ("xray", ["bioph", "radio", "imaging", "فيزيا", "أشعة"]), ("flask", ["biochem", "chem", "كيميا"]), ("bacteria", ["microb", "bacter", "virol", "parasit", "infect", "دقيقة", "جراثيم"]),
            ("microscope", ["histo", "embryo", "cyto", "أنسجة", "أجنة"]), ("ribs", ["anatom", "تشريح"]), ("skull", ["pathol", "forensic", "أمراض"]), ("pills", ["pharm", "أدوية", "صيدل"]),
            ("dna", ["genet", "molec", "وراث"]), ("blood", ["immun", "hemat", "haemat", "blood", "مناعة", "دم"]), ("lungs", ["resp", "chest", "pulmo", "lung", "تنفس"]),
            ("brain", ["neuro", "psych", "أعصاب", "نفسي"]), ("scalpel", ["surg", "جراح"]), ("teddy", ["pedia", "paedia", "child", "أطفال"]), ("eye", ["ophth", "eye", "عيون"]),
            ("heart", ["physio", "cardi", "وظائف", "قلب"]), ("stethoscope", ["clinic", "intern", "skill", "medicine", "سرير", "باطن"]), ("bag", ["public", "community", "health", "ethic", "statis", "inform", "صحة", "إحصاء"]),
        ]
        return words.first { _, l in l.contains { n.contains($0) } }?.0 ?? "medal"
    }
}

/// One of the app's little pictures, in the style chosen in Settings.
struct ArtIcon: View {
    let name: String
    var size: CGFloat = 40
    /// To show one of the two on purpose, whatever is chosen.
    var pixel: Bool? = nil
    @Environment(\.theme) private var theme
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        let pixel = pixel ?? Art.pixel(settings.artStyle, theme: theme)
        Group {
            if let i = Art.image(name, pixel: pixel) {
                // enlarged squares stay sharp; anything drawn smaller than it is gets smoothed
                let crisp = pixel && max(i.size.width, i.size.height) * i.scale < size * 2
                Image(uiImage: i).resizable().interpolation(crisp ? .none : .high).scaledToFit()
            } else {
                Image(systemName: "star.fill").resizable().scaledToFit().foregroundStyle(theme.accent).padding(size * 0.12)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The choice between the styles, each shown by its own pictures.
struct ArtStylePicker: View {
    @Binding var style: ArtStyle
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            ForEach(ArtStyle.allCases) { s in
                let on = style == s
                Button { style = s } label: {
                    VStack(spacing: 10) {
                        HStack(spacing: 8) {
                            ArtIcon(name: "trophy", size: 40, pixel: s == .pixel)
                            ArtIcon(name: s == .automatic ? "trophy" : "castle", size: 40, pixel: s != .painted)
                            if s != .automatic { ArtIcon(name: "coffee", size: 40, pixel: s == .pixel) }
                        }
                        Text(s.title).font(.footnote.weight(on ? .bold : .medium)).foregroundStyle(on ? theme.accent : .primary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? theme.accent.opacity(0.14) : Color.primary.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? theme.accent : .clear, lineWidth: 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("artStyle-\(s.rawValue)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
