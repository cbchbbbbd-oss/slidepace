import Foundation

/// Where he put a book, or something he has won, in the library. For everything the newest word counts, on whichever device it was said.
struct ShelfPlace: Codable, Equatable {
    /// Which bookcase, which of its shelves, and how far from its middle.
    var c: Int?
    var r: Int?
    var x: Double?
    /// How a book stands: "spine", "face" or "flat".
    var p: String?
    /// The lying book it stands on, and how far from the middle of that one.
    var on: String?
    var dx: Double?
    /// Things can be a little larger or smaller.
    var s: Double?
    /// In the drawer.
    var off: Bool?
    /// It finds its place by itself again.
    var auto: Bool?
    /// When this was said, in milliseconds.
    var at: Double = 0

    init(c: Int, r: Int, x: Double, p: String? = nil, at: Double = 0) { self.c = c; self.r = r; self.x = x; self.p = p; self.at = at }

    /// As the pages of the library say it. Anything odd is refused.
    init?(_ any: Any?, at when: Double? = nil) {
        guard let d = any as? [String: Any] else { return nil }
        let number = { (k: String) -> Double? in (d[k] as? NSNumber).map(\.doubleValue).flatMap { $0.isFinite && abs($0) < 1e14 ? $0 : nil } }
        at = when ?? number("at") ?? 0
        if d["off"] as? Bool == true { off = true; return }
        if d["auto"] as? Bool == true { auto = true; return }
        guard let c = number("c"), let r = number("r"), let x = number("x"), (0...7).contains(c), (0...7).contains(r), abs(x) < 50 else { return nil }
        self.c = Int(c); self.r = Int(r); self.x = x
        p = (d["p"] as? String).flatMap { ["spine", "face", "flat"].contains($0) ? $0 : nil }
        on = (d["on"] as? String).flatMap { ShelfPlace.isName($0) ? $0 : nil }
        dx = on == nil ? nil : number("dx").flatMap { abs($0) < 5 ? $0 : nil }
        s = number("s").flatMap { (0.5...2).contains($0) ? $0 : nil }
    }

    /// "month:2027-04", "book:…", "thing:rooster"
    static func isName(_ s: String) -> Bool { s.count <= 90 && ["month:", "book:", "thing:"].contains { s.hasPrefix($0) } }

    var json: [String: Any] {
        var d: [String: Any] = ["at": at]
        if off == true { d["off"] = true; return d }
        if auto == true { d["auto"] = true; return d }
        d["c"] = c; d["r"] = r; d["x"] = x
        if let p { d["p"] = p }
        if let on { d["on"] = on }
        if let dx { d["dx"] = dx }
        if let s { d["s"] = s }
        return d
    }

    /// The same without its hour, always written the same way: this is what goes to the other device.
    var text: String {
        var d = json
        d["at"] = nil
        return (try? JSONSerialization.data(withJSONObject: d, options: .sortedKeys)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
    init?(text: String, at: Double) {
        guard let d = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else { return nil }
        self.init(d, at: at)
    }
}

extension AppSettings {
    /// What the library says was moved. Older words than those that are known change nothing.
    func place(_ l: [String: Any]) {
        var all = shelf
        for (id, any) in l.prefix(3000) where ShelfPlace.isName(id) {
            guard let p = ShelfPlace(any), p.at > (all[id]?.at ?? -1) else { continue }
            all[id] = p
        }
        if all != shelf { shelf = all }
    }
}
