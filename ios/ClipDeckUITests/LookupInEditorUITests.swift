import XCTest

/// T-031: Lookup Mode in Make a Card. The Sentence of line 2 (元気ですか) becomes tappable text, the popup stays in the
/// editor sheet, and Use for a card fills this card's Word and Definition. With `-uiTestingDictionary`, 元気 has one
/// definition in the first dictionary: "healthy", "energetic". Make a Card's recording takes a few seconds on CI, so
/// every editor gets a long wait.
final class LookupInEditorUITests: XCTestCase {
    private let editorTimeout: TimeInterval = 60

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Helpers

    @MainActor
    private func launch(_ app: XCUIApplication, dictionary: Bool, extra: [String] = []) {
        app.launchArguments += ["-uiTesting"] + (dictionary ? ["-uiTestingDictionary"] : []) + extra
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
    }

    /// Player on line 2, then Make a Card until the editor is open.
    @MainActor
    private func openEditor(_ app: XCUIApplication) {
        let line = app.textViews["player.subtitle"]
        let cue = app.descendants(matching: .any)["cue.row.1"]
        XCTAssertTrue(cue.waitForExistence(timeout: 20), "The list shows line 1")
        let showsLine: () -> Bool = {
            guard let read = UITestSupport.readTogether(line) else { return false }
            return read.value == "元気ですか" || read.label == "元気ですか"
        }
        UITestSupport.tap(cue, patience: 8, until: showsLine)
        XCTAssertTrue(showsLine(), "The video shows 元気ですか")

        let make = app.buttons["player.makeCard"]
        let save = app.buttons["card.save"]
        UITestSupport.tap(make, patience: 10) { save.exists || (make.exists && make.label == "Recording") }
        XCTAssertTrue(save.waitForExistence(timeout: editorTimeout), "The card editor opens")
    }

    @MainActor
    private func closeEditor(_ app: XCUIApplication) {
        let save = app.buttons["card.save"]
        UITestSupport.tap(app.buttons["card.discard"], patience: 8) { !save.exists }
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !save.exists }, "The editor closes")
    }

    @MainActor
    private func setEditorLookup(_ app: XCUIApplication, from before: String, to after: String) {
        let toggle = app.buttons["card.lookupMode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The editor has a Lookup Mode toggle")
        XCTAssertTrue(UITestSupport.tapStep(toggle, reader: toggle, from: before, to: after), "Lookup Mode goes \(before) to \(after)")
    }

    /// The toggle's value, or "" when it isn't there.
    @MainActor
    private func value(_ element: XCUIElement) -> String {
        UITestSupport.readTogether(element)?.value ?? ""
    }

    /// Editor open, toggle on: taps 元気 in the Sentence until the popup reads "元気 げんき".
    @MainActor
    private func lookUpGenki(_ app: XCUIApplication) {
        setEditorLookup(app, from: "Off", to: "On")
        tapGenki(app)
    }

    /// The editor is in Lookup Mode: scrolls the Sentence into view and taps 元気 until the popup reads "元気 げんき".
    @MainActor
    private func tapGenki(_ app: XCUIApplication) {
        let sentence = app.textViews["card.sentence.lookup"]
        XCTAssertTrue(sentence.waitForExistence(timeout: 10), "The Sentence shows as tappable text")
        // The swipe starts low, on the fields, so it can't land on the timeline's handles.
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let size = app.windows.firstMatch.frame.size
        for _ in 0..<4 where !sentence.isHittable {
            origin.withOffset(CGVector(dx: size.width / 2, dy: size.height * 0.88)).press(
                forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: size.width / 2, dy: size.height * 0.45)))
            UITestSupport.settle(0.4)
        }
        let popup = UITestSupport.lookupPopup(app)
        for _ in 0..<3 where !popup.exists {
            // 14 pt in is the middle of 元, the first character.
            sentence.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 14, dy: sentence.frame.height / 2)).tap()
            _ = UITestSupport.waitForValue(popup, "元気 げんき", timeout: 20)
        }
        XCTAssertEqual(popup.value as? String, "元気 げんき", "The tap looks up 元気")
    }

    /// A multi-line `TextField` can be a text field or a text view, so the query goes by identifier alone.
    @MainActor
    private func field(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "card.field.\(name)").firstMatch
    }

    // MARK: Tests

    @MainActor
    func testTapUseForCardAndTogglingOff() throws {
        let app = XCUIApplication()
        launch(app, dictionary: true)
        openEditor(app)

        let toggle = app.buttons["card.lookupMode"]
        let save = app.buttons["card.save"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The toggle shows")
        XCTAssertEqual(value(toggle), "Off", "Lookup Mode starts off in the editor")
        XCTAssertLessThan(toggle.frame.minX, save.frame.minX, "The toggle sits left of Save card")
        XCTAssertLessThan(abs(toggle.frame.midY - save.frame.midY), 20, "The toggle is in the same top bar row as Save card")

        lookUpGenki(app)
        let popup = UITestSupport.lookupPopup(app)
        UITestSupport.attachScreenshot(app, name: "editor-lookup-popup", to: self)
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(popup.frame.minY, save.frame.maxY, "The popup lies below the editor's top bar, in the sheet")
        XCTAssertGreaterThanOrEqual(popup.frame.minX, window.minX, "The popup is inside the screen on the left")
        XCTAssertLessThanOrEqual(popup.frame.maxX, window.maxX, "The popup is inside the screen on the right")
        XCTAssertLessThanOrEqual(popup.frame.maxY, window.maxY, "The popup is inside the screen at the bottom")
        XCTAssertTrue(app.buttons["card.playClip"].exists, "Play clip is still there")

        let useForCard = app.buttons["lookup.popup.useForCard"]
        XCTAssertTrue(useForCard.waitForExistence(timeout: 10), "The popup offers Use for a card")
        UITestSupport.tap(useForCard, patience: 8) { !popup.exists }
        XCTAssertFalse(popup.exists, "The popup closes after Use for a card")
        XCTAssertTrue(save.exists, "No new card editor opened: still the same one")

        let word = field(app, "word")
        let definition = field(app, "definition")
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { word.exists && definition.exists }, "The editor has Word and Definition")
        XCTAssertEqual(word.value as? String, "元気", "Word is the dictionary form")
        XCTAssertEqual(definition.value as? String, "1. healthy; energetic", "Definition is the first dictionary's senses")

        setEditorLookup(app, from: "On", to: "Off")
        let sentence = field(app, "sentence")
        XCTAssertTrue(sentence.waitForExistence(timeout: 10), "The Sentence is a field again")
        XCTAssertFalse(app.textViews["card.sentence.lookup"].exists, "The tappable text is gone")
        XCTAssertEqual(sentence.value as? String, "元気ですか", "The Sentence kept its text")
        sentence.tap()
        sentence.typeText("x")
        XCTAssertTrue(
            UITestSupport.wait(timeout: 10) { (sentence.value as? String)?.count == 6 }, "Typing changes the Sentence: \(sentence.value ?? "nil")")
        XCTAssertTrue((sentence.value as? String)?.contains("x") == true, "The typed letter is in the Sentence")
    }

    /// T-060 AC-2: a hold on a definition word selects it, Copy puts it on the pasteboard, and it pastes into a card field.
    @MainActor
    func testCopyingADefinitionWordPastesIntoANotesField() throws {
        let app = XCUIApplication()
        launch(app, dictionary: true)
        openEditor(app)
        lookUpGenki(app)

        let gloss = app.webViews["lookup.popup.web"].staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "healthy")).firstMatch
        XCTAssertTrue(gloss.waitForExistence(timeout: 20), "The popup shows the gloss")
        let copy = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Copy")).firstMatch
        // A stalled main thread can turn the press into a tap on a loaded runner, so hold again once.
        for attempt in 0..<2 where !copy.exists {
            gloss.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 10, dy: gloss.frame.height / 2)).press(forDuration: 1.2)
            _ = copy.waitForExistence(timeout: attempt == 0 ? 6 : 10)
        }
        UITestSupport.attachScreenshot(app, name: "editor-popup-selection-menu", to: self)
        XCTAssertTrue(copy.exists, "A hold on a definition word shows the edit menu with Copy")
        XCTAssertEqual(app.descendants(matching: .any)["lookup.popup.moveCount"].label, "0", "The popup did not lift")
        UITestSupport.tap(copy, patience: 6) { !copy.exists }

        let popup = UITestSupport.lookupPopup(app)
        UITestSupport.tap(app.buttons["lookup.popup.close"], patience: 8) { !popup.exists }
        let notes = field(app, "notes")
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let size = app.windows.firstMatch.frame.size
        for _ in 0..<4 where !notes.isHittable {
            origin.withOffset(CGVector(dx: size.width / 2, dy: size.height * 0.88)).press(
                forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: size.width / 2, dy: size.height * 0.45)))
            UITestSupport.settle(0.4)
        }
        XCTAssertTrue(notes.waitForExistence(timeout: 10), "The Notes field shows")
        notes.tap()
        notes.press(forDuration: 1.0)
        let paste = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Paste")).firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 10), "The field offers Paste")
        paste.tap()
        XCTAssertTrue(
            UITestSupport.wait(timeout: 10) { (notes.value as? String)?.contains("healthy") == true },
            "Notes holds the copied word: \(notes.value ?? "nil")")
    }

    @MainActor
    func testPopupKeepsItsOwnPlaceInTheEditor() throws {
        let app = XCUIApplication()
        launch(app, dictionary: true)
        openEditor(app)
        lookUpGenki(app)

        let popup = UITestSupport.lookupPopup(app)
        let handle = app.descendants(matching: .any)["lookup.popup.move"]
        XCTAssertTrue(handle.waitForExistence(timeout: 10), "The popup has its move handle")
        let before = popup.frame
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: handle.frame.midX, dy: handle.frame.midY))
        start.press(
            forDuration: 0.3, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)), withVelocity: .slow, thenHoldForDuration: 0.5)
        UITestSupport.settle(0.4)
        XCTAssertTrue(
            UITestSupport.waitForFrame(popup, timeout: 15) { before.minY - $0.minY > 100 }, "The drag moved the popup up: \(popup.frame)")
        let moved = popup.frame

        UITestSupport.tap(app.buttons["lookup.popup.close"], patience: 8) { !popup.exists }
        XCTAssertFalse(popup.exists, "✕ closes the popup")
        tapGenki(app)
        XCTAssertTrue(
            UITestSupport.waitForFrame(popup, timeout: 15) { abs($0.minY - moved.minY) <= 3 && abs($0.minX - moved.minX) <= 3 },
            "A new lookup opens where the popup was left: \(popup.frame), left at \(moved)")
    }

    @MainActor
    func testEditorAndPlayerSettingsAreIndependent() throws {
        let app = XCUIApplication()
        launch(app, dictionary: false)
        let player = app.buttons["player.lookupMode"]
        XCTAssertTrue(player.waitForExistence(timeout: 10), "The player has its Lookup Mode toggle")
        XCTAssertEqual(value(player), "Off", "The player starts off")

        openEditor(app)
        setEditorLookup(app, from: "Off", to: "On")
        closeEditor(app)
        XCTAssertTrue(player.waitForExistence(timeout: 10), "The player is back")
        XCTAssertEqual(value(player), "Off", "Turning the editor on leaves the player's setting")

        XCTAssertTrue(UITestSupport.tapStep(player, reader: player, from: "Off", to: "On"), "The player turns on")
        openEditor(app)
        let toggle = app.buttons["card.lookupMode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The editor has its toggle")
        XCTAssertEqual(value(toggle), "On", "The editor's setting is still on after closing and reopening it")
        setEditorLookup(app, from: "On", to: "Off")
        closeEditor(app)
        XCTAssertTrue(player.waitForExistence(timeout: 10), "The player is back again")
        XCTAssertEqual(value(player), "On", "Turning the editor off leaves the player's setting")
    }

    @MainActor
    func testEditorSettingIsKeptAcrossLaunches() throws {
        let app = XCUIApplication()
        launch(app, dictionary: false)
        openEditor(app)
        setEditorLookup(app, from: "Off", to: "On")
        app.terminate()

        launch(app, dictionary: false, extra: ["-uiTestingKeepLookupMode"])
        openEditor(app)
        let toggle = app.buttons["card.lookupMode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The editor has its toggle")
        XCTAssertEqual(value(toggle), "On", "The editor's setting survived the relaunch")
        XCTAssertTrue(app.textViews["card.sentence.lookup"].waitForExistence(timeout: 10), "The Sentence is tappable at once")
    }
}
