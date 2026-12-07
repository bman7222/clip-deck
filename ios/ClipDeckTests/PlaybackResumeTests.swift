import Foundation
import SwiftData
import Testing
@testable import ClipDeck

struct PlaybackResumeTests {
    @Test func startsAtZeroWhenNothingWasSaved() {
        #expect(PlaybackResume.startMs(savedMs: 0, durationMs: 60_000) == 0)
    }

    @Test func resumesMidEpisode() {
        #expect(PlaybackResume.startMs(savedMs: 30_000, durationMs: 60_000) == 30_000)
    }

    @Test func startsOverWithinOneSecondOfTheEnd() {
        #expect(PlaybackResume.startMs(savedMs: 59_000, durationMs: 60_000) == 0)
        #expect(PlaybackResume.startMs(savedMs: 59_500, durationMs: 60_000) == 0)
        #expect(PlaybackResume.startMs(savedMs: 58_999, durationMs: 60_000) == 58_999)
    }

    @Test func startsOverPastTheEnd() {
        #expect(PlaybackResume.startMs(savedMs: 75_000, durationMs: 60_000) == 0)
    }

    @Test func startsAtZeroWhenTheDurationIsUnknown() {
        #expect(PlaybackResume.startMs(savedMs: 30_000, durationMs: 0) == 0)
    }

    @Test func checkpointsAtFiveSecondsApartInEitherDirection() {
        #expect(!PlaybackResume.needsCheckpoint(currentMs: 14_999, savedMs: 10_000))
        #expect(PlaybackResume.needsCheckpoint(currentMs: 15_000, savedMs: 10_000))
        #expect(!PlaybackResume.needsCheckpoint(currentMs: 10_000, savedMs: 14_999))
        #expect(PlaybackResume.needsCheckpoint(currentMs: 10_000, savedMs: 15_000))
    }
}

@MainActor
@Suite(.serialized)
struct PlaybackResumeIntegrationTests {
    @Test func playerRestoresTheSavedPositionBeforeItCountsAsRestored() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let video = folder.appending(path: "sample.mp4")
        try await TestMediaFactory.makeVideo(at: video, seconds: 6)

        let model = PlayerModel(videoURL: video, track: .empty, offsetMs: 0, startAtMs: 3_000)
        defer { model.tearDown() }
        #expect(!model.hasRestored)

        let deadline = Date().addingTimeInterval(10)
        while !model.hasRestored, Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(model.hasRestored)
        #expect(abs(model.currentMs - 3_000) <= 50, "restored to \(model.currentMs) ms")
    }

    @Test func aSavedPositionSurvivesReopeningTheStore() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.store")

        do {
            let container = try ModelContainer(for: Show.self, Episode.self, PendingCard.self,
                                               configurations: ModelConfiguration(url: url))
            let episode = Episode(title: "Episode 1", number: 1, videoPath: "Videos/Show/Episode 1.mp4", show: nil)
            container.mainContext.insert(episode)
            try container.mainContext.save()
            episode.lastPositionMs = 123_456
            try container.mainContext.save()
        }

        let reopened = try ModelContainer(for: Show.self, Episode.self, PendingCard.self,
                                          configurations: ModelConfiguration(url: url))
        let episodes = try reopened.mainContext.fetch(FetchDescriptor<Episode>())
        #expect(episodes.map(\.lastPositionMs) == [123_456])
    }
}
