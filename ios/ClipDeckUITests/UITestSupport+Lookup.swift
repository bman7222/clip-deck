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

    /// Portrait player (already launched with `-uiTestingDictionary`): Lookup Mode on, 元気ですか on the video, then a tap on
    /// 元気 until the popup reads "元気 げんき".
    static func lookUpGenki(_ app: XCUIApplication) {
        let toggle = app.buttons["player.lookupMode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The Lookup Mode toggle shows")
        XCTAssertTrue(tapStep(toggle, reader: toggle, from: "Off", to: "On"), "Lookup Mode turns on")

        let line = app.textViews["player.subtitle"]
        let cue = app.descendants(matching: .any)["cue.row.1"]
        XCTAssertTrue(cue.waitForExistence(timeout: 20), "The list shows line 1")
        let showsLine: () -> Bool = {
            guard let read = readTogether(line) else { return false }
            return read.value == "元気ですか" || read.label == "元気ですか"
        }
        tap(cue, patience: 8, until: showsLine)
        XCTAssertTrue(showsLine(), "The video shows 元気ですか")

        let popup = lookupPopup(app)
        for _ in 0..<3 where !popup.exists {
            line.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
            _ = waitForValue(popup, "元気 げんき", timeout: 20)
        }
        XCTAssertEqual(popup.value as? String, "元気 げんき", "The tap looks up 元気")
    }
}
