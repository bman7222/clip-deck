---
id: T-055
title: A tap on the video shows the controls and never pauses; only the play button plays or pauses
lane: frontend
depends_on: []
status: done
round: 2
base_sha: bdc7c7bae00e9f14e0506d7efe2e1c153e38a4ec
issue:
spec:
model:
---

## A tap on the video shows the controls and never pauses; only the play button plays or pauses

### What are we building?
Undo T-038's "pause wins a tap". A tap anywhere on the video (or on the subtitle line when it isn't a Lookup Mode word tap) only shows or hides the controls, like Netflix: portrait shows/hides the centred overlay (back 5 s, play/pause, forward 5 s), landscape shows/hides the bars and the overlay together. Play state changes only through a play/pause button (overlay `player.overlay.playPause` or bar `player.playPause`). Everything else about the overlay stays as it is today: it starts hidden, a second tap hides it, it auto-hides 3 s after playing starts, stays while paused, and a real pause shows it.

### Why?
Brent, 2026-12-01, urgent, breaks release v0.7.0: "Tapping on the video screen anywhere now seems to pause the video. The video should only pause and play when pressing on the button. Tapping somewhere else should simply bring up the overlay where pause/play and skip ahead buttons are much like Netflix." A new release (v0.7.1) ships the fix.

### Done when
- AC-1 Portrait, video playing, overlay hidden: a tap on the video (away from any button) leaves it "Playing" and shows the overlay. A second tap while the overlay shows hides it and the video is still "Playing".
- AC-2 Landscape, same: a tap shows the bars and the overlay without pausing; a second tap hides them; still "Playing".
- AC-3 A tap on a large subtitle line that covers the overlay's play spot (Lookup Mode off) behaves like AC-1/AC-2: shows the overlay, never pauses, portrait and landscape.
- AC-4 While playing, the overlay shown by a tap still auto-hides about 3 s later (existing timing tests stay green).
- AC-5 The overlay play/pause button toggles Playing/Paused, and back 5 s / forward 5 s skip, in both orientations (existing PlaybackOverlayUITests cases, minus their T-038 workarounds).
- AC-6 Lookup Mode unchanged: a word tap still highlights, pauses and opens the popup; ✕ resumes a video the lookup paused; LookupModeUITests and LookupModeTesterUITests stay green.
- AC-7 No test, helper or comment still claims a tap on the video pauses it.

### How to check
CI only (Windows, no Mac): push the branch, then
`gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/VideoTapUITests ClipDeckUITests/PlaybackOverlayUITests ClipDeckUITests/PlaybackOverlayTesterUITests ClipDeckUITests/PlayerLandscapeBehaviourUITests ClipDeckUITests/LookupModeUITests ClipDeckUITests/LookupModeTesterUITests ClipDeckUITests/MoveTextTesterUITests ClipDeckUITests/MoveTextUITests"` (space-separated). Read the `simulator-results-1` artifact only if something fails. Before landing, one full run (`scope=all`) since `UITestSupport.tapBarButtonWhilePlaying` is used across shards. Then the orchestrator tags `v0.7.1` (release.yml builds the IPA and updates the SideStore source).

Shards in `.github/workflows/ios-simulator.yml`: SHARD1_UI has PlaybackOverlayUITests, PlaybackOverlayTesterUITests; SHARD2_UI has PlayerLandscapeBehaviourUITests; SHARD3_UI has MoveTextUITests, MoveTextTesterUITests, LookupModeUITests, LookupModeTesterUITests. PausePrecedenceUITests is unlisted (shard 4); its replacement VideoTapUITests also lands in shard 4, which is fine (4 short tests).

### Agent notes
- Root cause, all in `ios/ClipDeck/Features/Player/PlayerView.swift`: `toggleControls()` (landscape, ~line 810) and `togglePortraitOverlay()` (portrait, ~line 833) each start with `if pauseIfPlaying() { …; return }`. Delete both lines and the `pauseIfPlaying()` helper (~line 815); the plain `.toggle()` + `restartHideTimer()` that follows is exactly the wanted behaviour. Both are reached from the video's `.onTapGesture(perform: onTap)` (~line 663), the subtitle line's `onPlainTap: onTap` (~line 742) and the landscape panel handle's single tap (~line 503), so this one change covers every tap path. Leave the style-menu / Move-Text early returns as they are.
- Update the stale comments: ~line 661 ("a tap now pauses, T-038") and ~line 741 ("pause wins"), and the doc comments on the two functions.
- Tests: replace `ios/ClipDeckUITests/PausePrecedenceUITests.swift` with `VideoTapUITests.swift` (delete the old file; XcodeGen picks up the folder). Keep its setup (30 s clip, `-uiTestingLongLine`, large line style `{"sizeStep":5,"up":0.45}`). Cases, portrait and landscape: tap the video at a spot away from the overlay buttons (e.g. normalized 0.37, 0.15, as today) → overlay appears and `player.video` value stays "Playing"; tap again → overlay gone, still "Playing"; tap the large line centre → overlay appears, still "Playing". Read play state from `player.video`'s accessibility value (no tap needed). Use `UITestSupport` launch/rotate helpers. Mind the 3 s auto-hide race (CONTEXT Learned: poll with `UITestSupport.wait(timeout:interval: 0.05)`; the first tap's idle wait can be slow, so the "second tap hides" check should first confirm the overlay is shown, then tap within its window, and accept a timer hide only if the play state is still "Playing").
- Remove T-038 workarounds that would now hide a regression: `UITestSupport.resumeIfPausedByTap` and its calls (`UITestSupport.swift` ~213–236, `PlaybackOverlayUITests.swift` ~284), the "if Paused, tap play again" block in `checkSkipsAndPlayPause` (~line 72), and fix the T-038 comments in `LookupModeUITests.swift` ~100 and `MoveTextTesterUITests.swift` ~225, ~318. Reading state from `player.video` can stay.
- docs/DESIGN.md line 144 already describes the wanted portrait rule; add the same "a tap never plays or pauses" to line 143 (landscape). Update docs/DEVELOPMENT.md if it lists UI classes.
- Design: this is a behaviour revert, no new visuals. Per CONTEXT, name the design skills consulted (gestures, mobile-native) in the Implementation notes; Mobbin not needed.
- Builders can't compile Swift: scan changed Swift files for lines with an odd number of `"`.
- Source: Brent's message 2026-12-01; reverses T-038 (#48).

### Out of scope
- Double-tap to skip (Netflix style), new overlay visuals, changing the 3 s auto-hide, or what a Lookup Mode word tap does.
- The release itself (tag `v0.7.1`) is the orchestrator's step after landing.

## Implementation notes (round 1)
- **What changed.** `PlayerView.toggleControls()` and `togglePortraitOverlay()` no longer start with `if pauseIfPlaying() { … return }`; the `pauseIfPlaying()` helper is deleted (no other callers). Every tap path (video `.onTapGesture`, subtitle line `onPlainTap`, landscape panel handle single tap) goes through these two functions, so a tap now only toggles the controls/overlay. Style-menu and Move-Text early returns are untouched; Lookup Mode word taps (`SelectableText` lookup path, `startLookup`) are untouched.
- **Tests.** `PausePrecedenceUITests.swift` deleted; new `VideoTapUITests.swift` (4 tests, shard 4): portrait/landscape "tap shows, second tap hides, still Playing" (landscape also checks the bars), and portrait/landscape "tap on the large line (sizeStep 5, up 0.45) shows the overlay, still Playing". Play state read from `player.video`'s value. Video tap spot is normalized (0.37, 0.3): away from the overlay row and below the landscape top bar.
- **T-038 workarounds removed.** `UITestSupport.resumeIfPausedByTap` and its 3 calls (2 in `tapBarButtonWhilePlaying`, 1 in `PlaybackOverlayUITests.readValue`); the "if Paused, tap play again" block in `PlaybackOverlayUITests.checkSkipsAndPlayPause`. `@discardableResult` now sits directly on `tapBarButtonWhilePlaying` again (it was on the removed helper by mistake).
- **Comments/docs (AC-7).** PlayerView comments (~661, ~741, toggle doc comment), `Components.swift` onPlainTap comment, `LookupModeUITests` playState doc, `MoveTextTesterUITests` two comments; `docs/DESIGN.md` landscape overlay bullet now says a tap never plays or pauses; CLAUDE.md status line for T-038 notes it was undone by T-055. DEVELOPMENT.md has no class list for these tests, so unchanged.
- **Checks.** No Mac: nothing compiled. Scanned changed Swift files for odd-quote lines (only pre-existing multi-line doc comments hit). grep: no `pauseIfPlaying`, `resumeIfPausedByTap`, `PausePrecedence` or `T-038` left in ios/, docs/, .github/. `project.yml` globs the whole `ClipDeckUITests` folder, so CI's `xcodegen generate` picks up the new file and drops the deleted one.
- **Design skills.** Read frontend-design.md; this is a behaviour revert with no visual change, so no design skill was invoked (gestures/mobile-native not needed; Mobbin not needed). write-swift followed for the new XCTest file.
- **Tester, look closely at:** `PlaybackOverlayUITests.checkSkipsAndPlayPause` now relies on `showOverlay` (a video tap while playing) and then a tap on the overlay's play/pause within its 3 s window, as it did before T-038; a slow runner could lose that window. `VideoTapUITests` second tap: if the timer hid the overlay first, the tap re-shows it and the test waits for the timer (6 s), still requiring "Playing". Full `scope=all` run before landing (tapBarButtonWhilePlaying is shared across shards).

CI: run 46682975071 (PR #74, full run): shards 2 and 3 passed; shard 4: 3 of 4 VideoTapUITests passed, the landscape show/hide test failed in setup after a double idle stall (a late overlay tap missed the hidden Play); shard 1 + ipa never got a macOS runner.

## Fix round 2
VideoTapUITests.openPlaying (landscape): start playback with a retry that re-shows the overlay and taps where its Play was read (tapBarButtonWhilePlaying pattern), so a tap delayed by an idle stall cannot miss. No product change.
CI round 2: run 46731458985 (PR #74): shards 1 and 2 passed; shard 3, shard 4 and ipa never got a macOS runner (GitHub capacity). Shard 3 already passed on the same app code in 46682975071. Shard 4 re-run alone (job 142943716911), pending.

## Test report (round 2)
_by loop-tester · 2026-12-01_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 portrait tap shows, second hides, Playing | Pass | VideoTapUITests portrait show/hide, run 46682975071 shard 4 and 46731458985 shard 4 |
| AC-2 landscape tap shows bars + overlay, second hides, Playing | Pass | VideoTapUITests landscape show/hide: failed in setup in -075 (test-side stall), passed in 46731458985 shard 4 after the retry fix |
| AC-3 large line tap, portrait and landscape | Pass | VideoTapUITests line tap x2, both runs |
| AC-4 auto-hide ~3 s | Pass | PlaybackOverlayUITests / PlayerLandscapeBehaviourUITests green in 46731458985 (shards 1, 2); no timer code changed |
| AC-5 overlay play/pause and skips, both orientations | Pass | PlaybackOverlayUITests shard 1 green in 46731458985 |
| AC-6 Lookup Mode unchanged | Pass | Lookup/MoveText classes (shard 3) green in 46682975071 on identical product code; no product change since; shard 3 got no runner in round 2 |
| AC-7 no stale claim | Pass | grep: no pauseIfPlaying, resumeIfPausedByTap, PausePrecedence in ios/docs/.github; comments in PlayerView, Components, LookupModeUITests, MoveTextTesterUITests updated |

### Findings
None. Diff read: product change is only the two deleted `pauseIfPlaying` lines, the helper, and comments; style-menu and Move-Text early returns untouched. Round-2 change is test-only (retry loop bounded at 3, each wait bounded).

```text
VERDICT: Pass
SPEC: AC-1 to AC-7 met
CHECKS_RUN: none run by me (per brief); CI 46682975071 (shards 2, 3, 4 partial) and 46731458985 (shards 1, 2, 4 incl. all 4 VideoTapUITests); shard 3 and ipa had no runner in round 2
UNVERIFIED: shard 3 and the ipa on 5e9f116 (never got a runner; shard 3 passed on identical app code, release.yml builds its own IPA). Orchestrator's scope=all run before landing covers it. Real-device feel of tap-to-show.
REVIEWED_AT: 5e9f116
```
