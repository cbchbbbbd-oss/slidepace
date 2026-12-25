import UIKit

/// The app's little pictures: Art/painted and Art/pixel hold the same names. The widgets read them from the app around them.
enum ArtFiles {
    static let folder: URL? = find("Art")
    private static let worlds: URL? = find("Worlds")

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

    /// A narrow view of a world, for the session's card. Small on purpose: the system takes no picture larger than the card.
    static func strip(_ world: String) -> UIImage? {
        guard !world.isEmpty, !world.contains("/"), let worlds else { return nil }
        return UIImage(contentsOfFile: worlds.appendingPathComponent("\(world).strip.jpg").path)
    }
}
