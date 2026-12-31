import UIKit

/// The app's little pictures: Art/painted and Art/pixel hold the same names. The widgets read them from the app around them.
enum ArtFiles {
    static let folder: URL? = find("Art")
    private static let worlds: URL? = find("Worlds")
    private static let roads: URL? = find("Roads")

    private static func find(_ name: String) -> URL? {
        if let u = Bundle.main.url(forResource: name, withExtension: nil) { return u }
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: app.path) ? app : nil
    }

    /// The name in a personal copy of the app (Art/owner.txt), if there is one.
    static var owner: String { folder.flatMap { try? String(contentsOf: $0.appendingPathComponent("owner.txt"), encoding: .utf8) }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }

    static func file(_ name: String, pixel: Bool) -> UIImage? {
        guard let folder else { return nil }
        for kind in ["webp", "png"] {
            if let i = UIImage(contentsOfFile: folder.appendingPathComponent("\(pixel ? "pixel" : "painted")/\(name).\(kind)").path) { return i }
        }
        return nil
    }

    /// The picture in the wanted style, or in the other one if it is missing.
    static func image(_ name: String, pixel: Bool) -> UIImage? { file(name, pixel: pixel) ?? file(name, pixel: !pixel) }

    /// The same for the card and the widgets: as large as it is shown and no larger, and as a plain bitmap.
    /// What stands outside the app is drawn by the system, which leaves a grey square where a picture is too large for it or of a kind it does not open.
    static func small(_ name: String, pixel: Bool, points: CGFloat) -> UIImage? {
        guard let i = image(name, pixel: pixel), i.size.width > 0, i.size.height > 0 else { return nil }
        let w = i.size.width * i.scale, h = i.size.height * i.scale, k = min(1, points * 3 / max(w, h)), size = CGSize(width: (w * k).rounded(), height: (h * k).rounded())
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = false
        f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: f).image { c in
            c.cgContext.interpolationQuality = .high
            i.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// The small painting of a road, for a widget.
    static func road(_ name: String) -> UIImage? {
        guard !name.isEmpty, !name.contains("/"), let roads else { return nil }
        return UIImage(contentsOfFile: roads.appendingPathComponent("\(name)-small.webp").path)
    }

    /// A narrow view of a world, for the session's card. Small on purpose: the system takes no picture larger than the card.
    static func strip(_ world: String) -> UIImage? {
        guard !world.isEmpty, !world.contains("/"), let worlds else { return nil }
        return UIImage(contentsOfFile: worlds.appendingPathComponent("\(world).strip.jpg").path)
    }
}
