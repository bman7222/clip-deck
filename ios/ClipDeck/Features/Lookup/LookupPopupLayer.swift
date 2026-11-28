import SwiftUI

/// Places the dictionary popup inside its area: the remembered frame for this orientation (JSON in `storedFrame`, empty
/// for the default place), clamped to the area every time it is drawn, so a smaller area (the side panel opening) pulls
/// it in without forgetting where the user left it. The handle moves it and the edge zones resize it, live; a finished
/// drag writes `storedFrame`.
struct LookupPopupLayer: View {
    let state: LookupPopupState
    /// How far the area is inset from this view's edges (the whole view in portrait, the video column in landscape).
    let insets: EdgeInsets
    let isLandscape: Bool
    @Binding var storedFrame: String
    let onClose: () -> Void
    var onUseForCard: (() -> Void)?

    /// The drag in progress. A GestureState, so a cancelled drag puts the popup back and only a finished one is saved.
    @GestureState private var live: Live? = nil

    private struct Live: Equatable {
        var drag: PopupGeometry.Drag
        var translation: CGSize
    }

    private struct Place {
        let area: CGRect
        let minSize: CGSize
        let base: CGRect
    }

    var body: some View {
        GeometryReader { proxy in
            let place = makePlace(in: proxy.size)
            let frame = live.map {
                PopupGeometry.applied($0.drag, to: place.base, by: $0.translation, minSize: place.minSize, in: place.area)
            } ?? place.base
            let global = proxy.frame(in: .global)
            LookupPopupView(
                state: state, label: label(area: place.area.offsetBy(dx: global.minX, dy: global.minY)), onClose: onClose,
                onUseForCard: onUseForCard,
                mover: LookupPopupView.Mover(
                    gesture: { gesture($0, place) },
                    nudge: { save(PopupGeometry.moved(place.base, by: $0, minSize: place.minSize, in: place.area)) })
            )
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
        }
    }

    private func makePlace(in size: CGSize) -> Place {
        let area = CGRect(
            x: insets.leading, y: insets.top,
            width: max(0, size.width - insets.leading - insets.trailing),
            height: max(0, size.height - insets.top - insets.bottom))
        let standard = LookupPopupPlacement.defaultFrame(in: area, isLandscape: isLandscape)
        let base = PopupGeometry.clamped(
            LookupPopupPlacement.frame(fromJSON: storedFrame) ?? standard, minSize: standard.size, in: area)
        return Place(area: area, minSize: standard.size, base: base)
    }

    private func gesture(_ drag: PopupGeometry.Drag, _ place: Place) -> AnyGesture<DragGesture.Value> {
        AnyGesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .updating($live) { value, state, _ in state = Live(drag: drag, translation: value.translation) }
                .onEnded { value in
                    save(PopupGeometry.applied(drag, to: place.base, by: value.translation, minSize: place.minSize, in: place.area))
                }
        )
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

/// The reset button's glyph: a reset arrow beside a document.
struct LookupResetGlyph: View {
    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "arrow.counterclockwise")
            Image(systemName: "doc.text")
        }
        .font(.system(size: 14, weight: .bold, design: .rounded))
        .accessibilityHidden(true)
    }
}
