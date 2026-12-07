---
id: T-059
title: An episode always reopens where you left off, even after the app is closed or killed
lane: backend
depends_on: []
status: todo
round: 0
base_sha:
issue:
spec:
model:
---

## An episode always reopens where you left off, even after the app is closed or killed

### What are we building?
The playback position (`Episode.lastPositionMs`, already in the model) is saved at every moment it can be lost, and it is restored exactly. Saves happen:
- on pause, including the stop at the end of the clip;
- on leaving the player;
- when the app goes inactive or to the background (app switcher, lock screen, swipe-kill);
- while playing, whenever the position has moved 5 s or more from the last saved value.

The last point also covers a seek. Every save writes the field and calls `context.save()` only when the value has changed. That means one small SQLite write at most every 5 s of playback, with no timer.

### Why?
Brent: a video doesn't always reopen where he left off. Causes found in the code (read, not run):
1. **Only one save point.** `PlayerView.onDisappear` (ios/ClipDeck/Features/Player/PlayerView.swift:161) is the only writer, and nothing calls `context.save()`. Backgrounding never fires `onDisappear`. If iOS kills the app in the background, or Brent swipes it away from the player, or the app crashes, the whole session's position is lost, along with any change SwiftData had not autosaved yet.
2. **Leaving before the restore resets to 0.** `PlayerModel.loadDuration` seeks to the saved place asynchronously, after the asset loads (PlayerModel.swift:160). Until then `currentMs` is 0, or whatever the 20 Hz tick reported. If you leave in that window (a quick in and out, or a slow load of a large converted file), `onDisappear` writes that value over the real position.

The restore rule itself stays as it is: resume when 0 < saved < duration − 1000 ms, else start at 0, so a finished episode starts over.

### Done when
- AC-1: A pure rule `PlaybackResume` (an enum next to `PlayerModel`) has two functions. `startMs(savedMs:durationMs:)` holds the existing rule, which moves out of `loadDuration`. `needsCheckpoint(currentMs:savedMs:)` returns true when the two differ by 5000 ms or more. `PlayerModel.loadDuration` uses `startMs`.
- AC-2: `PlayerModel` exposes `private(set) var hasRestored = false`. It is set to true when `loadDuration` finishes on every path: after the seek, when no seek is needed, and when the duration fails to load. No save happens before it is true.
- AC-3: PlayerView has one `savePosition()` (guard `hasRestored`, skip when unchanged, write, `try? context.save()`). It is called from the `isPlaying` true→false change, from `onDisappear` before `tearDown()`, from `scenePhase` becoming `.inactive` or `.background`, and from `.onChange(of: model?.currentMs)` when `needsCheckpoint` is true.
- AC-4: Unit tests in the new `ios/ClipDeckTests/PlaybackResumeTests.swift` (Swift Testing, ClipDeckTests, shard 1):
  - `startMs`: saved 0; saved mid-episode; within 1 s of the end; past the end; unknown duration 0.
  - `needsCheckpoint`: 4999 ms apart and 5000 ms apart, in both directions.
  - `PlayerModel` with a `TestMediaFactory.makeVideo` 6 s clip and `startAtMs: 3000`: `hasRestored` is false at first, then true, with `currentMs` 3000 ± 50.
  - A file-backed temporary `ModelContainer`: an episode's position, written and saved, is read back by a second container on the same URL. This is the "survives a kill" proof.
- AC-5: New UI test class `ios/ClipDeckUITests/ResumePositionUITests.swift` (shard 4, `-uiTestingSampleSeconds 30`). (a) Open Episode 1, play, pause near 0:05, read the `Playback position` slider value, go back with `player.back`, reopen: the slider reads the same value ± 0.5 s before any tap. (b) The same, but send the app to the background (`XCUIDevice.shared.press(.home)`, then `app.activate()`) while playing, before going back. Use the `UITestSupport` helpers for the launch and the taps.
- AC-6: docs/ARCHITECTURE.md (or the player section of DESIGN.md) gets one line for the save points and the restore rule.

### How to check
- CI (ci_only): `gh workflow run ios-simulator.yml --ref <branch> -f only_testing="ClipDeckTests ClipDeckUITests/ResumePositionUITests ClipDeckUITests/MiningFlowUITests ClipDeckUITests/PlaybackOverlayUITests"`, then one `scope=all` before landing. Shard map: ClipDeckTests (with PlaybackResumeTests), MiningFlowUITests and PlaybackOverlayUITests are in shard 1, and ResumePositionUITests is in shard 4.
- Brent's iPhone: watch to the middle, then swipe the app away from the app switcher. Reopen the app and the episode: it resumes within 5 s. Also lock the phone mid-episode: it resumes exactly.

### Agent notes
- Shape: no schema change, so no migration. `Episode.lastPositionMs: Int` stays the only store.
- `UITesting` uses an in-memory store, so a kill-and-relaunch UI test can't prove persistence. AC-4's file-backed test covers that instead.
- T-057 (PR #76, not on main) also edits PlayerView.swift, in the overlay hit areas. The changes are in different regions.
- Source: Brent's goal "home-header-and-resume", item 2.

### Out of scope
- Changing the near-the-end rule, a "Resume / Start over" prompt, progress bars on episode rows.
