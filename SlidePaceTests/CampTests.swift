import XCTest
@testable import SlidePace

@MainActor
final class CampTests: XCTestCase {
    func testEveryCampHasItsPictureItsMapAndItsLife() {
        XCTAssertEqual(Roads.longs.count, 5)
        for r in Roads.longs.flatMap(\.stages) {
            XCTAssertNotNil(CampFiles.file("/\(r.pic)-camp.webp"), r.pic)
            XCTAssertNotNil(CampFiles.file("/\(r.pic)-life.webp"), r.pic)
            XCTAssertNotNil(CampFiles.life[r.pic], r.pic)
        }
        XCTAssertNotNil(CampFiles.file("/camp.js"))
    }

    func testNothingOutsideTheFolderIsHandedOut() {
        for p in ["/../Info.plist", "/Info.plist", "/x/camp.js", "/.hidden.js", "/", ""] { XCTAssertNil(CampFiles.file(p), p) }
        XCTAssertEqual(CampFiles.type("webp"), "image/webp")
        XCTAssertTrue(CampFiles.page("silk1").contains("silk1-camp.webp"))
    }
}
