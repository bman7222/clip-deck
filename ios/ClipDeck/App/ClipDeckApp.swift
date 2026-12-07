@preconcurrency import AVFoundation
import SwiftData
import SwiftUI

@main
struct ClipDeckApp: App {
    @State private var settings: SettingsStore
    @State private var dictionaries: DictionaryManagerModel
    private let container: ModelContainer

    init() {
        let isUITesting = LaunchFlags.isUITesting
        #if DEBUG
        // UI tests only: prints any animation that never finishes, to find the cause of the idle stall (T-034).
        if isUITesting { UITestAnimationWatch.start() }
        #endif
        // UI tests get a fresh in-memory library and default settings on every launch.
        // -uiTestingKeepExpiryDismissal keeps only the expiry-banner dismissal day, so a test can relaunch the same day.
        if isUITesting {
            let kept = ProcessInfo.processInfo.arguments.contains("-uiTestingKeepExpiryDismissal")
                ? UserDefaults(suiteName: "uiTesting")?.string(forKey: ExpiryReminderStore.key) : nil
            UserDefaults.standard.removePersistentDomain(forName: "uiTesting")
            if let kept { UserDefaults(suiteName: "uiTesting")?.set(kept, forKey: ExpiryReminderStore.key) }
        }
        // The landscape panel width lives in the standard defaults, which outlive a UI-test launch. Start every
        // UI-test launch at the default width unless the test asks to keep it (-uiTestingKeepPanelWidth).
        if isUITesting, !ProcessInfo.processInfo.arguments.contains("-uiTestingKeepPanelWidth") {
            UserDefaults.standard.removeObject(forKey: "player.panelFraction")
        }
        // The subtitle style (global, in the standard defaults) is cleared on every UI-test launch too, unless
        // -uiTestingKeepSubtitleStyle is passed. -uiTestingSubtitleStyle <json> then seeds a style.
        if isUITesting {
            let arguments = ProcessInfo.processInfo.arguments
            if !arguments.contains("-uiTestingKeepSubtitleStyle") {
                UserDefaults.standard.removeObject(forKey: SubtitleStyle.storageKey)
            }
            if !arguments.contains("-uiTestingKeepTimelineSnap") {
                UserDefaults.standard.removeObject(forKey: ClipTimelineView.snapKey)
            }
            if !arguments.contains("-uiTestingKeepLookupPopup") {
                UserDefaults.standard.removeObject(forKey: LookupPopupPlacement.portraitKey)
                UserDefaults.standard.removeObject(forKey: LookupPopupPlacement.landscapeKey)
                UserDefaults.standard.removeObject(forKey: LookupPopupPlacement.editorPortraitKey)
                UserDefaults.standard.removeObject(forKey: LookupPopupPlacement.editorLandscapeKey)
            }
            if !arguments.contains("-uiTestingKeepLookupMode") {
                UserDefaults.standard.removeObject(forKey: LookupMode.key)
                UserDefaults.standard.removeObject(forKey: LookupMode.editorKey)
            }
            // Settings > Touch areas: tests always see the default overlay touch sizes.
            for key in [PlaybackOverlayMetrics.playHitWidthKey, PlaybackOverlayMetrics.playHitHeightKey, PlaybackOverlayMetrics.skipHitSizeKey] {
                UserDefaults.standard.removeObject(forKey: key)
            }
            if let seed = SubtitleStyle.seedJSON(in: arguments) {
                UserDefaults.standard.set(SubtitleStyle.seeded(from: seed).json, forKey: SubtitleStyle.storageKey)
            }
        }
        _settings = State(initialValue: isUITesting
            ? SettingsStore(defaults: UserDefaults(suiteName: "uiTesting") ?? .standard, key: "ankiSettings.uiTesting")
            : SettingsStore())
        // UI tests never touch the real dictionary database: each launch gets an empty one (-uiTestingDictionary fills it).
        _dictionaries = State(initialValue: isUITesting
            ? DictionaryManagerModel(url: FileManager.default.temporaryDirectory
                .appending(path: "uiTestingDictionaries-\(UUID().uuidString)/dictionaries.sqlite"))
            : DictionaryManagerModel())
        do {
            container = try ModelContainer(
                for: Show.self, Episode.self, PendingCard.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: isUITesting)
            )
        } catch {
            fatalError("Clip Deck couldn't open its library database: \(error)")
        }
        FileStore.live.ensureFolders()
        // An import killed mid-way (crash, force quit, iOS ending a background conversion) leaves its staging
        // folder behind; nothing reached Documents, so it is safe to delete before any new import starts.
        EpisodeImporter.sweepStaging()
        // Play sound even with the silent switch on, like a video app.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(LaunchFlags.forcedColorScheme)
        }
        .modelContainer(container)
        .environment(settings)
        .environment(dictionaries)
    }
}

enum LaunchFlags {
    /// Passed by the UI tests (see ClipDeckUITests). Debug builds only seed sample media when set.
    static var isUITesting: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }
    /// UI tests that need an empty library pass this too.
    static var shouldSeedSample: Bool {
        isUITesting && !ProcessInfo.processInfo.arguments.contains("-uiTestingNoSeed") && !shouldSeedMKV
    }
    /// `-uiTesting -uiTestingSampleSeconds <n>` (Debug): the seeded "Sample Show" video is n seconds long (1 to 600)
    /// instead of 6, so tests that play it can't run into its end on a slow runner. The subtitles stay the same.
    static var sampleSeconds: Int {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "-uiTestingSampleSeconds"), flag + 1 < arguments.count,
              let seconds = Int(arguments[flag + 1])
        else { return 6 }
        return min(max(seconds, 1), 600)
    }
    /// `-uiTestingLongLine` (Debug): the sample's second line lasts 0:02 to 0:25 so a test can tap a word during playback.
    static var longLine: Bool { isUITesting && ProcessInfo.processInfo.arguments.contains("-uiTestingLongLine") }
    /// `-uiTesting -uiTestingMKV` (Debug): instead of "Sample Show", import MKV fixture 4 through `EpisodeImporter`
    /// as "MKV Show / Episode 1" with the sample SRT. The fixture folder comes from the CLIPDECK_FIXTURES
    /// environment variable (UI tests forward it through `launchEnvironment`).
    static var shouldSeedMKV: Bool { isUITesting && ProcessInfo.processInfo.arguments.contains("-uiTestingMKV") }
    /// `-uiTesting -uiTestingSyncedCard` (Debug): adds one card already synced to Anki (sentence "Seeded synced card"),
    /// so the Sync screen's "Already synced cards" section can be tested without desktop Anki.
    static var shouldSeedSyncedCard: Bool { isUITesting && ProcessInfo.processInfo.arguments.contains("-uiTestingSyncedCard") }
    /// `-uiTesting -uiTestingShowCount <n>` (Debug): also inserts n placeholder shows ("Show 01"...; no episodes, 0 to 200), so the Shows grid can scroll.
    static var placeholderShowCount: Int {
        let arguments = ProcessInfo.processInfo.arguments
        guard isUITesting, let flag = arguments.firstIndex(of: "-uiTestingShowCount"), flag + 1 < arguments.count,
              let count = Int(arguments[flag + 1])
        else { return 0 }
        return min(max(count, 0), 200)
    }
    /// `-uiTesting -uiTestingDictionary` (Debug): imports the dictionary fixtures from `$CLIPDECK_FIXTURES/dictionaries/`
    /// (words-v3, words-second, frequency) through the real importer before the library shows.
    static var shouldSeedDictionary: Bool { isUITesting && ProcessInfo.processInfo.arguments.contains("-uiTestingDictionary") }
    /// `-uiTesting -uiTestingDarkMode` (Debug): the app is always dark, for dark-mode screenshots (the simulator's own
    /// appearance can't be set reliably on CI). Release builds ignore it.
    static var forcedColorScheme: ColorScheme? {
        #if DEBUG
        isUITesting && ProcessInfo.processInfo.arguments.contains("-uiTestingDarkMode") ? .dark : nil
        #else
        nil
        #endif
    }
    /// `-uiTesting -uiTestingLookup <text>` (Debug): the player runs an exact lookup of `<text>` when it appears and opens the
    /// dictionary popup. With `-uiTestingDictionary` the seed also imports `popup-frequency`, so 元気 has a frequency badge.
    static var lookupText: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard isUITesting, let flag = arguments.firstIndex(of: "-uiTestingLookup"), flag + 1 < arguments.count else { return nil }
        return arguments[flag + 1]
    }
}
