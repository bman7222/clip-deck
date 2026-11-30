import XCTest

/// T-029b: moving, resizing and resetting the dictionary popup. Every test opens the player with `-uiTestingLookup 元気`
/// and no dictionaries (the popup's chrome doesn't depend on its content, and nothing here plays the video).
///
/// The popup labels itself "Dictionary area x y w h" in UI-test launches: the area it may use, in screen points. Drags
/// use `press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)`. A drag's result is checked within AC-6's 3 pt
/// (run 46159567593 moved it by the drag exactly); a result the area or the minimum size decides (a clamp) within `exact`.
final class LookupPopupMoveResizeUITests: XCTestCase {
    private let tolerance: CGFloat = 3
    private let exact: CGFloat = 1.5

    private enum Edge { case left, right, top, bottom }

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    // MARK: Helpers

    @MainActor
    private func openPlayer(landscape: Bool, keepPopup: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingLookup", "元気"] + (keepPopup ? ["-uiTestingKeepLookupPopup"] : [])
        app.launchEnvironment["CLIPDECK_FIXTURES"] = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"] ?? ""
        UITestSupport.launchAndOpenSampleEpisode(app)
        if landscape { UITestSupport.rotateToLandscape(app) }
        XCTAssertTrue(handle(app).waitForExistence(timeout: 60), "The popup is open with its move handle")
        return app
    }

    @MainActor private func popup(_ app: XCUIApplication) -> XCUIElement { app.descendants(matching: .any)["lookup.popup"] }
    @MainActor private func handle(_ app: XCUIApplication) -> XCUIElement { app.descendants(matching: .any)["lookup.popup.move"] }

    /// The area the popup may use, from its label.
    @MainActor
    private func popupArea(_ app: XCUIApplication) -> CGRect {
        let numbers = popup(app).label.split(separator: " ").dropFirst(2).compactMap { Double($0) }
        XCTAssertEqual(numbers.count, 4, "The popup label holds its area: \(popup(app).label)")
        guard numbers.count == 4 else { return .zero }
        return CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
    }

    /// AC-5's default frame inside `area`.
    private func defaultFrame(in area: CGRect, landscape: Bool) -> CGRect {
        landscape
            ? CGRect(x: area.maxX - 16 - 300, y: area.minY + 16, width: 300, height: 200)
            : CGRect(x: area.minX + 16, y: area.maxY - 16 - 260, width: area.width - 32, height: 260)
    }

    private func near(_ a: CGRect, _ b: CGRect, _ tolerance: CGFloat) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    /// Waits until the popup's frame satisfies `check`, and returns it (failing with `message` if it never does).
    @MainActor
    @discardableResult
    private func waitFrame(_ app: XCUIApplication, _ message: String, timeout: TimeInterval = 15,
                           file: StaticString = #filePath, line: UInt = #line, _ check: (CGRect) -> Bool) -> CGRect {
        let held = UITestSupport.waitForFrame(popup(app), timeout: timeout, check)
        XCTAssertTrue(held, "\(message): the popup is at \(popup(app).frame), its area \(popupArea(app))", file: file, line: line)
        return popup(app).frame
    }

    /// Presses at `start`, drags by `vector` (the end is kept 2 pt inside the window) and holds before releasing.
    @MainActor
    private func drag(_ app: XCUIApplication, from start: CGPoint, by vector: CGVector) {
        let window = app.windows.firstMatch.frame.insetBy(dx: 2, dy: 2)
        let end = CGPoint(
            x: min(max(start.x + vector.dx, window.minX), window.maxX), y: min(max(start.y + vector.dy, window.minY), window.maxY))
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: start.x, dy: start.y)).press(
            forDuration: 0.3, thenDragTo: origin.withOffset(CGVector(dx: end.x, dy: end.y)),
            withVelocity: .default, thenHoldForDuration: 0.5)
        UITestSupport.settle(0.4)
    }

    @MainActor
    private func dragHandle(_ app: XCUIApplication, by vector: CGVector) {
        let frame = handle(app).frame
        drag(app, from: CGPoint(x: frame.midX, y: frame.midY), by: vector)
    }

    /// Presses 8 pt inside `edge` of the popup (in the middle of the zone) and drags by `vector`.
    @MainActor
    private func dragEdge(_ app: XCUIApplication, _ edge: Edge, by vector: CGVector) {
        let f = popup(app).frame
        let start: CGPoint
        switch edge {
        case .left: start = CGPoint(x: f.minX + 8, y: f.midY)
        case .right: start = CGPoint(x: f.maxX - 8, y: f.midY)
        case .top: start = CGPoint(x: f.midX, y: f.minY + 8)
        case .bottom: start = CGPoint(x: f.midX, y: f.maxY - 8)
        }
        drag(app, from: start, by: vector)
    }

    /// Landscape: shows or hides the bars with a tap on the video (the paused player keeps them up once shown).
    @MainActor
    private func setBars(_ app: XCUIApplication, shown: Bool) {
        let marker = app.buttons["player.panelToggle"]
        for _ in 0..<3 where marker.exists != shown {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.35)).tap()
            _ = UITestSupport.wait(timeout: 4) { marker.exists == shown }
        }
        XCTAssertEqual(marker.exists, shown, shown ? "The bars show" : "The bars hide")
    }

    @MainActor
    private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: popup(app).screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        UITestSupport.attachText("frame \(popup(app).frame)\narea \(popupArea(app))\n\n\(app.debugDescription)", name: "\(name)-tree", to: self)
    }

    /// A move from `start` that has room: left and down in landscape; in portrait up to 6 pt short of the area's top (the
    /// default sits at the bottom of the subtitle list, which leaves little room above it).
    private func roomyMove(_ start: CGRect, in area: CGRect, landscape: Bool) -> CGVector {
        landscape ? CGVector(dx: -80, dy: 40) : CGVector(dx: 0, dy: -(start.minY - area.minY - 6))
    }

    // MARK: Move

    @MainActor func testHandleMovesThePopupAndStaysInsidePortrait() throws { try checkMove(landscape: false) }
    @MainActor func testHandleMovesThePopupAndStaysInsideLandscape() throws { try checkMove(landscape: true) }

    @MainActor
    private func checkMove(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        let area = popupArea(app)
        let start = waitFrame(app, "The popup sits at its default place") { near($0, defaultFrame(in: area, landscape: landscape), exact) }

        let move = roomyMove(start, in: area, landscape: landscape)
        dragHandle(app, by: move)
        let moved = waitFrame(app, "Dragging the handle by \(move) moves the popup by the drag (±\(tolerance))") {
            abs($0.minX - (start.minX + move.dx)) <= tolerance && abs($0.minY - (start.minY + move.dy)) <= tolerance
        }
        XCTAssertEqual(moved.width, start.width, accuracy: exact, "A move keeps the width")
        XCTAssertEqual(moved.height, start.height, accuracy: exact, "A move keeps the height")
        attach(app, name: "lookup-move-\(landscape ? "landscape" : "portrait")")

        // Far off-screen: to the window's top-left corner, then its bottom-right corner. The popup stops at the area's corners.
        dragHandle(app, by: CGVector(dx: -5000, dy: -5000))
        let topLeft = waitFrame(app, "Dragged to the top-left corner the popup sits in the area's top-left corner") {
            abs($0.minX - area.minX) <= exact && abs($0.minY - area.minY) <= exact
        }
        XCTAssertEqual(topLeft.size.width, start.width, accuracy: exact)
        // The finger ends at the window's right edge, far from the close circle at the bottom-middle (T-040).
        dragHandle(app, by: CGVector(dx: 5000, dy: area.maxY - popup(app).frame.maxY + 30))
        waitFrame(app, "Dragged to the bottom-right corner the popup sits in the area's bottom-right corner") {
            abs($0.maxX - area.maxX) <= exact && abs($0.maxY - area.maxY) <= exact
        }
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(popup(app).frame.minX, window.minX, "The popup is on the screen")
        XCTAssertLessThanOrEqual(popup(app).frame.maxX, window.maxX)
        XCTAssertLessThanOrEqual(popup(app).frame.maxY, window.maxY)
    }

    // MARK: Resize

    @MainActor func testEdgesResizeThePopupWithinItsLimitsPortrait() throws { try checkResize(landscape: false) }
    @MainActor func testEdgesResizeThePopupWithinItsLimitsLandscape() throws { try checkResize(landscape: true) }

    @MainActor
    private func checkResize(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        let area = popupArea(app)
        let start = waitFrame(app, "The popup sits at its default place") { near($0, defaultFrame(in: area, landscape: landscape), exact) }

        // Right edge: only 16 pt of room to the area, so a long drag widens it to the area and no further.
        dragEdge(app, .right, by: CGVector(dx: 60, dy: 0))
        let widened = waitFrame(app, "The right edge widens the popup to the area's edge") {
            abs($0.maxX - area.maxX) <= exact && abs($0.width - (start.width + 16)) <= exact
        }
        XCTAssertEqual(widened.minX, start.minX, accuracy: exact, "The left edge stays")
        // Shrinking: the minimum is the default size.
        dragEdge(app, .right, by: CGVector(dx: -400, dy: 0))
        let narrowed = waitFrame(app, "The popup can't shrink below its minimum width") { abs($0.width - start.width) <= exact }
        XCTAssertEqual(narrowed.minX, start.minX, accuracy: exact, "The left edge stays")

        if landscape {
            dragEdge(app, .left, by: CGVector(dx: -60, dy: 0))
            waitFrame(app, "The left edge widens the popup by about the drag, keeping the right edge") {
                abs($0.width - (start.width + 60)) <= tolerance && abs($0.maxX - start.maxX) <= exact
            }
            dragEdge(app, .bottom, by: CGVector(dx: 0, dy: 40))
            waitFrame(app, "The bottom edge makes the popup taller by about the drag") { abs($0.height - (start.height + 40)) <= tolerance }
            dragEdge(app, .bottom, by: CGVector(dx: 0, dy: -300))
            waitFrame(app, "The popup can't shrink below its minimum height") { abs($0.height - start.height) <= exact }
        } else {
            dragEdge(app, .top, by: CGVector(dx: 0, dy: -30))
            waitFrame(app, "The top edge makes the popup taller by about the drag, keeping the bottom edge") {
                abs($0.height - (start.height + 30)) <= tolerance && abs($0.maxY - start.maxY) <= exact
            }
            dragEdge(app, .bottom, by: CGVector(dx: 0, dy: -150))
            waitFrame(app, "The popup can't shrink below its minimum height") { abs($0.height - start.height) <= exact }
        }
        attach(app, name: "lookup-resize-\(landscape ? "landscape" : "portrait")")

        // The maximum is the whole area, and a maximum-size popup dragged into a corner stays put.
        dragEdge(app, .left, by: CGVector(dx: -5000, dy: 0))
        dragEdge(app, .top, by: CGVector(dx: 0, dy: -5000))
        dragEdge(app, .right, by: CGVector(dx: 5000, dy: 0))
        dragEdge(app, .bottom, by: CGVector(dx: 0, dy: 5000))
        waitFrame(app, "Every edge dragged outwards makes the popup as big as its area") { near($0, area, exact) }
        dragHandle(app, by: CGVector(dx: 300, dy: 30))
        UITestSupport.settle()
        XCTAssertTrue(near(popup(app).frame, area, exact), "A maximum-size popup dragged into a corner stays in the area: \(popup(app).frame) vs \(area)")
        dragHandle(app, by: CGVector(dx: -5000, dy: -5000))
        UITestSupport.settle()
        XCTAssertTrue(near(popup(app).frame, area, exact), "…and into the opposite corner: \(popup(app).frame) vs \(area)")
        attach(app, name: "lookup-maximum-\(landscape ? "landscape" : "portrait")")
    }

    // MARK: Memory

    @MainActor func testThePlaceSurvivesARelaunchPortrait() throws { try checkRelaunch(landscape: false) }
    @MainActor func testThePlaceSurvivesARelaunchLandscape() throws { try checkRelaunch(landscape: true) }

    @MainActor
    private func checkRelaunch(landscape: Bool) throws {
        let first = openPlayer(landscape: landscape)
        let area = popupArea(first)
        let start = waitFrame(first, "The popup sits at its default place") { near($0, defaultFrame(in: area, landscape: landscape), exact) }
        dragEdge(first, .right, by: CGVector(dx: 60, dy: 0))
        dragHandle(first, by: roomyMove(start, in: area, landscape: landscape))
        let saved = waitFrame(first, "The popup moved and grew") { !self.near($0, start, 20) }
        UITestSupport.settle()

        first.terminate()
        XCUIDevice.shared.orientation = .portrait
        let again = openPlayer(landscape: landscape, keepPopup: true)
        let kept = waitFrame(again, "The popup comes back where it was left", timeout: 30) { near($0, saved, exact) }
        attach(again, name: "lookup-relaunch-\(landscape ? "landscape" : "portrait")")

        // Without the keep flag, a launch starts from the default again.
        again.terminate()
        XCUIDevice.shared.orientation = .portrait
        let fresh = openPlayer(landscape: landscape)
        let freshArea = popupArea(fresh)
        waitFrame(fresh, "A launch without the keep flag starts at the default place") {
            near($0, defaultFrame(in: freshArea, landscape: landscape), exact)
        }
        XCTAssertFalse(near(kept, defaultFrame(in: freshArea, landscape: landscape), 20), "The kept frame really differed from the default")
    }

    @MainActor
    func testEachOrientationKeepsItsOwnFrame() throws {
        let app = openPlayer(landscape: true)
        let landscapeArea = popupArea(app)
        let landscapeStart = waitFrame(app, "Landscape starts at its default place") {
            near($0, defaultFrame(in: landscapeArea, landscape: true), exact)
        }
        dragHandle(app, by: roomyMove(landscapeStart, in: landscapeArea, landscape: true))
        let landscapeMoved = waitFrame(app, "The landscape popup moved") { !self.near($0, landscapeStart, 20) }
        UITestSupport.settle()

        XCUIDevice.shared.orientation = .portrait
        let portraitArea = waitAreaChange(app, from: landscapeArea)
        let portraitStart = waitFrame(app, "Portrait starts at its own default place, not the landscape frame") {
            near($0, defaultFrame(in: portraitArea, landscape: false), exact)
        }
        dragHandle(app, by: roomyMove(portraitStart, in: portraitArea, landscape: false))
        let portraitMoved = waitFrame(app, "The portrait popup moved") { !self.near($0, portraitStart, 20) }
        UITestSupport.settle()

        XCUIDevice.shared.orientation = .landscapeLeft
        _ = waitAreaChange(app, from: portraitArea)
        waitFrame(app, "Back in landscape the popup is where it was left there", timeout: 30) { near($0, landscapeMoved, exact) }

        XCUIDevice.shared.orientation = .portrait
        _ = waitAreaChange(app, from: landscapeArea)
        waitFrame(app, "Back in portrait the popup is where it was left there", timeout: 30) { near($0, portraitMoved, exact) }
        attach(app, name: "lookup-orientations-portrait")
    }

    /// Waits for the popup's label to hold a different area (after a rotation) and returns it.
    @MainActor
    private func waitAreaChange(_ app: XCUIApplication, from old: CGRect) -> CGRect {
        let changed = UITestSupport.wait(timeout: 30) { popup(app).exists && popup(app).label.hasPrefix("Dictionary area") && popupArea(app) != old }
        XCTAssertTrue(changed, "The popup's area changes with the rotation: \(popup(app).label)")
        return popupArea(app)
    }

    // MARK: Over the controls (T-040)

    /// AC-4: drag the popup over the play button and back; it never leaves the area (the screen's safe area).
    @MainActor
    func testPopupDragsOverThePlayButtonAndBackPortrait() throws {
        let app = openPlayer(landscape: false)
        let area = popupArea(app)
        let standard = defaultFrame(in: area, landscape: false)
        let start = waitFrame(app, "The popup sits at its default place") { near($0, standard, exact) }
        let play = app.buttons["player.playPause"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "The play button is on screen")
        XCTAssertLessThan(area.minY, play.frame.minY, "The area reaches the play button")

        // Moves the popup's centre onto the play button's centre.
        // Read before the drag: once covered, the button's frame is not a reliable thing to poll.
        let playCentre = CGPoint(x: play.frame.midX, y: play.frame.midY)
        let toPlay = CGVector(dx: playCentre.x - start.midX, dy: playCentre.y - start.midY)
        dragHandle(app, by: toPlay)
        let over = waitFrame(app, "The popup moved over the play button") { $0.contains(playCentre) }
        XCTAssertTrue(area.insetBy(dx: -exact, dy: -exact).contains(over), "The popup is inside its area over the button: \(over)")
        UITestSupport.settle()

        // Drag back by how far the popup actually moved: the area's edge can clamp the first drag (CI run #134 came back 16 pt off).
        let moved = popup(app).frame
        dragHandle(app, by: CGVector(dx: start.minX - moved.minX, dy: start.minY - moved.minY))
        let back = waitFrame(app, "The popup came back to where it started") { near($0, start, tolerance) }
        XCTAssertTrue(area.insetBy(dx: -exact, dy: -exact).contains(back), "The popup is inside its area again: \(back)")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(back), "The popup never left the screen")
    }

    /// T-040: dragging the handle shows a close circle at the bottom-middle of the area; letting go on it closes the popup.
    @MainActor func testDroppingThePopupOnTheCloseTargetClosesItPortrait() throws { try checkDropOnTarget(landscape: false) }
    @MainActor func testDroppingThePopupOnTheCloseTargetClosesItLandscape() throws { try checkDropOnTarget(landscape: true) }

    @MainActor
    private func checkDropOnTarget(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        let area = popupArea(app)
        let from = handle(app).frame
        let target = CGPoint(x: area.midX, y: area.maxY - 16 - 32)
        dragHandle(app, by: CGVector(dx: target.x - from.midX, dy: target.y - from.midY))
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !popup(app).exists }, "Dropped on the close circle the popup is gone")
    }

    /// With the bars up the bottom bar draws over the area's bottom, so the circle sits above it (T-040). The popup is first
    /// moved below the top bar, then the bars are shown, then dropped on the circle just above the bar.
    @MainActor
    func testDroppingThePopupOnTheCloseTargetWithTheBarsUpLandscape() throws {
        let app = openPlayer(landscape: true)
        let area = popupArea(app)
        dragHandle(app, by: CGVector(dx: 0, dy: 90))
        UITestSupport.settle()
        setBars(app, shown: true)
        let bar = app.descendants(matching: .any).matching(identifier: "player.bottomBar").firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 10), "The bottom bar shows")
        let from = handle(app).frame
        // The circle's centre is 56 pt above the bar's top (8 pt gap, 16 pt inset, 32 pt radius), or 48 pt above the area's
        // bottom when the area ends above the line (T-039), whichever is higher.
        let shownArea = popupArea(app)
        let target = CGPoint(x: area.midX, y: min(bar.frame.minY - 56, shownArea.maxY - 48))
        dragHandle(app, by: CGVector(dx: target.x - from.midX, dy: target.y - from.midY))
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !popup(app).exists }, "Dropped on the circle above the bar the popup is gone")
    }

    /// Letting go short of the circle (here 120 pt above it) does not close the popup: the circle only counts under the finger.
    @MainActor
    func testLettingGoShortOfTheCloseTargetKeepsThePopupPortrait() throws {
        let app = openPlayer(landscape: false)
        let area = popupArea(app)
        let from = handle(app).frame
        let near = CGPoint(x: area.midX, y: area.maxY - 16 - 32 - 120)
        dragHandle(app, by: CGVector(dx: near.x - from.midX, dy: near.y - from.midY))
        UITestSupport.settle()
        XCTAssertTrue(popup(app).exists, "The popup stays open when the finger lifts away from the circle")
        XCTAssertFalse(app.descendants(matching: .any)["lookup.popup.dismissTarget"].exists, "The circle goes away with the drag")
    }

    // MARK: Reset

    @MainActor func testResetPutsThePopupBackAtTheDefaultPortrait() throws { try checkReset(landscape: false) }
    @MainActor func testResetPutsThePopupBackAtTheDefaultLandscape() throws { try checkReset(landscape: true) }

    @MainActor
    private func checkReset(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        let area = popupArea(app)
        let standard = defaultFrame(in: area, landscape: landscape)
        waitFrame(app, "The popup sits at its default place") { near($0, standard, exact) }
        dragEdge(app, .right, by: CGVector(dx: 60, dy: 0))
        dragHandle(app, by: roomyMove(standard, in: area, landscape: landscape))
        waitFrame(app, "The popup moved") { !self.near($0, standard, 20) }
        UITestSupport.settle()

        if landscape { setBars(app, shown: true) }
        // The shown bars push the area's top down (T-039), so the default place is measured in the area as it is now.
        let restored = landscape ? defaultFrame(in: popupArea(app), landscape: true) : standard
        let reset = app.buttons["player.lookupReset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 10), "↺📄 shows while the popup is open")
        UITestSupport.tap(reset, patience: 6) { self.near(self.popup(app).frame, restored, self.exact) }
        waitFrame(app, "↺📄 restores the default size and place") { near($0, restored, exact) }
        attach(app, name: "lookup-reset-\(landscape ? "landscape" : "portrait")")
    }

    @MainActor func testResetShowsOnlyWhilePopupIsOpenPortrait() throws { try checkResetVisibility(landscape: false) }
    @MainActor func testResetShowsOnlyWhilePopupIsOpenLandscape() throws { try checkResetVisibility(landscape: true) }

    @MainActor
    private func checkResetVisibility(landscape: Bool) throws {
        let app = openPlayer(landscape: landscape)
        let reset = app.buttons["player.lookupReset"]
        if landscape { setBars(app, shown: true) }
        XCTAssertTrue(reset.waitForExistence(timeout: 10), "↺📄 shows while the popup is open")
        XCTAssertTrue(app.buttons["player.moveText"].exists, "It sits in the bar with ✥A")
        if !landscape {
            let controlsBottom = max(reset.frame.maxY, app.buttons["player.makeCard"].frame.maxY)
            XCTAssertLessThan(popupArea(app).minY, controlsBottom, "The portrait popup's area is the whole safe area, controls included (T-040)")
        }
        if landscape { setBars(app, shown: false) }

        let close = app.buttons["lookup.popup.close"]
        UITestSupport.tap(close, patience: 10) { !self.popup(app).exists }
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { !popup(app).exists }, "✕ closes the popup")
        if landscape { setBars(app, shown: true) }
        XCTAssertTrue(UITestSupport.wait(timeout: 10) { app.buttons["player.moveText"].exists }, "The bar is still there")
        XCTAssertTrue(reset.waitForNonExistence(timeout: 10), "↺📄 is gone once the popup is closed")
    }
}
