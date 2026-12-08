import SwiftUI
import WebKit

/// What the popup shows.
enum LookupPopupState: Equatable {
    case loading
    case entries(LookupResult)
    case noEntries(String)
    case noDictionaries
    case failed(String)

    /// An exact lookup of `text` in the installed dictionaries. Offline: the engine reads only the local store.
    static func resolve(exact text: String, with dictionaries: DictionaryManagerModel) async -> LookupPopupState {
        await resolve(with: dictionaries, missing: text) { try await $0.lookup(exact: text) }
    }

    static func resolve(scan text: String, at index: String.Index, with dictionaries: DictionaryManagerModel) async -> LookupPopupState {
        await resolve(with: dictionaries, missing: String(text[index])) { try await $0.scan(text: text, at: index) }
    }

    private static func resolve(
        with dictionaries: DictionaryManagerModel, missing: String, query: (LookupEngine) async throws -> LookupResult?
    ) async -> LookupPopupState {
        await dictionaries.reload()
        guard let engine = dictionaries.makeEngine() else {
            return .failed(dictionaries.errorMessage ?? "The dictionaries couldn't be opened.")
        }
        if dictionaries.dictionaries.isEmpty { return .noDictionaries }
        do {
            return try await query(engine).map(LookupPopupState.entries) ?? .noEntries(missing)
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

/// The dictionary popup over the player: a native top row (the move handle, Use for a card when a handler is given,
/// and ✕) over one scrolling web view that shows every entry. Where it sits and its size are the host's job
/// (`LookupPopupLayer`); with a `mover` the handle and the four 16 pt edge zones drag it, and a "Hold empty space to move" footer says so.
struct LookupPopupView: View {
    let state: LookupPopupState
    /// The spoken name of the popup.
    var label = "Dictionary"
    let onClose: () -> Void
    var onUseForCard: (() -> Void)?
    var mover: Mover?
    /// Where a move is, nil when idle. The held look is the shared movable look (docs/DESIGN.md "Movable objects").
    var move: MovePhase?
    /// The edge being resized, which lights its grip.
    var activeEdge: PopupGeometry.Edge?
    /// Lets the host ask the web view whether a touch is on text (T-060).
    var textProbe: LookupTextProbe?

    nonisolated enum MovePhase: Equatable {
        /// A body hold still counting down to the lift: the anticipation cue (a slight shrink, the border turning accent).
        case anticipating
        /// The finger is down on the handle and hasn't moved yet: the pressed look.
        case pressed
        /// The popup follows the finger.
        case lifted
    }

    struct Mover {
        let gesture: (PopupGeometry.Drag) -> AnyGesture<DragGesture.Value>
        /// Press and hold on blank space, then drag: moves the popup (T-041). A hold on text selects it instead (T-060).
        /// The edge zones sit above it and win.
        let hold: AnyGesture<Void>
        /// VoiceOver's Make larger / Make smaller: the right and bottom edges by this much.
        let grow: (CGSize) -> Void
        let nudge: (CGSize) -> Void
        /// Closes the popup without a drag: VoiceOver's "Close dictionary" action on the handle.
        let dismiss: () -> Void
    }

    private static let edgeZoneSize: CGFloat = 16

    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How many times the move indicator has shown. Only UI tests read it (`lookup.popup.moveCount`): they can't query mid-gesture.
    @State private var indicatorCount = 0

    private var held: Bool { move == .pressed || move == .lifted }

    /// The hold counts down in linear time, the lift springs like the movable look, and a scroll or release lets go fast.
    private var holdMotion: Animation {
        switch move {
        case .anticipating?: .linear(duration: 0.3)
        case .lifted?: reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.18, bounce: 0.3)
        default: .easeOut(duration: 0.15)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.s) {
                if let mover { moveHandle(mover) }
                Spacer(minLength: 0)
                if let onUseForCard, case .entries = state {
                    Button("Use for a card", action: onUseForCard)
                        .font(.deckCallout)
                        .foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("lookup.popup.useForCard")
                }
                Button(action: onClose) { Image(systemName: "xmark") }
                    .buttonStyle(DeckIconButtonStyle())
                    .accessibilityLabel("Close dictionary")
                    .accessibilityIdentifier("lookup.popup.close")
            }
            .padding([.top, .horizontal], Spacing.xs)
            // Under the buttons, so the top zone takes only the touches the row's buttons leave.
            .background(alignment: .top) { edgeZone(.top) }
            // Behind the edge zone and the buttons: the row's empty space is body too.
            .background { holdArea }
            holdable(VStack(spacing: 0) {
                content
                if mover != nil { moveHint }
            })
            .overlay { edgeZones }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { panel }
        .overlay { grips }
        .overlay {
            let shape = RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
            ZStack {
                shape.strokeBorder(Theme.inkSoft.opacity(0.3), lineWidth: 1)
                // The anticipation cue's border; once held, the movable look's own frame covers it.
                shape.strokeBorder(Theme.accent, lineWidth: 2).opacity(move == .anticipating ? 1 : 0)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .topLeading) { testProbe }
        // Anticipation: the popup gives a little before it lifts (time passing, so linear over the 0.3 s hold).
        .scaleEffect(move == .anticipating && !reduceMotion ? 0.97 : 1)
        .animation(holdMotion, value: move)
        .movableLook(
            isPressed: held, isLifted: move == .lifted, cornerRadius: Radius.panel, showsIdle: false, gripsInside: true,
            gripsIdentifier: "lookup.popup.moveIndicator")
        .onChange(of: held) { if held { indicatorCount += 1 } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityIdentifier("lookup.popup")
        .accessibilityValue(spokenValue)
    }

    /// A long press on the body lifts and moves the popup unless it is on the web view's text, which it selects (T-060).
    @ViewBuilder private func holdable(_ content: some View) -> some View {
        if let mover { content.simultaneousGesture(mover.hold) } else { content }
    }

    @ViewBuilder private var holdArea: some View {
        if let mover { Color.clear.contentShape(Rectangle()).gesture(mover.hold) }
    }

    /// The card with three faint layered shadows. On the shape only, so the web view is never drawn offscreen for a shadow.
    private var panel: some View {
        RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
            .fill(Theme.panel)
            .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
            .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
            .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
    }

    /// Always shown while the popup can move (Brent, 2026-11-30). It sits under the definition, so it never covers it, and
    /// above the bottom edge's 16 pt resize zone, so holding the hint moves the popup. VoiceOver uses the handle's actions instead.
    private var moveHint: some View {
        Label("Hold empty space to move", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
            .font(.deckCaption)
            .foregroundStyle(Theme.inkSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Self.edgeZoneSize)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hold empty space to move")
            .accessibilityIdentifier("lookup.popup.moveHint")
            .accessibilityHidden(!Self.exposesProbes)
    }

    /// A short capsule centred on each draggable edge, 6 pt in, so the border says "grab here". The one being resized
    /// lengthens and turns accent. They sit under the edge zones and never take touches; they go while the popup moves.
    @ViewBuilder private var grips: some View {
        if mover != nil {
            ZStack {
                grip(.left).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                grip(.right).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                grip(.top).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                grip(.bottom).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .padding(6)
            .opacity(held ? 0 : 1)
            .animation(.easeOut(duration: 0.16), value: activeEdge)
            .allowsHitTesting(false)
            .accessibilityHidden(!Self.exposesProbes)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("lookup.popup.grips")
        }
    }

    private func grip(_ edge: PopupGeometry.Edge) -> some View {
        let active = activeEdge == edge
        let sideways = edge == .left || edge == .right
        let long: CGFloat = active ? 48 : 32
        let thick: CGFloat = active ? 5 : 4
        return Capsule()
            .fill(active ? Theme.accent : Theme.ink.opacity(0.25))
            .frame(width: sideways ? thick : long, height: sideways ? long : thick)
    }

    /// UI tests only: the number of times the move indicator has shown.
    @ViewBuilder private var testProbe: some View {
        #if DEBUG
        if LaunchFlags.isUITesting {
            Color.clear.frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityLabel("\(indicatorCount)")
                .accessibilityIdentifier("lookup.popup.moveCount")
        }
        #endif
    }

    private static var exposesProbes: Bool {
        #if DEBUG
        LaunchFlags.isUITesting
        #else
        false
        #endif
    }

    private func moveHandle(_ mover: Mover) -> some View {
        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.ink)
            .frame(width: 44, height: 44)
            .background(held ? Theme.accent.opacity(0.25) : Theme.shell, in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
            // A press is a shrink: the handle gives under the finger, then the popup lifts once it moves.
            .scaleEffect(move == .pressed && !reduceMotion ? 0.92 : 1)
            .contentShape(Rectangle())
            .gesture(mover.gesture(.move))
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Move dictionary")
            .accessibilityIdentifier("lookup.popup.move")
            .accessibilityAction(named: "Move up") { mover.nudge(CGSize(width: 0, height: -40)) }
            .accessibilityAction(named: "Move down") { mover.nudge(CGSize(width: 0, height: 40)) }
            .accessibilityAction(named: "Move left") { mover.nudge(CGSize(width: -40, height: 0)) }
            .accessibilityAction(named: "Move right") { mover.nudge(CGSize(width: 40, height: 0)) }
            .accessibilityAction(named: "Make larger") { mover.grow(CGSize(width: 40, height: 40)) }
            .accessibilityAction(named: "Make smaller") { mover.grow(CGSize(width: -40, height: -40)) }
            .accessibilityAction(named: "Close dictionary", mover.dismiss)
    }

    private var edgeZones: some View {
        ZStack {
            edgeZone(.left).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            edgeZone(.right).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            edgeZone(.bottom).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }

    @ViewBuilder private func edgeZone(_ edge: PopupGeometry.Edge) -> some View {
        if let mover {
            let sideways = edge == .left || edge == .right
            Color.clear
                .frame(width: sideways ? Self.edgeZoneSize : nil, height: sideways ? nil : Self.edgeZoneSize)
                .contentShape(Rectangle())
                .gesture(mover.gesture(.resize(edge)))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .entries(let result):
            // It doesn't scroll while the popup is lifted, so the text stays put under the finger that moves it.
            LookupWebView(html: LookupPage.html(result, palette: palette), scrolls: move != .lifted, probe: textProbe)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Radius.panel, bottomTrailingRadius: Radius.panel))
                // Fade, don't cut: the text fades out where it meets the hint, which says there is more to scroll.
                .mask {
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Spacing.m)
                    }
                }
        case .noEntries(let text):
            message("No entries for \(text)", detail: nil)
        case .noDictionaries:
            message("No dictionaries yet", detail: "Add one with the Dictionaries button in the Library.")
        case .failed(let reason):
            message("The lookup failed", detail: reason)
        }
    }

    private func message(_ title: String, detail: String?) -> some View {
        VStack(spacing: Spacing.xs) {
            Text(title)
                .font(.deckHeadline)
                .foregroundStyle(Theme.ink)
                .lineLimit(3)
                .accessibilityIdentifier("lookup.popup.message")
            if let detail {
                Text(detail)
                    .font(.deckCaption)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(4)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.m)
        .padding(.bottom, Spacing.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var spokenValue: String {
        switch state {
        case .loading: "Looking up"
        case .entries(let result): LookupPage.summary(result) ?? ""
        case .noEntries(let text): "No entries for \(text)"
        case .noDictionaries: "No dictionaries yet"
        case .failed(let reason): reason
        }
    }

    private var palette: LookupPage.Palette {
        func hex(_ color: Color) -> String {
            let resolved = color.resolve(in: environment)
            func byte(_ value: Float) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }
            return String(format: "#%02X%02X%02X", byte(resolved.red), byte(resolved.green), byte(resolved.blue))
        }
        return LookupPage.Palette(ink: hex(Theme.ink), inkSoft: hex(Theme.inkSoft), accent: hex(Theme.accent), shell: hex(Theme.shell))
    }
}

/// The popup body: one WKWebView with no way out. Page JavaScript is off (the app's own text-hit script runs in an isolated world, `LookupTextProbe`), the data store keeps nothing, the page's
/// Content-Security-Policy allows inline styles only, and every navigation but the first inline load (about:blank) is cancelled.
struct LookupWebView: UIViewRepresentable {
    let html: String
    var scrolls = true
    var probe: LookupTextProbe?

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.tintColor = UIColor(Theme.accent)
        view.accessibilityIdentifier = "lookup.popup.web"
        probe?.web = view
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        view.scrollView.isScrollEnabled = scrolls
        guard context.coordinator.loaded != html else { return }
        context.coordinator.loaded = html
        view.loadHTMLString(html, baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loaded = ""

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            navigationAction.request.url?.absoluteString == "about:blank" ? .allow : .cancel
        }
    }
}
