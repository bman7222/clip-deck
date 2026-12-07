import SwiftData
import SwiftUI

/// Home: shows as rounded-square tiles, a Subtitles folder tab, Sync, and Upload.
struct LibraryView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case shows = "Shows"
        case subtitles = "Subtitles"
        var id: String { rawValue }
    }

    @Query(sort: \Show.name) private var shows: [Show]
    @Query(filter: #Predicate<PendingCard> { $0.statusRaw == "pending" || $0.statusRaw == "failed" })
    private var unsyncedCards: [PendingCard]

    @State private var tab: Tab = .shows
    @State private var showUpload = false
    @State private var showSync = false
    @State private var showSettings = false
    @State private var showDictionaries = false

    @Environment(\.scenePhase) private var scenePhase
    /// Read once per launch; the profile can't change while the app runs.
    @State private var expiry = InstallExpiry.currentExpiry()
    @State private var expiryStore = ExpiryReminderStore(
        defaults: LaunchFlags.isUITesting ? (UserDefaults(suiteName: "uiTesting") ?? .standard) : .standard)
    @State private var bannerNow = Date()
    @State private var showExpiryBanner = false

    var body: some View {
        NavigationStack {
            Group {
                switch tab {
                case .shows: showsGrid
                case .subtitles: SubtitleBrowserView(folder: "Subtitles")
                }
            }
            .pinnedTop { pinnedHeader }
            .background(Theme.shell)
            // The system bar (and its large title, which collapses, stretches and truncates) is hidden here; the title
            // row lives in the pinned header. The title stays set so pushed screens' back button reads "Clip Deck".
            .navigationTitle("Clip Deck")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Show.self) { ShowDetailView(show: $0) }
            .navigationDestination(for: Episode.self) { EpisodeDestination(episode: $0) }
            .sheet(isPresented: $showUpload) { UploadEpisodeView() }
            .sheet(isPresented: $showSync) { SyncView() }
            .sheet(isPresented: $showSettings) { AnkiSettingsView() }
            .sheet(isPresented: $showDictionaries) { DictionariesView() }
            .onAppear(perform: refreshExpiryBanner)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refreshExpiryBanner() }
            }
        }
    }

    private func refreshExpiryBanner() {
        bannerNow = Date()
        showExpiryBanner = expiryStore.shouldShowBanner(now: bannerNow, expiry: expiry)
    }

    /// Pinned at the top: the title row, the expiry banner (when shown), then the Shows / Subtitles switch.
    private var pinnedHeader: some View {
        VStack(spacing: 0) {
            titleRow
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.xs)
            if showExpiryBanner, let expiry {
                ExpiryBanner(expiry: expiry, now: bannerNow) {
                    expiryStore.recordDismissal()
                    showExpiryBanner = false
                }
            }
            HStack {
                DeckSegmentedControl<Tab>(
                    selection: $tab,
                    options: Tab.allCases.map {
                        DeckSegmentedControl<Tab>.Option(
                            value: $0, title: $0.rawValue, id: "library.tab.\($0.rawValue.lowercased())")
                    })
                    .accessibilityIdentifier("library.tabs")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.s)
        }
    }

    private var title: some View {
        Text("Clip Deck")
            .font(.largeTitle.bold())
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6) // last resort; the buttons move below the title first
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("library.title")
    }

    /// Title leading, buttons trailing; at accessibility text sizes the buttons drop to their own row so the title never truncates.
    private var titleRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.s) {
                title.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: Spacing.s)
                headerButtons
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                title
                headerButtons.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var headerButtons: some View {
        HStack(spacing: 0) {
            Button { showSettings = true } label: { headerGlyph("gearshape.fill") }
                .accessibilityLabel("Anki settings")
                .accessibilityIdentifier("library.settings")
            Button { showDictionaries = true } label: { headerGlyph("character.book.closed.ja") }
                .accessibilityLabel("Dictionaries")
                .accessibilityIdentifier("library.dictionaries")
            Button { showSync = true } label: { syncLabel.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                .accessibilityLabel("Sync to Anki")
                .accessibilityValue("\(unsyncedCards.count) waiting")
                .accessibilityIdentifier("library.sync")
            Button { showUpload = true } label: { headerGlyph("plus") }
                .accessibilityLabel("Upload episode")
                .accessibilityIdentifier("library.upload")
        }
        .font(.title3.weight(.semibold))
        .foregroundStyle(Theme.ink)
        .buttonStyle(DeckPressStyle())
    }

    private func headerGlyph(_ name: String) -> some View {
        Image(systemName: name).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }

    private var syncLabel: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "arrow.triangle.2.circlepath")
            if !unsyncedCards.isEmpty { PendingBadge(count: unsyncedCards.count) }
        }
    }

    @ViewBuilder
    private var showsGrid: some View {
        if shows.isEmpty {
            ContentUnavailableView {
                Label("Your library is empty", systemImage: "play.rectangle.on.rectangle")
            } description: {
                Text("Upload an episode (MP4, MOV, M4V or MKV) to start watching and making cards.")
            } actions: {
                Button("Upload episode") { showUpload = true }
                    .buttonStyle(DeckPrimaryButtonStyle())
                    .accessibilityIdentifier("library.emptyUpload")
            }
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: Spacing.l)], spacing: Spacing.xl) {
                    ForEach(shows) { show in
                        NavigationLink(value: show) {
                            ShowTileLabel(show: show)
                        }
                        .buttonStyle(DeckPressStyle())
                        .accessibilityIdentifier("library.show.\(show.name)")
                    }
                }
                .padding(Spacing.l)
            }
        }
    }
}

private extension View {
    /// Pins `bar` under the navigation bar; content scrolls under it. iOS 26 gets the system scroll-edge fade,
    /// earlier versions a bar material (shortcut: pre-26 shows a hairline seam, fine while the app runs on iOS 26).
    @ViewBuilder
    func pinnedTop<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .top, spacing: 0) { bar() }
        } else {
            safeAreaInset(edge: .top, spacing: 0) { bar().background(.bar) }
        }
    }
}

private struct ShowTileLabel: View {
    let show: Show

    var body: some View {
        VStack(spacing: Spacing.s) {
            DeckTile(glyph: DeckTile.glyph(for: show.name), hue: Theme.hue(show.colorIndex))
            Text(show.name)
                .font(.deckCallout)
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Text(show.episodes.count == 1 ? "1 episode" : "\(show.episodes.count) episodes")
                .font(.deckCaption.monospacedDigit())
                .foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Opens the player, or explains which file is missing and where it should be.
struct EpisodeDestination: View {
    let episode: Episode
    private let store = FileStore.live

    var body: some View {
        if store.exists(episode.videoPath) {
            PlayerView(episode: episode)
        } else {
            MissingFileView(episode: episode)
        }
    }
}
