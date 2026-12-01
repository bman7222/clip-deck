import SwiftUI
import UIKit

/// A glossy rounded-square tile, like an app icon on the 3DS home menu.
struct DeckTile: View {
    let glyph: String
    let hue: Color
    var size: CGFloat = 96

    var body: some View {
        let radius = Radius.tile * size / 96
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(hue.gradient)
            .overlay(alignment: .top) {
                // The one bit of gloss in the app: a soft highlight across the top of each tile.
                RoundedRectangle(cornerRadius: radius - 3, style: .continuous)
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)], startPoint: .top, endPoint: .center))
                    .padding(3)
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.08), lineWidth: 1)
            }
            .overlay {
                Text(glyph)
                    .font(.system(size: size * 0.46, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.18), radius: 2, y: 2)
                    .minimumScaleFactor(0.5)
                    .padding(size * 0.12)
            }
            .frame(width: size, height: size)
            .layeredShadow(hue, strength: 2.5)
            .accessibilityHidden(true)
    }

    /// First character of a name, for the tile's big glyph.
    static func glyph(for name: String) -> String {
        name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?"
    }
}

/// Large filled action (e.g. Make a Card, Sync).
struct DeckPrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, tint: tint)
    }

    private struct StyledLabel: View {
        let configuration: Configuration
        let tint: Color
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
            configuration.label
            .font(.deckHeadline)
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
            .frame(minHeight: 48)
            .background { shape.fill(tint).layeredShadow(tint, strength: isEnabled ? 2 : 0) }
            .overlay { DeckSurfaceEdge(shape: shape, isPressed: configuration.isPressed) }
            .saturation(isEnabled ? 1 : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.2), value: configuration.isPressed)
        }
    }
}

/// Small square icon button on a panel (player controls, toolbar).
struct DeckIconButtonStyle: ButtonStyle {
    var isActive = false
    /// A destructive action (delete): the glyph is Danger red.
    var isDestructive = false
    /// The style menus' stronger press (T-048): a deeper shrink, a colour wash and a springy release. Off for every other icon button.
    var strongPress = false

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, isActive: isActive, isDestructive: isDestructive, strongPress: strongPress)
    }

    /// A View so it can read the environment: a disabled button is dimmed to 0.45 (like `DeckPrimaryButtonStyle`),
    /// and the press-scale is skipped under Reduce Motion.
    private struct StyledLabel: View {
        let configuration: Configuration
        let isActive: Bool
        let isDestructive: Bool
        let strongPress: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let pressed = configuration.isPressed
            configuration.label
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(isActive ? .white : (isDestructive ? Theme.danger : Theme.ink))
                .frame(width: 44, height: 44)
                .deckChip(isActive: isActive, isPressed: pressed)
                .overlay {
                    if strongPress {
                        // The fill change: an aqua wash on an idle chip, a darker aqua on an active one.
                        RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
                            .fill(isActive ? Color.black.opacity(0.2) : Theme.accent.opacity(0.35))
                            .opacity(pressed ? 1 : 0)
                            .allowsHitTesting(false)
                    }
                }
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(pressed && !reduceMotion ? (strongPress ? 0.84 : 0.92) : 1)
                // Quick in, a small spring out; under Reduce Motion the colour snaps and nothing moves.
                .animation(
                    reduceMotion ? nil : (strongPress && !pressed ? .spring(duration: 0.32, bounce: 0.4) : .spring(duration: 0.2)),
                    value: pressed)
        }
    }
}

/// A press for a view that draws its own surface (the show tiles, episode rows): a shrink plus a top highlight.
/// The press-scale is skipped under Reduce Motion. A wide row uses a smaller `scale` (a 0.96 shrink would pull its
/// edges in by about 7 pt) and a `wash`, because a white highlight alone is invisible on a light row.
struct DeckPressStyle: ButtonStyle {
    var radius: CGFloat = Radius.control
    var scale: CGFloat = 0.96
    var wash: Double = 0

    func makeBody(configuration: Configuration) -> some View {
        Pressed(configuration: configuration, radius: radius, scale: scale, wash: wash)
    }

    private struct Pressed: View {
        let configuration: Configuration
        let radius: CGFloat
        let scale: CGFloat
        let wash: Double
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            configuration.label
                .background { shape.fill(Theme.ink.opacity(configuration.isPressed ? wash : 0)) }
                .overlay {
                    shape
                        .fill(LinearGradient(colors: [.white.opacity(configuration.isPressed ? 0.28 : 0), .white.opacity(0)], startPoint: .top, endPoint: .center))
                        .allowsHitTesting(false)
                }
                .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
                .animation(reduceMotion ? nil : .spring(duration: 0.2), value: configuration.isPressed)
        }
    }
}

/// The edge of a control's surface: a translucent border, plus a top highlight while pressed.
struct DeckSurfaceEdge<S: InsettableShape>: View {
    let shape: S
    var isPressed = false
    var border: Color = Theme.hairline

    var body: some View {
        shape
            .fill(LinearGradient(colors: [.white.opacity(isPressed ? 0.28 : 0), .white.opacity(0)], startPoint: .top, endPoint: .center))
            .overlay { shape.strokeBorder(border, lineWidth: 1) }
            .allowsHitTesting(false)
    }
}

extension View {
    /// The 44 pt icon control's surface: aqua when active, otherwise the idle control fill, with its edge.
    func deckChip(isActive: Bool = false, isPressed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
        return background(isActive ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Theme.controlFill), in: shape)
            .overlay { DeckSurfaceEdge(shape: shape, isPressed: isPressed) }
    }
}

/// Count bubble for "cards waiting to sync".
struct PendingBadge: View {
    let count: Int

    var body: some View {
        Text(count > 99 ? "99+" : "\(count)")
            .font(.deckCaption.monospacedDigit())
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 6)
            .frame(minWidth: 20, minHeight: 20)
            .background(Theme.pending, in: Capsule())
    }
}

/// Inline message for a problem the user can fix.
struct ErrorBanner: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    /// With an action, the message and the button are separate VoiceOver elements (inside one group that keeps the
    /// caller's identifier), so the button can be activated. Without one, the banner is a single element.
    private var hasAction: Bool { actionTitle != nil && action != nil }

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.danger)
                .accessibilityHidden(hasAction)
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(message)
                    .font(.deckCallout)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let actionTitle, let action {
                    Button(actionTitle, action: action)
                        .font(.deckHeadline)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.m)
        .background(Theme.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .accessibilityElement(children: hasAction ? .contain : .combine)
    }
}

/// Short confirmation shown at the bottom of a screen.
struct Toast: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.deckCallout)
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
            .background(Theme.ink.opacity(0.92), in: Capsule())
            .padding(.bottom, Spacing.xl)
            .accessibilityIdentifier("toast")
    }
}

/// Read-only text the user can select, so iOS "Look Up" (the built-in dictionary) works on it.
struct SelectableText: UIViewRepresentable {
    var text: String
    var textStyle: UIFont.TextStyle = .title3
    var weight: UIFont.Weight = .bold
    var color: UIColor = .label
    var outlined = false
    /// Percent of the point size; 0 draws no outline.
    var outlineWidth: CGFloat = 3
    var outlineColor: UIColor = .black
    var alignment: NSTextAlignment = .center
    /// A ready-made font (the subtitle style's). When nil the system font at `textStyle` and `weight` is used.
    var font: UIFont?
    /// When true the view is only as wide as its text (up to the proposed width), so its frame is the frame
    /// of the visible text. Otherwise it takes the whole proposed width.
    var hugsWidth = false
    /// Set on the UITextView itself so UI tests can find it.
    var identifier: String?
    var highlight: NSRange?
    var lookup: SelectableTextLookup?
    /// Called on a tap with no lookup and no selection to clear, so a line over the video never swallows the video's tap.
    var onPlainTap: (() -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // Last: the text view adds its own double-tap only once it is selectable, and the single tap must wait for it.
        context.coordinator.installTap(on: view)
        return view
    }

    private func attributedString() -> NSAttributedString {
        let resolvedFont: UIFont
        if let font {
            resolvedFont = font
        } else {
            let base = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: textStyle).pointSize, weight: weight)
            resolvedFont = UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        var attributes: [NSAttributedString.Key: Any] = [
            .font: resolvedFont,
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ]
        if outlined, outlineWidth > 0 {
            // Negative stroke width = fill and stroke, so subtitles stay readable on any frame.
            attributes[.strokeColor] = outlineColor
            attributes[.strokeWidth] = -outlineWidth
        }
        return NSAttributedString(string: text, attributes: attributes)
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.lookup = lookup
        coordinator.onPlainTap = onPlainTap
        coordinator.tap?.isEnabled = lookup != nil || onPlainTap != nil
        // Setting the text drops a selection and closes the edit menu, so it is set only when the text or its style
        // changed; the highlight is changed in place.
        let attributed = attributedString()
        coordinator.isApplying = true
        if coordinator.applied?.isEqual(to: attributed) != true {
            let selection = view.selectedRange
            let sameText = view.text == attributed.string
            coordinator.applied = attributed
            coordinator.highlighted = nil
            view.attributedText = attributed
            if sameText, selection.length > 0 { view.selectedRange = selection }
        }
        if coordinator.highlighted != highlight {
            let storage = view.textStorage
            storage.removeAttribute(.backgroundColor, range: NSRange(location: 0, length: storage.length))
            if let highlight, highlight.location >= 0, NSMaxRange(highlight) <= storage.length {
                storage.addAttribute(.backgroundColor, value: UIColor(Theme.accent).withAlphaComponent(0.35), range: highlight)
            }
            coordinator.highlighted = highlight
        }
        coordinator.isApplying = false
        // Only an outlined line unclips: its stroke reaches at most half the width (percent of the point size) past the glyph box
        // and would be flattened at the edges. Plain text (the card editor's Sentence field) keeps clipping, so it never draws over a neighbour.
        view.clipsToBounds = !(outlined && outlineWidth > 0)
        view.accessibilityIdentifier = identifier
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var lookup: SelectableTextLookup?
        var onPlainTap: (() -> Void)?
        var applied: NSAttributedString?
        var highlighted: NSRange?
        /// True while `updateUIView` sets the text, so the selection changes it causes aren't lookups.
        var isApplying = false
        private(set) var tap: UITapGestureRecognizer?

        func installTap(on view: UITextView) {
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
            recognizer.isEnabled = false
            view.addGestureRecognizer(recognizer)
            for other in view.gestureRecognizers ?? [] where (other as? UITapGestureRecognizer)?.numberOfTapsRequired == 2 {
                recognizer.require(toFail: other)
            }
            tap = recognizer
        }

        @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
            guard let lookup else {
                // A tap that only clears a selection must not also show or hide the controls.
                if let view = recognizer.view as? UITextView, view.selectedRange.length == 0 { onPlainTap?() }
                return
            }
            guard let view = recognizer.view as? UITextView,
                  let offset = Self.characterOffset(at: recognizer.location(in: view), in: view),
                  let index = LookupText.index(utf16Offset: offset, in: view.text)
            else { return }
            view.selectedTextRange = nil
            lookup.onTap(index)
        }

        func textViewDidChangeSelection(_ view: UITextView) {
            guard !isApplying, let lookup, let selected = LookupText.selectedText(in: view.text, range: view.selectedRange) else { return }
            lookup.onSelect(selected)
        }

        /// `closestPosition` snaps to the nearest gap between characters, so a point in the previous character's box tapped that one.
        private static func characterOffset(at point: CGPoint, in view: UITextView) -> Int? {
            guard let gap = view.closestPosition(to: point) else { return nil }
            let offset = view.offset(from: view.beginningOfDocument, to: gap)
            guard offset > 0, let before = view.position(from: gap, offset: -1),
                  let previous = view.textRange(from: before, to: gap)
            else { return offset }
            return view.firstRect(for: previous).contains(point) ? offset - 1 : offset
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let proposed = proposal.width ?? 320
        var width = proposed
        if hugsWidth {
            // The widest line at the proposed width. Asking again at that width gives the same lines, so the
            // size is stable when SwiftUI proposes it back.
            let used = attributedString().boundingRect(
                with: CGSize(width: proposed, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                context: nil
            )
            width = min(proposed, ceil(used.width) + 1)
        }
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: fitted.height)
    }
}
