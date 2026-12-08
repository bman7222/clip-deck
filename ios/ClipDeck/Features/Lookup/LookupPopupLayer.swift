import SwiftUI

/// Clamps the remembered frame (empty `storedFrame` = the default place) to the area at every draw, so a smaller area
/// (the side panel opening) pulls the popup in without forgetting where the user left it. Only a finished drag is saved.
struct LookupPopupLayer: View {
    let state: LookupPopupState
    /// How far the area is inset from this view's edges (the whole view in portrait, the video column in landscape).
    let insets: EdgeInsets
    let isLandscape: Bool
    /// How far the close circle sits above the area's bottom edge, for what draws over the area there (the landscape bottom bar).
    var targetClearance: CGFloat = 0
    @Binding var storedFrame: String
    let onClose: () -> Void
    var onUseForCard: (() -> Void)?

    /// The drag in progress. A GestureState, so it always resets: a cancelled handle or edge drag puts the popup back (only
    /// `onEnded` saves those), and a body hold saves when it resets (`holdGesture`).
    @GestureState private var live: Live? = nil
    /// When the hold timer last fired. A still finger sends no events, so this redraw is what lifts a body hold at 0.3 s;
    /// it only counts for a touch that began 0.3 s or more before it, so it never needs resetting.
    @State private var holdClock = Date.distantPast
    /// What the web view said about the touch that began at `began` (T-060): on text, the hold selects instead of lifting.
    @State private var probed: Probed?
    @State private var textProbe = LookupTextProbe()

    private struct Probed: Equatable {
        let began: Date
        let isText: Bool
    }

    private struct Live: Equatable {
        var drag: PopupGeometry.Drag
        /// The finger, measured from its touch-down, so the popup follows it 1:1 (`MovableTouch`).
        var touch: MovableTouch
        /// A resize is always `.lifted`; a handle move is `.pressed` then `.lifted`; a body hold is `.anticipating` until
        /// 0.3 s and the web view's answer ("not text"), then `.lifted`, or nil once the finger strayed before that or the
        /// touch is on text, which makes it a scroll or a selection.
        var phase: LookupPopupView.MovePhase?
        /// A body hold only: when the finger came down.
        var began: Date?
    }

    private struct Place {
        let area: CGRect
        let minSize: CGSize
        let base: CGRect
        /// `area` in screen coordinates, where the drag's finger is measured.
        let screenArea: CGRect
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let global = proxy.frame(in: .global)
            let place = makePlace(in: proxy.size, origin: global.origin)
            let move = live.flatMap { $0.drag == .move ? phase(of: $0) : nil }
            let isMoving = move == .lifted
            let armed = isArmed(place)
            // Only a lifted move or a resize follows the finger.
            let frame = live.map { live -> CGRect in
                let translation = phase(of: live) == .lifted ? live.touch.translation : .zero
                return PopupGeometry.applied(live.drag, to: place.base, by: translation, minSize: place.minSize, in: place.area)
            } ?? place.base
            ZStack(alignment: .topLeading) {
            LookupPopupView(
                state: state, label: label(area: place.area.offsetBy(dx: global.minX, dy: global.minY)), onClose: onClose,
                onUseForCard: onUseForCard,
                mover: LookupPopupView.Mover(
                    gesture: { gesture($0, place) },
                    hold: holdGesture(place),
                    grow: { save(PopupGeometry.grown(place.base, by: $0, minSize: place.minSize, in: place.area)) },
                    nudge: { save(PopupGeometry.moved(place.base, by: $0, minSize: place.minSize, in: place.area)) },
                    dismiss: onClose),
                move: move,
                activeEdge: activeEdge,
                textProbe: textProbe
            )
            // Over the target the popup shrinks and dims: letting go now closes it, and moving back out cancels.
            .opacity(armed ? 0.55 : 1)
            .scaleEffect(armed && !reduceMotion ? 0.94 : 1)
            .animation(.easeOut(duration: 0.16), value: armed)
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            // The area's top moves when the landscape bars show or hide (T-039): the popup glides, or snaps with Reduce Motion.
            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: insets.top)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: insets.bottom)
            Group {
                if isMoving {
                    let centre = PopupGeometry.dismissTargetCenter(in: place.area, clearance: targetClearance)
                    LookupDismissTarget(armed: armed, reduceMotion: reduceMotion)
                        .offset(x: centre.x - LookupDismissTarget.width / 2, y: centre.y + PopupGeometry.dismissTargetDiameter / 2 - LookupDismissTarget.height)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .animation(.easeOut(duration: 0.18), value: isMoving)
            }
            .sensoryFeedback(trigger: armed) { _, now in now ? .impact(weight: .light) : nil }
            // Lifts a body hold whose finger stays still (no events to do it) once 0.3 s have passed.
            .task(id: live?.began) {
                guard live?.began != nil else { return }
                try? await Task.sleep(for: .seconds(Self.holdDuration + 0.02))
                if !Task.isCancelled { holdClock = .now }
            }
            // Asks the web view what is under a body touch. A press that is not on the page (the top row, the hint) is blank.
            .task(id: live?.began) {
                guard let began = live?.began, let start = live?.touch.start else { return }
                let isText = await textProbe.isText(atWindow: start)
                if !Task.isCancelled { probed = Probed(began: began, isText: isText) }
            }
            // WebKit's own long press (about 0.5 s) can still select a word after the lift at 0.3 s, so clear on the drop too: no selection or menu outlives a move.
            .onChange(of: isMoving) { textProbe.clearSelection() }
            // A body hold ends with its gesture state, which always resets: a release, or a cancel, which counts as one.
            .onChange(of: live) { old, new in
                guard new == nil, let old, old.began != nil, phase(of: old) == .lifted else { return }
                finish(.move, old.touch, place)
            }
        }
    }

    private func phase(of live: Live) -> LookupPopupView.MovePhase? {
        guard live.phase == .anticipating, let began = live.began else { return live.phase }
        guard let probed, probed.began == began else { return .anticipating }
        if probed.isText { return nil }
        return holdClock.timeIntervalSince(began) >= Self.holdDuration ? .lifted : .anticipating
    }

    private var activeEdge: PopupGeometry.Edge? {
        if case .resize(let edge)? = live?.drag { return edge }
        return nil
    }

    /// Whether the finger of a move is on the close circle.
    private func isArmed(_ place: Place) -> Bool {
        guard let live, live.drag == .move, phase(of: live) == .lifted else { return false }
        return PopupGeometry.armsDismissTarget(
            from: live.touch.start, to: live.touch.location, minTravel: Self.holdSlop, in: place.screenArea, clearance: targetClearance)
    }

    private func makePlace(in size: CGSize, origin: CGPoint) -> Place {
        let area = CGRect(
            x: insets.leading, y: insets.top,
            width: max(0, size.width - insets.leading - insets.trailing),
            height: max(0, size.height - insets.top - insets.bottom))
        let standard = LookupPopupPlacement.defaultFrame(in: area, isLandscape: isLandscape)
        let base = PopupGeometry.clamped(
            LookupPopupPlacement.frame(fromJSON: storedFrame) ?? standard, minSize: standard.size, in: area)
        return Place(area: area, minSize: standard.size, base: base, screenArea: area.offsetBy(dx: origin.x, dy: origin.y))
    }

    /// The handle (a move) shows the pressed look from its touch-down and lifts past the slop; an edge resizes from its first point.
    private func gesture(_ drag: PopupGeometry.Drag, _ place: Place) -> AnyGesture<DragGesture.Value> {
        AnyGesture(
            DragGesture(minimumDistance: drag == .move ? 0 : 1, coordinateSpace: .global)
                .updating($live) { value, state, _ in
                    let touch = MovableTouch.tracking(state?.touch, start: value.startLocation, location: value.location)
                    state = Live(drag: drag, touch: touch, phase: drag != .move || touch.hasMoved ? .lifted : .pressed)
                }
                .onEnded { value in
                    let touch = MovableTouch(start: value.startLocation).moved(to: value.location)
                    if drag != .move || touch.hasMoved { finish(drag, touch, place) }
                }
        )
    }

    /// A 0.3 s hold on the body lifts the popup (T-041), timed on one drag from the touch-down, which also measures the
    /// move, so the popup follows the finger 1:1 from the press point. Everything lives in the one gesture state, which
    /// resets on every touch-up and cancel: a long press composed with drags left the popup lifted after a plain hold
    /// (sequenced, CI 46520719913) or after a hold and drag (simultaneous, CI 46528546176). The save is in `onChange(of: live)`.
    private func holdGesture(_ place: Place) -> AnyGesture<Void> {
        AnyGesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .updating($live) { value, state, _ in
                    let touch = MovableTouch.tracking(state?.touch, start: value.startLocation, location: value.location)
                    // The same clock as `holdClock` (Date.now), so the two always compare.
                    let now = Date.now
                    let began = state?.began ?? now
                    var phase: LookupPopupView.MovePhase? = state == nil ? .anticipating : state?.phase
                    // Straying before 0.3 s makes the touch a scroll: no cue for the rest of it. The lift itself
                    // waits for the web view's answer, so `phase(of:)` makes it.
                    if phase == .anticipating, now.timeIntervalSince(began) < Self.holdDuration,
                        hypot(touch.translation.width, touch.translation.height) >= Self.holdSlop
                    {
                        phase = nil
                    }
                    state = Live(drag: .move, touch: touch, phase: phase, began: began)
                }
                .map { _ in () }
        )
    }

    /// How long the body must be held to lift the popup.
    private static let holdDuration: TimeInterval = 0.3
    /// How far a finger may stray during the body hold before it counts as a scroll.
    private static let holdSlop: CGFloat = 10

    private func finish(_ drag: PopupGeometry.Drag, _ touch: MovableTouch, _ place: Place) {
        if drag == .move, PopupGeometry.armsDismissTarget(
            from: touch.start, to: touch.location, minTravel: Self.holdSlop, in: place.screenArea, clearance: targetClearance)
        {
            onClose()
            return
        }
        save(PopupGeometry.applied(drag, to: place.base, by: touch.translation, minSize: place.minSize, in: place.area))
    }

    private func save(_ frame: CGRect) {
        storedFrame = LookupPopupPlacement.json(for: frame)
    }

    /// "Dictionary". In UI tests it also holds the allowed area in screen coordinates, which the tests can't see otherwise.
    private func label(area: CGRect) -> String {
        #if DEBUG
        if LaunchFlags.isUITesting {
            return String(format: "Dictionary area %.1f %.1f %.1f %.1f", area.minX, area.minY, area.width, area.height)
        }
        #endif
        return "Dictionary"
    }
}

/// The circle that shows at the bottom of the area while the handle is dragged. Dropping the popup on it closes it; it fills
/// red and says "Release to close" while the finger is on it, and dragging back out disarms it. It never takes touches.
private struct LookupDismissTarget: View {
    static let width: CGFloat = 160
    static let height: CGFloat = PopupGeometry.dismissTargetDiameter + 30
    let armed: Bool
    let reduceMotion: Bool

    var body: some View {
        VStack(spacing: Spacing.xs) {
            Text("Release to close")
                .font(.deckCaption)
                .foregroundStyle(Theme.danger)
                .padding(.horizontal, Spacing.s)
                .padding(.vertical, Spacing.xs)
                .background(Theme.panel, in: Capsule())
                .opacity(armed ? 1 : 0)
            Image(systemName: "xmark")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(armed ? Color.white : Theme.ink)
                .frame(width: PopupGeometry.dismissTargetDiameter, height: PopupGeometry.dismissTargetDiameter)
                .background(armed ? Theme.danger : Theme.panel, in: Circle())
                .overlay(Circle().strokeBorder(Theme.ink.opacity(0.2)))
                .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
                .scaleEffect(armed && !reduceMotion ? 1.12 : 1)
        }
        .frame(width: Self.width, height: Self.height, alignment: .bottom)
        .animation(.easeOut(duration: 0.16), value: armed)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Drop here to close the dictionary")
        .accessibilityValue(armed ? "Release to close" : "")
        .accessibilityIdentifier("lookup.popup.dismissTarget")
    }
}

struct LookupResetGlyph: View {
    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "arrow.counterclockwise")
            Image(systemName: "doc.text.magnifyingglass")
        }
        .font(.system(size: 14, weight: .bold, design: .rounded))
        .accessibilityHidden(true)
    }
}
