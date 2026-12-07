import CoreGraphics

/// The popup's move and resize maths (T-029b), pure. Every result lies inside `area` and is never smaller than `minSize`
/// (the default size) unless the area itself is smaller, which makes the area win. The maximum size is the area.
nonisolated enum PopupGeometry {
    enum Edge: Equatable, CaseIterable { case left, right, top, bottom }

    enum Drag: Equatable {
        case move
        case resize(Edge)
    }

    /// `frame` made to fit: its size between `minSize` and the area, then its place moved inside the area.
    static func clamped(_ frame: CGRect, minSize: CGSize, in area: CGRect) -> CGRect {
        let width = span(frame.width, minSize.width, area.width)
        let height = span(frame.height, minSize.height, area.height)
        return CGRect(
            x: span(frame.minX, area.minX, area.maxX - width), y: span(frame.minY, area.minY, area.maxY - height),
            width: width, height: height)
    }

    static func moved(_ frame: CGRect, by translation: CGSize, minSize: CGSize, in area: CGRect) -> CGRect {
        clamped(clamped(frame, minSize: minSize, in: area).offsetBy(dx: translation.width, dy: translation.height), minSize: minSize, in: area)
    }

    static func resized(_ frame: CGRect, edge: Edge, by translation: CGSize, minSize: CGSize, in area: CGRect) -> CGRect {
        let f = clamped(frame, minSize: minSize, in: area)
        switch edge {
        case .left:
            let width = span(f.width - translation.width, minSize.width, f.maxX - area.minX)
            return CGRect(x: f.maxX - width, y: f.minY, width: width, height: f.height)
        case .right:
            let width = span(f.width + translation.width, minSize.width, area.maxX - f.minX)
            return CGRect(x: f.minX, y: f.minY, width: width, height: f.height)
        case .top:
            let height = span(f.height - translation.height, minSize.height, f.maxY - area.minY)
            return CGRect(x: f.minX, y: f.maxY - height, width: f.width, height: height)
        case .bottom:
            let height = span(f.height + translation.height, minSize.height, area.maxY - f.minY)
            return CGRect(x: f.minX, y: f.minY, width: f.width, height: height)
        }
    }

    /// VoiceOver's "Make larger" / "Make smaller" (T-041): the right edge by `delta.width`, then the bottom edge by `delta.height`.
    static func grown(_ frame: CGRect, by delta: CGSize, minSize: CGSize, in area: CGRect) -> CGRect {
        let wider = resized(frame, edge: .right, by: CGSize(width: delta.width, height: 0), minSize: minSize, in: area)
        return resized(wider, edge: .bottom, by: CGSize(width: 0, height: delta.height), minSize: minSize, in: area)
    }

    static func applied(_ drag: Drag, to frame: CGRect, by translation: CGSize, minSize: CGSize, in area: CGRect) -> CGRect {
        switch drag {
        case .move: moved(frame, by: translation, minSize: minSize, in: area)
        case .resize(let edge): resized(frame, edge: edge, by: translation, minSize: minSize, in: area)
        }
    }

    /// The drop target that shows while the handle is dragged (T-040): a circle this wide, `dismissTargetInset` above the area's bottom.
    static let dismissTargetDiameter: CGFloat = 64
    static let dismissTargetInset: CGFloat = 16
    /// Letting go within this many points of the circle's edge still counts, so a thumb doesn't have to be exact.
    static let dismissTargetGrace: CGFloat = 16

    /// `clearance` lifts it further, above the landscape bottom bar while the bars show (they draw over the area).
    static func dismissTargetCenter(in area: CGRect, clearance: CGFloat = 0) -> CGPoint {
        CGPoint(x: area.midX, y: area.maxY - clearance - dismissTargetInset - dismissTargetDiameter / 2)
    }

    /// Whether a finger at `point` is on the drop target. The finger decides, not the popup's frame, which is clamped and can be big.
    /// One radius for both arming and letting go, so what the user sees armed is exactly what a release does.
    static func isOverDismissTarget(_ point: CGPoint, in area: CGRect, clearance: CGFloat = 0) -> Bool {
        let centre = dismissTargetCenter(in: area, clearance: clearance)
        return hypot(point.x - centre.x, point.y - centre.y) <= dismissTargetDiameter / 2 + dismissTargetGrace
    }

    /// Whether the circle is armed, and so whether letting go closes: the finger is over it and has travelled at least `minTravel`
    /// from its touch-down. A still hold that began on the circle (the "Hold empty space to move" hint sits beside it) never closes.
    static func armsDismissTarget(
        from start: CGPoint, to point: CGPoint, minTravel: CGFloat, in area: CGRect, clearance: CGFloat = 0
    ) -> Bool {
        hypot(point.x - start.x, point.y - start.y) >= minTravel && isOverDismissTarget(point, in: area, clearance: clearance)
    }

    /// `value` between `low` and `high`; when they cross, `high` wins (the area is the hard limit).
    private static func span(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        min(max(value, low), high)
    }
}
