@preconcurrency import AVFoundation
import Observation

/// Playback state for one episode: time, current subtitle, offset, and timed segment playback
/// (used by Make a Card to play exactly the clip being recorded).
@Observable
final class PlayerModel {
    let player: AVPlayer
    private(set) var track: CueTrack
    /// Added to subtitle times. Positive = subtitles appear later.
    var offsetMs: Int {
        didSet { updateCurrentCue() }
    }
    private(set) var currentMs = 0
    private(set) var durationMs = 0
    private(set) var isPlaying = false
    private(set) var currentCueIndex: Int?
    /// False until the saved position is restored (or there was nothing to restore). Before that `currentMs` isn't
    /// the episode's real place, so it must not be saved.
    private(set) var hasRestored = false
    /// While true, time updates don't move the scrubber (the user is dragging it).
    var isScrubbing = false

    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var segmentEndMs: Int?
    @ObservationIgnored private var segmentContinuation: CheckedContinuation<Void, Never>?
    /// True from a Play tap at the clip's end until `player.play()` runs after the seek to 0: the player still reads
    /// as paused in between, and `tick` must not turn that into a pause (the glyph would flip back and forth).
    @ObservationIgnored private var restartingFromEnd = false

    init(videoURL: URL, track: CueTrack, offsetMs: Int, startAtMs: Int = 0) {
        self.player = AVPlayer(url: videoURL)
        self.track = track
        self.offsetMs = offsetMs
        player.actionAtItemEnd = .pause
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(value: 1, timescale: 20),
            queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time) }
        }
        // The periodic tick stops once the player pauses at the end of the item, so listen for the end
        // explicitly: playback has really stopped, and anything waiting on a segment can continue.
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isPlaying = false
                self?.finishSegment()
            }
        }
        Task { await loadDuration(resumeAt: startAtMs) }
    }

    /// Call when the player screen goes away; stops playback and the time observer.
    func tearDown() {
        finishSegment()
        player.pause()
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
    }

    // MARK: Subtitles

    var currentCue: SubtitleCue? { currentCueIndex.map { track.cues[$0] } }

    /// Subtitle-clock time for the current video position.
    var subtitleMs: Int { currentMs - offsetMs }

    func replaceTrack(_ newTrack: CueTrack) {
        track = newTrack
        updateCurrentCue()
    }

    /// The cue to mine: the one on screen, else the most recent one before now.
    var cueForCard: SubtitleCue? {
        if let currentCue { return currentCue }
        return track.lastIndex(startingAtOrBefore: subtitleMs).map { track.cues[$0] }
    }

    func seek(to cue: SubtitleCue) {
        Task { await seek(toMs: cue.startMs + offsetMs) }
    }

    // MARK: Transport

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        if durationMs > 0, currentMs >= durationMs - 100 {
            restartingFromEnd = true
            Task { await seek(toMs: 0); restartingFromEnd = false; player.play() }
        } else {
            player.play()
        }
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
        finishSegment()
    }

    func skip(byMs delta: Int) {
        Task { await seek(toMs: currentMs + delta) }
    }

    func seek(toMs ms: Int) async {
        let clamped = max(0, durationMs > 0 ? min(ms, durationMs) : ms)
        currentMs = clamped
        updateCurrentCue()
        _ = await player.seek(
            to: CMTime(value: CMTimeValue(clamped), timescale: 1000),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    /// Jumps to `range.startMs`, plays, and pauses at `range.endMs`. Returns when playback stops.
    func playSegment(_ range: ClipRange) async {
        finishSegment()
        await seek(toMs: range.startMs)
        segmentEndMs = range.endMs
        player.play()
        isPlaying = true
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            segmentContinuation = continuation
        }
    }

    // MARK: Private

    private func tick(_ time: CMTime) {
        guard time.isNumeric else { return }
        let ms = Int((time.seconds * 1000).rounded())
        if !isScrubbing { currentMs = ms }
        if !restartingFromEnd { isPlaying = player.timeControlStatus != .paused }
        updateCurrentCue()
        if let end = segmentEndMs, ms >= end || (durationMs > 0 && ms >= durationMs - 50) {
            player.pause()
            isPlaying = false
            finishSegment()
        }
    }

    private func finishSegment() {
        segmentEndMs = nil
        segmentContinuation?.resume()
        segmentContinuation = nil
    }

    private func updateCurrentCue() {
        let index = track.indexOfCue(at: subtitleMs)
        if index != currentCueIndex { currentCueIndex = index }
    }

    private func loadDuration(resumeAt savedMs: Int) async {
        defer { hasRestored = true }
        guard let asset = player.currentItem?.asset,
              let duration = try? await asset.load(.duration),
              duration.isNumeric
        else { return }
        durationMs = Int((duration.seconds * 1000).rounded())
        let startMs = PlaybackResume.startMs(savedMs: savedMs, durationMs: durationMs)
        if startMs > 0 { await seek(toMs: startMs) }
    }
}

/// Where an episode reopens, and when a playing episode's position is worth saving again.
nonisolated enum PlaybackResume {
    /// The saved place, unless it is unset or within 1 s of the end (a finished episode starts over).
    static func startMs(savedMs: Int, durationMs: Int) -> Int {
        savedMs > 0 && savedMs < durationMs - 1000 ? savedMs : 0
    }

    /// True once playback (or a seek) has moved 5 s or more from the saved place.
    static func needsCheckpoint(currentMs: Int, savedMs: Int) -> Bool {
        abs(currentMs - savedMs) >= 5000
    }
}
