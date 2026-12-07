import XCTest

/// T-060: a hold on the popup's text selects it (handles and the edit menu with Copy) and never lifts the popup; a hold on
/// blank space (right of the headword, the hint) still lifts it, and lifting drops the selection. The page runs no script of
/// its own: the app's text-hit test runs in an isolated world (LookupWebViewTests).
final class LookupPopupTextSelectUITests: XCTestCase {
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

    @MainActor
    private func copyItem(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Copy")).firstMatch
    }

    /// Holds the first letters of the gloss "healthy" until the edit menu shows (one retry for a stalled runner).
    @MainActor
    private func selectGloss(_ app: XCUIApplication) {
        let web = app.webViews["lookup.popup.web"]
        let gloss = web.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "healthy")).firstMatch
        XCTAssertTrue(gloss.waitForExistence(timeout: 20), "The popup shows the gloss")
        // Landscape's short web view can have the gloss scrolled out of sight, where a press lands on the hint instead.
        for _ in 0..<4 where gloss.frame.maxY > web.frame.maxY {
            web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                .press(forDuration: 0.05, thenDragTo: web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)), withVelocity: .slow, thenHoldForDuration: 0)
        }
        XCTAssertLessThanOrEqual(gloss.frame.maxY, web.frame.maxY, "The gloss is in view")
        let copy = copyItem(app)
        for attempt in 0..<2 where !copy.exists {
            gloss.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 10, dy: gloss.frame.height / 2)).press(forDuration: 1.2)
            _ = copy.waitForExistence(timeout: attempt == 0 ? 6 : 10)
        }
    }

    @MainActor
    private func checkSelects(landscape: Bool, name: String) {
        let app = openPopup(landscape: landscape)
        let before = UITestSupport.lookupPopup(app).frame
        selectGloss(app)
        UITestSupport.attachScreenshot(app, name: name, to: self)
        UITestSupport.attachText(app.debugDescription, name: "\(name)-tree", to: self)
        XCTAssertTrue(copyItem(app).exists, "A hold on a definition word shows the edit menu with Copy")
        XCTAssertEqual(moveCount(app), 0, "The popup did not lift")
        XCTAssertEqual(UITestSupport.lookupPopup(app).frame.minY, before.minY, accuracy: 1.5, "The popup stayed put")
        XCTAssertEqual(UITestSupport.lookupPopup(app).frame.minX, before.minX, accuracy: 1.5, "The popup stayed put")
    }

    @MainActor func testHoldingADefinitionWordSelectsItInPortrait() throws { checkSelects(landscape: false, name: "popup-selection-portrait") }
    @MainActor func testHoldingADefinitionWordSelectsItInLandscape() throws { checkSelects(landscape: true, name: "popup-selection-landscape") }

    /// AC-3: blank space right of the headword lifts the popup.
    @MainActor func testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup() throws {
        let app = openPopup(landscape: false)
        let web = app.webViews["lookup.popup.web"]
        let head = web.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "元気")).firstMatch
        XCTAssertTrue(head.waitForExistence(timeout: 10), "The headword shows")
        let point = CGVector(dx: web.frame.maxX - 40, dy: head.frame.midY)
        app.coordinate(withNormalizedOffset: .zero).withOffset(point).press(forDuration: 0.8)
        UITestSupport.settle(0.4)
        XCTAssertGreaterThanOrEqual(moveCount(app), 1, "A hold beside the headword lifted the popup")
    }

    /// AC-4: holding blank space lifts the popup and drops the selection, so no edit menu is left behind.
    @MainActor func testLiftingDropsTheSelection() throws {
        let app = openPopup(landscape: false)
        selectGloss(app)
        let copy = copyItem(app)
        XCTAssertTrue(copy.exists, "A selection shows its menu")
        app.descendants(matching: .any)["lookup.popup.moveHint"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.8)
        UITestSupport.settle(0.4)
        XCTAssertGreaterThanOrEqual(moveCount(app), 1, "The hint hold lifted the popup")
        XCTAssertTrue(UITestSupport.wait(timeout: 6) { !copy.exists }, "The menu is gone after the lift")
    }
}
