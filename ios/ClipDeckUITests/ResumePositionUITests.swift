import XCTest

/// T-059: an episode reopens where it was left, read from the scrubber's elapsed time before any tap. Portrait, with
/// a 30 s sample so a slow runner can't play it to its end. The library is in memory, so a relaunch can't be tested
/// here; `PlaybackResumeTests` proves the position survives reopening a file-backed store.
final class ResumePositionUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testReopensWherePaused() throws {
        try checkResume(backgroundWhilePlaying: false)
    }

    @MainActor func testReopensWherePausedAfterTheAppWasInTheBackground() throws {
        try checkResume(backgroundWhilePlaying: true)
    }

    @MainActor
    private func checkResume(backgroundWhilePlaying: Bool) throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingSampleSeconds", "30"]
        UITestSupport.launchAndOpenSampleEpisode(app)

        let playPause = app.buttons["player.playPause"]
        XCTAssertTrue(playPause.waitForExistence(timeout: 10), "The bar's play button shows")
        UITestSupport.tap(playPause, patience: 5) { (playPause.value as? String) == "Playing" }
        XCTAssertTrue(UITestSupport.wait(timeout: 15) { (elapsedSeconds(app) ?? 0) >= 5 },
                      "Plays to about 0:05 (\(elapsedText(app)))")

        if backgroundWhilePlaying {
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10), "The app goes to the background")
            app.activate()
            XCTAssertTrue(playPause.waitForExistence(timeout: 15), "The player is back")
        }
        if (playPause.value as? String) == "Playing" {
            UITestSupport.tap(playPause, patience: 5) { (playPause.value as? String) == "Paused" }
        }
        XCTAssertTrue(UITestSupport.waitForValue(playPause, "Paused", timeout: 5), "Paused")
        UITestSupport.settle(0.5)
        let leftAt = try XCTUnwrap(elapsedSeconds(app), "The elapsed time is readable (\(elapsedText(app)))")
        XCTAssertGreaterThan(leftAt, 1, "Left mid-episode, not at the start")

        let episodeRow = app.buttons["episode.row.Episode 1"]
        UITestSupport.tap(app.navigationBars.buttons.element(boundBy: 0), patience: 5) { episodeRow.exists }
        XCTAssertTrue(episodeRow.waitForExistence(timeout: 10), "Back on the show")
        UITestSupport.tap(episodeRow, patience: 10) { app.descendants(matching: .any)["player.video"].exists }

        // The restore seek is asynchronous, so wait for it; no tap happens in between.
        let resumed = UITestSupport.wait(timeout: 10) {
            guard let now = elapsedSeconds(app) else { return false }
            return abs(now - leftAt) <= 0.5
        }
        XCTAssertTrue(resumed, "Reopens at \(leftAt) s ± 0.5 s, shows \(elapsedText(app))")
    }

    /// The scrubber's elapsed-time label ("0:05.0").
    @MainActor
    private func elapsedText(_ app: XCUIApplication) -> String {
        let label = app.staticTexts["player.currentTime"]
        return label.exists ? label.label : "no label"
    }

    @MainActor
    private func elapsedSeconds(_ app: XCUIApplication) -> Double? {
        let parts = elapsedText(app).split(separator: ":")
        guard parts.count == 2, let minutes = Double(parts[0]), let seconds = Double(parts[1]) else { return nil }
        return minutes * 60 + seconds
    }
}
