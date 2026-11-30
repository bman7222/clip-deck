import SwiftUI
import UIKit


struct MoveTextGlyph: View {
    var body: some View {
        ZStack {
            Text("A")
                .font(.system(size: 14, weight: .bold, design: .rounded))
            arrow("arrow.up").offset(y: -11)
            arrow("arrow.down").offset(y: 11)
            arrow("arrow.left").offset(x: -11)
            arrow("arrow.right").offset(x: 11)
        }
        .frame(width: 30, height: 30)
        .accessibilityHidden(true)
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 7, weight: .heavy))
    }
}

/// The four arrows. `canStepUp` is false (and Up reads "Highest") when one more step can't visibly move the line;
/// `highestUp` is then where a Down tap from above it lands.
private struct MoveArrows: View {
    @Binding var stored: String
    var canStepUp = true
    var highestUp = SubtitleStyle.upRange.upperBound
    var limitedByCard = false

    var body: some View {
        let current = SubtitleStyle.decoded(from: stored)
        HStack(spacing: Spacing.m) {
            StyleIconButton(
                symbol: "arrow.left", id: "left", label: "Move subtitles left", value: current.horizontalSpoken,
                enabled: current.canMoveLeft, prefix: "moveText",
                action: { stored = SubtitleStyle.edited(stored) { _ = $0.stepRight(-1) } })
            StyleIconButton(
                symbol: "arrow.up", id: "up", label: "Move subtitles up",
                value: canStepUp ? current.verticalSpoken : "Highest",
                enabled: current.canMoveUp && canStepUp, prefix: "moveText",
                action: { stored = SubtitleStyle.edited(stored) { _ = $0.stepUp(1) } })
            StyleIconButton(
                symbol: "arrow.down", id: "down", label: "Move subtitles down", value: current.verticalSpoken,
                enabled: current.canMoveDown, prefix: "moveText",
                action: {
                    stored = SubtitleStyle.edited(stored) { next in
                        if limitedByCard {
                            next.up = SubtitlePlacement.upAfterDownWithCardOpen(
                                stored: next.up, highestReachable: highestUp)
                        } else {
                            _ = next.stepUp(-1)
                        }
                    }
                })
            StyleIconButton(
                symbol: "arrow.right", id: "right", label: "Move subtitles right", value: current.horizontalSpoken,
                enabled: current.canMoveRight, prefix: "moveText",
                action: { stored = SubtitleStyle.edited(stored) { _ = $0.stepRight(1) } })
        }
    }
}

struct MoveTextCard: View {
    let insets: EdgeInsets
    var canStepUp = true
    var highestUp = SubtitleStyle.upRange.upperBound
    let onDone: () -> Void

    @AppStorage(SubtitleStyle.storageKey) private var stored = ""

    var body: some View {
        let current = SubtitleStyle.decoded(from: stored)
        ViewThatFits(in: .horizontal) {
            row(current, showsValue: true)
            row(current, showsValue: false)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .padding(.top, insets.top)
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
        .background(Color.black.opacity(0.55))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("moveText.card")
    }

    private func row(_ current: SubtitleStyle, showsValue: Bool) -> some View {
        HStack(spacing: Spacing.m) {
            MoveArrows(stored: $stored, canStepUp: canStepUp, highestUp: highestUp, limitedByCard: true)
            if showsValue {
                Text(current.positionText)
                    .font(.deckCallout)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityIdentifier("moveText.value")
            }
            StyleIconButton(
                symbol: "arrow.counterclockwise", id: "reset", label: "Reset position",
                value: current.isPositionDefault ? "Already the default place" : "Changed",
                enabled: !current.isPositionDefault, prefix: "moveText",
                action: { stored = SubtitleStyle.edited(stored) { $0.resetPosition() } })
            StyleIconButton(
                symbol: "checkmark", id: "done", label: "Done", value: "", active: true, prefix: "moveText",
                action: onDone)
            // A checkmark symbol is reported as Selected; Done is never a selection.
            .accessibilityRemoveTraits(.isSelected)
        }
    }
}

struct MoveTextSheet: View {
    let clearance: SheetClearance?

    @AppStorage(SubtitleStyle.storageKey) private var stored = ""
    @Environment(\.dismiss) private var dismiss

    init(clearance: SheetClearance?) {
        self.clearance = clearance
    }

    var body: some View {
        let current = SubtitleStyle.decoded(from: stored)
        VStack(spacing: 0) {
            HStack(spacing: Spacing.s) {
                Text("Move subtitles")
                    .font(.deckTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("moveText.title")
                Spacer(minLength: Spacing.s)
                Button { dismiss() } label: { Image(systemName: "checkmark") }
                    .buttonStyle(DeckIconButtonStyle(isActive: true))
                    .accessibilityLabel("Done")
                    .accessibilityRemoveTraits(.isSelected)
                    .accessibilityIdentifier("moveText.done")
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.l)
            .padding(.bottom, Spacing.s)
            ScrollView {
                VStack(spacing: Spacing.m) {
                    MoveArrows(stored: $stored)
                    Text(current.positionText)
                        .font(.deckCallout)
                        .foregroundStyle(Theme.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .accessibilityIdentifier("moveText.value")
                    Button {
                        stored = SubtitleStyle.edited(stored) { $0.resetPosition() }
                    } label: {
                        Label("Reset position", systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(DeckPrimaryButtonStyle())
                    .disabled(current.isPositionDefault)
                    .accessibilityIdentifier("moveText.reset")
                }
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.s)
                .padding(.bottom, Spacing.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("moveText.sheet")
        .fittedFirstDetent(clearance: clearance)
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.panel)
    }
}

/// The Move-Text outline: the shared movable look (`MovableLook`, docs/DESIGN.md "Movable objects") around the line.
/// Drawn inside its own frame, so the element's frame is exactly 6 pt larger on every side.
struct MoveTextOutline: View {
    static let gap: CGFloat = 6

    /// A finger is on the outline, from the touch-down (before it moves).
    var pressed = false
    /// The finger has moved it, so the line is following.
    var lifted = false

    @AppStorage(SubtitleStyle.storageKey) private var stored = ""
    /// False for the first frame, so a soft haptic says the line can move when Move-Text opens.
    @State private var shown = false
    /// How many times the pressed look has shown. Only UI tests read it (`moveText.pressCount`): they can't query mid-gesture.
    @State private var pressCount = 0

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .padding(-Self.gap)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: shown) { _, isShown in isShown }
            .accessibilityElement()
            .accessibilityLabel("Subtitle position")
            .accessibilityValue(SubtitleStyle.decoded(from: stored).positionText)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: nudge(up: 1)
                case .decrement: nudge(up: -1)
                @unknown default: break
                }
            }
            .accessibilityAction(named: "Move left") { nudge(right: -1) }
            .accessibilityAction(named: "Move right") { nudge(right: 1) }
            .accessibilityIdentifier("moveText.outline")
            // The frame and the arrows are siblings of the outline element, so a test can see `moveText.arrows`; they have
            // no label, so VoiceOver skips them (it has the adjustable outline).
            .overlay {
                Color.clear
                    .movableLook(isPressed: pressed, isLifted: lifted, gripsIdentifier: "moveText.arrows")
                    .padding(-Self.gap)
            }
            .overlay(alignment: .topLeading) { testProbe }
            .onAppear { shown = true }
            .onChange(of: pressed) { _, isPressed in
                if isPressed { pressCount += 1 }
            }
    }

    /// UI tests only: the number of times the pressed look has shown.
    @ViewBuilder private var testProbe: some View {
        #if DEBUG
        if LaunchFlags.isUITesting {
            Color.clear.frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("\(pressCount)")
                .accessibilityIdentifier("moveText.pressCount")
        }
        #endif
    }

    private func nudge(up: Int = 0, right: Int = 0) {
        stored = SubtitleStyle.edited(stored) { next in
            _ = next.stepUp(up)
            _ = next.stepRight(right)
        }
    }
}
