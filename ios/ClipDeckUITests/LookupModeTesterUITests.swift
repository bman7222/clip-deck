import XCTest

/// T-030a tester, portrait: the edit menu keeps Copy and Look Up (AC-4, also right after a tap highlighted a word), a
/// scrubber release closes the popup, and Make a Card's recording playback doesn't (AC-5).
final class LookupModeTesterUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testHoldShowsCopyAndLookUp() throws { try checkEditMenu(tapFirst: false) }
    @MainActor func testHoldAfterATapShowsCopyAndLookUp() throws { try checkEditMenu(tapFirst: true) }

    @MainActor
    func testAScrubberReleaseClosesThePopup() throws {
        let app = openOnLine()
        tapGenki(app)
        let slider = app.sliders["Playback position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10), "The scrubber shows")
        slider.adjust(toNormalizedSliderPosition: 0.8)
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !UITestSupport.lookupPopup(app).exists }, "Releasing the scrubber closes the popup")
    }

    @MainActor
    func testMakeACardRecordingKeepsThePopup() throws {
        // The 23 s line: the 6 s sample's line records in about 2 s, which a slow runner's 10 s wait missed (CI #201).
        let app = openOnLine(longLine: true)
        tapGenki(app)
        let makeCard = app.buttons["player.makeCard"]
        XCTAssertTrue(makeCard.waitForExistence(timeout: 10) && makeCard.isHittable, "Make a Card is reachable with the popup open")
        makeCard.tap()
        let recording = app.buttons.matching(NSPredicate(format: "label == %@", "Recording")).firstMatch
        XCTAssertTrue(recording.waitForExistence(timeout: 10), "Make a Card plays the recording")
        let popupStayed = UITestSupport.lookupPopup(app).exists
        UITestSupport.attachText(app.debugDescription, name: "lookup-mode-recording-tree", to: self)
        XCTAssertTrue(popupStayed, "The recording playback doesn't close the popup")
    }

    // MARK: Helpers

    /// Portrait player with Lookup Mode on and 元気ですか on the video, paused.
    @MainActor
    private func openOnLine(longLine: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingDictionary"]
        if longLine { app.launchArguments += ["-uiTestingSampleSeconds", "30", "-uiTestingLongLine"] }
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)

        let toggle = app.buttons["player.lookupMode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The Lookup Mode toggle shows")
        XCTAssertTrue(UITestSupport.tapStep(toggle, reader: toggle, from: "Off", to: "On"), "Lookup Mode turns on")

        let line = app.textViews["player.subtitle"]
        let cue = app.descendants(matching: .any)["cue.row.1"]
        XCTAssertTrue(cue.waitForExistence(timeout: 20), "The list shows line 1")
        let showsLine: () -> Bool = {
            guard let read = UITestSupport.readTogether(line) else { return false }
            return read.value == "元気ですか" || read.label == "元気ですか"
        }
        UITestSupport.tap(cue, patience: 8, until: showsLine)
        XCTAssertTrue(showsLine(), "The video shows 元気ですか")
        return app
    }

    @MainActor
    private func tapGenki(_ app: XCUIApplication) {
        let popup = UITestSupport.lookupPopup(app)
        let line = app.textViews["player.subtitle"]
        for _ in 0..<3 where !popup.exists {
            line.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
            _ = UITestSupport.waitForValue(popup, "元気 げんき", timeout: 20)
        }
        XCTAssertEqual(popup.value as? String, "元気 げんき", "The tap looks up 元気")
    }

    @MainActor
    private func checkEditMenu(tapFirst: Bool) throws {
        let app = openOnLine()
        if tapFirst { tapGenki(app) }
        let line = app.textViews["player.subtitle"]
        let copy = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Copy")).firstMatch
        let lookUp = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Look Up")).firstMatch
        let popup = UITestSupport.lookupPopup(app)
        // A main-thread stall on a loaded runner delivers the press's touch-down and touch-up together, so the app sees a
        // tap: a tap lookup of か and no selection (CI #202). Close that popup and hold again, once.
        var shown = false
        for attempt in 0..<2 where !shown {
            if attempt > 0, app.buttons["lookup.popup.close"].exists { app.buttons["lookup.popup.close"].tap() }
            line.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).press(forDuration: 1.2)
            shown = copy.waitForExistence(timeout: attempt == 0 ? 6 : 10)
        }
        UITestSupport.attachText("popup \(String(describing: popup.value))\n\n\(app.debugDescription)",
                                 name: tapFirst ? "lookup-mode-editmenu-after-tap-tree" : "lookup-mode-editmenu-tree", to: self)
        UITestSupport.attachScreenshot(app, name: tapFirst ? "lookup-mode-editmenu-after-tap" : "lookup-mode-editmenu", to: self)
        XCTAssertTrue(shown, "The edit menu shows Copy after a press and hold")
        XCTAssertTrue(lookUp.exists, "The edit menu shows Look Up")
        XCTAssertTrue(popup.exists, "The selection's lookup opened the popup")
    }
}
