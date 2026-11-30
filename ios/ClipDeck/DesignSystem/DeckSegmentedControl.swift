import SwiftUI

/// A two-or-more way switch (the Library's Shows / Subtitles). It is as wide as its labels plus padding, never edge to
/// edge. The selected pill slides to the tapped segment with a spring (a quick ease under Reduce Motion). Radii are
/// concentric: track `Radius.control` = pill `Radius.chip` + the track's 4 pt padding. A segment is 36 pt tall inside
/// that padding, so the control is 44 pt; at an accessibility text size the segments stack so no label truncates.
struct DeckSegmentedControl<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let title: String
        /// Accessibility identifier of this segment's button.
        let id: String
    }

    @Binding var selection: Value
    let options: [Option]

    @Namespace private var pillSpace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let track = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(options) { segment($0) }
        }
        .padding(Spacing.xs)
        .background(Theme.controlFill, in: track)
        .overlay { DeckSurfaceEdge(shape: track) }
        .accessibilityElement(children: .contain)
    }

    private func segment(_ option: Option) -> some View {
        let selected = option.value == selection
        return Button {
            guard !selected else { return }
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.15)) {
                selection = option.value
            }
        } label: {
            Text(option.title)
                .font(.system(.callout, design: .rounded, weight: .semibold))
                .foregroundStyle(selected ? Color.white : Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.l)
                .frame(minHeight: 36)
                .frame(maxWidth: typeSize.isAccessibilitySize ? CGFloat.infinity : nil)
                .background {
                    if selected { pill.matchedGeometryEffect(id: "pill", in: pillSpace) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(DeckPressStyle(radius: Radius.chip, wash: 0.06))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(option.id)
    }

    private var pill: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
        return shape
            .fill(Theme.accent)
            .overlay { DeckSurfaceEdge(shape: shape) }
            .layeredShadow(Theme.accent, strength: 0.6)
    }
}
