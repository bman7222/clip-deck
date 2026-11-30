import XCTest

/// T-049: the landscape style card's second page (Weight, Outline and Background). The "more" button
/// (`subtitleStyle.card.more`) swaps the first page for it, Back returns, and the card always reopens on the first
/// page. The controls share the portrait sheet's identifiers.
final class SubtitleStyleCardMoreUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor
    func testSecondPageStepsWeightOutlineAndBackgroundThenBackAndReopenOnTheFirstPage() throws {
        let app = launchLandscape(seed: #"{"weight":"medium","outlineWidth":2,"backgroundOpacity":40}"#)
        openCard(app)

        let more = app.buttons["subtitleStyle.card.more"]
        XCTAssertTrue(more.isHittable, "The first page has the more button")
        more.tap()
        let weightUp = app.buttons["subtitleStyle.weightUp"]
        XCTAssertTrue(weightUp.waitForExistence(timeout: 5), "The second page opens")
        settle()
        XCTAssertTrue(app.buttons["subtitleStyle.card.back"].isHittable)
        XCTAssertTrue(app.buttons["subtitleStyle.done"].isHittable, "Done is on the second page too")

        // Weight
        let weightValue = app.staticTexts["subtitleStyle.weightValue"]
        let weightBefore = weightValue.label
        weightUp.tap()
        settle()
        XCTAssertNotEqual(weightValue.label, weightBefore, "Weight up changes the value")

        // Outline down to Off: the swatches go disabled.
        let outlineValue = app.staticTexts["subtitleStyle.outlineValue"]
        let swatch = app.buttons["subtitleStyle.outlineColor.black"]
        XCTAssertTrue(swatch.isEnabled, "Swatches work while there is an outline")
        for _ in 0..<2 { app.buttons["subtitleStyle.outlineDown"].tap() }
        settle()
        XCTAssertEqual(outlineValue.label, "Off")
        XCTAssertFalse(swatch.isEnabled, "Swatches are disabled at outline 0")

        // Background
        let backgroundValue = app.staticTexts["subtitleStyle.backgroundValue"]
        let backgroundBefore = backgroundValue.label
        app.buttons["subtitleStyle.backgroundUp"].tap()
        settle()
        XCTAssertNotEqual(backgroundValue.label, backgroundBefore, "Background up changes the value")
        attachEvidence(app, name: "landscape-style-more-page-2")

        // Back
        app.buttons["subtitleStyle.card.back"].tap()
        let sizeUp = app.buttons["subtitleStyle.sizeUp"]
        XCTAssertTrue(sizeUp.waitForExistence(timeout: 5), "Back shows the first page")
        settle()
        XCTAssertTrue(sizeUp.isHittable)
        XCTAssertFalse(app.buttons["subtitleStyle.weightUp"].exists, "The second page is gone")

        // Reopen: always the first page, even after closing from the second.
        more.tap()
        XCTAssertTrue(app.buttons["subtitleStyle.weightUp"].waitForExistence(timeout: 5))
        app.buttons["subtitleStyle.done"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["subtitleStyle.card"].waitForNonExistence(timeout: 5))
        openCard(app)
        XCTAssertTrue(app.buttons["subtitleStyle.sizeUp"].exists, "The card reopens on the first page")
        XCTAssertFalse(app.buttons["subtitleStyle.weightUp"].exists)
    }

    // MARK: Helpers

    @MainActor
    private func launchLandscape(seed: String) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingSubtitleStyle", seed]
        let showTile = UITestSupport.launchSeeded(app)
        showTile.tap()
        let episodeRow = app.buttons["episode.row.Episode 1"]
        XCTAssertTrue(episodeRow.waitForExistence(timeout: 5))
        episodeRow.tap()
        UITestSupport.rotateToLandscape(app)
        XCTAssertTrue(app.descendants(matching: .any)["player.video"].waitForExistence(timeout: 10))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.35)).tap()
        XCTAssertTrue(app.buttons["player.back"].waitForExistence(timeout: 5), "A tap shows the controls")
        return app
    }

    @MainActor
    private func openCard(_ app: XCUIApplication) {
        let opener = app.buttons["player.subtitleStyle"]
        XCTAssertTrue(opener.waitForExistence(timeout: 10), "The bottom bar has the style button")
        opener.tap()
        XCTAssertTrue(app.buttons["subtitleStyle.done"].waitForExistence(timeout: 5), "The style card opens")
    }

    /// Lets the page transition and the value flash finish.
    @MainActor
    private func settle() {
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    }

    @MainActor
    private func attachEvidence(_ app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.descendants(matching: .any)["player.video"].screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        let frames = XCTAttachment(string: app.debugDescription)
        frames.name = name + "-frames"
        frames.lifetime = .keepAlways
        add(frames)
    }
}
