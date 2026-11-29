import XCTest

/// T-043: the Weight, Outline (width and colour) and Background rows of the portrait style sheet. The sheet's preview
/// (`subtitleStyle.preview`, value like "Heavy, outline 4 of 8 navy, background 20 percent") redraws on every tap,
/// and the line on the video takes the same style.
final class SubtitleWeightOutlineUITests: XCTestCase {
    private let defaultPreview = "Bold, outline 3 of 8 black, background Off"

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor
    func testDefaultsAreUnchanged() throws {
        let app = launch(seed: nil)
        openStyleSheet(app)
        let preview = app.descendants(matching: .any)["subtitleStyle.preview"]
        reveal(app.buttons["subtitleStyle.outlineUp"], in: app)
        XCTAssertEqual(preview.value as? String, defaultPreview)
        XCTAssertEqual(app.buttons["subtitleStyle.weightUp"].value as? String, "Bold")
        XCTAssertEqual(app.buttons["subtitleStyle.outlineUp"].value as? String, "3 of 8")
        XCTAssertTrue(app.buttons["subtitleStyle.outlineColor.black"].isSelected, "Black is the default outline")
        XCTAssertEqual(app.buttons["subtitleStyle.backgroundUp"].value as? String, "Off")
        XCTAssertFalse(app.buttons["subtitleStyle.backgroundDown"].isEnabled, "No panel is the lowest value")
        XCTAssertFalse(app.buttons["subtitleStyle.reset"].isEnabled, "The default style needs no reset")
        UITestSupport.attachScreenshot(app, name: "style-weight-outline-default", to: self)
        app.terminate()
    }

    @MainActor
    func testWeightOutlineAndPanelChangeThePreviewAndTheLineAndSurviveARelaunch() throws {
        let first = launch(seed: nil)
        let line = seekToSecondLine(first)
        let plainLine = line.screenshot().pngRepresentation
        openStyleSheet(first)

        let weightUp = first.buttons["subtitleStyle.weightUp"]
        // The outline row sits just under the preview, so revealing it brings the preview on screen too.
        reveal(first.buttons["subtitleStyle.outlineUp"], in: first)
        reveal(weightUp, in: first)
        let preview = first.descendants(matching: .any)["subtitleStyle.preview"]
        let plainPreview = preview.screenshot().pngRepresentation
        XCTAssertTrue(UITestSupport.tapStep(weightUp, reader: weightUp, from: "Bold", to: "Heavy"), "Heavier steps to Heavy")
        XCTAssertFalse(weightUp.isEnabled, "Heavy is the heaviest weight")
        UITestSupport.settle()
        XCTAssertNotEqual(preview.screenshot().pngRepresentation, plainPreview, "The preview redraws in the new weight")

        let outlineUp = first.buttons["subtitleStyle.outlineUp"]
        reveal(outlineUp, in: first)
        XCTAssertTrue(UITestSupport.tapStep(outlineUp, reader: outlineUp, from: "3 of 8", to: "4 of 8"))
        let navy = first.buttons["subtitleStyle.outlineColor.navy"]
        reveal(navy, in: first)
        XCTAssertTrue(UITestSupport.tap(navy) { navy.isSelected }, "Navy becomes the outline colour")
        XCTAssertFalse(first.buttons["subtitleStyle.outlineColor.black"].isSelected)

        let backgroundUp = first.buttons["subtitleStyle.backgroundUp"]
        reveal(backgroundUp, in: first)
        XCTAssertTrue(UITestSupport.tapStep(backgroundUp, reader: backgroundUp, from: "Off", to: "10 percent"))
        XCTAssertTrue(UITestSupport.tapStep(backgroundUp, reader: backgroundUp, from: "10 percent", to: "20 percent"))
        let changed = "Heavy, outline 4 of 8 navy, background 20 percent"
        XCTAssertTrue(UITestSupport.waitForValue(preview, changed, timeout: 5), "The preview shows every change")
        UITestSupport.attachScreenshot(first, name: "style-weight-outline-changed", to: self)

        closeStyleSheet(first)
        XCTAssertEqual(first.buttons["player.subtitleStyle"].value as? String, "Changed")
        XCTAssertTrue(line.waitForExistence(timeout: 5), "The line is still on screen")
        XCTAssertNotEqual(line.screenshot().pngRepresentation, plainLine, "The line is drawn in the new style")
        first.terminate()

        let second = launch(seed: nil, extraArguments: ["-uiTestingKeepSubtitleStyle"])
        openStyleSheet(second)
        let kept = second.descendants(matching: .any)["subtitleStyle.preview"]
        reveal(second.buttons["subtitleStyle.outlineUp"], in: second)
        XCTAssertEqual(kept.value as? String, changed, "Weight, outline and panel survived the relaunch")
        XCTAssertTrue(second.buttons["subtitleStyle.outlineColor.navy"].isSelected)
        second.terminate()
    }

    @MainActor
    func testLimitsAndAnOutlineTurnedOff() throws {
        let app = launch(seed: #"{"weight":"regular","outlineWidth":1,"backgroundOpacity":100}"#)
        openStyleSheet(app)
        let weightDown = app.buttons["subtitleStyle.weightDown"]
        reveal(weightDown, in: app)
        XCTAssertEqual(weightDown.value as? String, "Regular")
        XCTAssertFalse(weightDown.isEnabled, "Regular is the lightest weight")
        XCTAssertEqual(app.buttons["subtitleStyle.bold"].value as? String, "Off", "Regular is not bold")

        let outlineDown = app.buttons["subtitleStyle.outlineDown"]
        reveal(outlineDown, in: app)
        XCTAssertTrue(UITestSupport.tapStep(outlineDown, reader: outlineDown, from: "1 of 8", to: "Off"))
        XCTAssertFalse(outlineDown.isEnabled, "No outline is the lowest value")
        XCTAssertFalse(app.buttons["subtitleStyle.outlineColor.navy"].isEnabled, "Colours do nothing without an outline")

        let backgroundUp = app.buttons["subtitleStyle.backgroundUp"]
        reveal(backgroundUp, in: app)
        XCTAssertEqual(backgroundUp.value as? String, "100 percent")
        XCTAssertFalse(backgroundUp.isEnabled, "A fully opaque panel is the highest value")
        app.terminate()
    }

    @MainActor
    func testTheOldBoldKeyStillReadsAndResetRestoresTheDefaults() throws {
        let app = launch(seed: #"{"bold":false,"outlineColor":"wine","backgroundOpacity":30}"#)
        openStyleSheet(app)
        let preview = app.descendants(matching: .any)["subtitleStyle.preview"]
        reveal(app.buttons["subtitleStyle.outlineUp"], in: app)
        XCTAssertEqual(preview.value as? String, "Regular, outline 3 of 8 wine, background 30 percent")

        let reset = app.buttons["subtitleStyle.reset"]
        reveal(reset, in: app)
        XCTAssertTrue(UITestSupport.tap(reset) { (reset.value as? String) == "Default" }, "Reset restores the font group")
        XCTAssertTrue(UITestSupport.waitForValue(preview, defaultPreview, timeout: 5))
        app.terminate()
    }

    // MARK: Driving the player

    @MainActor
    private func launch(seed: String?, extraArguments: [String] = []) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        app.launchArguments += extraArguments
        if let seed { app.launchArguments += ["-uiTestingSubtitleStyle", seed] }
        let showTile = UITestSupport.launchSeeded(app)
        showTile.tap()
        let episodeRow = app.buttons["episode.row.Episode 1"]
        XCTAssertTrue(episodeRow.waitForExistence(timeout: 5))
        episodeRow.tap()
        XCTAssertTrue(app.descendants(matching: .any)["player.video"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func seekToSecondLine(_ app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any)["cue.row.1"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The cue list shows the lines")
        row.tap()
        let subtitle = app.textViews["player.subtitle"]
        XCTAssertTrue(subtitle.waitForExistence(timeout: 10), "Tapping a line seeks and shows it")
        UITestSupport.settle()
        return subtitle
    }

    @MainActor
    private func openStyleSheet(_ app: XCUIApplication) {
        let opener = app.buttons["player.subtitleStyle"]
        XCTAssertTrue(opener.waitForExistence(timeout: 10), "The controls row has the style button")
        opener.tap()
        XCTAssertTrue(app.buttons["subtitleStyle.done"].waitForExistence(timeout: 5), "The style sheet opens")
    }

    @MainActor
    private func closeStyleSheet(_ app: XCUIApplication) {
        let done = app.buttons["subtitleStyle.done"]
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Done closes the sheet")
        UITestSupport.settle()
    }

    /// Swipes up (the sheet's content scrolls, or the sheet grows) until the element can be tapped.
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        var swipes = 0
        while !element.isHittable && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.isHittable, "The control can be reached")
    }
}
