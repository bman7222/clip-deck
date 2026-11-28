import XCTest

/// Helpers for the dictionary popup and Lookup Mode tests (T-030a).
extension UITestSupport {
    /// The dictionary popup (`lookup.popup`); its value is the top entry's "expression reading".
    static func lookupPopup(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["lookup.popup"]
    }

    /// Landscape: shows or hides the bars with a tap on the video, left of the popup's default place (a paused player
    /// keeps the bars up once shown, a playing one hides them after 3 s). Does nothing when they are already as asked.
    static func setLandscapeBars(_ app: XCUIApplication, shown: Bool) {
        let marker = app.buttons["player.panelToggle"]
        for _ in 0..<3 where marker.exists != shown {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.35)).tap()
            _ = wait(timeout: 4) { marker.exists == shown }
        }
        XCTAssertEqual(marker.exists, shown, shown ? "The bars show" : "The bars hide")
    }
}
