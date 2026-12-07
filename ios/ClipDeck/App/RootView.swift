import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(DictionaryManagerModel.self) private var dictionaries
    @State private var isSeeding = LaunchFlags.shouldSeedSample || LaunchFlags.shouldSeedMKV || LaunchFlags.shouldSeedDictionary

    var body: some View {
        if isSeeding {
            ProgressView("Preparing sample episode…")
                .task {
                    #if DEBUG
                    if LaunchFlags.shouldSeedDictionary { await UITestSeeder.seedDictionaries(into: dictionaries) }
                    if LaunchFlags.shouldSeedMKV {
                        await UITestSeeder.seedMKV(context: context)
                    } else if LaunchFlags.shouldSeedSample {
                        await UITestSeeder.seed(context: context)
                    }
                    if LaunchFlags.shouldSeedSyncedCard { UITestSeeder.seedSyncedCard(context: context) }
                    UITestSeeder.seedPlaceholderShows(LaunchFlags.placeholderShowCount, context: context)
                    #endif
                    isSeeding = false
                }
        } else {
            LibraryView()
        }
    }
}

#if DEBUG
/// UI-test only (`-uiTesting` launch argument, Debug builds): creates "Sample Show" with a
/// generated 6-second video (`-uiTestingSampleSeconds <n>` changes the length) and a 3-line SRT, so tests exercise the real player and Make a Card.
enum UITestSeeder {
    static func seed(context: ModelContext) async {
        let store = FileStore.live
        let videoPath = "Videos/Sample Show/Episode 1.mp4"
        let subtitlePath = "Subtitles/Sample Show/Episode 1/sample.srt"
        // One retry: a slow CI runner can make the first attempt fail, and a failed seed leaves the library empty.
        var seeded = false
        for attempt in 1...2 where !seeded {
            do {
                try await TestMediaFactory.makeVideo(at: store.absoluteURL(videoPath), seconds: LaunchFlags.sampleSeconds)
                let subtitleURL = store.absoluteURL(subtitlePath)
                try FileManager.default.createDirectory(at: subtitleURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                let srt = LaunchFlags.longLine ? TestMediaFactory.longLineSRT : TestMediaFactory.sampleSRT
                try srt.write(to: subtitleURL, atomically: true, encoding: .utf8)
                seeded = true
            } catch {
                print("UITestSeeder failed (attempt \(attempt)): \(error)")
            }
        }
        guard seeded else { return }
        let show = Show(name: "Sample Show", colorIndex: 3)
        context.insert(show)
        context.insert(Episode(title: "Episode 1", number: 1, videoPath: videoPath, subtitlePath: subtitlePath, show: show))
        try? context.save()
    }

    /// `-uiTestingShowCount <n>`: n shows without episodes, named "Show 01"... (after "Sample Show" in the grid's sort order).
    static func seedPlaceholderShows(_ count: Int, context: ModelContext) {
        guard count > 0 else { return }
        for index in 1...count {
            context.insert(Show(name: String(format: "Show %02d", index), colorIndex: index))
        }
        try? context.save()
    }

    /// `-uiTestingSyncedCard`: one card already synced to Anki, created before any card the test makes afterwards.
    static func seedSyncedCard(context: ModelContext) {
        let card = PendingCard(
            id: UUID(), showName: "Sample Show", episodeTitle: "Episode 1", startMs: 0, endMs: 1_000,
            fields: [CardField.sentence.rawValue: "Seeded synced card"], audioFileName: nil, imageFileName: nil
        )
        card.status = .synced
        context.insert(card)
        try? context.save()
    }

    /// `-uiTestingDictionary`: the words v3 fixture, the second words fixture, then the frequency fixture, in that order
    /// (and `popup-frequency` after them when `-uiTestingLookup` is passed, which the Dictionaries sheet tests never do).
    /// A failure prints why and stops, so the UI test fails at its first check.
    static func seedDictionaries(into model: DictionaryManagerModel) async {
        guard let folder = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"], !folder.isEmpty else {
            print("UITestSeeder: -uiTestingDictionary needs CLIPDECK_FIXTURES (the folder from scripts/make-test-media.sh)")
            return
        }
        let directory = URL(fileURLWithPath: folder, isDirectory: true).appending(path: "dictionaries", directoryHint: .isDirectory)
        for name in ["words-v3", "words-second", "frequency"] + (LaunchFlags.lookupText == nil ? [] : ["popup-frequency"]) {
            await model.importFile(directory.appending(path: "\(name).zip"))
            if let message = model.errorMessage {
                print("UITestSeeder: importing \(name).zip failed: \(message)")
                return
            }
        }
    }

    static let mkvFixtureName = "04-nosubs-aac51.mkv"
    /// Fixture 1: SRT + ASS tracks inside the MKV (T-005).
    static let mkvSubtitlesFixtureName = "01-h264-bframes-aac-srt-ass.mkv"

    /// `-uiTestingMKV`: imports MKV fixture 4 (no subtitle tracks, AAC 5.1) from CLIPDECK_FIXTURES through the
    /// real `EpisodeImporter` (prepare, convert, move, save) as "MKV Show / Episode 1", with the sample SRT as
    /// its subtitle file, then fixture 1 as "Episode 2" using its embedded SRT. On failure it prints why and seeds nothing, so the UI test fails at its first wait.
    static func seedMKV(context: ModelContext) async {
        guard let folder = ProcessInfo.processInfo.environment["CLIPDECK_FIXTURES"], !folder.isEmpty else {
            print("UITestSeeder: -uiTestingMKV needs CLIPDECK_FIXTURES (the folder from scripts/make-test-media.sh)")
            return
        }
        let source = URL(fileURLWithPath: folder, isDirectory: true).appending(path: mkvFixtureName)
        let store = FileStore.live
        // Documents outlive the in-memory library between UI-test launches; start from clean folders so the
        // episode always lands at "Videos/MKV Show/Episode 1.mp4".
        try? FileManager.default.removeItem(at: store.absoluteURL(store.videoFolderPath(show: "MKV Show")))
        try? FileManager.default.removeItem(at: store.absoluteURL("Subtitles/\(FileStore.safeName("MKV Show"))"))
        let subtitle = FileManager.default.temporaryDirectory
            .appending(path: "uiTestingMKV", directoryHint: .isDirectory)
            .appending(path: "sample.srt")
        do {
            try FileManager.default.createDirectory(at: subtitle.deletingLastPathComponent(), withIntermediateDirectories: true)
            try TestMediaFactory.sampleSRT.write(to: subtitle, atomically: true, encoding: .utf8)
            let importer = EpisodeImporter()
            let prepared = try await importer.prepare(source)
            _ = try await importer.importEpisode(
                prepared,
                as: NewEpisodeDetails(showName: "MKV Show", title: "Episode 1", number: 1, subtitleFile: subtitle),
                into: context)
        } catch {
            print("UITestSeeder: importing \(source.path(percentEncoded: false)) failed: \(error)")
        }

        // "Episode 2": fixture 1 with its embedded SRT as the subtitle file; every text track is saved, so the ASS
        // track shows under "Load different subtitles". A failure here leaves Episode 1 in place.
        let subtitled = URL(fileURLWithPath: folder, isDirectory: true).appending(path: mkvSubtitlesFixtureName)
        do {
            let importer = EpisodeImporter()
            let prepared = try await importer.prepare(subtitled)
            _ = try await importer.importEpisode(
                prepared,
                as: NewEpisodeDetails(showName: "MKV Show", title: "Episode 2", number: 2),
                options: EpisodeImportOptions(
                    embeddedSubtitleStreams: prepared.usableSubtitleStreamIndices,
                    chosenSubtitleStream: prepared.subtitleTracks.first?.streamIndex),
                into: context)
        } catch {
            print("UITestSeeder: importing \(subtitled.path(percentEncoded: false)) failed: \(error)")
        }
    }
}
#endif
