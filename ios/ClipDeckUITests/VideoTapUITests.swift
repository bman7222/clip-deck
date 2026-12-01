import XCTest

/// T-055: a tap on the playing video, or on a large subtitle line over the overlay's play spot (Lookup Mode off), only
/// shows or hides the controls and never pauses; only a play/pause button plays or pauses. Portrait and landscape, on
/// the 0:02 to 0:25 line of the seeded 30 s clip. The play state is read from `player.video`'s value (no tap needed).
final class VideoTapUITests: XCTestCase {
    /// Away from the overlay buttons (vertical centre) and below the landscape top bar.
    private let videoSpot = CGVector(dx: 0.37, dy: 0.3)

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    @MainActor func testTapShowsAndHidesOverlayWithoutPausingPortrait() { checkVideoTaps(landscape: false) }
    @MainActor func testTapShowsAndHidesOverlayWithoutPausingLandscape() { checkVideoTaps(landscape: true) }
    @MainActor func testTapOnLargeLineShowsOverlayWithoutPausingPortrait() { checkLineTap(landscape: false) }
    @MainActor func testTapOnLargeLineShowsOverlayWithoutPausingLandscape() { checkLineTap(landscape: true) }

    /// A tap shows the overlay (and the bars in landscape), a second tap hides it; the video plays throughout.
    @MainActor
    private func checkVideoTaps(landscape: Bool) {
        let app = openPlaying(landscape: landscape)
        let video = app.descendants(matching: .any)["player.video"]
        let overlayPlay = app.buttons["player.overlay.playPause"]

        video.coordinate(withNormalizedOffset: videoSpot).tap()
        // Poll often: the overlay auto-hides 3 s after it shows while playing.
        XCTAssertTrue(UITestSupport.wait(timeout: 3, interval: 0.05) { overlayPlay.exists }, "A tap shows the overlay")
        if landscape { XCTAssertTrue(app.buttons["player.playPause"].exists, "A tap shows the bars too") }
        XCTAssertEqual(playState(app), "Playing", "A tap that shows the overlay doesn't pause")

        // A second tap within the overlay's 3 s hides it. A slow tap may meet the timer's hide instead (then this tap
        // shows it again and the timer hides it); either way it must end hidden with the video still playing.
        video.coordinate(withNormalizedOffset: videoSpot).tap()
        XCTAssertTrue(overlayPlay.waitForNonExistence(timeout: 6), "A second tap hides the overlay")
        if landscape { XCTAssertTrue(app.buttons["player.playPause"].waitForNonExistence(timeout: 2), "The bars hide with it") }
        XCTAssertEqual(playState(app), "Playing", "A tap that hides the overlay doesn't pause")
    }

    /// The large line sits over the overlay's play spot. A tap on it (Lookup Mode off) shows the overlay, no pause.
    @MainActor
    private func checkLineTap(landscape: Bool) {
        let app = openPlaying(landscape: landscape)
        let overlayPlay = app.buttons["player.overlay.playPause"]
        let line = app.textViews["player.subtitle"]
        XCTAssertTrue(line.waitForExistence(timeout: 10), "The line shows over the video")

        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(UITestSupport.wait(timeout: 3, interval: 0.05) { overlayPlay.exists },
                      "A tap on the line shows the overlay")
        XCTAssertEqual(playState(app), "Playing", "A tap on the line doesn't pause")
    }

    /// Opens the sample with the large long line, starts playback with a play button, and waits until the overlay
    /// has hidden on its own, so the next tap on the video is one that shows it.
    @MainActor
    private func openPlaying(landscape: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        // Size step 5 and up 0.45: the line is large and sits in the middle of the video, over the play button.
        app.launchArguments += ["-uiTesting", "-uiTestingSampleSeconds", "30", "-uiTestingLongLine",
                                "-uiTestingSubtitleStyle", #"{"sizeStep":5,"up":0.45}"#]
        UITestSupport.launchAndOpenSampleEpisode(app)
        let video = app.descendants(matching: .any)["player.video"]
        XCTAssertTrue(video.waitForExistence(timeout: 10))
        let overlayPlay = app.buttons["player.overlay.playPause"]

        if landscape {
            UITestSupport.rotateToLandscape(app)
            // The controls start hidden in landscape and hide 3 s after a tap even while paused. After an idle stall a
            // tap lands a minute late, so retry: show the overlay, tap where its play button was read (as
            // tapBarButtonWhilePlaying does). A late tap that misses lands on the video and only shows the overlay.
            for _ in 0..<3 where playState(app) != "Playing" {
                if !overlayPlay.exists {
                    video.coordinate(withNormalizedOffset: videoSpot).tap()
                    _ = UITestSupport.wait(timeout: 3, interval: 0.05) { overlayPlay.exists }
                }
                guard let frame = try? overlayPlay.snapshot().frame else { continue }
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
                _ = UITestSupport.wait(timeout: 5) { playState(app) == "Playing" }
            }
        } else {
            let barPlay = app.buttons["player.playPause"]
            XCTAssertTrue(barPlay.waitForExistence(timeout: 5))
            barPlay.tap()
        }
        XCTAssertTrue(UITestSupport.wait(timeout: 5) { playState(app) == "Playing" }, "The play button starts playback")
        XCTAssertTrue(overlayPlay.waitForNonExistence(timeout: 8), "Playing: the overlay hides on its own")
        return app
    }

    /// "Playing" or "Paused" from the video's own accessibility value.
    @MainActor
    private func playState(_ app: XCUIApplication) -> String? {
        UITestSupport.readTogether(app.descendants(matching: .any)["player.video"])?.value
    }
}
