import CoreImage
import CoreImage.CIFilterBuiltins
import LocalAuthentication
import SwiftUI
import UIKit

extension RelaySync {
    /// Link and token in one line, for the laptop's camera. Only made when it is about to be shown.
    func laptopLine() -> String? {
        guard isConfigured, let token = secretToken, !token.isEmpty else { return nil }
        return LaptopLink.line(url: urlText.trimmed, token: token)
    }
}

enum LaptopLink {
    private static let head = "https://script.google.com/macros/s/", tail = "/exec"

    /// "SP1|deployment|token": short, so that the squares stay big enough for an ordinary laptop camera.
    static func line(url: String, token: String) -> String {
        let id = url.hasPrefix(head) && url.hasSuffix(tail) ? String(url.dropFirst(head.count).dropLast(tail.count)) : url
        return ["SP1", id, token].joined(separator: "|")
    }

    static func square(_ text: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "M"
        guard let o = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)), let c = CIContext(options: [.useSoftwareRenderer: true]).createCGImage(o, from: o.extent) else { return nil }
        return UIImage(cgImage: c)
    }

    /// Face ID, or the code of the iPad. An iPad without a code has nothing to ask.
    @MainActor static func mayShow() async -> Bool {
        if LaunchOptions.isUITest || LaunchOptions.isUnitTest { return true }
        let c = LAContext()
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { return (e as? LAError)?.code == .passcodeNotSet }
        return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: Lang.t("Shows the key to your Google Drive folder for the camera of your laptop."))) ?? false
    }
}

/// Connects the laptop without typing: after Face ID the link and the token stand on the screen as a square, and the laptop's camera reads them.
/// The square is there for two minutes, it is left out of screenshots and recordings, and nothing of it is kept or sent.
struct LaptopLinkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @State private var square: UIImage?
    @State private var refused = false
    @State private var until = Date.distantFuture
    @State private var was: CGFloat?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.white)
                        if let square, scenePhase != .background {
                            NotInPictures { Image(uiImage: square).interpolation(.none).resizable().scaledToFit().accessibilityLabel(Text("The square for your laptop")) }
                                .padding(26)
                        } else if refused {
                            Button { Task { await open() } } label: { Label("Show it", systemImage: "faceid").font(.headline).frame(minHeight: 34) }.buttonStyle(.borderedProminent).tint(theme.accent)
                        } else {
                            ProgressView().tint(.black)
                        }
                    }
                    .frame(width: 360, height: 360)
                    .shadow(color: .black.opacity(0.28), radius: 20, y: 10)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("laptopSquare")

                    VStack(alignment: .leading, spacing: 14) {
                        step(1, "On the laptop open SlidePace, then Settings and Your iPad.")
                        step(2, "Press “Show it to the camera”.")
                        step(3, "Hold this square in front of the laptop's camera, as far away as a book.")
                    }
                    .frame(maxWidth: 440, alignment: .leading)

                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        let left = max(0, Int(until.timeIntervalSince(t.date).rounded(.up)))
                        Text(verbatim: square == nil ? " " : Lang.f("It goes away in %@.", Fmt.clock(left)))
                            .font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                            .onChange(of: left) { _, l in if l == 0, square != nil { dismiss() } }
                    }
                    Label("Whoever reads this square can reach your SlidePace folder in Google Drive. It is left out of screenshots.", systemImage: "lock")
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: 440, alignment: .leading)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26).padding(.horizontal, 24)
            }
            .navigationTitle(Text("Connect a laptop"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("laptopDone") } }
        }
        .task { await open() }
        .onDisappear { square = nil; if let was { UIScreen.main.brightness = was } }
        .onChange(of: scenePhase) { _, p in if p == .background { dismiss() } }
    }

    private func step(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: Fmt.num(n)).font(theme.numberFont(17)).foregroundStyle(theme.accent).frame(width: 20)
            Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func open() async {
        refused = false
        guard await LaptopLink.mayShow(), let l = RelaySync.shared.laptopLine() else { refused = true; return }
        square = LaptopLink.square(l)
        until = Date().addingTimeInterval(120)
        if was == nil { was = UIScreen.main.brightness }
        UIScreen.main.brightness = max(UIScreen.main.brightness, 0.75)
    }
}

/// What is inside is seen by eyes and cameras, but iPadOS leaves it out of screenshots, recordings and mirrored screens, as it does with passwords.
struct NotInPictures<Content: View>: UIViewRepresentable {
    @ViewBuilder var content: Content

    final class Keeper { let field = UITextField(); var host: UIHostingController<Content>? }
    func makeCoordinator() -> Keeper { Keeper() }

    func makeUIView(context: Context) -> UIView {
        let k = context.coordinator, h = UIHostingController(rootView: content)
        k.field.isSecureTextEntry = true
        k.field.isUserInteractionEnabled = false
        let inside = k.field.subviews.first { String(describing: type(of: $0)).contains("Canvas") } ?? UIView()
        inside.subviews.forEach { $0.removeFromSuperview() }
        h.view.backgroundColor = .clear
        h.view.translatesAutoresizingMaskIntoConstraints = false
        inside.addSubview(h.view)
        NSLayoutConstraint.activate([h.view.topAnchor.constraint(equalTo: inside.topAnchor), h.view.bottomAnchor.constraint(equalTo: inside.bottomAnchor), h.view.leadingAnchor.constraint(equalTo: inside.leadingAnchor), h.view.trailingAnchor.constraint(equalTo: inside.trailingAnchor)])
        k.host = h
        return inside
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.host?.rootView = content }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? { proposal.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 300)) }
}
