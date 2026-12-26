import UIKit

/// A picture of your own in Google Drive: the cover you chose for a month, or a background you made with everything that belongs to it.
struct PictureParcel: Codable {
    var app = "SlidePace"
    /// "cover-2027-04", or the id of a background.
    var name: String
    var world: MyWorld?
    var files: [String: Data]
    /// Which version of the picture this is, as the device says it that sent it.
    var mark: String?

    static func file(_ name: String) -> String { "SlidePace-picture-\(name).json" }
    /// The script in Google takes nine million letters at once, and a picture written as letters is a third longer. A longer film stays on this iPad.
    static let most = 6_600_000
}

/// The covers you chose and the backgrounds you made, for the backup. Each lies in a file of its own beside it and is sent once;
/// the backup only lists them, so that after installing anew, and on the laptop, it is known which ones there are.
@MainActor
struct OwnPictures {
    /// Under this name the list goes along with the settings.
    nonisolated static let key = "ownPictures"
    nonisolated private static let parts = ["picture.jpg", "card.jpg", "near.png", "film.mp4"]

    var worlds: WorldLibrary = .shared
    var covers: URL = LibraryData.coversFolder

    /// What there is, each with a mark that changes when the picture does.
    var marks: [String: String] {
        var out: [String: String] = [:]
        for u in (try? FileManager.default.contentsOfDirectory(at: covers, includingPropertiesForKeys: nil)) ?? [] where u.pathExtension == "jpg" {
            let month = u.deletingPathExtension().lastPathComponent
            guard MonthBook(id: month) != nil, let a = try? FileManager.default.attributesOfItem(atPath: u.path) else { continue }
            out["cover-" + month] = "\(Int((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)).\((a[.size] as? NSNumber)?.intValue ?? 0)"
        }
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        for w in worlds.mine { if let d = try? e.encode(w) { out[w.id] = String(d.reduce(UInt64(5381)) { ($0 &* 33) ^ UInt64($1) }, radix: 36) } }
        return out
    }
    nonisolated static func text(_ marks: [String: String]) -> String { marks.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ";") }
    nonisolated static func listed(_ text: String?) -> [String: String] {
        Dictionary((text ?? "").split(separator: ";").compactMap { e in let p = e.split(separator: "="); return p.count == 2 ? (String(p[0]), String(p[1])) : nil }, uniquingKeysWith: { a, _ in a })
    }

    func has(_ name: String) -> Bool { cover(name).map { FileManager.default.fileExists(atPath: $0.path) } ?? (worlds.my(name) != nil) }

    /// nil when it is not there any more, or too long for Drive.
    func parcel(_ name: String) -> PictureParcel? {
        let mark = marks[name]
        if let u = cover(name) { return (try? Data(contentsOf: u)).map { PictureParcel(name: name, files: ["cover.jpg": $0], mark: mark) } }
        guard let w = worlds.my(name) else { return nil }
        let folder = w.folder(in: worlds.directory), files = Dictionary(uniqueKeysWithValues: Self.parts.compactMap { p in (try? Data(contentsOf: folder.appendingPathComponent(p))).map { (p, $0) } })
        guard !files.isEmpty, files.values.reduce(0, { $0 + $1.count }) <= PictureParcel.most else { return nil }
        return PictureParcel(name: name, world: w, files: files, mark: mark)
    }

    /// Thrown away on the other device.
    func drop(_ name: String) { if let u = cover(name) { try? FileManager.default.removeItem(at: u) } else if let w = worlds.my(name) { worlds.delete(w) } }

    /// Lays a picture where it belongs. Only what really is a picture or a film gets in.
    func put(_ p: PictureParcel) -> Bool {
        if let u = cover(p.name) {
            guard let d = p.files["cover.jpg"], UIImage(data: d) != nil, (try? FileManager.default.createDirectory(at: covers, withIntermediateDirectories: true)) != nil else { return false }
            return (try? d.write(to: u, options: .atomic)) != nil
        }
        guard let w = p.world, w.id == p.name, w.id.hasPrefix("my-"), w.id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }), p.files["card.jpg"].flatMap(UIImage.init(data:)) != nil, p.files[w.film ? "film.mp4" : "picture.jpg"] != nil else { return false }
        let t = FileManager.default.temporaryDirectory.appendingPathComponent("parcel-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: t) }
        do {
            try FileManager.default.createDirectory(at: t, withIntermediateDirectories: true)
            var files: [String: URL] = [:]
            for (name, d) in p.files where Self.parts.contains(name) {
                files[name] = t.appendingPathComponent(name)
                try d.write(to: t.appendingPathComponent(name))
            }
            try worlds.save(w, files: files)
            return true
        } catch { return false }
    }

    private func cover(_ name: String) -> URL? {
        guard name.hasPrefix("cover-"), let b = MonthBook(id: String(name.dropFirst(6))) else { return nil }
        return covers.appendingPathComponent("\(b.id).jpg")
    }
}
