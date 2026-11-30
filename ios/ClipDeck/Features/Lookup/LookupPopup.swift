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
/// (`LookupPopupLayer`); with a `mover` the handle and the four 16 pt edge zones drag it.
struct LookupPopupView: View {
    let state: LookupPopupState
    /// The spoken name of the popup.
    var label = "Dictionary"
    let onClose: () -> Void
    var onUseForCard: (() -> Void)?
    var mover: Mover?
    /// True while the popup is being moved (by the handle or a long press on the body): the Move-Text look, a blue border and arrows.
    var isMoving = false
    /// The edge being resized, which lights its grip.
    var activeEdge: PopupGeometry.Edge?

    struct Mover {
        let gesture: (PopupGeometry.Drag) -> AnyGesture<DragGesture.Value>
        /// Press and hold on the body, then drag: moves the popup (T-041). The edge zones sit above it and win.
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
            holdable(content).overlay { edgeZones }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Radius.panel, style: .continuous))
        .overlay { grips }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                .strokeBorder(isMoving ? Theme.accent : Theme.inkSoft.opacity(0.3), lineWidth: isMoving ? (reduceMotion ? 3 : 2) : 1)
                .allowsHitTesting(false)
        }
        .overlay { if isMoving { moveArrows } }
        .overlay(alignment: .topLeading) { testProbe }
        .shadow(color: .black.opacity(0.25), radius: 8, y: 2)
        .scaleEffect(isMoving && !reduceMotion ? 1.02 : 1)
        .animation(.easeOut(duration: 0.18), value: isMoving)
        .onChange(of: isMoving) { if isMoving { indicatorCount += 1 } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityIdentifier("lookup.popup")
        .accessibilityValue(spokenValue)
    }

    /// A long press on the body (not the web view's text, which is not selectable here) lifts and moves the popup.
    @ViewBuilder private func holdable(_ content: some View) -> some View {
        if let mover { content.simultaneousGesture(mover.hold) } else { content }
    }

    /// The Move-Text arrows, one on each edge's middle and inside the border so a popup at the screen's edge still shows them.
    private var moveArrows: some View {
        Color.clear
            .overlay(alignment: .top) { arrow("arrow.up") }
            .overlay(alignment: .bottom) { arrow("arrow.down") }
            .overlay(alignment: .leading) { arrow("arrow.left") }
            .overlay(alignment: .trailing) { arrow("arrow.right") }
            .padding(Spacing.s)
            .allowsHitTesting(false)
            .transition(.opacity)
            .accessibilityHidden(!Self.exposesProbes)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("lookup.popup.moveIndicator")
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 12, weight: .heavy))
            .foregroundStyle(Theme.accent)
            .frame(width: 24, height: 24)
            .background(Theme.panel.opacity(0.9), in: Circle())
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
            .opacity(isMoving ? 0 : 1)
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
            .background(isMoving ? Theme.accent.opacity(0.25) : Theme.shell, in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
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
            LookupWebView(html: LookupPage.html(result, palette: palette))
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Radius.panel, bottomTrailingRadius: Radius.panel))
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

/// The popup body: one WKWebView with no way out. JavaScript is off, the data store keeps nothing, the page's
/// Content-Security-Policy allows inline styles only, and every navigation but the first inline load (about:blank) is cancelled.
struct LookupWebView: UIViewRepresentable {
    let html: String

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
        view.accessibilityIdentifier = "lookup.popup.web"
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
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
