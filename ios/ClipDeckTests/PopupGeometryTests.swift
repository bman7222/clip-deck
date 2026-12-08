import CoreGraphics
import Testing
@testable import ClipDeck

/// T-029b: the dictionary popup's move, resize and clamp maths, and the remembered frame's JSON. The area is
/// x 10...410, y 20...320 (400 x 300) and the minimum size is 300 x 200; the frame under test starts at (100, 80, 300, 200).
struct PopupGeometryTests {
    private let area = CGRect(x: 10, y: 20, width: 400, height: 300)
    private let minSize = CGSize(width: 300, height: 200)
    private let frame = CGRect(x: 100, y: 80, width: 300, height: 200)

    private func move(_ frame: CGRect, _ dx: CGFloat, _ dy: CGFloat) -> CGRect {
        PopupGeometry.moved(frame, by: CGSize(width: dx, height: dy), minSize: minSize, in: area)
    }

    private func resize(_ edge: PopupGeometry.Edge, _ dx: CGFloat, _ dy: CGFloat, from start: CGRect? = nil) -> CGRect {
        PopupGeometry.resized(start ?? frame, edge: edge, by: CGSize(width: dx, height: dy), minSize: minSize, in: area)
    }

    // MARK: Grow (T-041, VoiceOver)

    @Test func growingMovesTheRightAndBottomEdgesAndKeepsTheLimits() {
        let grown = PopupGeometry.grown(frame, by: CGSize(width: 40, height: 40), minSize: minSize, in: area)
        #expect(grown == CGRect(x: 100, y: 80, width: 310, height: 240))
        let smaller = PopupGeometry.grown(grown, by: CGSize(width: -400, height: -400), minSize: minSize, in: area)
        #expect(smaller == CGRect(x: 100, y: 80, width: 300, height: 200))
    }

    // MARK: Move

    @Test func aMoveInsideTheAreaFollowsTheDrag() {
        #expect(move(frame, 5, -7) == CGRect(x: 105, y: 73, width: 300, height: 200))
    }

    @Test func aMoveStopsAtEachEdge() {
        #expect(move(frame, -1000, 0) == CGRect(x: 10, y: 80, width: 300, height: 200))
        #expect(move(frame, 1000, 0) == CGRect(x: 110, y: 80, width: 300, height: 200))
        #expect(move(frame, 0, -1000) == CGRect(x: 100, y: 20, width: 300, height: 200))
        #expect(move(frame, 0, 1000) == CGRect(x: 100, y: 120, width: 300, height: 200))
    }

    @Test func aMoveStopsInEachCorner() {
        #expect(move(frame, -1000, -1000).origin == CGPoint(x: 10, y: 20))
        #expect(move(frame, 1000, -1000).origin == CGPoint(x: 110, y: 20))
        #expect(move(frame, -1000, 1000).origin == CGPoint(x: 10, y: 120))
        #expect(move(frame, 1000, 1000).origin == CGPoint(x: 110, y: 120))
    }

    @Test func aMoveKeepsTheSize() {
        #expect(move(frame, -1000, 1000).size == frame.size)
    }

    // MARK: Resize

    @Test func theLeftEdgeMovesAndTheRightEdgeStays() {
        #expect(resize(.left, -50, 0) == CGRect(x: 50, y: 80, width: 350, height: 200))
        #expect(resize(.left, -500, 0) == CGRect(x: 10, y: 80, width: 390, height: 200), "stops at the area")
        #expect(resize(.left, 500, 0) == CGRect(x: 100, y: 80, width: 300, height: 200), "stops at the minimum")
    }

    @Test func theRightEdgeMovesAndTheLeftEdgeStays() {
        #expect(resize(.right, 5, 0) == CGRect(x: 100, y: 80, width: 305, height: 200))
        #expect(resize(.right, 500, 0) == CGRect(x: 100, y: 80, width: 310, height: 200), "stops at the area")
        #expect(resize(.right, -500, 0) == CGRect(x: 100, y: 80, width: 300, height: 200), "stops at the minimum")
    }

    @Test func theTopEdgeMovesAndTheBottomEdgeStays() {
        #expect(resize(.top, 0, -30) == CGRect(x: 100, y: 50, width: 300, height: 230))
        #expect(resize(.top, 0, -500) == CGRect(x: 100, y: 20, width: 300, height: 260), "stops at the area")
        #expect(resize(.top, 0, 500) == CGRect(x: 100, y: 80, width: 300, height: 200), "stops at the minimum")
    }

    @Test func theBottomEdgeMovesAndTheTopEdgeStays() {
        #expect(resize(.bottom, 0, 30) == CGRect(x: 100, y: 80, width: 300, height: 230))
        #expect(resize(.bottom, 0, 500) == CGRect(x: 100, y: 80, width: 300, height: 240), "stops at the area")
        #expect(resize(.bottom, 0, -500) == CGRect(x: 100, y: 80, width: 300, height: 200), "stops at the minimum")
    }

    @Test func aResizeIgnoresTheOtherAxis() {
        #expect(resize(.right, 50, 999) == resize(.right, 50, 0))
        #expect(resize(.top, 999, -30) == resize(.top, 0, -30))
    }

    // MARK: Maximum, minimum and re-clamping

    @Test func aMaximumSizePopupStaysPutWhateverIsDraggedIntoACorner() {
        #expect(move(area, 1000, 1000) == area)
        #expect(move(area, -1000, -1000) == area)
        for edge in PopupGeometry.Edge.allCases {
            #expect(resize(edge, 1000, 1000, from: area).size.width <= area.width)
            #expect(resize(edge, -1000, -1000, from: area).minX >= area.minX)
        }
        #expect(resize(.right, 1000, 0, from: area) == area)
        #expect(resize(.bottom, 0, 1000, from: area) == area)
        #expect(resize(.left, -1000, 0, from: area) == area)
        #expect(resize(.top, 0, -1000, from: area) == area)
    }

    @Test func dragEveryEdgeOutwardsReachesTheWholeArea() {
        var current = frame
        let outwards: [(PopupGeometry.Edge, CGSize)] = [
            (.left, CGSize(width: -999, height: 0)), (.right, CGSize(width: 999, height: 0)),
            (.top, CGSize(width: 0, height: -999)), (.bottom, CGSize(width: 0, height: 999))]
        for (edge, delta) in outwards {
            current = PopupGeometry.resized(current, edge: edge, by: delta, minSize: minSize, in: area)
        }
        #expect(current == area)
    }

    @Test func aFrameBelowTheMinimumGrowsToIt() {
        let clamped = PopupGeometry.clamped(CGRect(x: 50, y: 50, width: 100, height: 40), minSize: minSize, in: area)
        #expect(clamped == CGRect(x: 50, y: 50, width: 300, height: 200))
    }

    @Test func aFrameBiggerThanTheAreaShrinksToIt() {
        #expect(PopupGeometry.clamped(CGRect(x: -50, y: -50, width: 900, height: 900), minSize: minSize, in: area) == area)
    }

    @Test func aSmallerAreaPullsTheFrameIn() {
        let smaller = CGRect(x: 0, y: 0, width: 350, height: 250)
        let clamped = PopupGeometry.clamped(CGRect(x: 300, y: 200, width: 300, height: 200), minSize: minSize, in: smaller)
        #expect(clamped == CGRect(x: 50, y: 50, width: 300, height: 200))
    }

    @Test func anAreaSmallerThanTheMinimumWins() {
        let tiny = CGRect(x: 5, y: 5, width: 250, height: 150)
        #expect(PopupGeometry.clamped(frame, minSize: minSize, in: tiny) == tiny)
        #expect(PopupGeometry.resized(frame, edge: .right, by: CGSize(width: 50, height: 0), minSize: minSize, in: tiny) == tiny)
    }

    @Test func aResizeStartsFromAFrameClampedIntoTheArea() {
        let outside = CGRect(x: 400, y: 300, width: 300, height: 200)
        #expect(resize(.left, -10, 0, from: outside) == CGRect(x: 100, y: 120, width: 310, height: 200))
    }

    @Test func appliedPicksMoveOrResize() {
        let delta = CGSize(width: -50, height: 10)
        #expect(PopupGeometry.applied(.move, to: frame, by: delta, minSize: minSize, in: area) == move(frame, -50, 10))
        #expect(PopupGeometry.applied(.resize(.left), to: frame, by: delta, minSize: minSize, in: area) == resize(.left, -50, 10))
    }

    // MARK: The default place is the minimum size

    @Test func theDefaultSizeIsTheMinimumAndFitsTheArea() {
        let portraitArea = CGRect(x: 0, y: 59, width: 402, height: 781)
        let portrait = LookupPopupPlacement.defaultFrame(in: portraitArea, isLandscape: false)
        #expect(portrait.size == CGSize(width: 370, height: 260))
        #expect(PopupGeometry.clamped(portrait, minSize: portrait.size, in: portraitArea) == portrait)
        let landscapeArea = CGRect(x: 62, y: 0, width: 750, height: 393)
        let landscape = LookupPopupPlacement.defaultFrame(in: landscapeArea, isLandscape: true)
        #expect(landscape.size == CGSize(width: 300, height: 200))
        #expect(PopupGeometry.clamped(landscape, minSize: landscape.size, in: landscapeArea) == landscape)
    }

    // MARK: Swipe down to dismiss (T-040)

    @Test func theDismissTargetSitsAtTheBottomMiddleOfTheArea() {
        #expect(PopupGeometry.dismissTargetCenter(in: area) == CGPoint(x: 210, y: 272))
    }

    @Test func theDismissTargetLiftsAboveWhatDrawsOverTheBottomOfTheArea() {
        #expect(PopupGeometry.dismissTargetCenter(in: area, clearance: 50) == CGPoint(x: 210, y: 222))
        #expect(PopupGeometry.isOverDismissTarget(CGPoint(x: 210, y: 222), in: area, clearance: 50))
        #expect(!PopupGeometry.isOverDismissTarget(CGPoint(x: 210, y: 272), in: area, clearance: 50), "the old place is not the target now")
    }

    @Test func onlyAFingerOnTheDismissTargetIsOverIt() {
        let centre = PopupGeometry.dismissTargetCenter(in: area)
        #expect(PopupGeometry.isOverDismissTarget(centre, in: area))
        #expect(PopupGeometry.isOverDismissTarget(CGPoint(x: centre.x + 48, y: centre.y), in: area), "the grace ring counts")
        #expect(!PopupGeometry.isOverDismissTarget(CGPoint(x: centre.x + 49, y: centre.y), in: area))
        #expect(!PopupGeometry.isOverDismissTarget(CGPoint(x: centre.x, y: centre.y - 49), in: area))
        #expect(!PopupGeometry.isOverDismissTarget(CGPoint(x: area.maxX, y: area.maxY), in: area), "the bottom-right corner is not the target")
        #expect(!PopupGeometry.isOverDismissTarget(CGPoint(x: area.minX, y: area.minY), in: area))
    }

    @Test func aStillHoldOnTheDismissTargetNeverArmsIt() {
        let centre = PopupGeometry.dismissTargetCenter(in: area)
        #expect(!PopupGeometry.armsDismissTarget(from: centre, to: centre, minTravel: 10, in: area), "no travel, no close")
        let near = CGPoint(x: centre.x + 9, y: centre.y)
        #expect(!PopupGeometry.armsDismissTarget(from: centre, to: near, minTravel: 10, in: area))
        let from = CGPoint(x: centre.x, y: centre.y - 100)
        #expect(PopupGeometry.armsDismissTarget(from: from, to: centre, minTravel: 10, in: area), "a drag onto it arms")
        #expect(!PopupGeometry.armsDismissTarget(from: centre, to: CGPoint(x: centre.x, y: centre.y - 60), minTravel: 10, in: area), "off the circle")
    }

    // MARK: The remembered frame

    @Test func theRememberedFrameSurvivesJSON() {
        let saved = CGRect(x: 12.5, y: 40, width: 333.25, height: 210)
        #expect(LookupPopupPlacement.frame(fromJSON: LookupPopupPlacement.json(for: saved)) == saved)
    }

    @Test func noJSONOrBadJSONMeansNoFrame() {
        #expect(LookupPopupPlacement.frame(fromJSON: "") == nil)
        #expect(LookupPopupPlacement.frame(fromJSON: "not json") == nil)
        #expect(LookupPopupPlacement.frame(fromJSON: "[[1,2],[0,50]]") == nil, "no width")
        #expect(LookupPopupPlacement.frame(fromJSON: "[[1,2],[50,-3]]") == nil, "a negative height")
        #expect(LookupPopupPlacement.frame(fromJSON: "{\"x\":1}") == nil)
    }

    @Test func theTwoOrientationsHaveTheirOwnKeys() {
        #expect(LookupPopupPlacement.portraitKey != LookupPopupPlacement.landscapeKey)
    }
}
