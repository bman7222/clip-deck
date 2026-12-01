import XCTest

/// T-048: the stepper buttons of the portrait style sheet. The press and haptic feedback can't be asserted, so this
/// checks what must stay true under it: every tap changes the value text, and a button disables exactly at its limit.
final class SubtitleStepperFeedbackUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor
    func testWeightAndBackgroundStepToTheirLimitsAndBack() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        let showTile = UITestSupport.launchSeeded(app)
        showTile.tap()
        let episodeRow = app.buttons["episode.row.Episode 1"]
        XCTAssertTrue(episodeRow.waitForExistence(timeout: 5))
        episodeRow.tap()
        let opener = app.buttons["player.subtitleStyle"]
        XCTAssertTrue(opener.waitForExistence(timeout: 10), "The controls row has the style button")
        opener.tap()
        XCTAssertTrue(app.buttons["subtitleStyle.done"].waitForExistence(timeout: 5), "The style sheet opens")

        // Weight starts at Bold: one step up to Heavy, then four down to Regular, then four back up.
        walk(app, id: "weight", up: true)
        walk(app, id: "weight", up: false)
        walk(app, id: "weight", up: true)
        // Background starts at Off, the lowest: up to 100 %, then back down to Off.
        walk(app, id: "background", up: true)
        walk(app, id: "background", up: false)
        app.terminate()
    }

    /// Taps one stepper button until it disables. Each tap must change the value text, and the button must be
    /// enabled before every tap and disabled after the last one.
    @MainActor
    private func walk(_ app: XCUIApplication, id: String, up: Bool) {
        let button = app.buttons["subtitleStyle.\(id)\(up ? "Up" : "Down")"]
        let value = app.staticTexts["subtitleStyle.\(id)Value"]
        var swipes = 0
        while !button.isHittable && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        var taps = 0
        while button.isEnabled && taps < 15 {
            let before = value.label
            XCTAssertTrue(button.isHittable, "The \(id) button can be reached")
            button.tap()
            taps += 1
            XCTAssertTrue(
                UITestSupport.wait(timeout: 5) { value.label != before },
                "Tap \(taps) on \(id) \(up ? "up" : "down") changes the value from \(before)")
        }
        XCTAssertGreaterThan(taps, 0, "\(id) \(up ? "up" : "down") had room to step")
        XCTAssertFalse(button.isEnabled, "\(id) \(up ? "up" : "down") is disabled at its limit")
    }
}
