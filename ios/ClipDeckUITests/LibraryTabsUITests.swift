import XCTest

/// T-050: the Library's Shows / Subtitles switch (`DeckSegmentedControl`). Attachments: library-tabs-light,
/// library-tabs-dark.
final class LibraryTabsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSwitchIsCompactAndSwitchesContent() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        let tile = UITestSupport.launchSeeded(app)
        UITestSupport.settle()

        let tabs = app.descendants(matching: .any)["library.tabs"]
        let shows = app.buttons["library.tab.shows"]
        let subtitles = app.buttons["library.tab.subtitles"]
        XCTAssertTrue(tabs.waitForExistence(timeout: 10), "The tab switch should show")
        XCTAssertLessThan(tabs.frame.width, app.windows.firstMatch.frame.width * 0.8, "The switch sizes to its labels")
        XCTAssertGreaterThanOrEqual(shows.frame.height, 36, "Each segment is at least 36 pt tall (44 with the track)")
        XCTAssertTrue(shows.isSelected, "Shows is selected at launch")
        UITestSupport.attachScreenshot(app, name: "library-tabs-light", to: self)

        // The Subtitles browser always ends with the "Also in the Files app" footer, so it marks that tab's content.
        let browser = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Also in the Files app'")).firstMatch
        UITestSupport.tap(subtitles, patience: 10) { browser.exists }
        XCTAssertTrue(browser.waitForExistence(timeout: 10), "The subtitle browser should show")
        XCTAssertTrue(subtitles.isSelected, "Subtitles should be selected")
        XCTAssertFalse(shows.isSelected)

        UITestSupport.tap(shows, patience: 10) { tile.exists }
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "The Sample Show tile should be back")
        XCTAssertTrue(shows.isSelected, "Shows should be selected again")
    }

    @MainActor
    func testDarkScreenshot() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingDarkMode"]
        _ = UITestSupport.launchSeeded(app)
        UITestSupport.settle()
        XCTAssertTrue(app.buttons["library.tab.shows"].waitForExistence(timeout: 10))
        UITestSupport.attachScreenshot(app, name: "library-tabs-dark", to: self)
    }
}
