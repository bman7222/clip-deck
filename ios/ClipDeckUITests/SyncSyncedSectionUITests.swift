import XCTest

/// T-054: cards already in Anki sit in their own "Already synced cards" section and are read-only. `-uiTestingSyncedCard`
/// seeds one synced card, so no desktop Anki is needed.
final class SyncSyncedSectionUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSyncedCardsLiveInTheirOwnSectionAndAreLocked() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingSyncedCard"]
        let tile = UITestSupport.launchSeeded(app)
        UITestSupport.openSampleEpisode(app, tile: tile)
        makeACard(app)

        let sync = app.buttons["library.sync"]
        XCTAssertTrue(sync.waitForExistence(timeout: 5))
        sync.tap()

        let rows = app.buttons.matching(identifier: "sync.card.row")
        let waitingRow = rows.matching(NSPredicate(format: "value == %@", "Waiting to sync")).firstMatch
        let syncedRow = rows.matching(NSPredicate(format: "value == %@", "In Anki")).firstMatch
        let header = app.descendants(matching: .any)["sync.syncedSection"]
        XCTAssertTrue(waitingRow.waitForExistence(timeout: 15), "The new card shows in Cards")
        XCTAssertTrue(syncedRow.waitForExistence(timeout: 15), "The seeded synced card shows")
        XCTAssertTrue(header.waitForExistence(timeout: 10), "The Already synced cards section shows")
        XCTAssertTrue(app.staticTexts["1 card waiting to sync"].exists, "Only the waiting card counts")
        UITestSupport.attachScreenshot(app, name: "01-two-sections", to: self)

        // Order on screen: the waiting card, then the section header, then the synced card.
        XCTAssertLessThan(waitingRow.frame.minY, header.frame.minY, "Cards comes before the synced section")
        XCTAssertLessThan(header.frame.minY, syncedRow.frame.minY, "The synced card is under its header")

        // Only the waiting card has Edit and Delete.
        XCTAssertEqual(app.buttons.matching(identifier: "sync.card.edit").count, 1, "Only the waiting card can be edited")
        XCTAssertEqual(app.buttons.matching(identifier: "sync.card.delete").count, 1, "Only the waiting card can be deleted")

        // A swipe on the synced row offers no Delete.
        syncedRow.swipeLeft()
        XCTAssertFalse(app.buttons["Delete"].waitForExistence(timeout: 2), "A synced card has no swipe action")

        // Tapping the synced row opens the preview, read-only. With no swipe action the swipe can land as a tap on the
        // row's button and open the preview already (CI run 46582413400), so tap only if it isn't open.
        let preview = app.descendants(matching: .any)["sync.preview"]
        if !preview.waitForExistence(timeout: 2) { syncedRow.tap() }
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "The preview opens")
        XCTAssertTrue(app.staticTexts["Already in Anki. Edit it there."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["sync.preview.edit"].exists, "No Edit in a synced card's preview")
        XCTAssertFalse(app.buttons["sync.preview.delete"].exists, "No Delete in a synced card's preview")
        XCTAssertFalse(app.descendants(matching: .any)["sync.edit.sentence"].exists, "No edit field")
        UITestSupport.attachScreenshot(app, name: "02-synced-preview", to: self)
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
