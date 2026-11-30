import XCTest

/// T-052: a card on the Sync screen opens as a preview that looks like the Anki card, and a card that isn't in Anki
/// yet can be edited (and the edit cancelled).
final class SyncCardPreviewUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testPreviewShowsTheCardAndEditsSaveOrCancel() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        let tile = UITestSupport.launchSeeded(app)
        UITestSupport.openSampleEpisode(app, tile: tile)
        makeACard(app)

        // Library -> Sync: the card is a row.
        let sync = app.buttons["library.sync"]
        XCTAssertTrue(sync.waitForExistence(timeout: 5))
        sync.tap()
        let row = app.buttons["sync.card.row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The card shows as a row")
        XCTAssertTrue(app.buttons["sync.card.edit"].exists, "A card that isn't synced has an Edit button")

        // Tapping the row opens the preview and starts no sync.
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["sync.preview"].waitForExistence(timeout: 5), "The preview opens")
        let sentence = element(app, "sync.preview.sentence")
        XCTAssertTrue(sentence.waitForExistence(timeout: 5))
        XCTAssertEqual(sentence.label, "元気ですか")
        XCTAssertTrue(element(app, "sync.preview.anki.word").exists, "Each part shows the Anki field it goes to")
        XCTAssertEqual(element(app, "sync.preview.word").label, "Empty", "An empty field shows as empty, not hidden")
        XCTAssertFalse(app.staticTexts["sync.summary"].exists, "Opening a card never starts a sync")
        UITestSupport.attachScreenshot(app, name: "01-preview", to: self)

        // Edit Word and save: the preview shows the new word at once.
        app.buttons["sync.preview.edit"].tap()
        let word = element(app, "sync.edit.word")
        XCTAssertTrue(word.waitForExistence(timeout: 5))
        UITestSupport.attachScreenshot(app, name: "02-edit", to: self)
        word.tap()
        word.typeText("genki")
        app.buttons["sync.edit.save"].tap()
        let newWord = element(app, "sync.preview.word")
        XCTAssertTrue(newWord.waitForExistence(timeout: 5))
        XCTAssertTrue(UITestSupport.waitForLabel(newWord, "genki", timeout: 5), "The preview shows the saved word")
        UITestSupport.attachScreenshot(app, name: "03-preview-after-save", to: self)

        // Edit again and cancel: the word doesn't change.
        app.buttons["sync.preview.edit"].tap()
        let again = element(app, "sync.edit.word")
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        again.tap()
        again.typeText("zzz")
        app.buttons["sync.edit.cancel"].tap()
        XCTAssertTrue(app.buttons["sync.preview.edit"].waitForExistence(timeout: 5), "Cancel returns to the preview")
        XCTAssertEqual(element(app, "sync.preview.word").label, "genki", "Cancel discards the change")

        // The row's pencil opens the same sheet in edit mode.
        app.buttons["sync.preview.done"].tap()
        let pencil = app.buttons["sync.card.edit"]
        XCTAssertTrue(pencil.waitForExistence(timeout: 5))
        pencil.tap()
        XCTAssertTrue(app.buttons["sync.edit.save"].waitForExistence(timeout: 5), "The pencil opens the card in edit mode")
        XCTAssertTrue(app.buttons["sync.edit.cancel"].exists)
    }

    /// The Make a Card steps of `MiningFlowUITests`: from the open player, make a card for the second line, save it
    /// and go back to the library.
    @MainActor
    private func makeACard(_ app: XCUIApplication) {
        let secondLine = app.descendants(matching: .any)["cue.row.1"]
        XCTAssertTrue(secondLine.waitForExistence(timeout: 10))
        secondLine.tap()
        XCTAssertTrue(app.textViews["player.subtitle"].waitForExistence(timeout: 5))
        app.buttons["player.makeCard"].tap()
        let save = app.buttons["card.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 60), "Card editor should open after recording")
        save.tap()
        XCTAssertTrue(app.descendants(matching: .any)["toast"].waitForExistence(timeout: 5), "Saved confirmation shows")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    /// The element with this identifier, whatever its type (a multi-line TextField is a text field or a text view,
    /// depending on the iOS version).
    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }
}
