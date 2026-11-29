import XCTest

/// T-030b: "Use for a card" in the dictionary popup. With `-uiTestingDictionary`, 元気 has one definition in the first
/// dictionary: "healthy", "energetic". Make a Card's recording takes a few seconds on CI, so the editor gets a long wait.
final class LookupUseForCardUITests: XCTestCase {
    private let editorTimeout: TimeInterval = 60

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testUseForACardFillsWordAndDefinitionAndSaveKeepsThePopup() throws { try checkUseForCard(save: true) }
    @MainActor func testDiscardKeepsThePopup() throws { try checkUseForCard(save: false) }

    @MainActor
    private func checkUseForCard(save: Bool) throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingDictionary"]
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
        UITestSupport.lookUpGenki(app)

        let popup = UITestSupport.lookupPopup(app)
        let useForCard = app.buttons["lookup.popup.useForCard"]
        XCTAssertTrue(useForCard.waitForExistence(timeout: 10), "The popup shows Use for a card next to ✕")
        XCTAssertTrue(app.buttons["lookup.popup.close"].exists, "✕ is still there")

        let badge = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Recording clip")).firstMatch
        let saveButton = app.buttons["card.save"]
        var sawBadge = false
        var popupDuringRecording = false
        UITestSupport.tap(useForCard, patience: 10) {
            if badge.exists {
                sawBadge = true
                popupDuringRecording = popup.exists
            }
            return sawBadge || saveButton.exists
        }
        XCTAssertTrue(sawBadge, "The recording badge shows")
        XCTAssertTrue(popupDuringRecording, "The popup stays open during the recording")
        XCTAssertTrue(saveButton.waitForExistence(timeout: editorTimeout), "The card editor opens")

        let word = field(app, "word")
        let definition = field(app, "definition")
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { word.exists && definition.exists }, "The editor has Word and Definition")
        XCTAssertEqual(word.value as? String, "元気", "Word is the dictionary form")
        XCTAssertEqual(definition.value as? String, "1. healthy; energetic", "Definition is the first dictionary's senses, numbered")
        UITestSupport.attachScreenshot(app, name: "use-for-card-editor", to: self)

        if save {
            saveButton.tap()
            XCTAssertTrue(app.descendants(matching: .any)["toast"].waitForExistence(timeout: 10), "Saved confirmation shows")
        } else {
            app.buttons["card.discard"].tap()
        }
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !saveButton.exists }, "The editor closes")
        XCTAssertTrue(popup.waitForExistence(timeout: 10), "The popup is still open after the editor closes")
        XCTAssertEqual(popup.value as? String, "元気 げんき", "It still shows 元気")
    }

    /// A multi-line `TextField` can be a text field or a text view, so the query goes by identifier alone.
    @MainActor
    private func field(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "card.field.\(name)").firstMatch
    }
}
