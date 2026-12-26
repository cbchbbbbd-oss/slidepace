import SwiftUI
import UIKit

/// Where the worlds come from: the ones inside the app (Worlds/worlds.json), a second file that may lie beside it (Worlds/extra.json),
/// and your own pictures and films.
@MainActor
final class WorldLibrary: ObservableObject {
    static let shared = WorldLibrary()
    nonisolated static let folder = Bundle.main.url(forResource: "Worlds", withExtension: nil)

    /// Themes that came with extra.json.
    private(set) var packed: [Theme] = []
    /// Your own, newest first.
    @Published private(set) var mine: [MyWorld] = []

    private var scenes: [String: WorldScene] = [:]
    private var cards: [String: UIImage] = [:]
    let directory: URL

    nonisolated static var defaultDirectory: URL { Store.defaultDirectory.appendingPathComponent("MyWorlds", isDirectory: true) }

    init(directory: URL = WorldLibrary.defaultDirectory, folder: URL? = WorldLibrary.folder) {
        self.directory = directory
        if let folder {
            for file in ["worlds.json", "extra.json"] {
                let (s, t) = WorldLibrary.read(folder.appendingPathComponent(file))
                scenes.merge(s) { $1 }
                packed += t
            }
        }
        mine = WorldLibrary.readMine(directory)
        // version 5.0 left the cards as they were when the other words were chosen
        for (i, w) in mine.enumerated() where w.unreadable {
            let f = w.folder(in: directory)
            mine[i].wear(dark: w.dark, card: UIImage(contentsOfFile: f.appendingPathComponent("card.jpg").path)?.cgImage)
            try? JSONEncoder().encode(mine[i]).write(to: f.appendingPathComponent("world.json"), options: .atomic)
        }
    }

    /// A list of worlds: their pictures (beside the file), the numbers that move them, and sometimes a theme.
    nonisolated static func read(_ file: URL) -> ([String: WorldScene], [Theme]) {
        guard let d = try? Data(contentsOf: file), let list = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return ([:], []) }
        let folder = file.deletingLastPathComponent()
        var scenes: [String: WorldScene] = [:], themes: [Theme] = []
        for w in list {
            guard let id = w["id"] as? String, let image = w["image"] as? String else { continue }
            func url(_ key: String) -> URL? { (w[key] as? String).map(folder.appendingPathComponent) }
            scenes[id] = WorldScene(id: id, image: folder.appendingPathComponent(image), map1: url("map1"), map2: url("map2"), sprite: url("sprite"),
                                    values: WorldScene.numbers(w["values"] as? [String: Any] ?? [:]), layers: (w["also"] as? [[String: Any]] ?? []).map(WorldScene.numbers))
            if let t = w["theme"], let td = try? JSONSerialization.data(withJSONObject: t), let card = try? JSONDecoder().decode(ThemeCard.self, from: td) { themes.append(Theme(card: card)) }
        }
        return (scenes, themes)
    }

    var ids: Set<String> { Set(scenes.keys) }
    func scene(_ id: String) -> WorldScene? { scenes[id] ?? my(id).flatMap { $0.film ? nil : $0.scene(in: directory) } }
    /// The film of one of your backgrounds.
    func film(_ id: String) -> URL? { my(id).flatMap { $0.film ? $0.folder(in: directory).appendingPathComponent("film.mp4") : nil } }
    func my(_ id: String) -> MyWorld? { mine.first { $0.id == id } }

    /// A small picture of a world, for choosing and for the first moment.
    func postcard(_ id: String) -> UIImage? {
        if let i = cards[id] { return i }
        let url = my(id)?.folder(in: directory).appendingPathComponent("card.jpg") ?? scenes[id].map { $0.image.deletingPathExtension().appendingPathExtension("card.jpg") }
        guard let url, let i = UIImage(contentsOfFile: url.path) else { return nil }
        cards[id] = i
        return i
    }

    // MARK: Yours

    nonisolated private static func readMine(_ directory: URL) -> [MyWorld] {
        let list = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return list.compactMap { f in (try? Data(contentsOf: f.appendingPathComponent("world.json"))).flatMap { try? JSONDecoder().decode(MyWorld.self, from: $0) } }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Adds a background or saves a changed one. `files` are moved into its folder first (picture.jpg, card.jpg, near.png, film.mp4).
    func save(_ w: MyWorld, files: [String: URL] = [:]) throws {
        let f = w.folder(in: directory)
        try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        for (name, from) in files {
            let to = f.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: to)
            try FileManager.default.moveItem(at: from, to: to)
        }
        try JSONEncoder().encode(w).write(to: f.appendingPathComponent("world.json"), options: .atomic)
        cards[w.id] = nil
        if let i = mine.firstIndex(where: { $0.id == w.id }) { mine[i] = w } else { mine.insert(w, at: 0) }
        WorldEngine.shared.reload(w.id)
    }

    func delete(_ w: MyWorld) {
        mine.removeAll { $0.id == w.id }
        cards[w.id] = nil
        try? FileManager.default.removeItem(at: w.folder(in: directory))
    }
}

/// A background of your own: a picture that the app brings to life, or a film.
struct MyWorld: Codable, Identifiable, Equatable {
    var id = "my-" + UUID().uuidString.prefix(8).lowercased()
    var name = ""
    var film = false
    var createdAt = Date()
    // colours taken from the picture
    var dark = true
    var background = "#101014"
    var card = "#1E1E26"
    var accent = "#FFB454"
    // how it moves
    var motion = Motion.gentle
    var air = Air.none
    var light = Light.none
    var brightness = 0.9
    /// The part that must stay in view when the iPad is turned.
    var focusX = 0.5, focusY = 0.5

    enum Motion: String, Codable, CaseIterable, Identifiable {
        case still, gentle, deep
        var id: String { rawValue }
        var title: String { self == .still ? "Still" : self == .gentle ? "Gentle" : "Deep" }
        var reach: Float { self == .still ? 0 : self == .gentle ? 0.010 : 0.024 }
    }
    enum Air: String, Codable, CaseIterable, Identifiable {
        case none, dust, snow, rain, petals, leaves, embers, fireflies, stars, lanterns, birds
        var id: String { rawValue }
        var title: String {
            switch self {
            case .none: return "Nothing"
            case .dust: return "Dust in the light"
            case .snow: return "Snow"
            case .rain: return "Rain"
            case .petals: return "Petals"
            case .leaves: return "Leaves"
            case .embers: return "Embers"
            case .fireflies: return "Fireflies"
            case .stars: return "Shooting stars"
            case .lanterns: return "Lanterns"
            case .birds: return "Birds"
            }
        }
        var values: [String: [Float]] {
            switch self {
            case .none: return [:]
            case .dust: return ["kind": [7], "count": [150], "partSize": [1.1], "partColor": [1, 0.92, 0.74]]
            case .snow: return ["kind": [1], "count": [520], "wind": [0.8], "partColor": [1, 1, 1]]
            case .rain: return ["kind": [2], "count": [560], "wind": [0.7], "partColor": [0.78, 0.86, 0.95]]
            case .petals: return ["kind": [3], "count": [64], "wind": [0.9], "partColor": [1, 0.80, 0.87], "partColor2": [0.93, 0.50, 0.66]]
            case .leaves: return ["kind": [4], "count": [44], "wind": [0.9], "partColor": [0.95, 0.42, 0.12], "partColor2": [0.70, 0.13, 0.07]]
            case .embers: return ["kind": [5], "count": [170], "partColor": [1, 0.68, 0.26], "partColor2": [1, 0.36, 0.10]]
            case .fireflies: return ["kind": [6], "count": [120], "partSize": [1.4], "partColor": [0.85, 1, 0.42]]
            case .stars: return ["kind": [10], "count": [3]]
            case .lanterns: return ["kind": [11], "count": [120], "partSize": [1.15], "wind": [0.6], "horizon": [0.80], "partColor": [1, 0.62, 0.24], "partColor2": [0.86, 0.26, 0.10]]
            case .birds: return ["kind": [12], "count": [9], "partGlow": [3.6], "partSpeed": [0.6], "breatheAt": [0.55, 0.26], "partColor": [0.06, 0.07, 0.09]]
            }
        }
    }
    enum Light: String, Codable, CaseIterable, Identifiable {
        case none, rays, mist
        var id: String { rawValue }
        var title: String { self == .none ? "As it is" : self == .rays ? "Sunbeams" : "Mist" }
        var values: [String: [Float]] {
            switch self {
            case .none: return [:]
            case .rays: return ["rays": [0.5], "raysFrom": [0.72, -0.2], "raysReach": [0.95], "raysSpeed": [0.03], "raysColor": [1, 0.90, 0.68]]
            case .mist: return ["fog": [0.5], "fogColor": [0.82, 0.86, 0.90], "fogScale": [1.7], "fogSpeed": [0.035], "fogNear": [0.1], "fogFar": [0.8], "fogLow": [0.5], "fogHigh": [1]]
            }
        }
    }

    func folder(in directory: URL) -> URL { directory.appendingPathComponent(id, isDirectory: true) }

    /// Light or dark words, and the background, the cards and the accent that can be read with them.
    mutating func wear(dark v: Bool, card picture: CGImage?) {
        dark = v
        guard let picture else { return }
        let c = MyWorldMaker.Colours(of: picture, dark: v)
        background = c.background; card = c.card; accent = c.accents.first ?? accent
    }
    /// The cards are light and so are the words, or both are dark.
    var unreadable: Bool {
        guard card.count == 7, let n = UInt32(card.dropFirst(), radix: 16) else { return false }
        let l = (0.299 * Double(n >> 16 & 255) + 0.587 * Double(n >> 8 & 255) + 0.114 * Double(n & 255)) / 255
        return dark ? l > 0.5 : l < 0.5
    }

    func scene(in directory: URL) -> WorldScene {
        let f = folder(in: directory), near = f.appendingPathComponent("near.png")
        var v: [String: [Float]] = ["focus": [Float(focusX), Float(focusY)], "zoom": [motion == .still ? 1.0 : 1.05], "move": [motion.reach], "pivot": [0.35],
                                    "shade": [Float(brightness)], "vignette": [dark ? 0.30 : 0.10]]
        v.merge(air.values) { $1 }
        v.merge(light.values) { $1 }
        return WorldScene(id: id, image: f.appendingPathComponent("picture.jpg"), map1: FileManager.default.fileExists(atPath: near.path) ? near : nil, map2: nil, values: v)
    }

    var theme: Theme {
        Theme(card: ThemeCard(id: id, name: name, world: film ? "Your film" : "Your picture", dark: dark, bg: background, card: card, accent: accent, group: "mine"))
    }
}
