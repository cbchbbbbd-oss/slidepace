import XCTest
import AVFoundation
import MetalKit
import SwiftUI
@testable import SlidePace

@MainActor
final class WorldTests: XCTestCase {
    private var folder: URL!

    override func setUp() { folder = FileManager.default.temporaryDirectory.appendingPathComponent("worlds-\(UUID().uuidString)") }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func shader() throws -> String { try String(contentsOf: XCTUnwrap(WorldLibrary.folder).appendingPathComponent("world.shader"), encoding: .utf8) }

    // MARK: Drawing

    func testTheValuesLieWhereTheShaderLooksForThem() async throws {
        let source = try shader()
        var u = WorldUniforms(source: source)
        XCTAssertGreaterThan(u.fields.count, 60)
        XCTAssertEqual(u.bytes.count % 16, 0)
        for (name, f) in u.fields { XCTAssertEqual(f.offset % (f.count == 1 ? 4 : f.count == 2 ? 8 : 16), 0, name) }
        u.set("fogColor", [0.25, 0.5, 0.75]); u.set("time", 7); u.set("nonsense", 3)
        XCTAssertEqual(u.value("fogColor"), [0.25, 0.5, 0.75])
        XCTAssertEqual(u.value("time"), [7])
        XCTAssertEqual(u.value("fog"), [0], "its neighbours are untouched")
        // Metal's own word on where every value lies
        guard let device = MTLCreateSystemDefaultDevice() else { throw XCTSkip("no graphics chip") }
        let part = "#include <metal_stdlib>\nusing namespace metal;\n#define vec2 float2\n#define vec3 float3\n" + source[source.range(of: "struct U {")!.lowerBound..<source.range(of: "const float PI")!.lowerBound]
            + "\nkernel void probe(constant U& u [[buffer(0)]], device float* out [[buffer(1)]]) { out[0] = u.time + u.size.x + u.partSpread; }"
        let library = try await device.makeLibrary(source: part, options: nil)
        let (_, r) = try await device.makeComputePipelineState(function: XCTUnwrap(library.makeFunction(name: "probe")), options: [.bindingInfo, .bufferTypeInfo])
        let b = try XCTUnwrap(r?.bindings.compactMap { $0 as? MTLBufferBinding }.first { $0.index == 0 })
        XCTAssertEqual(b.bufferDataSize, u.bytes.count)
        for m in try XCTUnwrap(b.bufferStructType).members { XCTAssertEqual(u.fields[m.name]?.offset, m.offset, m.name) }
    }

    func testEveryWorldDrawsAPictureThatMoves() async throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("no graphics chip") }
        let r = try await WorldRenderer.make(source: shader())
        for id in WorldLibrary.shared.ids.sorted() {
            let l = try await r.load(XCTUnwrap(WorldLibrary.shared.scene(id)))
            XCTAssertGreaterThan(l.image.width, 2000, id)
            XCTAssertGreaterThan(l.image.mipmapLevelCount, 6, id)
            let image = await r.still(l, .init(time: 9), width: 480, height: 360), other = await r.still(l, .init(time: 14), width: 480, height: 360)
            let a = try pixels(image), b = try pixels(other)
            let mean = Double(a.reduce(0) { $0 + Int($1) }) / Double(a.count)
            XCTAssertGreaterThan(mean, 8, "\(id) is black"); XCTAssertLessThan(mean, 246, "\(id) is white")
            XCTAssertGreaterThan(Set(stride(from: 0, to: a.count, by: 97).map { a[$0] }).count, 25, "\(id) is one colour")
            let moved = zip(a, b).filter { abs(Int($0) - Int($1)) > 3 }.count
            XCTAssertGreaterThan(Double(moved) / Double(a.count), 0.01, "\(id) stands still")
            let shot = XCTAttachment(image: try XCTUnwrap(image)); shot.name = "world-\(id)"; shot.lifetime = .keepAlways; add(shot)
        }
    }

    private func pixels(_ image: UIImage?) throws -> [UInt8] {
        let cg = try XCTUnwrap(image?.cgImage)
        return [UInt8](try XCTUnwrap(cg.dataProvider?.data as Data?))
    }

    // MARK: Files

    func testAWorldPackBesideTheAppAddsAndReplaces() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let json = """
        [{"id":"dark","image":"mine.jpg","values":{"fog":0.5,"focus":[0.2,0.3]},"also":[{"kind":3,"count":9}],
          "theme":{"id":"dark","name":"My night","name_ar":"\u{0644}\u{064a}\u{0644}\u{064a}","dark":true,"bg":"#000000","card":"#111111","accent":"#FFAA00","group":"mine"}},
         {"id":"new","image":"new.jpg","theme":{"id":"new","name":"New","dark":false,"bg":"#FFFFFF","card":"#EEEEEE","accent":"#334455","face":"cinzel","radius":7}},
         {"broken":true}]
        """
        try Data(json.utf8).write(to: folder.appendingPathComponent("extra.json"))
        let l = WorldLibrary(directory: folder.appendingPathComponent("mine"), folder: folder)
        XCTAssertEqual(l.ids, ["dark", "new"])
        XCTAssertEqual(l.scene("dark")?.values["focus"], [0.2, 0.3])
        XCTAssertEqual(l.scene("dark")?.layers.first?["kind"], [3])
        XCTAssertEqual(l.packed.map(\.id), ["dark", "new"])
        XCTAssertEqual(l.packed[0].group, .mine)
        XCTAssertEqual(l.packed[1].radius, 7)
        XCTAssertEqual(l.packed[1].scheme, .light)
    }

    // MARK: Your own backgrounds

    private func photo(_ w: Int, _ h: Int, dark: Bool = true) -> Data {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).jpegData(withCompressionQuality: 0.9) { c in
            (dark ? UIColor(red: 0.05, green: 0.08, blue: 0.2, alpha: 1) : UIColor(red: 0.9, green: 0.94, blue: 1, alpha: 1)).setFill()
            c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            UIColor.orange.setFill()
            c.cgContext.fillEllipse(in: CGRect(x: w / 3, y: h / 4, width: h / 2, height: h / 2))
        }
    }

    func testAPhotoBecomesABackground() async throws {
        let l = WorldLibrary(directory: folder, folder: nil)
        let (w, files) = try await MyWorldMaker.picture(photo(4032, 3024), name: "Sea")
        XCTAssertEqual(Set(files.keys), ["picture.jpg", "card.jpg", "near.png"])
        XCTAssertTrue(w.dark)
        try l.save(w, files: files)
        XCTAssertEqual(l.mine.map(\.name), ["Sea"])
        let scene = try XCTUnwrap(l.scene(w.id))
        let image = try XCTUnwrap(UIImage(contentsOfFile: scene.image.path))
        XCTAssertEqual(max(image.size.width * image.scale, image.size.height * image.scale), CGFloat(MyWorldMaker.widest), "no bigger than needed")
        XCTAssertNotNil(scene.map1)
        XCTAssertNotNil(l.postcard(w.id))
        XCTAssertEqual(w.theme.group, .mine)
        // the changes of the editor are kept, and a second start finds them
        var v = w; v.air = .snow; v.motion = .deep; v.brightness = 0.6
        try l.save(v)
        let again = WorldLibrary(directory: folder, folder: nil)
        XCTAssertEqual(again.mine, [v])
        XCTAssertEqual(again.scene(w.id)?.values["kind"], [1])
        XCTAssertEqual(again.scene(w.id)?.values["shade"], [0.6])
        again.delete(v)
        XCTAssertTrue(WorldLibrary(directory: folder, folder: nil).mine.isEmpty)
    }

    func testLightPhotosGetDarkWordsAndReadableAccents() async throws {
        let (w, _) = try await MyWorldMaker.picture(photo(1200, 900, dark: false))
        XCTAssertFalse(w.dark)
        XCTAssertNotNil(Color(hex: w.accent)); XCTAssertNotNil(Color(hex: w.background)); XCTAssertNotNil(Color(hex: w.card))
        do { _ = try await MyWorldMaker.picture(Data("not a picture".utf8)); XCTFail("should refuse") } catch { XCTAssertFalse(error.localizedDescription.isEmpty) }
    }

    func testAGifBecomesASilentFilm() async throws {
        let d = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(d, "com.compuserve.gif" as CFString, 8, nil))
        for i in 0..<8 {
            let f = UIGraphicsImageRendererFormat(); f.scale = 1
            let image = UIGraphicsImageRenderer(size: CGSize(width: 66, height: 100), format: f).image { c in
                UIColor.black.setFill(); c.fill(CGRect(x: 0, y: 0, width: 66, height: 100))
                UIColor.yellow.setFill(); c.fill(CGRect(x: i * 7, y: 40, width: 10, height: 10))
            }
            CGImageDestinationAddImage(dest, image.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.12]] as CFDictionary)
        }
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        let (w, files) = try await MyWorldMaker.picture(d as Data)
        XCTAssertTrue(w.film)
        let film = AVURLAsset(url: try XCTUnwrap(files["film.mp4"]))
        let seconds = try await film.load(.duration).seconds, sound = try await film.loadTracks(withMediaType: .audio)
        XCTAssertGreaterThan(seconds, 5, "short loops are written several times over")
        XCTAssertTrue(sound.isEmpty)
        let size = try await film.loadTracks(withMediaType: .video)[0].load(.naturalSize)
        XCTAssertEqual(size.width.truncatingRemainder(dividingBy: 2), 0)
        XCTAssertGreaterThan(size.height, 1000, "pixels grow by whole steps")
        // and that film can be added again as a film (as from Photos or Files)
        let (again, more) = try await MyWorldMaker.film(try XCTUnwrap(files["film.mp4"]), name: "Loop")
        XCTAssertTrue(again.film)
        XCTAssertNotNil(more["card.jpg"])
        do { _ = try await MyWorldMaker.film(URL(fileURLWithPath: "/nowhere.mov")); XCTFail("should refuse") } catch {}
    }
}
