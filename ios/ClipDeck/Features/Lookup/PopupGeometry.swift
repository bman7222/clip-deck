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

    static func applied(_ drag: Drag, to frame: CGRect, by translation: CGSize, minSize: CGSize, in area: CGRect) -> CGRect {
        switch drag {
        case .move: moved(frame, by: translation, minSize: minSize, in: area)
        case .resize(let edge): resized(frame, edge: edge, by: translation, minSize: minSize, in: area)
        }
    }

    /// A move that pushes the popup this far past the bottom of the area is a swipe down to dismiss (T-040).
    static let dismissOvershoot: CGFloat = 60

    static func isDismissSwipe(_ frame: CGRect, by translation: CGSize, in area: CGRect) -> Bool {
        frame.maxY + translation.height > area.maxY + dismissOvershoot
    }

    /// `value` between `low` and `high`; when they cross, `high` wins (the area is the hard limit).
    private static func span(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        min(max(value, low), high)
    }
}
