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

    /// The drag in progress. A GestureState, so a cancelled drag puts the popup back and only a finished one is saved.
    @GestureState private var live: Live? = nil
    /// Set when the body hold reaches 0.3 s, cleared when that touch ends or is cancelled. The gesture state can't say
    /// it: the long press has ended by then, and a drag sequenced after it never ends when the finger lifts without
    /// moving, which left the popup lifted after a plain hold (T-047 round 2, CI 46520719913).
    @State private var bodyLifted = false

    private struct Live: Equatable {
        var drag: PopupGeometry.Drag
        /// The finger, measured from its touch-down, so the popup follows it 1:1 (`MovableTouch`).
        var touch: MovableTouch
        /// A resize is always `.lifted`; a handle move is `.pressed` then `.lifted`; a body hold is `.anticipating` (lifted
        /// by `bodyLifted`), or nil once the finger strayed before the lift, which makes the touch a scroll.
        var phase: LookupPopupView.MovePhase?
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
                activeEdge: activeEdge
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
            // Every end of a touch, a cancelled one too, returns a body hold to idle.
            .onChange(of: live == nil) { if live == nil { bodyLifted = false } }
        }
    }

    private func phase(of live: Live) -> LookupPopupView.MovePhase? {
        live.phase == .anticipating && bodyLifted ? .lifted : live.phase
    }

    private var activeEdge: PopupGeometry.Edge? {
        if case .resize(let edge)? = live?.drag { return edge }
        return nil
    }

    /// Whether the finger of a move is on the close circle.
    private func isArmed(_ place: Place) -> Bool {
        guard let live, live.drag == .move, phase(of: live) == .lifted else { return false }
        return PopupGeometry.isOverDismissTarget(live.touch.location, in: place.screenArea, clearance: targetClearance)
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

    /// A long press on the body lifts the popup (T-041); the move itself is measured from the touch-down by a drag that
    /// runs alongside, so the popup follows the finger 1:1 from the press point (a drag sequenced after the hold starts
    /// where the hold ended, which lost 7.7 of 40 pt on CI, main run #171). The long press only sets `bodyLifted`.
    private func holdGesture(_ place: Place) -> AnyGesture<Void> {
        AnyGesture(
            LongPressGesture(minimumDuration: 0.3, maximumDistance: Self.holdSlop)
                .onEnded { _ in bodyLifted = true }
                .simultaneously(with: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                .updating($live) { value, state, _ in
                    guard let finger = value.second else { return }
                    let touch = MovableTouch.tracking(state?.touch, start: finger.startLocation, location: finger.location)
                    // Straying before the lift makes the touch a scroll: no cue for the rest of it.
                    let scrolled = state != nil && state?.phase == nil
                    let strays = !bodyLifted && hypot(touch.translation.width, touch.translation.height) >= Self.holdSlop
                    state = Live(drag: .move, touch: touch, phase: scrolled || strays ? nil : .anticipating)
                }
                .onEnded { value in
                    let lifted = bodyLifted
                    bodyLifted = false
                    guard lifted, let finger = value.second else { return }
                    finish(.move, MovableTouch(start: finger.startLocation).moved(to: finger.location), place)
                }
                .map { _ in () }
        )
    }

    /// How far a finger may stray during the body hold before it counts as a scroll (LongPressGesture's default).
    private static let holdSlop: CGFloat = 10

    private func finish(_ drag: PopupGeometry.Drag, _ touch: MovableTouch, _ place: Place) {
        if drag == .move, PopupGeometry.isOverDismissTarget(touch.location, in: place.screenArea, clearance: targetClearance) {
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
