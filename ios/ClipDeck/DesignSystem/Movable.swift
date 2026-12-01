import SwiftUI

/// One finger on a movable object, measured from the touch-down point, so the object follows the finger 1:1.
/// Build it from a `DragGesture(minimumDistance: 0)`, whose `startLocation` is the touch-down. A drag sequenced after a
/// hold starts where the hold ended and loses the movement made during the hold (the popup body move, main CI run #171).
nonisolated struct MovableTouch: Equatable, Sendable {
    /// Movement under this (points) is a press, not a move: a held finger jitters.
    static let slop: CGFloat = 3

    let start: CGPoint
    private(set) var translation: CGSize = .zero
    /// True once the finger has gone `slop` from the start; it stays true for the rest of the touch.
    private(set) var hasMoved = false

    /// Where the finger is now.
    var location: CGPoint { CGPoint(x: start.x + translation.width, y: start.y + translation.height) }

    init(start: CGPoint) {
        self.start = start
    }

    /// The touch after the finger reached `location`.
    func moved(to location: CGPoint) -> MovableTouch {
        var next = self
        next.translation = CGSize(width: location.x - start.x, height: location.y - start.y)
        next.hasMoved = hasMoved || hypot(next.translation.width, next.translation.height) >= Self.slop
        return next
    }

    /// For a drag gesture's `updating`: a new touch at its touch-down point, or the current one moved.
    static func tracking(_ touch: MovableTouch?, start: CGPoint, location: CGPoint) -> MovableTouch {
        (touch ?? MovableTouch(start: start)).moved(to: location)
    }
}

/// The look of anything the user can drag (docs/DESIGN.md "Movable objects"). The view it modifies is the object's frame.
/// - Idle: a 2 pt accent frame and four accent arrow grips just outside its edges: it can move.
/// - Pressed (`isPressed`, from the touch-down) or lifted (`isLifted`, once it moves): the grips push outward, the frame
///   goes to 3 pt with an accent tint, a light haptic; lifted, the frame and grips also grow 3 %.
/// - Settling: on release everything springs back, and a soft haptic marks the drop after a move.
/// Reduce Motion: nothing travels or scales; only the stroke, the tint and the grips' fade change.
/// Lifted, the object itself grows with its look (the Move-Text outline's object is a clear frame, so only the look shows it).
struct MovableLook: ViewModifier {
    let isPressed: Bool
    let isLifted: Bool
    var cornerRadius: CGFloat = Radius.chip
    /// False: nothing shows until the object is held, for an object with an idle look of its own (the dictionary popup).
    var showsIdle = true
    /// True: the grips sit inside the frame, for an object that can sit flush with the screen's edge (the dictionary popup).
    var gripsInside = false
    /// The grips' test identifier. They have no label, so VoiceOver skips them.
    let gripsIdentifier: String

    private static let gripSize: CGFloat = 22
    private static let gripGap: CGFloat = 4
    private static let push: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// False for the first frame, so the grips ease in when the object becomes movable.
    @State private var gripsIn = false

    private var held: Bool { isPressed || isLifted }

    /// Press: quick, with a little overshoot so small grips read it. Release: a softer spring, the follow-through.
    private var motion: Animation {
        if reduceMotion { return .easeOut(duration: 0.15) }
        return held ? .spring(duration: 0.18, bounce: 0.3) : .spring(duration: 0.35, bounce: 0.15)
    }

    func body(content: Content) -> some View {
        content
            .overlay { look }
            .scaleEffect(isLifted && !reduceMotion ? 1.03 : 1)
            .animation(motion, value: isLifted)
            .onAppear { gripsIn = true }
            .sensoryFeedback(trigger: held) { _, isHeld in isHeld ? SensoryFeedback.impact(weight: .light) : nil }
            .sensoryFeedback(trigger: isLifted) { was, now in was && !now ? SensoryFeedback.impact(flexibility: .soft) : nil }
    }

    private var look: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let rest = gripsInside ? -Spacing.s : Self.gripSize + Self.gripGap
        let reach = rest + (held && !reduceMotion ? Self.push : 0)
        return ZStack {
            shape.fill(Theme.accent.opacity(held ? 0.14 : 0))
            shape.strokeBorder(Theme.accent, lineWidth: 2)
            // A crossfade to the thicker stroke: a line width doesn't animate.
            shape.strokeBorder(Theme.accent, lineWidth: 3).opacity(held ? 1 : 0)
            // Built only while they can show: a faded-out grip view stays in the accessibility tree, so a held look that
            // had already gone still read as there (T-047 CI #194-#196).
            if showsIdle || held {
                grips(reach: reach).transition(.opacity)
            }
        }
        .opacity(showsIdle || held ? 1 : 0)
        .animation(motion, value: held)
        .animation(motion, value: isLifted)
        .allowsHitTesting(false)
    }

    private func grips(reach: CGFloat) -> some View {
        Color.clear
            .overlay(alignment: .top) { grip("arrow.up").offset(y: -reach) }
            .overlay(alignment: .bottom) { grip("arrow.down").offset(y: reach) }
            .overlay(alignment: .leading) { grip("arrow.left").offset(x: -reach) }
            .overlay(alignment: .trailing) { grip("arrow.right").offset(x: reach) }
            .opacity(gripsIn ? 1 : 0)
            .scaleEffect(gripsIn || reduceMotion ? 1 : 0.85)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.2), value: gripsIn)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier(gripsIdentifier)
    }

    /// An accent disc, so the arrow reads on bright and dark video alike; layered faint shadows lift it off the frame.
    private func grip(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .heavy))
            .foregroundStyle(Color.white)
            .frame(width: Self.gripSize, height: Self.gripSize)
            .background(Theme.accent, in: Circle())
            .overlay { Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1) }
            .shadow(color: Color.black.opacity(0.18), radius: 1, y: 0.5)
            .shadow(color: Color.black.opacity(0.14), radius: 3, y: 1.5)
            .shadow(color: Color.black.opacity(0.10), radius: 8, y: 4)
    }
}

extension View {
    /// The shared movable look around this view's frame (see `MovableLook`).
    func movableLook(
        isPressed: Bool, isLifted: Bool, cornerRadius: CGFloat = Radius.chip, showsIdle: Bool = true, gripsInside: Bool = false,
        gripsIdentifier: String
    ) -> some View {
        modifier(MovableLook(
            isPressed: isPressed, isLifted: isLifted, cornerRadius: cornerRadius, showsIdle: showsIdle, gripsInside: gripsInside,
            gripsIdentifier: gripsIdentifier))
    }
}
