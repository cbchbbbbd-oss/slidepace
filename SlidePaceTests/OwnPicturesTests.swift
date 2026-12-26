import UIKit
import XCTest
@testable import SlidePace

/// The covers you chose and the backgrounds you made: they go to Google Drive beside the backup, and come back after installing anew.
@MainActor
final class OwnPicturesTests: XCTestCase {
    /// A small stand-in for the folder in Drive.
    private final class Drive: @unchecked Sendable {
        var files: [String: String] = [:]
        var saved: [String] = []
        func answer(_ body: Data) -> (Int, Data) {
            let b = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:], name = b["name"] as? String ?? ""
            var out: [String: Any] = ["ok": true]
            if b["action"] as? String == "save" { files[name] = b["content"] as? String; saved.append(name) }
            else if let t = files[name] { out["content"] = t } else { out = ["ok": false, "error": "not found"] }
            return (200, (try? JSONSerialization.data(withJSONObject: out)) ?? Data())
        }
        var pictures: [String] { saved.filter { $0.hasPrefix("SlidePace-picture-") } }
    }

    private var dir: URL!
    private var drive: Drive!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("own-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let d = Drive()
        drive = d
        StubProtocol.responder = { _, body in d.answer(body) }
    }
    override func tearDown() async throws { StubProtocol.responder = nil; try? FileManager.default.removeItem(at: dir) }

    private func photo(_ sky: UIColor, _ ground: UIColor, _ w: CGFloat = 800, _ h: CGFloat = 600) -> Data {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).jpegData(withCompressionQuality: 0.8) { c in
            sky.setFill(); c.fill(CGRect(x: 0, y: 0, width: w, height: h * 0.6))
            ground.setFill(); c.fill(CGRect(x: 0, y: h * 0.6, width: w, height: h * 0.4))
        }
    }
    /// An iPad with a folder of its own.
    private func iPad(_ name: String) throws -> (RelaySync, OwnPictures, Store) {
        let at = dir.appendingPathComponent(name, isDirectory: true), own = OwnPictures(worlds: WorldLibrary(directory: at.appendingPathComponent("MyWorlds", isDirectory: true), folder: nil), covers: at.appendingPathComponent("Covers", isDirectory: true))
        try FileManager.default.createDirectory(at: own.covers, withIntermediateDirectories: true)
        let r = RelaySync(defaults: try XCTUnwrap(UserDefaults(suiteName: "own-\(UUID().uuidString)")), keychainPrefix: "test-\(UUID().uuidString)-")
        r.session = StubProtocol.session()
        r.pictures = own
        r.configure(url: "https://script.example/exec", token: "t")
        return (r, own, Store(directory: at.appendingPathComponent("Data", isDirectory: true)))
    }
    private func settings() throws -> AppSettings { AppSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: "own-\(UUID().uuidString)"))) }

    func testTheyComeBackAfterInstallingAnew() async throws {
        let (a, own, store) = try iPad("first"), choices = try settings()
        defer { a.forget() }
        let cover = photo(.brown, .orange, 600, 900), at = own.covers.appendingPathComponent("2027-04.jpg")
        try cover.write(to: at)
        try Data("not a cover".utf8).write(to: own.covers.appendingPathComponent("notes.jpg"))
        let (w, files) = try await MyWorldMaker.picture(photo(.purple, .black), name: "The sea")
        try own.worlds.save(w, files: files)

        var went = await a.send(store: store, settings: choices, force: true)
        XCTAssertTrue(went, a.error ?? "")
        XCTAssertEqual(Set(drive.pictures), ["SlidePace-picture-cover-2027-04.json", "SlidePace-picture-\(w.id).json"])
        XCTAssertEqual(drive.saved.first, "SlidePace-backup.json", "what was studied goes first")
        let listed = OwnPictures.listed(try Store.decodeBackup(Data(try XCTUnwrap(drive.files["SlidePace-backup.json"]).utf8)).settings[OwnPictures.key])
        XCTAssertEqual(Set(listed.keys), ["cover-2027-04", w.id])

        // nothing is sent twice, and only what was changed is sent again
        went = await a.send(store: store, settings: choices, force: true)
        XCTAssertTrue(went); XCTAssertEqual(drive.pictures.count, 2)
        var v = w; v.air = .snow
        try own.worlds.save(v)
        went = await a.send(store: store, settings: choices, force: true)
        XCTAssertTrue(went); XCTAssertEqual(drive.pictures.count, 3); XCTAssertEqual(drive.pictures.last, "SlidePace-picture-\(w.id).json")

        // the app was deleted and installed again: link, token, "Restore from Google Drive"
        let (b, back, fresh) = try iPad("second")
        defer { b.forget() }
        let r = await b.restore(store: fresh, settings: try settings())
        XCTAssertNotNil(r, b.error ?? "")
        XCTAssertEqual(try Data(contentsOf: back.covers.appendingPathComponent("2027-04.jpg")), cover)
        XCTAssertEqual(back.worlds.mine.map(\.id), [w.id]); XCTAssertEqual(back.worlds.mine.first?.name, "The sea"); XCTAssertEqual(back.worlds.mine.first?.air, .snow); XCTAssertEqual(back.worlds.mine.first?.accent, w.accent)
        for name in files.keys { XCTAssertEqual(try Data(contentsOf: w.folder(in: back.worlds.directory).appendingPathComponent(name)), try Data(contentsOf: w.folder(in: own.worlds.directory).appendingPathComponent(name)), name) }
        await b.sendPictures()
        XCTAssertEqual(drive.pictures.count, 3, "they are in Drive already")
        // a second restore leaves alone what is there
        let mine = photo(.blue, .cyan, 600, 900)
        try mine.write(to: back.covers.appendingPathComponent("2027-04.jpg"))
        _ = await b.restore(store: fresh, settings: try settings())
        XCTAssertEqual(try Data(contentsOf: back.covers.appendingPathComponent("2027-04.jpg")), mine)
    }

    /// Nothing gets in that is not a picture, or that wants to lie somewhere else.
    func testOnlyPicturesGetIn() throws {
        let (r, own, _) = try iPad("careful")
        defer { r.forget() }
        let good = photo(.red, .black)
        XCTAssertFalse(own.put(PictureParcel(name: "cover-2027-04", files: ["cover.jpg": Data("<html>".utf8)])))
        XCTAssertFalse(own.put(PictureParcel(name: "cover-../../x", files: ["cover.jpg": good])))
        var w = MyWorld()
        w.id = "my-../../x"
        XCTAssertFalse(own.put(PictureParcel(name: w.id, world: w, files: ["picture.jpg": good, "card.jpg": good])))
        w.id = "my-abcd1234"
        XCTAssertFalse(own.put(PictureParcel(name: w.id, world: w, files: ["card.jpg": good])), "without its picture")
        XCTAssertTrue(own.put(PictureParcel(name: w.id, world: w, files: ["picture.jpg": good, "card.jpg": good, "../evil.txt": good])))
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: w.folder(in: own.worlds.directory).path)), ["picture.jpg", "card.jpg", "world.json"])
        XCTAssertEqual(OwnPictures.listed("cover-2027-04=1.2;;my-a=b=c;my-abcd1234=zz"), ["cover-2027-04": "1.2", "my-abcd1234": "zz"]); XCTAssertEqual(OwnPictures.listed(nil), [:])
        // a film that is too long for Drive stays here, and the rest still goes
        w.id = "my-long0000"; w.film = true
        let f = dir.appendingPathComponent("film.mp4"), card = dir.appendingPathComponent("card.jpg")
        try Data(count: PictureParcel.most + 1).write(to: f); try good.write(to: card)
        try own.worlds.save(w, files: ["film.mp4": f, "card.jpg": card])
        XCTAssertNil(own.parcel(w.id)); XCTAssertNotNil(own.parcel("my-abcd1234"))
        // the largest that goes is not more than the script in Google takes
        try Data(count: PictureParcel.most - good.count).write(to: f); try good.write(to: card)
        try own.worlds.save(w, files: ["film.mp4": f, "card.jpg": card])
        XCTAssertLessThan(try Store.makeEncoder().encode(try XCTUnwrap(own.parcel(w.id))).count, 9 * 1024 * 1024)
    }

    // MARK: Words that can be read

    private func lightness(_ hex: String) -> Double {
        let n = UInt32(hex.dropFirst(), radix: 16) ?? 0
        return (0.299 * Double(n >> 16 & 255) + 0.587 * Double(n >> 8 & 255) + 0.114 * Double(n & 255)) / 255
    }

    func testTheCardsFollowTheWords() async throws {
        for (data, dark) in [(photo(UIColor(red: 0.16, green: 0.07, blue: 0.30, alpha: 1), .black), true), (photo(.white, UIColor(red: 0.95, green: 0.80, blue: 0.55, alpha: 1)), false)] {
            let picture = try XCTUnwrap(UIImage(data: data)?.cgImage)
            XCTAssertEqual(MyWorldMaker.Colours(of: picture).dark, dark)
            for v in [true, false] {
                let c = MyWorldMaker.Colours(of: picture, dark: v)
                XCTAssertEqual(c.dark, v)
                if v { XCTAssertLessThan(lightness(c.card), 0.3); XCTAssertLessThan(lightness(c.background), 0.2); XCTAssertTrue(c.accents.allSatisfy { lightness($0) > 0.35 }, "\(c.accents)") }
                else { XCTAssertGreaterThan(lightness(c.card), 0.9); XCTAssertGreaterThan(lightness(c.background), 0.75); XCTAssertTrue(c.accents.allSatisfy { lightness($0) < 0.62 }, "\(c.accents)") }
            }
        }
        // a background on which version 5.0 left dark words on dark cards
        let at = dir.appendingPathComponent("Old", isDirectory: true), l = WorldLibrary(directory: at, folder: nil)
        var (w, files) = try await MyWorldMaker.picture(photo(.purple, .black), name: "Night")
        XCTAssertTrue(w.dark); XCTAssertFalse(w.unreadable)
        w.dark = false
        XCTAssertTrue(w.unreadable)
        try l.save(w, files: files)
        files = [:]
        for _ in 0..<2 {
            let again = try XCTUnwrap(WorldLibrary(directory: at, folder: nil).mine.first)
            XCTAssertFalse(again.unreadable); XCTAssertFalse(again.dark, "what he chose stays"); XCTAssertGreaterThan(lightness(again.card), 0.9); XCTAssertEqual(again.name, "Night")
        }
    }
}
