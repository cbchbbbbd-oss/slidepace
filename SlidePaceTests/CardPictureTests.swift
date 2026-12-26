import XCTest
@testable import SlidePace

/// Outside the app the system draws no picture that is larger than the card itself, which is at most 160 points high: it leaves a grey square instead.
final class CardPictureTests: XCTestCase {
    func testEveryPictureFitsOnTheCard() throws {
        let folder = try XCTUnwrap(ArtFiles.folder)
        var n = 0
        for pixel in [true, false] {
            for f in try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent(pixel ? "pixel" : "painted").path) where f.hasSuffix(".png") || f.hasSuffix(".webp") {
                let i = try XCTUnwrap(ArtFiles.small((f as NSString).deletingPathExtension, pixel: pixel, points: 42), f), c = try XCTUnwrap(i.cgImage, f)
                XCTAssertLessThanOrEqual(max(c.width, c.height), 126, f)
                XCTAssertGreaterThan(min(c.width, c.height), 4, f)
                XCTAssertEqual(c.colorSpace?.model, .rgb, f)
                XCTAssertEqual(c.bitsPerComponent, 8, f)
                n += 1
            }
        }
        XCTAssertGreaterThan(n, 100)
    }

    /// The narrow views of the worlds behind it, and the one that is made from a picture of his own.
    func testEveryWorldBehindTheCardFits() throws {
        let worlds = try XCTUnwrap(ArtFiles.folder).deletingLastPathComponent().appendingPathComponent("Worlds")
        var n = 0
        for f in try FileManager.default.contentsOfDirectory(atPath: worlds.path) where f.hasSuffix(".strip.jpg") {
            let c = try XCTUnwrap(ArtFiles.strip(String(f.dropLast(".strip.jpg".count)))?.cgImage, f)
            XCTAssertLessThanOrEqual(c.width, 848, f); XCTAssertLessThanOrEqual(c.height, 320, f)
            n += 1
        }
        XCTAssertGreaterThan(n, 4)
    }
}
