import XCTest

/// T-047: the popup always shows a "Hold empty space to move" footer (`lookup.popup.moveHint`) under the definition, in both
/// orientations, and a 0.6 s hold on blank space lifts it (`lookup.popup.moveCount`, UI-test launches only, counts the lifts).
final class LookupPopupHintUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor
    private func openPopup(landscape: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingLookup", "元気", "-uiTestingDictionary"]
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
        if landscape { UITestSupport.rotateToLandscape(app) }
        let popup = UITestSupport.lookupPopup(app)
        XCTAssertTrue(popup.waitForExistence(timeout: 60), "The popup is open")
        XCTAssertTrue(UITestSupport.waitForValue(popup, "元気 げんき", timeout: 60), "The popup shows the 元気 entry")
        UITestSupport.settle()
        return app
    }

    @MainActor
    private func moveCount(_ app: XCUIApplication) -> Int {
        Int(app.descendants(matching: .any)["lookup.popup.moveCount"].label) ?? -1
    }

    /// AC-2: the hint reads "Hold empty space to move", sits inside the popup at its bottom, and is below the definition, never on it.
    @MainActor
    private func checkHint(_ app: XCUIApplication, name: String) {
        let popup = UITestSupport.lookupPopup(app).frame
        let hint = app.descendants(matching: .any)["lookup.popup.moveHint"]
        XCTAssertTrue(hint.waitForExistence(timeout: 10), "The hint shows")
        XCTAssertEqual(hint.label, "Hold empty space to move", "The hint reads as Brent chose (T-060 Q1)")
        let frame = hint.frame
        XCTAssertTrue(popup.insetBy(dx: -1, dy: -1).contains(frame), "The hint is inside the popup: \(frame) in \(popup)")
        XCTAssertGreaterThan(frame.minY, popup.maxY - 60, "The hint sits at the popup's bottom: \(frame) in \(popup)")
        let web = app.webViews["lookup.popup.web"]
        XCTAssertTrue(web.exists, "The definition shows")
        XCTAssertLessThanOrEqual(web.frame.maxY, frame.minY + 1, "The definition ends above the hint: \(web.frame), \(frame)")

        let attachment = XCTAttachment(screenshot: UITestSupport.lookupPopup(app).screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        UITestSupport.attachText(app.debugDescription, name: "\(name)-tree", to: self)
    }

    @MainActor func testTheHintShowsUnderTheDefinitionInPortrait() throws {
        let app = openPopup(landscape: false)
        checkHint(app, name: "popup-hint-portrait")
    }

    @MainActor func testTheHintShowsUnderTheDefinitionInLandscape() throws {
        let app = openPopup(landscape: true)
        checkHint(app, name: "popup-hint-landscape")
    }

    /// AC-5: a 0.6 s hold on blank space (the hint; the middle of the popup is text now, T-060) lifts the popup, and the hint stays.
    @MainActor func testHoldingTheBodyLiftsThePopup() throws {
        let app = openPopup(landscape: false)
        XCTAssertEqual(moveCount(app), 0, "Nothing lifted yet")
        app.descendants(matching: .any)["lookup.popup.moveHint"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.6)
        UITestSupport.settle(0.4)
        XCTAssertGreaterThanOrEqual(moveCount(app), 1, "The hold lifted the popup")
        XCTAssertFalse(app.descendants(matching: .any)["lookup.popup.moveIndicator"].exists, "The held look goes when the finger lifts")
        XCTAssertTrue(app.descendants(matching: .any)["lookup.popup.moveHint"].exists, "The hint is always there")
    }
}
