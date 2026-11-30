import XCTest

/// T-030a: Lookup Mode in the player. Every launch uses `-uiTestingDictionary`, so 元気 finds "げんき" and こんにちは its own
/// entry. The sample's lines are こんにちは (cue.row.0) and 元気ですか (cue.row.1); in 元気ですか, 元 sits at x 0.1 to 0.2 of
/// the line's width and で-す at 0.4 to 0.6. Landscape opens the side panel to reach the cue rows (the portrait list lies
/// under the popup). A test that plays the video uses `-uiTestingLongLine`, which keeps 元気ですか on screen until 0:25.
final class LookupModeUITests: XCTestCase {
    private let lookupTimeout: TimeInterval = 60

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    // MARK: Helpers

    @MainActor
    private func openPlayer(landscape: Bool, longLine: Bool = false, keepMode: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingDictionary"]
        if longLine { app.launchArguments += ["-uiTestingLongLine", "-uiTestingSampleSeconds", "30"] }
        if keepMode { app.launchArguments += ["-uiTestingKeepLookupMode"] }
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
        if landscape { UITestSupport.rotateToLandscape(app) }
        return app
    }

    @MainActor private func popup(_ app: XCUIApplication) -> XCUIElement { UITestSupport.lookupPopup(app) }
    @MainActor private func line(_ app: XCUIApplication) -> XCUIElement { app.textViews["player.subtitle"] }

    @MainActor
    private func lineText(_ app: XCUIApplication) -> String? {
        guard let read = UITestSupport.readTogether(line(app)) else { return nil }
        return read.value?.isEmpty == false ? read.value : read.label
    }

    /// Landscape: the bars show (once), then the side panel opens, so the cue rows can be tapped.
    @MainActor
    private func openSidePanel(_ app: XCUIApplication) {
        UITestSupport.setLandscapeBars(app, shown: true)
        let panel = app.descendants(matching: .any)["player.sidePanel"]
        UITestSupport.tap(app.buttons["player.panelToggle"]) { panel.exists }
        XCTAssertTrue(panel.exists, "The subtitle panel opens")
    }

    @MainActor
    private func turnOnLookupMode(_ app: XCUIApplication, landscape: Bool) {
        if landscape { UITestSupport.setLandscapeBars(app, shown: true) }
        let toggle = app.buttons["player.lookupMode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The Lookup Mode toggle shows")
        XCTAssertEqual(toggle.value as? String, "Off", "Lookup Mode starts off")
        XCTAssertTrue(UITestSupport.tapStep(toggle, reader: toggle, from: "Off", to: "On"), "The toggle turns on: \(String(describing: toggle.value))")
    }

    /// Taps cue row `row` (the video seeks there) and waits until the line on the video reads `text`.
    @MainActor
    private func showLine(_ app: XCUIApplication, row: Int, text: String) {
        let cue = app.descendants(matching: .any)["cue.row.\(row)"]
        XCTAssertTrue(cue.waitForExistence(timeout: 20), "The list shows line \(row)")
        UITestSupport.tap(cue, patience: 8) { self.lineText(app) == text }
        XCTAssertEqual(lineText(app), text, "The video shows the line \(text)")
    }

    /// Taps the line at `x` (a fraction of its width) until the popup is open and its value satisfies `matches`.
    @MainActor
    private func tapWord(_ app: XCUIApplication, x: CGFloat, until matches: (String?) -> Bool) -> Bool {
        for _ in 0..<3 {
            line(app).coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
            if UITestSupport.wait(timeout: lookupTimeout / 3, until: { self.popup(app).exists && matches(self.popup(app).value as? String) }) {
                return true
            }
        }
        return false
    }

    @MainActor
    private func tapWord(_ app: XCUIApplication, x: CGFloat, expecting value: String) -> Bool {
        tapWord(app, x: x) { $0 == value }
    }

    /// Presses the play button until the video plays. It reads the state first, so a tap that landed late is never repeated.
    @MainActor
    private func play(_ app: XCUIApplication, landscape: Bool) -> Bool {
        let button = app.buttons["player.playPause"]
        for _ in 0..<3 {
            if playState(app, landscape: landscape) == "Playing" { return true }
            // The bars may be hidden (✕ hides them); the state read no longer taps them up, so show them here.
            if landscape { UITestSupport.setLandscapeBars(app, shown: true) }
            if button.exists, button.isHittable { button.tap() }
            if waitForPlayState(app, landscape: landscape, "Playing", timeout: 6) { return true }
        }
        return false
    }

    /// "Playing" or "Paused", read from the video's value, which needs no tap (since T-038 a tap on a playing video pauses
    /// it). Falls back to the bar's play button; landscape shows the bars first when they are hidden.
    @MainActor
    private func playState(_ app: XCUIApplication, landscape: Bool) -> String? {
        let video = app.descendants(matching: .any).matching(identifier: "player.video").firstMatch
        if video.exists, let value = video.value as? String, value == "Playing" || value == "Paused" { return value }
        let button = app.buttons["player.playPause"]
        for _ in 0..<4 {
            if let value = UITestSupport.readTogether(button)?.value { return value }
            guard landscape else { return nil }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.35)).tap()
            _ = UITestSupport.wait(timeout: 3, interval: 0.05) { button.exists }
        }
        return nil
    }

    @MainActor
    private func waitForPlayState(_ app: XCUIApplication, landscape: Bool, _ expected: String, timeout: TimeInterval = 15) -> Bool {
        UITestSupport.wait(timeout: timeout) { self.playState(app, landscape: landscape) == expected }
    }

    /// ✕. Landscape hides the bars first: while they show, the top bar covers the popup's top row.
    @MainActor
    private func closePopup(_ app: XCUIApplication, landscape: Bool) {
        if landscape { UITestSupport.setLandscapeBars(app, shown: false) }
        let close = app.buttons["lookup.popup.close"]
        UITestSupport.tap(close, patience: 10) { !self.popup(app).exists }
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !self.popup(app).exists }, "✕ closes the popup")
    }

    @MainActor
    private func attach(_ element: XCUIElement, name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: The toggle

    @MainActor func testToggleSitsLeftOfMakeCardAndOffMeansNoLookupPortrait() throws { try checkToggleAndOffMode(landscape: false) }
    @MainActor func testToggleSitsLeftOfMakeCardAndOffMeansNoLookupLandscape() throws { try checkToggleAndOffMode(landscape: true) }

    /// The toggle is just left of Make a Card in the portrait row, the landscape bar and the side panel, and all of them
    /// share one state. With Lookup Mode off a tap on a word opens nothing.
    @MainActor
    private func checkToggleAndOffMode(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        if landscape { UITestSupport.setLandscapeBars(app, shown: true) }

        func assertLeftOfMakeCard(_ toggle: XCUIElement, _ makeCard: XCUIElement, _ place: String) {
            XCTAssertTrue(toggle.waitForExistence(timeout: 10) && makeCard.exists, "\(place) has the toggle and Make a Card")
            XCTAssertLessThanOrEqual(toggle.frame.maxX, makeCard.frame.minX + 1, "\(place): the toggle is left of Make a Card")
            XCTAssertLessThanOrEqual(makeCard.frame.minX - toggle.frame.maxX, 16, "\(place): the toggle is right next to Make a Card")
            XCTAssertEqual(toggle.frame.midY, makeCard.frame.midY, accuracy: 8, "\(place): on the same row")
            XCTAssertEqual(toggle.label, "Lookup Mode", "\(place): the toggle's label")
        }
        let toggle = app.buttons["player.lookupMode"]
        assertLeftOfMakeCard(toggle, app.buttons["player.makeCard"], landscape ? "The landscape bar" : "The portrait row")
        XCTAssertEqual(toggle.value as? String, "Off", "Lookup Mode starts off")

        if landscape { openSidePanel(app) }
        showLine(app, row: 1, text: "元気ですか")
        line(app).coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        XCTAssertFalse(UITestSupport.wait(timeout: 4) { self.popup(app).exists }, "With Lookup Mode off a tap opens no popup")

        if landscape {
            UITestSupport.setLandscapeBars(app, shown: true)
            let panelToggle = app.buttons["player.panel.lookupMode"]
            assertLeftOfMakeCard(panelToggle, app.buttons["player.panel.makeCard"], "The side panel")
            XCTAssertTrue(UITestSupport.tapStep(panelToggle, reader: panelToggle, from: "Off", to: "On"), "The panel toggle turns it on")
            XCTAssertTrue(UITestSupport.waitForValue(toggle, "On", timeout: 10), "The bar toggle follows the panel toggle")
            XCTAssertTrue(UITestSupport.tapStep(toggle, reader: toggle, from: "On", to: "Off"), "The bar toggle turns it off")
            XCTAssertTrue(UITestSupport.waitForValue(panelToggle, "Off", timeout: 10), "The panel toggle follows the bar toggle")
        } else {
            XCTAssertTrue(UITestSupport.tapStep(toggle, reader: toggle, from: "Off", to: "On"), "The toggle turns Lookup Mode on")
            XCTAssertTrue(UITestSupport.tapStep(toggle, reader: toggle, from: "On", to: "Off"), "The toggle turns it off again")
        }
        UITestSupport.attachText(app.debugDescription, name: landscape ? "lookup-mode-toggle-landscape-tree" : "lookup-mode-toggle-portrait-tree", to: self)
    }

    @MainActor
    func testTheToggleSurvivesARelaunchOnlyWithTheKeepFlag() throws {
        let first = openPlayer(landscape: false)
        turnOnLookupMode(first, landscape: false)
        first.terminate()

        let kept = openPlayer(landscape: false, keepMode: true)
        let keptToggle = kept.buttons["player.lookupMode"]
        XCTAssertTrue(keptToggle.waitForExistence(timeout: 10), "The toggle shows after a relaunch")
        XCTAssertTrue(UITestSupport.waitForValue(keptToggle, "On", timeout: 10), "-uiTestingKeepLookupMode keeps Lookup Mode on: \(String(describing: keptToggle.value))")
        kept.terminate()

        let cleared = openPlayer(landscape: false)
        let clearedToggle = cleared.buttons["player.lookupMode"]
        XCTAssertTrue(clearedToggle.waitForExistence(timeout: 10), "The toggle shows after another relaunch")
        XCTAssertTrue(UITestSupport.waitForValue(clearedToggle, "Off", timeout: 10), "A -uiTesting launch clears Lookup Mode: \(String(describing: clearedToggle.value))")
    }

    // MARK: Tap

    @MainActor func testTapOpensReplacesAndClosesThePopupPortrait() throws { try checkTap(landscape: false) }
    @MainActor func testTapOpensReplacesAndClosesThePopupLandscape() throws { try checkTap(landscape: true) }

    /// A tap on 元気 opens the popup (and the video stays paused), another tap on a word replaces its content, and ✕ leaves
    /// a video the user had paused paused. Landscape replaces with こんにちは (its panel keeps the cue rows reachable);
    /// portrait, where the popup covers the list, replaces with です from the same line.
    @MainActor
    private func checkTap(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        turnOnLookupMode(app, landscape: landscape)
        if landscape { openSidePanel(app) }
        showLine(app, row: 1, text: "元気ですか")

        XCTAssertTrue(tapWord(app, x: 0.15, expecting: "元気 げんき"), "A tap on 元気 opens the popup with its entry: \(String(describing: popup(app).value))")
        XCTAssertTrue(waitForPlayState(app, landscape: landscape, "Paused"), "The video is paused")
        attach(line(app), name: landscape ? "lookup-mode-highlight-landscape" : "lookup-mode-highlight-portrait")
        attach(popup(app), name: landscape ? "lookup-mode-popup-landscape" : "lookup-mode-popup-portrait")

        if landscape {
            showLine(app, row: 0, text: "こんにちは")
            XCTAssertTrue(tapWord(app, x: 0.1, expecting: "こんにちは"), "A tap on こんにちは replaces the content: \(String(describing: popup(app).value))")
        } else {
            // です is its own entry unless the tokenizer joins it to 元気; either way the content changes.
            XCTAssertTrue(tapWord(app, x: 0.5) { $0 != "元気 げんき" }, "A tap on です replaces the content: \(String(describing: popup(app).value))")
            UITestSupport.attachText("popup value after the tap on です: \(String(describing: popup(app).value))", name: "lookup-mode-replaced-value", to: self)
        }

        closePopup(app, landscape: landscape)
        XCTAssertTrue(waitForPlayState(app, landscape: landscape, "Paused"), "✕ leaves a video the user had paused paused")
        UITestSupport.attachText(app.debugDescription, name: "lookup-mode-tap-tree", to: self)
    }

    // MARK: Playing video

    @MainActor func testALookupPausesAPlayingVideoAndPlayClosesThePopupPortrait() throws { try checkPlaying(landscape: false) }
    @MainActor func testALookupPausesAPlayingVideoAndPlayClosesThePopupLandscape() throws { try checkPlaying(landscape: true) }

    /// The video plays; a tap on a word pauses it, and ✕ resumes it because the lookup paused it. Another lookup, then the
    /// play button: the popup closes and the video keeps playing.
    @MainActor
    private func checkPlaying(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape, longLine: true)
        turnOnLookupMode(app, landscape: landscape)
        if landscape { openSidePanel(app) }
        showLine(app, row: 1, text: "元気ですか")

        XCTAssertTrue(play(app, landscape: landscape), "The video plays")

        XCTAssertTrue(tapWord(app, x: 0.15, expecting: "元気 げんき"), "A tap on a word of the playing video opens the popup: \(String(describing: popup(app).value))")
        XCTAssertTrue(waitForPlayState(app, landscape: landscape, "Paused"), "The lookup paused the video")
        attach(popup(app), name: landscape ? "lookup-mode-playing-popup-landscape" : "lookup-mode-playing-popup-portrait")

        closePopup(app, landscape: landscape)
        XCTAssertTrue(waitForPlayState(app, landscape: landscape, "Playing"), "✕ resumes what the lookup paused")

        XCTAssertTrue(tapWord(app, x: 0.15, expecting: "元気 げんき"), "A second lookup opens the popup again: \(String(describing: popup(app).value))")
        XCTAssertTrue(waitForPlayState(app, landscape: landscape, "Paused"), "The second lookup paused the video")
        XCTAssertTrue(play(app, landscape: landscape), "Play starts the video")
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !self.popup(app).exists }, "Playback the user started closes the popup")
        XCTAssertTrue(waitForPlayState(app, landscape: landscape, "Playing"), "The video keeps playing")
        UITestSupport.attachText(app.debugDescription, name: "lookup-mode-playing-tree", to: self)
    }

    // MARK: Press and hold

    @MainActor func testHoldingAWordThenDraggingAHandleUpdatesThePopupPortrait() throws { try checkHold(landscape: false) }
    @MainActor func testHoldingAWordThenDraggingAHandleUpdatesThePopupLandscape() throws { try checkHold(landscape: true) }

    /// A press and hold on 元気 selects it and the popup shows its entry; dragging the selection's end handle over です
    /// changes the selection, so the popup changes with it.
    @MainActor
    private func checkHold(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        turnOnLookupMode(app, landscape: landscape)
        if landscape { openSidePanel(app) }
        showLine(app, row: 1, text: "元気ですか")

        let text = line(app)
        XCTAssertTrue(text.waitForExistence(timeout: 10), "The line shows")
        let frame = text.frame
        text.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).press(forDuration: 1.2)
        XCTAssertTrue(UITestSupport.waitForValue(popup(app), "元気 げんき", timeout: lookupTimeout),
                      "Pressing and holding 元気 selects it and shows its entry: \(String(describing: popup(app).value))")
        attach(text, name: landscape ? "lookup-mode-selection-landscape" : "lookup-mode-selection-portrait")

        // The end handle sits at the right edge of 元気 (0.4 of the line's width). Drag it over です.
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: frame.minX + frame.width * 0.4, dy: frame.midY))
        let end = origin.withOffset(CGVector(dx: frame.minX + frame.width * 0.75, dy: frame.midY))
        start.press(forDuration: 0.3, thenDragTo: end)
        let changed = UITestSupport.wait(timeout: lookupTimeout) {
            self.popup(app).exists && (self.popup(app).value as? String) != "元気 げんき"
        }
        UITestSupport.attachText("popup value \(String(describing: popup(app).value))\n\n\(app.debugDescription)", name: "lookup-mode-selection-tree", to: self)
        attach(text, name: landscape ? "lookup-mode-selection-after-drag-landscape" : "lookup-mode-selection-after-drag-portrait")
        XCTAssertTrue(changed, "Dragging the selection's end handle updates the popup: \(String(describing: popup(app).value))")
    }
}
