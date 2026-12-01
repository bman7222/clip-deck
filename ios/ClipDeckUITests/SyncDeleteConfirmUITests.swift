import XCTest

/// T-053: every way of deleting a card on the Sync screen asks "Delete this card?" first; Cancel changes nothing.
final class SyncDeleteConfirmUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDeleteAsksFirstThenRemovesTheCard() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        let tile = UITestSupport.launchSeeded(app)
        UITestSupport.openSampleEpisode(app, tile: tile)
        makeACard(app)

        let sync = app.buttons["library.sync"]
        XCTAssertTrue(sync.waitForExistence(timeout: 5))
        sync.tap()
        XCTAssertTrue(app.buttons["sync.card.row"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["1 card waiting to sync"].exists)

        // Delete asks first; Cancel keeps the card.
        let delete = app.buttons["sync.card.delete"]
        XCTAssertTrue(delete.exists, "A card that isn't synced has a Delete button")
        delete.tap()
        let confirm = app.buttons["sync.delete.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "The prompt shows")
        XCTAssertTrue(app.staticTexts["Delete this card?"].exists)
        UITestSupport.attachScreenshot(app, name: "01-delete-prompt", to: self)
        // iOS 26 shows a dialog anchored to its button as a popover with no Cancel button (CI #200): a tap outside cancels.
        let cancel = app.buttons["Cancel"]
        let outside = app.otherElements["PopoverDismissRegion"]
        if cancel.exists { cancel.tap() } else if outside.exists { outside.tap() } else {
            XCTFail("Neither a Cancel button nor a tap-outside region to cancel: \(app.debugDescription)")
        }
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { !confirm.exists }, "Cancel closes the prompt")
        XCTAssertTrue(app.buttons["sync.card.row"].firstMatch.exists, "Cancel keeps the card")
        XCTAssertTrue(app.staticTexts["1 card waiting to sync"].exists)

        // The preview's Delete asks too; confirming removes the card and closes the preview.
        app.buttons["sync.card.row"].firstMatch.tap()
        let previewDelete = app.buttons["sync.preview.delete"]
        XCTAssertTrue(previewDelete.waitForExistence(timeout: 5), "The preview has a Delete button")
        previewDelete.tap()
        let confirms = app.buttons.matching(identifier: "sync.delete.confirm")
        XCTAssertTrue(confirms.firstMatch.waitForExistence(timeout: 5))
        // CI #202 found two matches here; the tree shows whether iOS lists the popover's button twice or two prompts are up.
        UITestSupport.attachText(app.debugDescription, name: "02-preview-delete-prompt-tree", to: self)
        let shownConfirm = confirms.allElementsBoundByIndex.first { $0.isHittable } ?? confirms.firstMatch
        shownConfirm.tap()

        XCTAssertTrue(app.staticTexts["Everything is in Anki."].waitForExistence(timeout: 10), "Confirming deletes the card")
        XCTAssertFalse(app.buttons["sync.card.row"].exists)
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { !confirms.firstMatch.exists }, "No second delete prompt is left on screen")
    }

    /// The Make a Card steps of `SyncCardPreviewUITests`.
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
}
