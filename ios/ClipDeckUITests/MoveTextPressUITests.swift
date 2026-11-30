import XCTest

/// T-046: a touch on the Move-Text outline shows the pressed look at once, before it moves (`moveText.pressCount`, a
/// UI-test-only probe, because XCUITest can't read state mid-gesture). A still press leaves the line where it was; a drag
/// still moves it.
final class MoveTextPressUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAStillPressShowsThePressedLookAndADragMovesTheLine() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingSampleSeconds", "30"]
        UITestSupport.launchAndOpenSampleEpisode(app)

        let row = app.descendants(matching: .any)["cue.row.1"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The list shows the second line")
        row.tap()
        XCTAssertTrue(app.textViews["player.subtitle"].waitForExistence(timeout: 10), "Tapping a line seeks and shows it")

        app.buttons["player.moveText"].tap()
        let outline = app.descendants(matching: .any)["moveText.outline"]
        let probe = app.descendants(matching: .any)["moveText.pressCount"]
        let down = app.buttons["moveText.down"]
        XCTAssertTrue(outline.waitForExistence(timeout: 5), "The outline shows")
        XCTAssertTrue(probe.waitForExistence(timeout: 5), "The press probe is there in UI tests")
        XCTAssertTrue(down.waitForExistence(timeout: 5), "The Move-Text menu is open")
        UITestSupport.settle()
        let before = Int(probe.label) ?? -1
        let place = down.value as? String

        outline.press(forDuration: 0.6)
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { (Int(probe.label) ?? -1) > before },
                      "The pressed look showed before any movement: count was \(before), now \(probe.label)")
        UITestSupport.settle(0.5)
        XCTAssertEqual(down.value as? String, place, "A still press leaves the line where it was")
        XCTAssertTrue(outline.exists, "A press doesn't close the menu")

        let centre = outline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // Slow, with a hold before release: a fast drag lost 7 to 15 pt at its start (run 46192341412).
        centre.press(forDuration: 0.3, thenDragTo: centre.withOffset(CGVector(dx: 0, dy: -80)),
                     withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { (down.value as? String) != place },
                      "A drag still moves the line: value was \(place ?? "nil"), now \(down.value as? String ?? "nil")")
        UITestSupport.attachScreenshot(app, name: "move-press-after-drag", to: self)
    }
}
