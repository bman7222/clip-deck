import XCTest

/// T-039 AC-3: in landscape with the bars showing, the top bar never covers the popup's move handle or ✕, and the
/// popup stays below it.
final class LookupPopupTopBarUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor
    func testTopBarNeverCoversTheHandleOrCloseInLandscape() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingLookup", "元気"]
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
        UITestSupport.rotateToLandscape(app)
        let popup = UITestSupport.lookupPopup(app)
        let handle = app.descendants(matching: .any)["lookup.popup.move"]
        let close = app.buttons["lookup.popup.close"]
        XCTAssertTrue(handle.waitForExistence(timeout: 60), "The popup is open with its move handle")

        UITestSupport.setLandscapeBars(app, shown: true)
        let topBar = app.descendants(matching: .any)["player.topBar"]
        XCTAssertTrue(topBar.waitForExistence(timeout: 5), "The top bar shows")
        let barBottom = topBar.frame.maxY

        // AC-2: the popup's area starts below the bar.
        XCTAssertTrue(
            UITestSupport.waitForFrame(popup, timeout: 10) { $0.minY >= barBottom - 1.5 },
            "The popup sits below the top bar (bar bottom \(barBottom), popup \(popup.frame))")

        // AC-1: dragging the handle to the very top stops under the bar, and the handle is still tappable.
        let start = handle.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: start.midX, dy: start.midY)).press(
            forDuration: 0.3, thenDragTo: origin.withOffset(CGVector(dx: start.midX - 40, dy: 2)),
            withVelocity: .default, thenHoldForDuration: 0.5)
        UITestSupport.settle(0.4)
        XCTAssertTrue(popup.exists, "A drag that ends away from the close circle keeps the popup")
        XCTAssertGreaterThanOrEqual(popup.frame.minY, barBottom - 1.5, "Dragged to the top the popup stays below the top bar")
        XCTAssertGreaterThanOrEqual(handle.frame.minY, barBottom - 1.5, "The handle is not under the top bar")
        XCTAssertTrue(handle.isHittable, "The move handle is tappable with the bars showing")

        // AC-1: ✕ is tappable and closes the popup.
        XCTAssertTrue(close.isHittable, "✕ is tappable with the bars showing")
        close.tap()
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !popup.exists }, "✕ closes the popup")
    }
}
