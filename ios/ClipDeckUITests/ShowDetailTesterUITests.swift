import XCTest

/// T-044 tester: the Show screen's per-episode Subtitles button moved from `.borderless` to `DeckIconButtonStyle`.
/// It sits in the same List row as the episode's NavigationLink, so a tap on it must open only the subtitle
/// picker and never also push the player.
final class ShowDetailTesterUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSubtitlesButtonOpensThePickerWithoutOpeningTheEpisode() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        let tile = UITestSupport.launchSeeded(app)
        let subtitles = app.buttons["episode.subtitles.Episode 1"]
        UITestSupport.tap(tile, patience: 10) { subtitles.exists }
        XCTAssertTrue(subtitles.waitForExistence(timeout: 10), "The Show screen should open")

        let picker = app.navigationBars["Subtitles for Episode 1"]
        let video = app.descendants(matching: .any)["player.video"]
        UITestSupport.tap(subtitles, patience: 5) { picker.exists || video.exists }
        UITestSupport.attachScreenshot(app, name: "tester-show-subtitles-tap", to: self)
        XCTAssertTrue(picker.waitForExistence(timeout: 5), "The Subtitles button opens the subtitle picker")
        XCTAssertFalse(video.exists, "The Subtitles tap also opened the episode: \(app.debugDescription)")

        // Close the picker: the Show screen is still on top, so the tap never pushed the player.
        let done = picker.buttons["Done"]
        if done.waitForExistence(timeout: 3) { done.tap() } else { picker.swipeDown(velocity: .fast) }
        XCTAssertTrue(UITestSupport.wait(timeout: 5, until: { !picker.exists }), "The picker closes")
        UITestSupport.settle()
        XCTAssertFalse(video.exists, "The player opened behind the picker: \(app.debugDescription)")
        XCTAssertTrue(app.buttons["episode.row.Episode 1"].isHittable, "The Show screen stays on top")
    }
}
