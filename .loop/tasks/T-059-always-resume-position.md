---
id: T-059
title: An episode always reopens where you left off, even after the app is closed or killed
lane: backend
depends_on: []
status: done
round: 1
base_sha: 2a6a0c55b7da6935c3e68e8f124ea8a6d9bb5c91
issue:
spec:
model: opus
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

## Implementation notes (round 1)
_by loop-backend · 2026-12-07 03:59_
- Root causes confirmed by reading: `PlayerView.onDisappear` was the only writer and nothing called `context.save()`; `PlayerModel.loadDuration` seeks to the saved place asynchronously with no "done" signal, so leaving before that seek wrote the tick's 0 (or a partial value) over the real place.
- Changed:
  - `PlayerModel.swift`: new `nonisolated enum PlaybackResume` (`startMs(savedMs:durationMs:)` holds the old rule, `needsCheckpoint(currentMs:savedMs:)` is `abs(diff) >= 5000`). `loadDuration` uses `startMs`; new `private(set) var hasRestored`, set by a `defer` in `loadDuration`, so it turns true on every path (after the seek, no seek, duration failed).
  - `PlayerView.swift`: one `savePosition()` (guard `hasRestored`, `durationMs > 0`, value changed; write; `try? context.save()`). Called on `isPlaying` true→false, in `onDisappear` before `tearDown()`, on `scenePhase` != `.active`, and from the 5 s checkpoint. T-057's overlay metrics and `restartingFromEnd` are untouched.
  - `docs/ARCHITECTURE.md`: one line on the save points and the restore rule (Data, `Episode`).
- Files: ios/ClipDeck/Features/Player/PlayerModel.swift, ios/ClipDeck/Features/Player/PlayerView.swift, ios/ClipDeckTests/PlaybackResumeTests.swift (new), ios/ClipDeckUITests/ResumePositionUITests.swift (new), docs/ARCHITECTURE.md
- Tests: `PlaybackResumeTests` (startMs: 0, mid, within 1 s of end incl. 58 999 vs 59 000, past end, duration 0; needsCheckpoint 4999/5000 both ways) and `PlaybackResumeIntegrationTests` (PlayerModel with a 6 s TestMediaFactory clip and startAtMs 3000: hasRestored false at first, then true with currentMs 3000 ± 50; a file-backed ModelContainer write read back by a second container on the same URL). UI: `ResumePositionUITests` (a) pause near 0:05, back, reopen; (b) the same with home + activate while playing.
- Checked: nothing runs on this Windows machine (ci_only). `git diff --check` clean. only_testing: `ClipDeckTests ClipDeckUITests/ResumePositionUITests ClipDeckUITests/MiningFlowUITests ClipDeckUITests/PlaybackOverlayUITests`. ResumePositionUITests is in no shard list, so a full run puts it in shard 4.
- Gotchas (deviations, simplest safe option taken):
  - The `currentMs` observer is not on PlayerView's body. PlayerView.body never read `currentMs` before (only `Scrubber` does), and an `.onChange(of: model?.currentMs)` there would re-evaluate the whole player body at 20 Hz. It sits in a tiny `PositionCheckpoint` child view in a `.background`, so only that view redraws per tick. Same mechanism as AC-3, narrower scope.
  - `savePosition` also guards `durationMs > 0`: AC-2 sets `hasRestored` when the duration fails to load, and without this a video that failed to load would save 0 over the real place on leaving.
  - The UI test runs in portrait and goes back with the navigation bar's back button: `player.back` exists only in the landscape top bar, and landscape hides the scrubber until a tap (AC-5 says "before any tap"). It reads the `player.currentTime` label (0.1 s steps) next to the `Playback position` slider, because the slider's accessibility value is a whole percentage (0.3 s steps on 30 s).
- Tester, look at:
  - Does the restore seek ever leave `currentMs` at a stale tick value once `hasRestored` is true? The integration test checks 3000 ± 50; if it fails, that is the race.
  - UI test (a) also passed on the old code path (onDisappear already wrote the value in memory); it is a regression guard. The kill/background fix is proven by the file-backed unit test plus Brent's iPhone checks (swipe-kill, lock).
  - Make a Card's `playSegment` pauses also save the position (the clip's end). That is where the user is, so intended.

CI round 1: run 47785556938 (PR #78): plan, ipa, shards 1, 2, 4 passed (PlaybackResumeTests in ClipDeckTests, ResumePositionUITests in shard 4 green). Shard 3: LookupModeTesterUITests.testHoldAfterATapShowsCopyAndLookUp, "Timed out while evaluating UI query" inside UITestSupport.launchSeeded (line 18, waiting for the Library's Sample Show tile at launch), before the player opened. Treated as a runner flake: reran shard 3 only.

## Test report (round 1)
_by loop-tester · 2026-12-07_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 `PlaybackResume.startMs` / `needsCheckpoint`, `loadDuration` uses `startMs` | Pass | PlayerModel.swift: `nonisolated enum PlaybackResume`, rule identical to the old one (`saved > 0 && saved < duration - 1000`), `abs(diff) >= 5000`; unit tests green in run 47785556938 shard 1 (xcresult queried) |
| AC-2 `hasRestored` true on every path, no save before | Pass | `defer { hasRestored = true }` covers no-asset, failed load, no seek, after seek (PlayerModel.swift:164); `savePosition` guards it (PlayerView.swift:~1029); integration test `playerRestoresTheSavedPositionBeforeItCountsAsRestored` Success |
| AC-3 one `savePosition()` from pause, onDisappear (before tearDown), scenePhase != active, 5 s checkpoint | Pass (read, plus UI tests) | PlayerView.swift diff: all four call sites. Checkpoint sits in child `PositionCheckpoint` instead of `.onChange(of: model?.currentMs)` on the body: a sound deviation (no 20 Hz body redraw). After a save `lastPositionMs == currentMs`, so no repeat saves; before restore the call is a cheap guarded no-op. |
| AC-4 unit tests (startMs 5 cases, needsCheckpoint both ways, PlayerModel restore 3000 ± 50, file-backed second container) | Pass | xcresult shard 1: all 6 `PlaybackResumeTests` + 2 `PlaybackResumeIntegrationTests` = Success (ran, not skipped) |
| AC-5 `ResumePositionUITests` (a) pause/back/reopen, (b) home + activate | Pass | xcresult shard 4: `testReopensWherePaused`, `testReopensWherePausedAfterTheAppWasInTheBackground` = Success. Deviation accepted: portrait + nav-bar back, `player.currentTime` label (player.back is landscape-only) |
| AC-6 ARCHITECTURE.md line | Pass | docs/ARCHITECTURE.md Episode bullet |

### Review notes
- Swift 6: `PlaybackResume` is `nonisolated` (module default is MainActor), closure and child view are MainActor; no isolation problem, and it compiled in CI.
- T-057 code (`restartingFromEnd`, overlay metrics) untouched; only additive hunks in PlayerView (isPlaying onChange gets one line first).
- The `isPlaying` true->false line runs before the controls code, so it cannot affect T-057's logic.

### Findings
Could fix (not blocking): UI test (a) also passes on the old code, and no revert-the-code check was possible (no Mac). The kill-survival proof is the file-backed store test plus Brent's iPhone check.
Could fix: shard 3 `LookupModeTesterUITests.testHoldAfterATapShowsCopyAndLookUp` timed out in `UITestSupport.launchSeeded` at launch, before the player. Unrelated to this diff (the test does not touch resume), green on rerun. Treated as a pre-existing flake.

```text
VERDICT: Pass
SPEC: AC-1..AC-6 met
CHECKS_RUN: CI run 47785556938 on afa44cb (plan, ipa, shards 1-4 success, shard 3 after one rerun); xcresult shard 1 and 4 queried: 8 unit tests and 2 UI tests ran and passed
UNVERIFIED: Brent on iPhone: swipe the app away mid-episode, reopen (resumes within 5 s); lock the phone mid-episode (resumes exactly)
REVIEWED_AT: afa44cb
```
