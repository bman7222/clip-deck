import XCTest

/// T-044b: dark-mode evidence for the Library, the Show screen and the portrait player. `-uiTestingDarkMode` forces the
/// app dark (the simulator's own appearance can't be set reliably on CI). Attachments: dark-01-library, dark-02-show,
/// dark-03-player.
final class DarkModeScreenshotsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLibraryShowAndPortraitPlayerInDarkMode() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingDarkMode", "-uiTestingSampleSeconds", "30"]
        let tile = UITestSupport.launchSeeded(app)
        UITestSupport.settle()
        UITestSupport.attachScreenshot(app, name: "dark-01-library", to: self)

        let episodeRow = app.buttons["episode.row.Episode 1"]
        UITestSupport.tap(tile, patience: 10) { episodeRow.exists }
        XCTAssertTrue(episodeRow.waitForExistence(timeout: 10), "The Show screen should open")
        UITestSupport.settle()
        UITestSupport.attachScreenshot(app, name: "dark-02-show", to: self)

        let video = app.descendants(matching: .any)["player.video"]
        UITestSupport.tap(episodeRow, patience: 10) { video.exists }
        XCTAssertTrue(video.waitForExistence(timeout: 10), "The player should open")
        UITestSupport.settle()
        UITestSupport.attachScreenshot(app, name: "dark-03-player", to: self)
    }
}
