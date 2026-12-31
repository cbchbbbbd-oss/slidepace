import SwiftUI

/// The page where he chooses what the floating window is: the window as it will look, and under it every thing, in the colours of his theme.
struct FloatingChoice: View {
    @ObservedObject private var look = FloatingLook.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .subheadline) private var narrowest: CGFloat = 150
    @State private var window: UIImage?
    @State private var things: [FloatingFace: UIImage] = [:]

    /// The pictures are made again when one of these is another.
    private var dress: String { "\(settings.themeID)|\(scheme == .dark)|\(Lang.code)|\(settings.artStyle)|\(settings.worldOn)" }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 12) {
                    picture(window, radius: 20)
                        .frame(maxWidth: 520)
                        .accessibilityHidden(true)
                    Text(verbatim: Lang.t("It floats over your other apps while you study."))
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: narrowest), spacing: 16, alignment: .top)], spacing: 20) {
                    ForEach(FloatingFace.allCases) { tile($0) }
                }
            }
            .padding(24)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .background(WorldBackdrop(style: .quiet))
        .navigationTitle(Text(verbatim: Lang.t("Floating window")))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(dress)|\(look.face.id)") { window = Self.window(look.face) }
        .task(id: dress) {
            // one after the other, so that the page is there at once
            for f in FloatingFace.allCases {
                await Task.yield()
                if Task.isCancelled { return }
                things[f] = Self.thing(f)
            }
        }
    }

    private func tile(_ face: FloatingFace) -> some View {
        let on = look.face == face
        return Button { look.face = face } label: {
            VStack(spacing: 8) {
                picture(things[face], radius: 14)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? theme.accent : .clear, lineWidth: 3))
                HStack(spacing: 5) {
                    if on { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(theme.accent) }
                    Text(verbatim: Lang.t(face.title)).font(.subheadline.weight(on ? .semibold : .regular)).foregroundStyle(.primary)
                }
                .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Lang.t(face.title)))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("face-\(face.id)")
    }

    /// As wide as its place and as high as the window would be. Until it is made, the ground it will stand on.
    private func picture(_ image: UIImage?, radius: CGFloat) -> some View {
        theme.cardColor
            .aspectRatio(Brush.window.width / Brush.window.height, contentMode: .fit)
            .overlay { if let image { Image(uiImage: image).resizable().interpolation(.high) } }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
    }

    // MARK: The pictures

    /// An hour of study, a little more than half of it done.
    @MainActor static func sample() -> SessionStage {
        let subject = Subject(name: "Pathology", colorIndex: 0, secondsPerSlide: 300)
        return SessionStage(engine: SessionEngine(subject: subject, fileName: Lang.t("Hepatic failure"), mode: .countdown, countdown: 3600, from: Date().addingTimeInterval(-2100)))
    }

    /// The whole window, as it floats.
    @MainActor static func window(_ face: FloatingFace) -> UIImage {
        let stage = sample()
        return face == .ring ? FrameRenderer.image(FrameState(stage)) : Brush().image(FaceState(stage, face: face, moving: false))
    }

    /// Only the thing, at the size of the small pictures.
    @MainActor static func thing(_ face: FloatingFace) -> UIImage {
        let stage = sample(), size = CGSize(width: 480, height: 270)
        return face == .ring ? FrameRenderer.image(FrameState(stage), size: size) : Brush().portrait(FaceState(stage, face: face, moving: false), size: size)
    }
}
