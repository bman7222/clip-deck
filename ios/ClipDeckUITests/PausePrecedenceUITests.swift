import XCTest

/// T-038: a tap on the video pauses it, even when a large subtitle line covers the spot where the play button
/// shows, in portrait and landscape. Uses the 0:02 to 0:25 line of the seeded 30 s clip.
final class PausePrecedenceUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor func testTapOnLargeLinePausesPortrait() { checkTapPauses(landscape: false) }
    @MainActor func testTapOnLargeLinePausesLandscape() { checkTapPauses(landscape: true) }

    @MainActor
    private func checkTapPauses(landscape: Bool) {
        let app = XCUIApplication()
        // Size step 5 and up 0.45: the line is large and sits in the middle of the video, over the play button.
        app.launchArguments += ["-uiTesting", "-uiTestingSampleSeconds", "30", "-uiTestingLongLine",
                                "-uiTestingSubtitleStyle", #"{"sizeStep":5,"up":0.45}"#]
        UITestSupport.launchAndOpenSampleEpisode(app)
        let video = app.descendants(matching: .any)["player.video"]
        XCTAssertTrue(video.waitForExistence(timeout: 10))
        if landscape {
            UITestSupport.rotateToLandscape(app)
            XCTAssertTrue(video.waitForExistence(timeout: 10))
        }
        let overlayPlay = app.buttons["player.overlay.playPause"]
        let barPlay = app.buttons["player.playPause"]

        // Start playing. Portrait has the bar button; landscape shows the controls with a tap, then uses the overlay.
        if landscape {
            video.coordinate(withNormalizedOffset: CGVector(dx: 0.37, dy: 0.15)).tap()
            XCTAssertTrue(overlayPlay.waitForExistence(timeout: 5))
            overlayPlay.tap()
            XCTAssertTrue(UITestSupport.wait(timeout: 5) { overlayPlay.exists && overlayPlay.value as? String == "Playing" })
            XCTAssertTrue(overlayPlay.waitForNonExistence(timeout: 8), "Playing: the overlay hides on its own")
        } else {
            XCTAssertTrue(barPlay.waitForExistence(timeout: 5))
            barPlay.tap()
            XCTAssertTrue(UITestSupport.wait(timeout: 5) { barPlay.value as? String == "Playing" })
        }

        let line = app.textViews["player.subtitle"]
        XCTAssertTrue(line.waitForExistence(timeout: 10), "The line shows over the video")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

        let paused = landscape ? overlayPlay : barPlay
        XCTAssertTrue(
            UITestSupport.wait(timeout: 5) { paused.exists && paused.value as? String == "Paused" },
            "A tap on the line pauses the video")
    }
}
