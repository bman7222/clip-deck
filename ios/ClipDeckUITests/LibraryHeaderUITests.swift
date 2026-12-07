import XCTest

/// T-058: the Library header (title, four buttons, Shows / Subtitles switch) stays put on scroll, overscroll and tab
/// switches, and the title never touches the switch. Attachments: library-header-light, library-header-scrolled,
/// library-header-dark-ax.
final class LibraryHeaderUITests: XCTestCase {
    private let buttonIDs = ["library.settings", "library.dictionaries", "library.sync", "library.upload"]

    override func setUp() {
        continueAfterFailure = false
    }

    /// Frames of the title, the switch and the four buttons.
    private struct Header {
        let title: CGRect
        let tabs: CGRect
        let buttons: [CGRect]
    }

    @MainActor
    private func read(_ app: XCUIApplication) -> Header {
        let title = app.staticTexts["library.title"]
        XCTAssertEqual(title.label, "Clip Deck")
        // Not truncated, never under a button: beside the buttons it ends before the first one; at large text the buttons sit below it.
        let first = app.buttons[buttonIDs[0]].frame
        if first.minY < title.frame.maxY {
            XCTAssertLessThanOrEqual(title.frame.maxX, first.minX + 0.5, "The title must not run into the buttons")
        } else {
            XCTAssertLessThanOrEqual(title.frame.maxY, first.minY + 0.5, "The buttons sit below the title")
        }
        return Header(
            title: title.frame,
            tabs: app.descendants(matching: .any)["library.tabs"].frame,
            buttons: buttonIDs.map { app.buttons[$0].frame })
    }

    @MainActor
    private func assertSame(_ now: Header, _ first: Header, _ step: String) {
        let rects = zip([now.title, now.tabs] + now.buttons, [first.title, first.tabs] + first.buttons)
        for (index, (a, b)) in rects.enumerated() {
            for (x, y) in [(a.minX, b.minX), (a.minY, b.minY), (a.width, b.width), (a.height, b.height)] {
                XCTAssertEqual(x, y, accuracy: 1, "Header item \(index) moved or resized after \(step)")
            }
        }
        XCTAssertLessThanOrEqual(now.title.maxY, now.tabs.minY + 0.5, "The title must end above the switch after \(step)")
    }

    @MainActor
    private func assertButtonsHittable(_ app: XCUIApplication, _ step: String) {
        for id in buttonIDs {
            XCTAssertTrue(app.buttons[id].isHittable, "\(id) should be hittable after \(step)")
        }
    }

    /// Swipe up, swipe down, then a slow pull past the top; after each step the header equals `first`.
    @MainActor
    private func exercise(_ app: XCUIApplication, first: Header, tab: String) {
        let steps: [(String, () -> Void)] = [
            ("swipe up", { app.swipeUp() }),
            ("swipe down", { app.swipeDown() }),
            ("pull down past the top", {
                let window = app.windows.firstMatch
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).press(
                    forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)),
                    withVelocity: .slow, thenHoldForDuration: 1.0)
            }),
        ]
        for (name, run) in steps {
            run()
            UITestSupport.settle()
            let step = "\(name) on \(tab)"
            assertSame(read(app), first, step)
            assertButtonsHittable(app, step)
        }
    }

    @MainActor
    func testHeaderStaysPutOnBothTabs() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-uiTestingShowCount", "30"]
        let tile = UITestSupport.launchSeeded(app)
        UITestSupport.settle()
        XCTAssertTrue(app.descendants(matching: .any)["library.tabs"].waitForExistence(timeout: 10))

        let first = read(app)
        assertSame(first, first, "launch")
        assertButtonsHittable(app, "launch")
        UITestSupport.attachScreenshot(app, name: "library-header-light", to: self)

        exercise(app, first: first, tab: "Shows")
        app.swipeUp()
        UITestSupport.settle()
        UITestSupport.attachScreenshot(app, name: "library-header-scrolled", to: self)
        app.swipeDown()

        let browser = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Also in the Files app'")).firstMatch
        UITestSupport.tap(app.buttons["library.tab.subtitles"], patience: 10) { browser.exists }
        XCTAssertTrue(browser.waitForExistence(timeout: 10), "The subtitle browser should show")
        UITestSupport.settle()
        assertSame(read(app), first, "switching to Subtitles")
        exercise(app, first: first, tab: "Subtitles")

        UITestSupport.tap(app.buttons["library.tab.shows"], patience: 10) { tile.exists }
        XCTAssertTrue(tile.waitForExistence(timeout: 10))
        UITestSupport.settle()
        assertSame(read(app), first, "switching back to Shows")
    }

    @MainActor
    func testDarkLargeTextNeverOverlaps() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-uiTesting", "-uiTestingDarkMode", "-uiTestingShowCount", "30",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ]
        UITestSupport.launchSeeded(app)
        UITestSupport.settle()
        XCTAssertTrue(app.descendants(matching: .any)["library.tabs"].waitForExistence(timeout: 10))

        let first = read(app)
        assertSame(first, first, "launch")
        UITestSupport.attachScreenshot(app, name: "library-header-dark-ax", to: self)
        exercise(app, first: first, tab: "Shows (dark, large text)")
    }
}
