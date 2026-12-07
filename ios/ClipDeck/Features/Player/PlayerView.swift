import SwiftData
import SwiftUI
import UIKit

/// Episode player. Portrait is laid out like a 3DS: video is the "top screen", and the controls
/// plus the subtitle list form the "bottom screen". In landscape the list is a side panel (a quarter of the screen).
struct PlayerView: View {
    @Bindable var episode: Episode
    @Environment(\.modelContext) private var context
    @Environment(SettingsStore.self) private var settings
    @Environment(DictionaryManagerModel.self) private var dictionaries

    @State private var model: PlayerModel?
    @State private var subtitleProblem: String?
    @State private var showSidePanel = false
    @State private var showOffset = false
    @State private var showSubtitlePicker = false
    /// The portrait subtitle style sheet. Landscape has its own card (`styleMenuOpen`).
    @State private var showStyleSheet = false
    /// The landscape subtitle style card, shown in place of the bottom bar. Plain state, not a Menu: gestures on a
    /// Menu don't fire on iOS 26. It is part of `keepsControlsUp`.
    @State private var styleMenuOpen = false
    /// The system font picker opened from the card. A presented state SwiftUI clears itself, so it can hold the
    /// controls up, and the card stays open under it.
    @State private var showCardFontPicker = false
    @State private var showMoveTextSheet = false
    @State private var moveTextCardOpen = false
    /// True when opening the Move-Text menu paused a playing video, so closing it resumes only then. A rotation clears it.
    @State private var moveTextPausedIt = false
    @State private var moveCardHeight: CGFloat = 60
    /// The card's measured height, so the line can be pushed above it like it is above the bottom bar.
    @State private var styleCardHeight: CGFloat = 100
    /// The measured video and subtitle line sizes, so the landscape card knows when Up can't move the line.
    @State private var subtitleVideoSize: CGSize = .zero
    @State private var subtitleLineSize: CGSize = .zero
    /// The bottom of the portrait video in global coordinates, so the style sheet's first detent can stay under it.
    @State private var videoMaxY: CGFloat = 0
    @State private var lookupSession = LookupSession()
    /// Where the user left the popup, per orientation (JSON; empty is the default place). ↺📄 empties the current one.
    @AppStorage(LookupPopupPlacement.portraitKey) private var popupFramePortrait = ""
    @AppStorage(LookupPopupPlacement.landscapeKey) private var popupFrameLandscape = ""
    /// Lookup Mode (the 📄🔍 toggle), one setting for the portrait row, the landscape bar and the side panel.
    @AppStorage(LookupMode.key) private var lookupMode = false
    @State private var lookupPause = LookupPauseRules()
    @State private var miningRange: ClipRange?
    @State private var miningError: String?
    @State private var draft: CardDraft?
    @State private var toast: String?
    @State private var isLandscape = false
    @State private var controlsVisible = false
    /// The portrait playback overlay (the landscape one follows `controlsVisible`). Starts hidden; a tap on the
    /// video shows or hides it, and a real pause shows it.
    @State private var portraitOverlayVisible = false
    @State private var hideTask: Task<Void, Never>?
    @State private var topBarHeight: CGFloat = 60
    @State private var bottomBarHeight: CGFloat = 100
    /// Landscape subtitles dialog. A presented state SwiftUI clears itself, so it can hold the controls up.
    @State private var subtitleDialogOpen = false
    /// The panel width the user chose, as a fraction of the usable width (screen width minus both insets).
    @AppStorage("player.panelFraction") private var storedPanelFraction: Double = Double(PlayerView.panelFraction)
    /// The handle drag in progress (where it started and its horizontal translation). A GestureState resets
    /// itself when the gesture ends or is cancelled, so a cancelled drag can't leave the panel or the auto-hide stuck.
    @GestureState private var panelDrag: PanelDrag? = nil
    /// The finger on the Move-Text outline, from its touch-down (so the pressed look shows before any movement); nil when
    /// idle. A GestureState, so a cancelled drag puts the line back and only a finished one writes the style.
    @GestureState private var lineTouch: MovableTouch? = nil
    /// The one direction latch for a handle drag: where the drag started, and whether its first event was
    /// mostly horizontal (a resize). Decided once, in `onChanged`. The live resize (`liveResizeX`) and the
    /// save in `onEnded` both read it, so a drag that resizes live is always saved and one that doesn't never moves the panel.
    @State private var panelDragOrigin: CGPoint?
    @State private var panelDragResizes = false
    /// The saved subtitle style (JSON). A string AppStorage, so a later menu that writes it updates the line live.
    @AppStorage(SubtitleStyle.storageKey) private var storedSubtitleStyle = ""
    @Environment(\.dismiss) private var dismiss
    /// Read so a text size change redraws the line (its font is built from the current Dynamic Type size).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverOn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private let store = FileStore.live

    /// Default share of the usable width the landscape subtitle panel takes.
    private static let panelFraction: CGFloat = 0.25
    /// The panel can be dragged up to this share of the usable width.
    private static let panelMaxFraction: CGFloat = 0.5
    /// The handle's 44 pt touch area reaches this far over the video, so the bars keep this much trailing
    /// padding while the panel is open and the toggle and Make a Card stay clear of it.
    private static let panelHandleClearance: CGFloat = 32
    /// The panel is never narrower than this many points.
    private static let panelMinWidth: CGFloat = 180
    /// The least height the landscape popup's area keeps between the top bar and the line (a 44 pt row plus a little entry).
    private static let popupMinRoom: CGFloat = 120

    var body: some View {
        Group {
            if let model {
                GeometryReader { geometry in
                    if geometry.size.width > geometry.size.height {
                        landscape(model, size: geometry.size, insets: geometry.safeAreaInsets)
                    } else {
                        portrait(model)
                    }
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(isLandscape ? Color.black : Theme.shell)
        .background {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size, initial: true) { _, size in
                    let landscape = size.width > size.height
                    guard landscape != isLandscape else { return }
                    isLandscape = landscape
                    // Entering or leaving landscape always starts with the controls hidden.
                    controlsVisible = false
                    portraitOverlayVisible = false
                    subtitleDialogOpen = false
                    moveTextPausedIt = false
                    showMoveTextSheet = false
                    moveTextCardOpen = false
                    showStyleSheet = false
                    styleMenuOpen = false
                    showCardFontPicker = false
                    hideTask?.cancel()
                }
            }
        }
        .navigationTitle(episode.title)
        .navigationBarTitleDisplayMode(.inline)
        // The sheet leaves the video and the bar usable, so the back button is hidden while it is open
        // (otherwise the player could be popped with the sheet still presented).
        .navigationBarBackButtonHidden(showStyleSheet || showMoveTextSheet)
        .toolbarBackground(Theme.shell, for: .navigationBar)
        .toolbar(isLandscape ? .hidden : .automatic, for: .navigationBar)
        .statusBarHidden(isLandscape && !controlsShown)
        .persistentSystemOverlays(isLandscape ? .hidden : .automatic)
        .onChange(of: model?.isPlaying) { wasPlaying, playing in
            if wasPlaying == true, playing == false { savePosition() }
            // Pausing (or a finished clip) brings the controls (and the portrait overlay) back; playing starts the countdown.
            // Only a real pause counts (true -> false). The model appearing paused (nil -> false) does not, so
            // landscape always starts with the controls hidden, also when the player opens already in landscape.
            // A pause the lookup made keeps the controls away, so they don't cover the popup.
            if wasPlaying == true, playing == false, !lookupPause.pausedByLookup {
                if isLandscape { controlsVisible = true } else { portraitOverlayVisible = true }
            }
            // Playback the user starts closes the popup; the recording playback of Make a Card doesn't.
            if wasPlaying == false, playing == true, lookupSession.popup != nil, miningRange == nil { closeLookup(resuming: false) }
            restartHideTimer()
        }
        .background { if let model { PositionCheckpoint(model: model, episode: episode, save: { savePosition() }) } }
        // Backgrounding never fires onDisappear, and iOS may kill the app there (or the user swipes it away).
        .onChange(of: scenePhase) { _, phase in if phase != .active { savePosition() } }
        .onChange(of: model?.currentCueIndex) { lookupSession.highlight = nil }
        .onChange(of: lookupMode) { if !lookupMode { lookupSession.highlight = nil } }
        .onChange(of: keepsControlsUp) { restartHideTimer() }
        .onChange(of: moveTextOpen) { wasOpen, isOpen in
            guard wasOpen, !isOpen else { return }
            if moveTextPausedIt { model?.play() }
            moveTextPausedIt = false
            restartHideTimer()
        }
        .onAppear(perform: setUp)
        .onDisappear {
            savePosition()
            model?.tearDown()
        }
        .sheet(isPresented: $showOffset) {
            if let model { OffsetSheet(model: model, onChange: { episode.offsetMs = $0 }) }
        }
        .sheet(isPresented: $showStyleSheet) {
            SubtitleStyleSheet(clearance: styleSheetClearance)
        }
        .sheet(isPresented: $showMoveTextSheet) {
            MoveTextSheet(clearance: styleSheetClearance)
        }
        .sheet(isPresented: $showCardFontPicker) {
            SystemFontPicker(
                onPick: { name in
                    var next = SubtitleStyle.decoded(from: storedSubtitleStyle)
                    if next.pickFont(name) { storedSubtitleStyle = next.clamped().json }
                    showCardFontPicker = false
                },
                onCancel: { showCardFontPicker = false }
            )
            .accessibilityIdentifier("subtitleStyle.fontPicker")
        }
        .sheet(isPresented: $showSubtitlePicker, onDismiss: reloadSubtitles) {
            SubtitlePickerSheet(episode: episode)
        }
        .sheet(item: $draft) { draft in
            if let model {
                CardEditorView(
                    draft: draft,
                    videoURL: store.absoluteURL(episode.videoPath),
                    track: model.track,
                    offsetMs: model.offsetMs,
                    videoDurationMs: model.durationMs,
                    onSaved: { waiting in
                        toast = waiting == 1 ? "Card saved. 1 card waiting to sync." : "Card saved. \(waiting) cards waiting to sync."
                    }
                )
            }
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Toast(message: toast)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task {
                        try? await Task.sleep(for: .seconds(2.5))
                        withAnimation { self.toast = nil }
                    }
            }
        }
        .animation(.spring(duration: 0.3), value: toast)
    }

    // MARK: Layouts

    private func portrait(_ model: PlayerModel) -> some View {
        VStack(spacing: 0) {
            // The overlay gives way to the style sheet (as it does to the landscape card) and returns when it closes.
            videoScreen(
                model, showsOverlay: overlayShown && !showStyleSheet && !showMoveTextSheet,
                showsMoveOutline: showMoveTextSheet, onTap: togglePortraitOverlay)
                .aspectRatio(16 / 9, contentMode: .fit)
                .background {
                    GeometryReader { proxy in
                        Color.clear.onChange(of: proxy.frame(in: .global).maxY, initial: true) { _, value in
                            videoMaxY = value
                        }
                    }
                }
            VStack(spacing: 0) {
                controls(model)
                    .padding(Spacing.m)
                Divider()
                if let subtitleProblem {
                    ErrorBanner(message: subtitleProblem, actionTitle: "Choose subtitles") { showSubtitlePicker = true }
                        .padding(Spacing.m)
                }
                CuePanel(model: model)
            }
            .background(Theme.panel, in: UnevenRoundedRectangle(topLeadingRadius: Radius.panel, topTrailingRadius: Radius.panel, style: .continuous))
            .padding(.top, Spacing.s)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The whole safe area, so the popup can be dragged over the video and the controls too (T-040).
        .overlay { lookupPopupLayer(insets: EdgeInsets(), isLandscape: false) }
    }

    /// The dictionary popup inside `insets` of the host, at the place and size remembered for this orientation. Landscape
    /// draws it from `videoScreen`, under the centre overlay and the bars; portrait covers the whole safe area, controls included.
    @ViewBuilder
    private func lookupPopupLayer(insets: EdgeInsets, isLandscape: Bool, targetClearance: CGFloat = 0) -> some View {
        if let lookup = lookupSession.popup {
            LookupPopupLayer(
                state: lookup, insets: insets, isLandscape: isLandscape, targetClearance: targetClearance,
                storedFrame: isLandscape ? $popupFrameLandscape : $popupFramePortrait,
                onClose: { closeLookup(resuming: true) },
                onUseForCard: useForCardAction(for: lookup))
        }
    }

    /// Use for a card: Make a Card for the current line, with Word and Definition from the entry shown now. Nil unless the
    /// popup shows an entry; ignored while a card is already being recorded.
    private func useForCardAction(for state: LookupPopupState) -> (() -> Void)? {
        guard case .entries(let result) = state, let model else { return nil }
        return {
            guard miningRange == nil else { return }
            Task { await makeCard(model, from: result) }
        }
    }

    /// Where the portrait video ends, so the style sheet's first detent can stay under it (the sheet measures itself
    /// and corrects the detent). Nil before the video is measured, which makes the sheet `.large` only (landscape
    /// uses the card, not the sheet).
    private var styleSheetClearance: SheetClearance? {
        guard !isLandscape, videoMaxY > 0 else { return nil }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        guard let windowHeight = scene?.keyWindow?.bounds.height ?? scene?.screen.bounds.height,
              windowHeight > videoMaxY
        else { return nil }
        return SheetClearance(windowHeight: windowHeight, videoMaxY: videoMaxY)
    }

    private func landscape(_ model: PlayerModel, size: CGSize, insets: EdgeInsets) -> some View {
        let shown = controlsShown
        // Work in full-screen widths: the whole layout ignores the safe area and the bars and the panel
        // pad their own content by the insets, so 75 % / 25 % is of the real screen width.
        // Panel content = max(25 % of the usable width, 180 pt); the trailing inset is added on top as padding.
        let totalWidth = size.width + insets.leading + insets.trailing
        let usableWidth = size.width
        let baseFraction = clampedPanelFraction(CGFloat(storedPanelFraction), usable: usableWidth)
        let fraction = liveResizeX.map { draggedPanelFraction(base: baseFraction, translation: $0, usable: usableWidth) }
            ?? baseFraction
        let panelWidth = showSidePanel ? max(usableWidth * fraction, Self.panelMinWidth) + insets.trailing : 0
        let videoWidth = totalWidth - panelWidth
        let barInsets = EdgeInsets(
            top: insets.top, leading: insets.leading,
            bottom: insets.bottom, trailing: showSidePanel ? Self.panelHandleClearance : insets.trailing
        )
        let lineMargins = SubtitleMargins(
            top: Spacing.s + insets.top, leading: Spacing.l + barInsets.leading,
            bottom: Spacing.m + insets.bottom, trailing: Spacing.l + barInsets.trailing)
        // `up` counts from the video's bottom as when the card is closed: bottom obstruction 0.
        let moveCard = moveTextCardOpen
        let lineTopObstruction: CGFloat = shown ? (moveCard ? moveCardHeight : topBarHeight) + Spacing.s : 0
        let lineBottomObstruction: CGFloat = shown && !moveCard
            ? (styleMenuOpen ? styleCardHeight : bottomBarHeight) + Spacing.s : 0
        // With the Move-Text card the line (or its sample) is always drawn, so its measured size is always current.
        let measuredLine: CGSize = (model.currentCue == nil && !moveCard) ? .zero : subtitleLineSize
        let cardCanStepUp = SubtitlePlacement.canStepUpWithCardOpen(
            videoSize: subtitleVideoSize, margins: lineMargins,
            topObstruction: lineTopObstruction, bottomObstruction: lineBottomObstruction,
            lineSize: measuredLine,
            style: SubtitleStyle.decoded(from: storedSubtitleStyle),
            stepsFromObstruction: !moveCard)
        let cardHighestUp = SubtitlePlacement.highestReachableUp(
            videoSize: subtitleVideoSize, margins: lineMargins,
            topObstruction: lineTopObstruction, bottomObstruction: lineBottomObstruction,
            lineSize: measuredLine, stepsFromObstruction: !moveCard)
        // The top bar draws over the area's top, so while it shows the area starts below it (the popup glides down, T-039).
        let popupTop = shown ? max(insets.top, moveCard ? moveCardHeight : topBarHeight) : insets.top
        // While the bars show the line sits between them, and pushed below the top bar the popup would cover it (CI run #158):
        // the area then ends just above the line, so the popup shrinks to fit and every word stays tappable. A line placed
        // so high that too little room is left keeps the full area.
        let lineTop: CGFloat? = shown && !moveCard && model.currentCue != nil
            ? SubtitlePlacement.frame(
                videoSize: subtitleVideoSize, margins: lineMargins,
                topObstruction: lineTopObstruction, bottomObstruction: lineBottomObstruction,
                lineSize: subtitleLineSize, style: SubtitleStyle.decoded(from: storedSubtitleStyle),
                stepsFromObstruction: styleMenuOpen,
                avoid: styleMenuOpen ? nil : SubtitlePlacement.overlayBand(videoSize: subtitleVideoSize)).minY
            : nil
        let popupBottomAboveLine: CGFloat? = lineTop.flatMap { top -> CGFloat? in
            top - Spacing.s - popupTop >= Self.popupMinRoom ? top - Spacing.s : nil
        }
        return HStack(spacing: 0) {
            videoScreen(
                model,
                showsOverlay: shown && !styleMenuOpen && !moveCard,
                subtitleMargins: lineMargins,
                subtitleTopObstruction: lineTopObstruction,
                subtitleBottomObstruction: lineBottomObstruction,
                subtitleStepsFromCard: shown && styleMenuOpen,
                showsMoveOutline: moveCard,
                badgeTopPadding: shown ? topBarHeight + Spacing.s : insets.top,
                edgeInsets: EdgeInsets(top: 0, leading: barInsets.leading, bottom: 0, trailing: barInsets.trailing),
                popupInsets: EdgeInsets(
                    top: popupTop, leading: barInsets.leading,
                    bottom: popupBottomAboveLine.map { max(insets.bottom, subtitleVideoSize.height - $0) } ?? insets.bottom,
                    trailing: barInsets.trailing),
                // The bars draw over the popup's area, so the close circle sits above the bottom bar while it shows
                // (an area that ends above the line is already clear of it).
                popupTargetClearance: popupBottomAboveLine == nil ? max(0, lineBottomObstruction - insets.bottom) : 0,
                onTap: toggleControls
            )
            .frame(width: videoWidth)
            // The bars lie over the fixed-width video and take its width as a hard limit, so they can never
            // widen or re-centre the video column. If a bar still can't fit, it keeps its leading edge (the back
            // button stays inside the safe area) and is clipped on the trailing side.
            .overlay(alignment: .leading) {
                // Rendered only while shown, so the accessibility tree matches the screen.
                if shown {
                    VStack(alignment: .leading, spacing: 0) {
                        if moveCard {
                            MoveTextCard(
                                insets: barInsets, canStepUp: cardCanStepUp, highestUp: cardHighestUp,
                                onDone: closeMoveText
                            )
                            .measuredHeight($moveCardHeight)
                            .transition(moveCardTransition)
                        } else {
                            topBar(insets: barInsets)
                                .measuredHeight($topBarHeight)
                        }
                        Spacer(minLength: 0)
                        // The style card replaces the bottom bar while it is open; the top bar stays.
                        if moveCard {
                            EmptyView()
                        } else if styleMenuOpen {
                            SubtitleStyleCard(
                                insets: barInsets,
                                onMoreFonts: { showCardFontPicker = true },
                                onDone: closeStyleMenu
                            )
                            .measuredHeight($styleCardHeight)
                            .transition(styleCardTransition)
                        } else {
                            bottomBar(model, insets: barInsets)
                                .measuredHeight($bottomBarHeight)
                                .transition(.opacity)
                        }
                    }
                    .animation(.easeOut(duration: 0.25), value: styleMenuOpen)
                    .animation(.easeOut(duration: 0.25), value: moveCard)
                    .frame(width: videoWidth, alignment: .leading)
                    .clipped()
                    .environment(\.colorScheme, .dark)
                    .transition(.opacity)
                }
            }
            .clipped()
            .animation(.easeOut(duration: 0.2), value: shown)
            if showSidePanel {
                sidePanel(model, width: panelWidth, insets: insets)
                    .overlay(alignment: .leading) { panelHandle(usable: usableWidth, fraction: fraction) }
                    .transition(.move(edge: .trailing))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .clipped()
        .ignoresSafeArea()
        .animation(.spring(duration: 0.3), value: showSidePanel)
        // Landscape uses a dialog, not a Menu: gestures on a Menu don't fire on iOS 26, so an open Menu
        // can't be tracked and the auto-hide would tear it down. The dialog's binding clears on any dismissal.
        .confirmationDialog("Subtitles", isPresented: $subtitleDialogOpen, titleVisibility: .hidden) {
            Button("Load different subtitles") { showSubtitlePicker = true }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// A handle drag in progress: where it started and how far it has moved sideways.
    private struct PanelDrag: Equatable {
        var start: CGPoint
        var x: CGFloat
    }

    /// The live translation of the handle drag, only while the latch judged that drag a resize.
    private var liveResizeX: CGFloat? {
        guard let drag = panelDrag, panelDragResizes, panelDragOrigin == drag.start else { return nil }
        return drag.x
    }

    /// Keeps a panel fraction between 180 pt and 50 % of the usable width.
    private func clampedPanelFraction(_ value: CGFloat, usable: CGFloat) -> CGFloat {
        guard usable > 0 else { return Self.panelFraction }
        let lower = min(Self.panelMinWidth / usable, Self.panelMaxFraction)
        return min(max(value, lower), Self.panelMaxFraction)
    }

    /// Dragging left widens the panel: content width = start width - translation.
    private func draggedPanelFraction(base: CGFloat, translation: CGFloat, usable: CGFloat) -> CGFloat {
        guard usable > 0 else { return Self.panelFraction }
        return clampedPanelFraction((base * usable - translation) / usable, usable: usable)
    }

    private func resetPanelWidth() {
        withAnimation(.spring(duration: 0.3)) { storedPanelFraction = Double(Self.panelFraction) }
        restartHideTimer()
    }

    /// Drag handle on the divider: a grip with a 44 pt wide touch area that sits mostly over the video
    /// (only 12 pt overlap the panel, which is the cue rows' own padding).
    /// It has its own DragGesture (gestures on bars don't fire on iOS 26), so the video's tap and the cue
    /// list's scrolling are untouched. Double-tap resets; VoiceOver gets an adjustable control.
    private func panelHandle(usable: CGFloat, fraction: CGFloat) -> some View {
        Color.clear
            .frame(width: 44)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay(alignment: .leading) {
                // The grip is centred on the panel's leading edge: the area reaches 32 pt over the video.
                // Light with a thin dark outline, so it reads over both the dark video and the light panel.
                Capsule()
                    .fill(Color.white)
                    .overlay(Capsule().stroke(Color.black.opacity(0.5), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.35), radius: 1.5)
                    .frame(width: 5, height: 40)
                    .padding(.leading, Self.panelHandleClearance - 2.5)
            }
            .offset(x: -Self.panelHandleClearance)
            .gesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .global)
                    .updating($panelDrag) { value, state, _ in
                        // Only tracks the drag; whether it resizes is the latch's call (see `liveResizeX`).
                        state = PanelDrag(start: value.startLocation, x: value.translation.width)
                    }
                    .onChanged { value in
                        // The latch: decided by the first event of each drag (a new start location), never revised.
                        // Only a mostly horizontal start resizes; a vertical start is left alone.
                        if panelDragOrigin != value.startLocation {
                            panelDragOrigin = value.startLocation
                            panelDragResizes = abs(value.translation.width) > abs(value.translation.height)
                        }
                    }
                    .onEnded { value in
                        // Same latch as the live resize, so what moved live is what gets saved.
                        let resizes = panelDragOrigin == value.startLocation && panelDragResizes
                        panelDragOrigin = nil
                        panelDragResizes = false
                        if resizes {
                            let base = clampedPanelFraction(CGFloat(storedPanelFraction), usable: usable)
                            storedPanelFraction = Double(
                                draggedPanelFraction(base: base, translation: value.translation.width, usable: usable))
                        }
                        restartHideTimer()
                    }
            )
            .onTapGesture(count: 2) { resetPanelWidth() }
            // The handle covers the video's rightmost 32 pt, so a single tap there still shows or hides the controls.
            .onTapGesture { toggleControls() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Subtitle panel width")
            .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
            .accessibilityAdjustableAction { direction in
                let step: CGFloat = direction == .increment ? 0.05 : -0.05
                storedPanelFraction = Double(clampedPanelFraction(fraction + step, usable: usable))
                restartHideTimer()
            }
            .accessibilityAction(named: "Reset subtitle panel width") { resetPanelWidth() }
            .accessibilityIdentifier("player.panelHandle")
    }

    /// The landscape subtitle panel: problem banner, a compact Make a Card, then the cue list.
    /// It stays open when the overlay controls auto-hide. Its background runs to the screen edge.
    private func sidePanel(_ model: PlayerModel, width: CGFloat, insets: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            if let subtitleProblem {
                ErrorBanner(message: subtitleProblem, actionTitle: "Choose subtitles") { showSubtitlePicker = true }
                    .padding(Spacing.s)
            }
            // Full label when it fits, icon only on a very narrow panel.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.s) {
                    lookupModeButton(identifier: "player.panel.lookupMode")
                    makeCardButton(model, fullWidth: true, identifier: "player.panel.makeCard")
                        .fixedSize(horizontal: false, vertical: true)
                        .lineLimit(1)
                }
                HStack(spacing: Spacing.s) {
                    lookupModeButton(identifier: "player.panel.lookupMode")
                    makeCardButton(model, fullWidth: true, iconOnly: true, identifier: "player.panel.makeCard")
                }
            }
            .padding(.horizontal, Spacing.s)
            .padding(.vertical, Spacing.xs)
            CuePanel(model: model, compact: true)
        }
        .padding(.top, insets.top)
        .padding(.bottom, insets.bottom)
        .padding(.trailing, insets.trailing)
        .frame(width: width)
        .background(Theme.panel)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.sidePanel")
    }

    /// Landscape top bar: back, episode title, and the button that opens or closes the subtitle panel.
    private func topBar(insets: EdgeInsets) -> some View {
        HStack(spacing: Spacing.s) {
            Button { dismiss() } label: { Image(systemName: "chevron.left") }
                .buttonStyle(DeckIconButtonStyle())
                .accessibilityLabel("Back")
                .accessibilityIdentifier("player.back")
            Text(episode.title)
                .font(.deckHeadline)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                showSidePanel.toggle()
                restartHideTimer()
            } label: { Image(systemName: "sidebar.right") }
                .buttonStyle(DeckIconButtonStyle(isActive: showSidePanel))
                .accessibilityLabel(showSidePanel ? "Hide subtitle list" : "Show subtitle list")
                .accessibilityIdentifier("player.panelToggle")
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .padding(.top, insets.top)
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
        .background {
            Color.black.opacity(0.55)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
                }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.topBar")
    }

    /// Landscape bottom bar: scrubber, then transport and Make a Card on one row.
    private func bottomBar(_ model: PlayerModel, insets: EdgeInsets) -> some View {
        VStack(spacing: Spacing.xs) {
            Scrubber(model: model, onRelease: { closeLookup(resuming: false) })
            // With the side list open there is less room: fall back to an icon-only Make a Card, and when even that
            // doesn't fit, to two rows (the transport row above an icon-only Make a Card on the trailing side).
            ViewThatFits(in: .horizontal) {
                bottomRow(model, iconOnly: false)
                bottomRow(model, iconOnly: true)
                bottomStackedRows(model)
            }
            if let miningError {
                ErrorBanner(message: miningError)
            }
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .padding(.bottom, insets.bottom)
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
        .background {
            Color.black.opacity(0.55)
                .overlay(alignment: .top) {
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
                }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.bottomBar")
    }

    private func bottomRow(_ model: PlayerModel, iconOnly: Bool) -> some View {
        HStack(spacing: Spacing.s) {
            transportButtons(model, landscape: true)
            Spacer(minLength: Spacing.s)
            lookupModeButton()
            makeCardButton(model, fullWidth: false, iconOnly: iconOnly)
        }
    }

    /// The tightest bar: two rows, so the transport row keeps all its buttons.
    private func bottomStackedRows(_ model: PlayerModel) -> some View {
        VStack(spacing: Spacing.xs) {
            HStack(spacing: Spacing.s) {
                transportButtons(model, landscape: true)
                Spacer(minLength: 0)
            }
            HStack(spacing: Spacing.s) {
                Spacer(minLength: 0)
                lookupModeButton()
                makeCardButton(model, fullWidth: false, iconOnly: true)
            }
        }
    }

    /// The video with its subtitle line and the centred playback overlay. A tap shows or hides the controls (landscape)
    /// or the overlay (portrait). Z-order: video, line, overlay, recording badge; the landscape bars lie above all of it.
    private func videoScreen(
        _ model: PlayerModel,
        showsOverlay: Bool,
        subtitleMargins: SubtitleMargins = SubtitleMargins(
            top: Spacing.s, leading: Spacing.l, bottom: Spacing.m, trailing: Spacing.l),
        subtitleTopObstruction: CGFloat = 0,
        subtitleBottomObstruction: CGFloat = 0,
        subtitleStepsFromCard: Bool = false,
        showsMoveOutline: Bool = false,
        badgeTopPadding: CGFloat = 0,
        edgeInsets: EdgeInsets = EdgeInsets(),
        popupInsets: EdgeInsets? = nil,
        popupTargetClearance: CGFloat = 0,
        onTap: @escaping () -> Void
    ) -> some View {
        ZStack(alignment: .bottom) {
            PlayerLayerView(player: model.player)
                .accessibilityIdentifier("player.video")
                // VoiceOver hears the playback state on the video; tests read it without showing the controls.
                .accessibilityValue(model.isPlaying ? "Playing" : "Paused")
                .onTapGesture(perform: onTap)
        }
        // The line is an overlay, so it takes the video's size and never changes the video's layout. While the
        // Move-Text menu is open with no line on screen, a one-line sample takes its place so the outline has a frame.
        .overlay {
            if let cue = model.currentCue {
                subtitleLine(
                    cue.text, margins: subtitleMargins,
                    topObstruction: subtitleTopObstruction, bottomObstruction: subtitleBottomObstruction,
                    stepsFromCard: subtitleStepsFromCard, avoidsOverlay: showsOverlay, outlined: showsMoveOutline,
                    onTap: onTap)
            } else if showsMoveOutline {
                subtitleLine(
                    "あいう Abc", margins: subtitleMargins,
                    topObstruction: subtitleTopObstruction, bottomObstruction: subtitleBottomObstruction,
                    stepsFromCard: subtitleStepsFromCard, avoidsOverlay: false, outlined: true, isSample: true)
            }
        }
        // The dictionary popup (landscape only) lies under the centre overlay and the bars, so every control stays usable.
        .overlay {
            if let popupInsets { lookupPopupLayer(insets: popupInsets, isLandscape: true, targetClearance: popupTargetClearance) }
        }
        // The overlay is positioned against this container (the 16:9 video in portrait, the video column in
        // landscape), so it re-centres when the panel opens or is resized. Rendered only while shown, so the
        // accessibility tree matches the screen; it fades in and out (opacity only, so Reduce Motion needs nothing more).
        .overlay {
            ZStack {
                if showsOverlay {
                    PlaybackOverlay(model: model, onInteract: restartHideTimer)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: showsOverlay)
        }
        // The recording badge is drawn after (above) the line, so a line moved up and left can't cover it.
        .overlay {
            if let miningRange {
                RecordingBadge(range: miningRange)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.top, badgeTopPadding)
                    .padding(.leading, edgeInsets.leading)
                    .padding(Spacing.s)
            }
        }
        .background { Color.black }
        .clipped()
    }

    /// The line on the video, drawn in the saved style and placed by `SubtitlePlacement` (it stays inside the
    /// video, below the top bar and above the bottom bar while they show).
    private func subtitleLine(
        _ text: String, margins: SubtitleMargins, topObstruction: CGFloat, bottomObstruction: CGFloat,
        stepsFromCard: Bool, avoidsOverlay: Bool, outlined: Bool = false, isSample: Bool = false,
        onTap: (() -> Void)? = nil
    ) -> some View {
        _ = dynamicTypeSize
        let stored = SubtitleStyle.decoded(from: storedSubtitleStyle)
        let dragged: (CGSize) -> SubtitleStyle = { translation in
            SubtitlePlacement.dragged(
                stored, by: translation, videoSize: subtitleVideoSize, margins: margins,
                topObstruction: topObstruction, lineSize: subtitleLineSize)
        }
        // Under the slop a touch is a press: the line stays put.
        let style = lineTouch.flatMap { $0.hasMoved ? dragged($0.translation) : nil } ?? stored
        return GeometryReader { geometry in
            let regionHeight = max(0, geometry.size.height - margins.top - margins.bottom)
            SubtitleLineLayout(
                style: style, margins: margins, topObstruction: topObstruction, bottomObstruction: bottomObstruction,
                stepsFromObstruction: stepsFromCard, avoidsOverlay: avoidsOverlay
            ) {
                SelectableText(
                    text: text, textStyle: .title3, weight: .bold, color: .white, outlined: true,
                    outlineWidth: style.strokeWidth, outlineColor: style.outlineColor.uiColor,
                    font: style.uiFont(regionHeight: regionHeight), hugsWidth: true,
                    identifier: isSample ? "moveText.sample" : "player.subtitle",
                    highlight: isSample ? nil : lookupSession.highlight,
                    lookup: lookupMode && !isSample && !outlined ? lookupHandlers(for: text) : nil,
                    // A tap on the line is a tap on the video (shows or hides the controls); lookup and the Move-Text outline keep their own.
                    onPlainTap: isSample || outlined ? nil : onTap)
                .subtitlePanel(style)
                .opacity(isSample ? 0.5 : 1)
                .measuredSize($subtitleLineSize)
                .overlay {
                    if outlined {
                        MoveTextOutline(pressed: lineTouch != nil, lifted: lineTouch?.hasMoved == true)
                            .gesture(
                                // From the touch-down, so the pressed look shows at once; the line moves only past the slop.
                                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                                    .updating($lineTouch) { drag, touch, _ in
                                        touch = MovableTouch.tracking(touch, start: drag.startLocation, location: drag.location)
                                    }
                                    .onEnded { drag in
                                        let touch = MovableTouch(start: drag.startLocation).moved(to: drag.location)
                                        if touch.hasMoved { storedSubtitleStyle = dragged(touch.translation).json }
                                    }
                            )
                            // A plain tap on the outline does nothing (it doesn't close the menu).
                            .onTapGesture {}
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .measuredSize($subtitleVideoSize)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: bottomObstruction)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: topObstruction)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: avoidsOverlay)
    }

    // MARK: Overlay timing

    private var controlsShown: Bool { controlsVisible || voiceOverOn }

    /// Whether the centred playback overlay shows: landscape follows the controls, portrait has its own state.
    private var overlayShown: Bool { isLandscape ? controlsShown : (portraitOverlayVisible || voiceOverOn) }

    /// While any of these hold, the controls never auto-hide.
    private var keepsControlsUp: Bool {
        let dialogs = showOffset || showSubtitlePicker || showStyleSheet || moveTextOpen || subtitleDialogOpen || draft != nil
        let styleMenu = styleMenuOpen || showCardFontPicker
        let busy = miningRange != nil || panelDrag != nil || !(model?.isPlaying ?? false) || (model?.isScrubbing ?? false)
        return voiceOverOn || dialogs || styleMenu || busy
    }

    /// The card grows from its button while fading in, or only fades under Reduce Motion; it leaves the same way.
    private var styleCardTransition: AnyTransition {
        reduceMotion ? AnyTransition.opacity : Self.growsFromBar
    }

    /// Both cards grow out of the bottom bar's leading side, where Aa and Move-Text sit.
    private static var growsFromBar: AnyTransition { AnyTransition.scale(scale: 0.94, anchor: .bottomLeading).combined(with: .opacity) }

    private var moveTextOpen: Bool { showMoveTextSheet || moveTextCardOpen }

    private var moveCardTransition: AnyTransition {
        reduceMotion ? AnyTransition.opacity : Self.growsFromBar
    }

    private func toggleControls() {
        if styleMenuOpen {
            closeStyleMenu()
            return
        }
        if moveTextCardOpen {
            closeMoveText()
            return
        }
        controlsVisible.toggle()
        restartHideTimer()
    }

    /// A tap on the portrait video shows or hides the overlay; it never plays or pauses (only play/pause buttons do).
    private func togglePortraitOverlay() {
        if showMoveTextSheet {
            closeMoveText()
            return
        }
        if showStyleSheet {
            showStyleSheet = false
            return
        }
        portraitOverlayVisible.toggle()
        restartHideTimer()
    }

    /// Closes the landscape style card (Done, or a tap on the video) and restarts the hide countdown.
    private func closeStyleMenu() {
        styleMenuOpen = false
        restartHideTimer()
    }

    private func openMoveText(_ model: PlayerModel, landscape: Bool) {
        guard !moveTextOpen, !showStyleSheet, !styleMenuOpen else { return }
        // The popup and its highlight would sit over the line being moved. Moving never resumes the video.
        closeLookup(resuming: false)
        moveTextPausedIt = model.isPlaying
        if model.isPlaying { model.pause() }
        if landscape { moveTextCardOpen = true } else { showMoveTextSheet = true }
        restartHideTimer()
    }

    private func closeMoveText() {
        moveTextCardOpen = false
        showMoveTextSheet = false
    }

    private func restartHideTimer() {
        hideTask?.cancel()
        hideTask = nil
        // Landscape hides the controls (and so the overlay); portrait hides its own overlay.
        let inLandscape = isLandscape
        guard inLandscape ? controlsVisible : portraitOverlayVisible, !keepsControlsUp else { return }
        hideTask = Task {
            try? await Task.sleep(for: .seconds(3))
            // Re-checked when it fires: a countdown started during a brief playing blip (a clip's end) must not hide
            // the controls of a now-paused video (CI run 46782361604).
            guard !Task.isCancelled, !keepsControlsUp else { return }
            if inLandscape { controlsVisible = false } else { portraitOverlayVisible = false }
        }
    }

    private func controls(_ model: PlayerModel) -> some View {
        VStack(spacing: Spacing.s) {
            Scrubber(model: model, onRelease: { closeLookup(resuming: false) })
            HStack(spacing: Spacing.s) {
                transportButtons(model, landscape: false)
                Spacer(minLength: 0)
            }
            HStack(spacing: Spacing.s) {
                lookupModeButton()
                makeCardButton(model, fullWidth: true)
            }
            if let miningError {
                ErrorBanner(message: miningError)
            }
        }
    }

    /// The bar's transport row: play/pause, offset, subtitles and style. The ±5 s skips live in the centred
    /// overlay now. Play/pause is plain while playing and aqua while paused.
    @ViewBuilder
    private func transportButtons(_ model: PlayerModel, landscape: Bool) -> some View {
        Button { model.togglePlay() } label: {
            PlayPauseGlyph(isPlaying: model.isPlaying)
        }
            .buttonStyle(DeckIconButtonStyle(isActive: !model.isPlaying))
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            .accessibilityValue(model.isPlaying ? "Playing" : "Paused")
            .accessibilityIdentifier("player.playPause")
        Button { showOffset = true } label: {
            Text(TimeFormat.offset(model.offsetMs))
                .font(.deckCaption.monospacedDigit())
                .lineLimit(1)
                .frame(width: 60)
        }
        .buttonStyle(DeckIconButtonStyle(isActive: model.offsetMs != 0))
        .frame(width: 60)
        .accessibilityLabel("Subtitle offset \(TimeFormat.offset(model.offsetMs))")
        .accessibilityIdentifier("player.offset")
        if landscape {
            // Same identifier as the portrait Menu; opens the landscape dialog (see `landscape(_:insets:)`).
            Button { subtitleDialogOpen = true } label: { Image(systemName: "captions.bubble.fill") }
                .buttonStyle(DeckIconButtonStyle())
                .accessibilityLabel("Subtitles")
                .accessibilityIdentifier("player.subtitlesMenu")
        } else {
            Menu {
                Button("Load different subtitles", systemImage: "captions.bubble") { showSubtitlePicker = true }
            } label: {
                Image(systemName: "captions.bubble.fill")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .deckChip()
            }
            .accessibilityLabel("Subtitles")
            .accessibilityIdentifier("player.subtitlesMenu")
        }
        // Directly after the subtitles button, in portrait and in all landscape rows. A Button with a presented
        // state, not a Menu: gestures on a Menu don't fire on iOS 26. Aqua when the style isn't the default.
        let styleIsDefault = SubtitleStyle.decoded(from: storedSubtitleStyle).isFontDefault
        Button {
            guard !moveTextOpen else { return }
            // Landscape opens the card in place of the bottom bar; portrait presents the sheet.
            if landscape { styleMenuOpen = true } else { showStyleSheet = true }
            restartHideTimer()
        } label: { Image(systemName: "textformat") }
            .buttonStyle(DeckIconButtonStyle(isActive: !styleIsDefault))
            .accessibilityLabel("Subtitle style")
            .accessibilityValue(styleIsDefault ? "Default" : "Changed")
            .accessibilityIdentifier("player.subtitleStyle")
        let position = SubtitleStyle.decoded(from: storedSubtitleStyle)
        Button {
            openMoveText(model, landscape: landscape)
        } label: { MoveTextGlyph() }
            .buttonStyle(DeckIconButtonStyle(isActive: !position.isPositionDefault))
            .accessibilityLabel("Move subtitles")
            .accessibilityValue(position.positionText)
            .accessibilityIdentifier("player.moveText")
        // Only while a popup is open: puts it back at the default size and place for this orientation.
        if lookupSession.popup != nil {
            Button {
                if landscape { popupFrameLandscape = "" } else { popupFramePortrait = "" }
                restartHideTimer()
            } label: { LookupResetGlyph() }
                .buttonStyle(DeckIconButtonStyle())
                .accessibilityLabel("Reset dictionary position and size")
                .accessibilityIdentifier("player.lookupReset")
        }
    }

    /// Lookup Mode: aqua while on. It sits just left of every Make a Card.
    private func lookupModeButton(identifier: String = "player.lookupMode") -> some View {
        Button {
            lookupMode.toggle()
            restartHideTimer()
        } label: { Image(systemName: "doc.text.magnifyingglass") }
            .buttonStyle(DeckIconButtonStyle(isActive: lookupMode))
            .accessibilityLabel("Lookup Mode")
            .accessibilityValue(lookupMode ? "On" : "Off")
            .accessibilityIdentifier(identifier)
    }

    private func makeCardButton(
        _ model: PlayerModel, fullWidth: Bool, iconOnly: Bool = false, identifier: String = "player.makeCard"
    ) -> some View {
        Button {
            Task { await makeCard(model) }
        } label: {
            Label(miningRange == nil ? "Make a Card" : "Recording…", systemImage: "rectangle.stack.badge.plus")
                .labelStyle(MakeCardLabelStyle(iconOnly: iconOnly))
                .frame(maxWidth: fullWidth ? .infinity : nil)
        }
        .accessibilityLabel(miningRange == nil ? "Make a Card" : "Recording")
        .buttonStyle(DeckPrimaryButtonStyle())
        .disabled(miningRange != nil || model.track.isEmpty)
        .accessibilityIdentifier(identifier)
    }

    // MARK: Lookup Mode

    private func lookupHandlers(for text: String) -> SelectableTextLookup {
        lookupSession.handlers(
            for: text, dictionaries: dictionaries, isCurrent: { text == model?.currentCue?.text }, willStart: pauseForLookup)
    }

    /// A lookup while the video plays pauses it (remembering that the lookup did). Not while Make a Card's recording plays:
    /// pausing ends the recording early.
    private func pauseForLookup() {
        if miningRange == nil, lookupPause.lookupMade(isPlaying: model?.isPlaying ?? false) { model?.pause() }
    }

    /// Closes the popup and clears the highlight. ✕ resumes the video when the lookup paused it; playback the user
    /// started (or a scrubber release) leaves the video as it is.
    private func closeLookup(resuming: Bool) {
        lookupSession.close()
        if lookupPause.closed(), resuming, miningRange == nil { model?.play() }
    }

    // MARK: Actions

    private func setUp() {
        guard model == nil else { return }
        let newModel = PlayerModel(
            videoURL: store.absoluteURL(episode.videoPath),
            track: loadTrack(),
            offsetMs: episode.offsetMs,
            startAtMs: episode.lastPositionMs
        )
        model = newModel
        #if DEBUG
        // `-uiTestingLookup <text>` opens the popup on an exact lookup of the text.
        if let text = LaunchFlags.lookupText {
            pauseForLookup()
            lookupSession.start { await LookupPopupState.resolve(exact: text, with: dictionaries) }
        }
        #endif
    }

    /// Writes the playback position to the episode and the store. Never before the restore, so a quick in-and-out
    /// can't overwrite the real place with 0; never for a video that didn't load (it has no position).
    private func savePosition() {
        guard let model, model.hasRestored, model.durationMs > 0, episode.lastPositionMs != model.currentMs else { return }
        episode.lastPositionMs = model.currentMs
        try? context.save()
    }

    private func reloadSubtitles() {
        model?.replaceTrack(loadTrack())
    }

    /// Loads the episode's subtitle file, recording a clear problem message if it can't.
    private func loadTrack() -> CueTrack {
        subtitleProblem = nil
        guard let path = episode.subtitlePath else {
            subtitleProblem = "No subtitles are assigned to this episode yet."
            return .empty
        }
        guard store.exists(path) else {
            let name = (path as NSString).lastPathComponent
            subtitleProblem = "Subtitle file “\(name)” is missing. It should be in \(store.locationDescription(ofRelativePath: path))."
            return .empty
        }
        do {
            return CueTrack(cues: try SubtitleParser.parse(contentsOf: store.absoluteURL(path)))
        } catch {
            subtitleProblem = error.localizedDescription
            return .empty
        }
    }

    /// Make a Card: jump to the line's start, play it to the end while cutting the audio and
    /// screenshot from the file, then open the card editor.
    private func makeCard(_ model: PlayerModel, from result: LookupResult? = nil) async {
        miningError = nil
        guard let cue = model.cueForCard else {
            miningError = "There's no subtitle line at this point. Play to a line, or tap one in the list."
            return
        }
        let range = ClipMath.range(of: cue, offsetMs: model.offsetMs)
        let id = UUID()
        let videoURL = store.absoluteURL(episode.videoPath)
        let extractor = ClipExtractor(
            startPaddingMs: settings.anki.audioPaddingStartMs,
            endPaddingMs: settings.anki.audioPaddingEndMs
        )
        miningRange = range

        let extraction = Task {
            try await CardDraft.recordMedia(id: id, videoURL: videoURL, range: range, extractor: extractor, store: store)
        }
        await model.playSegment(range)
        let media = await extraction.result
        miningRange = nil

        switch media {
        case .success(let hasImage):
            draft = CardDraft(
                id: id,
                showName: episode.show?.name ?? "",
                episodeTitle: episode.title,
                range: range,
                sentence: ClipMath.sentence(for: range, track: model.track, offsetMs: model.offsetMs),
                hasImage: hasImage,
                word: result.map(LookupCardFields.word) ?? "",
                definition: result.map(LookupCardFields.definition) ?? ""
            )
        case .failure(let error):
            miningError = error.localizedDescription
        }
    }
}

// MARK: - Pieces

/// Red "recording" chip shown over the video while a clip is being captured.
private struct RecordingBadge: View {
    let range: ClipRange

    var body: some View {
        Label("\(TimeFormat.clock(range.startMs)) – \(TimeFormat.clock(range.endMs))", systemImage: "record.circle.fill")
            .font(.deckCaption.monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.s)
            .padding(.vertical, Spacing.xs)
            .background(Theme.danger, in: Capsule())
            .accessibilityLabel("Recording clip")
    }
}

/// The sizes of the centred overlay's buttons, in points. The one place they are written: `PlaybackOverlay` draws
/// with them and `SubtitlePlacement.overlayBand` takes its band from them. Change the play button here.
nonisolated enum PlaybackOverlayMetrics {
    /// Settings > Touch areas stores the three touch sizes in the standard defaults under these keys; the overlay reads
    /// them live and falls back to the defaults below. Cleared on every `-uiTesting` launch.
    static let playHitWidthKey = "overlay.playHitWidth"
    static let playHitHeightKey = "overlay.playHitHeight"
    static let skipHitSizeKey = "overlay.skipHitSize"
    /// Slider ranges (step 2) for those three sizes.
    static let playHitWidthRange: ClosedRange<Double> = 52...120
    static let playHitHeightRange: ClosedRange<Double> = 52...110
    static let skipHitSizeRange: ClosedRange<Double> = 44...110

    /// The drawn circle of the centre play/pause button.
    static let playDiameter: CGFloat = 52
    /// The size of the play/pause glyph inside that circle.
    static let playGlyph: CGFloat = 24
    /// The default width of the play button's touch area, a capsule centred on the circle. The skips' centres sit 25 % of the video's width
    /// from it (93.75 pt on a 375 pt video), so `playHitWidth / 2 + skipHitSize / 2` must stay under that or the areas overlap.
    static let playHitWidth: CGFloat = 96
    /// The default height of that touch area. It may reach past `SubtitlePlacement.overlayBand` (the subtitle line keeps out of the band,
    /// not out of the touch areas): the overlay is drawn above the line, so a tap in the overlap hits the button.
    static let playHitHeight: CGFloat = 88
    /// The drawn circle of the back 5 s and forward 5 s buttons.
    static let skipDiameter: CGFloat = 44
    /// The default touch area of each skip button, a capsule (a circle at 1:1) centred on its circle. Keep it inside the video at 375 pt wide.
    static let skipHitSize: CGFloat = 88
    /// The size of the skip glyphs.
    static let skipGlyph: CGFloat = 20
}

/// The centred playback overlay: back 5 s, play/pause, forward 5 s, on translucent dark circles so they read on
/// bright scenes. Their centres sit at 25 %, 50 % and 75 % of the container's width, vertically centred.
private struct PlaybackOverlay: View {
    let model: PlayerModel
    /// Restarts the auto-hide countdown (a skip or a play/pause tap).
    let onInteract: () -> Void
    // The touch sizes, live from Settings > Touch areas. Large values can overlap: the later button below wins.
    @AppStorage(PlaybackOverlayMetrics.playHitWidthKey) private var playHitWidth: Double = Double(PlaybackOverlayMetrics.playHitWidth)
    @AppStorage(PlaybackOverlayMetrics.playHitHeightKey) private var playHitHeight: Double = Double(PlaybackOverlayMetrics.playHitHeight)
    @AppStorage(PlaybackOverlayMetrics.skipHitSizeKey) private var skipHitSize: Double = Double(PlaybackOverlayMetrics.skipHitSize)

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Button { model.skip(byMs: -5_000); onInteract() } label: { Image(systemName: "gobackward.5") }
                    .buttonStyle(OverlayButtonStyle(
                        diameter: PlaybackOverlayMetrics.skipDiameter, glyphSize: PlaybackOverlayMetrics.skipGlyph,
                        hitSize: CGSize(width: CGFloat(skipHitSize), height: CGFloat(skipHitSize))))
                    .accessibilityLabel("Back 5 seconds")
                    .accessibilityIdentifier("player.overlay.back5")
                    .position(x: proxy.size.width * 0.25, y: proxy.size.height / 2)
                Button { model.togglePlay(); onInteract() } label: {
                    PlayPauseGlyph(isPlaying: model.isPlaying)
                }
                .buttonStyle(OverlayButtonStyle(
                    diameter: PlaybackOverlayMetrics.playDiameter, glyphSize: PlaybackOverlayMetrics.playGlyph,
                    hitSize: CGSize(width: CGFloat(playHitWidth), height: CGFloat(playHitHeight))))
                .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
                .accessibilityValue(model.isPlaying ? "Playing" : "Paused")
                .accessibilityIdentifier("player.overlay.playPause")
                .position(x: proxy.size.width * 0.5, y: proxy.size.height / 2)
                Button { model.skip(byMs: 5_000); onInteract() } label: { Image(systemName: "goforward.5") }
                    .buttonStyle(OverlayButtonStyle(
                        diameter: PlaybackOverlayMetrics.skipDiameter, glyphSize: PlaybackOverlayMetrics.skipGlyph,
                        hitSize: CGSize(width: CGFloat(skipHitSize), height: CGFloat(skipHitSize))))
                    .accessibilityLabel("Forward 5 seconds")
                    .accessibilityIdentifier("player.overlay.forward5")
                    .position(x: proxy.size.width * 0.75, y: proxy.size.height / 2)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

/// The play/pause glyph of the bar and the overlay. The swap is a SwiftUI transition (blur, scale, fade) timed by
/// the `.animation` below: 0.15 s on a strong ease-out. Under Reduce Motion it is a plain 0.1 s fade. (The symbol
/// replace effect runs on its own timing, so an `.animation` does not shorten it.)
private struct PlayPauseGlyph: View {
    let isPlaying: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if isPlaying {
                Image(systemName: "pause.fill").transition(GlyphSwap(plain: reduceMotion))
            } else {
                Image(systemName: "play.fill").transition(GlyphSwap(plain: reduceMotion))
            }
        }
        .animation(.timingCurve(0.23, 1, 0.32, 1, duration: reduceMotion ? 0.1 : 0.15), value: isPlaying)
    }
}

/// One half of the glyph swap: the leaving glyph shrinks, blurs and fades out while the arriving one does the reverse.
/// `plain` (Reduce Motion) keeps only the fade.
private struct GlyphSwap: Transition {
    let plain: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .scaleEffect(phase.isIdentity || plain ? 1 : 0.7)
            .blur(radius: phase.isIdentity || plain ? 0 : 3)
    }
}

/// A white glyph on a translucent black circle. The press-scale is skipped under Reduce Motion. `hitSize` is the
/// touch area, a capsule centred on the circle; without it the touch area is the circle's own size.
private struct OverlayButtonStyle: ButtonStyle {
    let diameter: CGFloat
    let glyphSize: CGFloat
    var hitSize: CGSize?

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, diameter: diameter, glyphSize: glyphSize, hitSize: hitSize)
    }

    private struct StyledLabel: View {
        let configuration: Configuration
        let diameter: CGFloat
        let glyphSize: CGFloat
        let hitSize: CGSize?
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .font(.system(size: glyphSize, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: diameter, height: diameter)
                .background(Color.black.opacity(0.5), in: Circle())
                .overlay { DeckSurfaceEdge(shape: Circle(), isPressed: configuration.isPressed, border: .white.opacity(0.18)) }
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
                .animation(reduceMotion ? nil : .spring(duration: 0.2), value: configuration.isPressed)
                // Outside the scale, so the touch area stays still while the circle shrinks. A capsule is a circle at 1:1.
                .frame(width: hitSize?.width ?? diameter, height: hitSize?.height ?? diameter)
                .contentShape(Capsule())
        }
    }
}

private struct MakeCardLabelStyle: LabelStyle {
    let iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        if iconOnly {
            configuration.icon
        } else {
            Label(configuration)
        }
    }
}

private extension View {
    /// Writes this view's size into `size` whenever it changes.
    func measuredSize(_ size: Binding<CGSize>) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size, initial: true) { _, value in size.wrappedValue = value }
            }
        }
    }

    /// Writes this view's height into `height` whenever it changes.
    func measuredHeight(_ height: Binding<CGFloat>) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size.height, initial: true) { _, value in height.wrappedValue = value }
            }
        }
    }
}

private struct Scrubber: View {
    @Bindable var model: PlayerModel
    /// Called when the finger lifts: playback moved, so a dictionary popup for the old spot closes.
    var onRelease: () -> Void = {}
    @State private var dragValue: Double = 0

    var body: some View {
        HStack(spacing: Spacing.s) {
            Text(TimeFormat.clock(model.isScrubbing ? Int(dragValue) : model.currentMs))
                .font(.deckTime)
                .foregroundStyle(Theme.inkSoft)
                .accessibilityIdentifier("player.currentTime")
            Slider(
                value: Binding(
                    get: { model.isScrubbing ? dragValue : Double(model.currentMs) },
                    set: { dragValue = $0 }
                ),
                in: 0...Double(max(model.durationMs, 1)),
                onEditingChanged: { editing in
                    if editing {
                        dragValue = Double(model.currentMs)
                        model.isScrubbing = true
                    } else {
                        model.isScrubbing = false
                        Task { await model.seek(toMs: Int(dragValue)) }
                        onRelease()
                    }
                }
            )
            .accessibilityLabel("Playback position")
            Text(TimeFormat.clock(model.durationMs))
                .font(.deckTime)
                .foregroundStyle(Theme.inkSoft)
        }
    }
}

/// Saves the position while playing once it has moved 5 s from the saved place (a seek counts too). Its own view so
/// the 20 Hz `currentMs` updates redraw only this, not the whole player.
private struct PositionCheckpoint: View {
    let model: PlayerModel
    let episode: Episode
    let save: () -> Void

    var body: some View {
        Color.clear.onChange(of: model.currentMs) { _, ms in
            if PlaybackResume.needsCheckpoint(currentMs: ms, savedMs: episode.lastPositionMs) { save() }
        }
    }
}

/// Every subtitle line in order; the current one is highlighted. Tap a line to jump to it.
struct CuePanel: View {
    let model: PlayerModel
    /// Compact rows (time above the text, tighter padding) for the narrow landscape panel.
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if model.track.isEmpty {
            ContentUnavailableView(
                "No subtitle lines",
                systemImage: "captions.bubble",
                description: Text("Choose a subtitle file from the subtitles menu.")
            )
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.track.cues) { cue in
                            CueRow(cue: cue, offsetMs: model.offsetMs, isCurrent: cue.id == model.currentCueIndex, compact: compact)
                                .id(cue.id)
                                .onTapGesture { model.seek(to: cue) }
                                // One element per line (time + text), so VoiceOver and UI tests see a single button.
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(.isButton)
                                .accessibilityIdentifier("cue.row.\(cue.id)")
                        }
                    }
                    .padding(.vertical, Spacing.s)
                }
                .onChange(of: model.currentCueIndex) { _, index in
                    guard let index else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { proxy.scrollTo(index, anchor: .center) }
                }
            }
        }
    }
}

private struct CueRow: View {
    let cue: SubtitleCue
    let offsetMs: Int
    let isCurrent: Bool
    var compact = false

    private var timeText: some View {
        Text(TimeFormat.clock(cue.startMs + offsetMs))
            .font(.deckTime)
            .foregroundStyle(isCurrent ? .white.opacity(0.85) : Theme.inkSoft)
    }

    private var lineText: some View {
        Text(cue.text)
            .font(.deckBody)
            .foregroundStyle(isCurrent ? .white : Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        Group {
            if compact {
                VStack(alignment: .leading, spacing: 2) {
                    timeText
                    lineText
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                    timeText.frame(width: 56, alignment: .leading)
                    lineText
                }
            }
        }
        .padding(.horizontal, compact ? Spacing.s : Spacing.m)
        .padding(.vertical, compact ? Spacing.xs : Spacing.s)
        .background(
            isCurrent ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.clear),
            in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
        )
        .padding(.horizontal, compact ? Spacing.xs : Spacing.s)
        .contentShape(Rectangle())
    }
}

/// Offset control: nudge subtitles earlier or later until they match the speech.
private struct OffsetSheet: View {
    let model: PlayerModel
    let onChange: (Int) -> Void

    var body: some View {
        VStack(spacing: Spacing.l) {
            Text("Subtitle offset")
                .font(.deckTitle)
                .foregroundStyle(Theme.ink)
            Text(TimeFormat.offset(model.offsetMs))
                .font(.system(.largeTitle, design: .rounded, weight: .heavy).monospacedDigit())
                .foregroundStyle(Theme.accent)
                .contentTransition(.numericText())
                .accessibilityIdentifier("offset.value")
            Text("Later shows subtitles after the speech; earlier shows them before.")
                .font(.deckCallout)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
            HStack(spacing: Spacing.s) {
                nudge("−1 s", -1_000)
                nudge("−0.1 s", -100)
                nudge("+0.1 s", 100)
                nudge("+1 s", 1_000)
            }
            Button("Reset to 0") { set(0) }
                .font(.deckHeadline)
                .disabled(model.offsetMs == 0)
        }
        .padding(Spacing.xl)
        .presentationDetents([.height(320)])
        .presentationBackground(Theme.panel)
    }

    private func nudge(_ title: String, _ delta: Int) -> some View {
        Button(title) { set(model.offsetMs + delta) }
            .font(.deckHeadline)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.shell, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .accessibilityIdentifier("offset.\(delta)")
    }

    private func set(_ value: Int) {
        withAnimation { model.offsetMs = value }
        onChange(value)
    }
}
