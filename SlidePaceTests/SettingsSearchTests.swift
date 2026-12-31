import XCTest
@testable import SlidePace

/// The search of Settings finds a row by its words in English and in Arabic, whatever language the app is in.
final class SettingsSearchTests: XCTestCase {
    var was = ""
    override func setUp() { was = Lang.code; Lang.code = "en" }
    override func tearDown() { Lang.code = was }

    func testNothingSearchedShowsEverything() {
        XCTAssertNil(SettingsIndex.hits(""))
        XCTAssertNil(SettingsIndex.hits("   "))
        XCTAssertTrue(SettingsIndex.shows(group: "Forest", hits: nil))
    }

    func testARowIsFoundByItsEnglishWords() {
        XCTAssertTrue(SettingsIndex.hits("loud")!.contains("How loud"))
        XCTAssertTrue(SettingsIndex.hits("lock screen")!.contains("Session on the Lock Screen"), "every word, in any order")
        XCTAssertTrue(SettingsIndex.hits("SCREEN LOCK")!.contains("Session on the Lock Screen"), "case does not matter")
        XCTAssertTrue(SettingsIndex.hits("plant")!.contains("Plant a tree for every session"))
        XCTAssertTrue(SettingsIndex.hits("csv")!.contains("Save a full backup file"), "found by a word of the row, not only its name")
        XCTAssertEqual(SettingsIndex.hits("zebra"), [])
    }

    func testARowIsFoundByItsArabicWordsWhileTheAppIsInEnglish() {
        XCTAssertEqual(SettingsIndex.hits("هدف اليوم"), ["Daily goal"])
        XCTAssertTrue(SettingsIndex.hits("فورست")!.contains("Plant a tree for every session"), "the name of the section finds its rows")
        XCTAssertTrue(SettingsIndex.hits("اللغة")!.contains("Language"))
        XCTAssertTrue(SettingsIndex.hits("العربية")!.contains("Language"), "the language by the name it has in its own letters")
    }

    func testArabicIsFoundWithoutVowelSignsAndWithEitherAlif() {
        XCTAssertEqual(SettingsIndex.normalize("أسلوب"), SettingsIndex.normalize("اسلوب"))
        XCTAssertEqual(SettingsIndex.normalize("مُذاكرة"), SettingsIndex.normalize("مذاكره"))
        XCTAssertEqual(SettingsIndex.normalize("Café"), "cafe")
        XCTAssertTrue(SettingsIndex.hits("اسلوب الايقونات")!.contains("Icon style"))
    }

    func testTheSameRowsInArabicAsInEnglish() {
        let english = SettingsIndex.hits("هدف")
        Lang.code = "ar"
        XCTAssertEqual(SettingsIndex.hits("هدف"), english)
        XCTAssertTrue(SettingsIndex.hits("loud")!.contains("How loud"), "an English word still works with the app in Arabic")
    }

    func testAGroupShowsOnlyWhenOneOfItsRowsIsFound() {
        let h = SettingsIndex.hits("loud")
        XCTAssertTrue(SettingsIndex.shows(group: "The bell", hits: h))
        XCTAssertFalse(SettingsIndex.shows(group: "Forest", hits: h))
        XCTAssertFalse(SettingsIndex.shows(group: "Nothing of that name", hits: h))
    }

    func testEveryNameTheSearchKnowsHasItsArabic() {
        var keys = SettingsPane.allCases.map(\.key)
        for g in SettingsIndex.groups { keys.append(g.key); keys += g.rows.map(\.key) }
        let missing = keys.filter { SettingsIndex.arabic($0).isEmpty }
        XCTAssertEqual(missing, [], "names without Arabic cannot be found in Arabic")
        XCTAssertEqual(Set(SettingsIndex.groups.flatMap { $0.rows.map(\.key) }).count, SettingsIndex.groups.reduce(0) { $0 + $1.rows.count }, "every row has its own name")
        XCTAssertEqual(SettingsIndex.groups.map(\.pane), SettingsIndex.groups.map(\.pane).sorted { SettingsPane.allCases.firstIndex(of: $0)! < SettingsPane.allCases.firstIndex(of: $1)! }, "the groups stand in the order of the sections")
    }
}
