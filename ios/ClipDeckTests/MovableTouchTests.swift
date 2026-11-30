import CoreGraphics
import Testing
@testable import ClipDeck

/// T-046: a finger on a movable object is measured from its touch-down point, and moves it only past the 3 pt slop.
struct MovableTouchTests {
    private let down = CGPoint(x: 100, y: 200)

    @Test func aStillPressHasNotMoved() {
        let touch = MovableTouch.tracking(nil, start: down, location: CGPoint(x: 101, y: 201))
        #expect(touch.start == down)
        #expect(!touch.hasMoved)
    }

    @Test func theTranslationIsFromTheTouchDownPoint() {
        // A later event's own start is ignored: the first touch-down wins, so no movement is lost.
        let first = MovableTouch.tracking(nil, start: down, location: down)
        let moved = MovableTouch.tracking(first, start: CGPoint(x: 140, y: 240), location: CGPoint(x: 100, y: 160))
        #expect(moved.translation == CGSize(width: 0, height: -40))
        #expect(moved.hasMoved)
    }

    @Test func movingPastTheSlopStaysMovedWhenTheFingerComesBack() {
        let out = MovableTouch(start: down).moved(to: CGPoint(x: 100, y: 200 + MovableTouch.slop))
        #expect(out.hasMoved)
        let back = out.moved(to: down)
        #expect(back.hasMoved)
        #expect(back.translation == .zero)
    }
}
