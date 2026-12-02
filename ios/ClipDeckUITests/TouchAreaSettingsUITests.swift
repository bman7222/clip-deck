import XCTest

/// T-057: Settings > Touch areas. A slider moves its points readout and Reset puts the defaults back (96 / 88 / 88).
/// The defaults being back on every launch is the `-uiTesting` clearing of the `overlay.*` keys.
final class TouchAreaSettingsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSliderMovesTheReadoutAndResetRestoresTheDefault() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingNoSeed"]
        app.launch()
        let settings = app.buttons["library.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 45), "The library's Settings button appears")
        let settingsBar = app.navigationBars["Anki settings"]
        UITestSupport.tap(settings, patience: 10) { settingsBar.exists }

        let slider = app.sliders["settings.touch.playWidth"]
        var tries = 0
        while !(slider.exists && slider.isHittable) && tries < 12 { app.swipeUp(); tries += 1 }
        XCTAssertTrue(slider.exists && slider.isHittable, "Settings has the play width slider on screen")
        let readout = app.staticTexts["settings.touch.playWidth.value"]
        XCTAssertEqual(readout.label, "96 pt", "The default play width")

        slider.adjust(toNormalizedSliderPosition: 1)
        // The end of the range is 120 pt; allow a step of rounding slack in what the accessibility adjust lands on.
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { (Int(readout.label.dropLast(3)) ?? 0) >= 118 },
                      "Dragging the slider to its end raises the readout from 96 pt (\(readout.label))")

        app.buttons["settings.touch.reset"].tap()
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { readout.label == "96 pt" }, "Reset restores 96 pt (\(readout.label))")
        XCTAssertEqual(app.staticTexts["settings.touch.playHeight.value"].label, "88 pt")
        XCTAssertEqual(app.staticTexts["settings.touch.skip.value"].label, "88 pt")
    }
}
