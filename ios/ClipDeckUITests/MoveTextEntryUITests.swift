import XCTest

/// T-045: entering Move-Text closes the dictionary popup (and with it the word highlight, one `LookupSession.close()`),
/// and shows the outline and the four arrows at once, with no long press.
final class MoveTextEntryUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func openPlayer() -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingDictionary"]
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
        return app
    }

    /// AC-1: with the popup open, the Move-Text button closes it.
    @MainActor
    func testEnteringMoveTextClosesThePopup() throws {
        let app = openPlayer()
        UITestSupport.lookUpGenki(app)
        let popup = UITestSupport.lookupPopup(app)
        XCTAssertTrue(popup.exists, "The popup is open")

        let move = app.buttons["player.moveText"]
        XCTAssertTrue(move.waitForExistence(timeout: 5), "The Move-Text button shows")
        move.tap()
        XCTAssertTrue(popup.waitForNonExistence(timeout: 5), "Entering Move-Text closes the popup")
        XCTAssertTrue(app.descendants(matching: .any)["moveText.outline"].waitForExistence(timeout: 5),
                      "The outline shows in its place")
    }

    /// AC-2: the outline and the arrows are there on entry, without touching the line.
    @MainActor
    func testTheOutlineAndArrowsShowAtOnce() throws {
        let app = openPlayer()
        app.buttons["player.moveText"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["moveText.outline"].waitForExistence(timeout: 5),
                      "The outline shows with no long press")
        XCTAssertTrue(app.descendants(matching: .any)["moveText.arrows"].waitForExistence(timeout: 5),
                      "The four arrows show with no long press")
    }
}
