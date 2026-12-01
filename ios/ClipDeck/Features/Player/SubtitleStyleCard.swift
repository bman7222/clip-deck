import SwiftUI
import UIKit

/// The landscape subtitle style menu: a card docked to the bottom of the video column, in place of the bottom bar
/// while it is open. It holds the font, bold and size controls of the portrait sheet, icon only (the values are
/// spoken), and writes the same saved style, so every tap shows on the line above it at once. The position has its
/// own menu (`MoveTextCard`).
///
/// It has the bars' look (`Color.black.opacity(0.55)`; the player puts it in the `.dark` colour scheme) and only
/// Theme colours: idle Shell and Ink, on or selected Accent with white. The layout comes from `ViewThatFits`: one
/// row of 13, otherwise rows of 7 and 6, otherwise rows of 5, 4 and 4.
struct SubtitleStyleCard: View {
    /// The bars' insets (safe area, and the handle clearance while the panel is open), so the card stays inside the
    /// video column and the safe area exactly like the bottom bar.
    let insets: EdgeInsets
    let onMoreFonts: () -> Void
    let onDone: () -> Void

    /// The same saved value the player reads, so every change shows on the line at once.
    @AppStorage(SubtitleStyle.storageKey) private var stored = ""

    private enum Control: Hashable {
        case sans, rounded, serif, more, bold
        case sizeDown, sizeUp
        case weightMore, reset, done
    }

    /// The second page's pieces: Back and Done, the three steppers and the outline colour swatches.
    private enum Piece: Hashable {
        case back, weight, outline, swatches, background, done
    }

    private static let oneRow: [[Control]] = [
        [.sans, .rounded, .serif, .more, .bold, .sizeDown, .sizeUp, .weightMore, .reset, .done],
    ]
    private static let twoRows: [[Control]] = [
        [.sans, .rounded, .serif, .more, .bold],
        [.sizeDown, .sizeUp, .weightMore, .reset, .done],
    ]

    private static let pageOneRow: [[Piece]] = [[.back, .weight, .outline, .swatches, .background, .done]]
    private static let pageTwoRows: [[Piece]] = [[.back, .weight, .background, .done], [.outline, .swatches]]
    private static let pageThreeRows: [[Piece]] = [[.weight, .background], [.outline, .swatches], [.back, .done]]
    private static let pageFourRows: [[Piece]] = [[.weight, .background], [.outline], [.swatches], [.back, .done]]

    private enum Page { case style, more }

    /// The card is torn down when it closes, so it always reopens on the first page.
    @State private var page = Page.style
    /// The direction of the last stepper tap, so the value's digits roll the way the number moved.
    @State private var lastStep = 1
    /// The outline swatch ring slides between swatches.
    @Namespace private var ringSpace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var style: SubtitleStyle { SubtitleStyle.decoded(from: stored) }

    /// A page grows from the bottom, near the "more" button, while fading in, or only fades under Reduce Motion.
    private var pageTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .scale(scale: 0.94, anchor: UnitPoint(x: 0.6, y: 1)).combined(with: .opacity)
    }

    var body: some View {
        let current = style
        ZStack(alignment: .bottom) {
            switch page {
            case .style:
                ViewThatFits(in: .horizontal) {
                    rows(Self.oneRow) { control($0, current) }
                    rows(Self.twoRows) { control($0, current) }
                }
                .transition(pageTransition)
            case .more:
                ViewThatFits(in: .horizontal) {
                    rows(Self.pageOneRow) { piece($0, current) }
                    rows(Self.pageTwoRows) { piece($0, current) }
                    rows(Self.pageThreeRows) { piece($0, current) }
                    rows(Self.pageFourRows) { piece($0, current) }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: stored)
                .transition(pageTransition)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.1), value: page)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .padding(.bottom, insets.bottom)
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
        .background(Color.black.opacity(0.55))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("subtitleStyle.card")
    }

    private func rows<Item: Hashable, Content: View>(
        _ layout: [[Item]], @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        VStack(spacing: Spacing.s) {
            ForEach(layout.indices, id: \.self) { index in
                HStack(spacing: Spacing.s) {
                    ForEach(layout[index], id: \.self) { item in
                        content(item)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func piece(_ item: Piece, _ current: SubtitleStyle) -> some View {
        switch item {
        case .back:
            StyleIconButton(
                symbol: "chevron.left", id: "card.back", label: "Back", value: "", action: { page = .style }
            )
        case .weight:
            stepper(
                "Weight", id: "weight", valueText: current.weight.title, spoken: current.weight.title,
                labels: ("Lighter text", "Heavier text"), enabled: (current.canWeightDown, current.canWeightUp)
            ) { _ = $0.stepWeight($1) }
        case .outline:
            stepper(
                "Outline", id: "outline", valueText: current.outlineText, spoken: current.outlineSpoken,
                labels: ("Thinner outline", "Thicker outline"), enabled: (current.canOutlineDown, current.canOutlineUp)
            ) { _ = $0.stepOutline($1) }
        case .swatches:
            HStack(spacing: 0) {
                ForEach(SubtitleOutlineColor.allCases, id: \.self) { color in
                    OutlineSwatchButton(
                        color: color, selected: current.outlineColor == color, enabled: current.outlineWidth > 0,
                        ringSpace: ringSpace
                    ) { update { $0.outlineColor = color } }
                }
            }
        case .background:
            stepper(
                "Background", id: "background", valueText: current.backgroundText, spoken: current.backgroundSpoken,
                labels: ("Lighter background", "Darker background"),
                enabled: (current.canBackgroundDown, current.canBackgroundUp)
            ) { _ = $0.stepBackground($1) }
        case .done:
            doneButton
        }
    }

    /// Minus, the value under its name (so each pair of arrows says what it changes), plus. The value shows as text
    /// and every change shows on the line above at once.
    private func stepper(
        _ title: String, id: String, valueText: String, spoken: String, labels: (down: String, up: String),
        enabled: (down: Bool, up: Bool), step: @escaping (inout SubtitleStyle, Int) -> Void
    ) -> some View {
        HStack(spacing: Spacing.xs) {
            StyleIconButton(
                symbol: "minus", id: "\(id)Down", label: labels.down, value: spoken, enabled: enabled.down,
                haptic: .decrease, action: { lastStep = -1; update { step(&$0, -1) } }
            )
            VStack(spacing: 0) {
                Text(title)
                    .font(.deckCaption)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityHidden(true)
                StyleValueText(text: valueText, id: id, countsDown: lastStep < 0)
                    .lineLimit(1)
            }
            .frame(minWidth: 72)
            StyleIconButton(
                symbol: "plus", id: "\(id)Up", label: labels.up, value: spoken, enabled: enabled.up,
                haptic: .increase, action: { lastStep = 1; update { step(&$0, 1) } }
            )
        }
    }

    private var doneButton: some View {
        StyleIconButton(symbol: "checkmark", id: "done", label: "Done", value: "", active: true, action: onDone)
            // The checkmark symbol was reported as Selected in the portrait sheet; Done is never a selection.
            .accessibilityRemoveTraits(.isSelected)
    }

    @ViewBuilder
    private func control(_ item: Control, _ current: SubtitleStyle) -> some View {
        switch item {
        case .sans: presetChip(.sans, current)
        case .rounded: presetChip(.rounded, current)
        case .serif: presetChip(.serif, current)
        case .more:
            let pickedName = current.pickedFamilyName
            StyleIconButton(
                symbol: "ellipsis.circle", id: "font.more", label: "More fonts", value: pickedName ?? "None",
                active: pickedName != nil, action: onMoreFonts
            )
            .accessibilityAddTraits(pickedName != nil ? .isSelected : [])
        case .bold:
            StyleIconButton(
                symbol: "bold", id: "bold", label: "Bold", value: current.boldSpoken, active: current.bold,
                action: { update { $0.bold.toggle() } }
            )
        case .sizeDown:
            StyleIconButton(
                symbol: "textformat.size.smaller", id: "sizeDown", label: "Smaller text", value: current.sizeSpoken,
                enabled: current.canSizeDown, action: { update { _ = $0.stepSize(-1) } }
            )
        case .sizeUp:
            StyleIconButton(
                symbol: "textformat.size.larger", id: "sizeUp", label: "Larger text", value: current.sizeSpoken,
                enabled: current.canSizeUp, action: { update { _ = $0.stepSize(1) } }
            )
        case .weightMore:
            StyleIconButton(
                symbol: "slider.horizontal.3", id: "card.more", label: "Weight and outline", value: "",
                action: { page = .more }
            )
        case .reset:
            StyleIconButton(
                symbol: "arrow.counterclockwise", id: "reset", label: "Reset to default",
                value: current.isFontDefault ? "Already the default" : "Changed",
                enabled: !current.isFontDefault, action: { update { $0.resetFont() } }
            )
        case .done:
            doneButton
        }
    }

    /// One preset chip: "Aあ" drawn in that font and the current weight, so both scripts can be judged.
    private func presetChip(_ font: SubtitleFont, _ current: SubtitleStyle) -> some View {
        let selected = current.pickedFontName == nil && current.font == font
        let sample = SubtitleStyle(font: font, weight: current.weight).uiFont(pointSize: 18)
        return Button {
            update {
                $0.font = font
                $0.pickedFontName = nil
            }
        } label: {
            Text("Aあ")
                .font(Font(sample as CTFont))
                .lineLimit(1)
        }
        .buttonStyle(DeckIconButtonStyle(isActive: selected))
        .accessibilityLabel("\(font.title) font")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("subtitleStyle.font.\(font.rawValue)")
    }

    /// Applies a change to the saved style. The mutators clamp, so a change never leaves the allowed ranges.
    private func update(_ change: (inout SubtitleStyle) -> Void) {
        stored = SubtitleStyle.edited(stored, change)
    }
}
