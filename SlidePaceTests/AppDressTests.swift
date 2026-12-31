import XCTest
@testable import SlidePace

@MainActor
final class AppDressTests: XCTestCase {
    /// Every dress is in the app: the picture for the Home Screen, and the small one for Settings.
    func testEveryDressIsThere() throws {
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons~ipad") as? [String: Any] ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let others = try XCTUnwrap(icons["CFBundleAlternateIcons"] as? [String: Any])
        for d in AppDress.allCases {
            XCTAssertNotNil(UIImage(named: d.preview), d.rawValue)
            if let i = d.icon { XCTAssertNotNil(others[i], i) }
            XCTAssertEqual(AppDress.of(d.icon), d)
        }
        XCTAssertNotNil(icons["CFBundlePrimaryIcon"])
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Trace")
        XCTAssertEqual(AppDress.of("something old"), .bronze)
    }
}
