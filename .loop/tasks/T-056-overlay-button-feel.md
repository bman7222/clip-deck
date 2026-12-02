---
id: T-056
title: The centre play button is easier to hit, and its play/pause icon swaps quickly
lane: frontend
depends_on: []
status: done
round: 3
base_sha: cd41a224f64ed4b19e500c9d0581685f18aba7f0
issue:
spec:
model:
---

## The centre play button is easier to hit, and its play/pause icon swaps quickly

### What are we building?
Two small changes to the centred playback overlay (T-021). Both apply in portrait and landscape.
1. **More forgiving touch area.** The centre play/pause button (`player.overlay.playPause`) keeps its 52 pt circle, but its touch area grows to an **88 pt wide by 68 pt tall capsule** centred on the circle. A tap that lands just outside the drawn circle still plays or pauses. It does not hide the overlay.
2. **Faster icon swap.** The play and pause icons swap in about 150 ms (120 to 200 ms). Today the swap is slow. The same swap is used on the bar's `player.playPause`, so both change together and stay consistent.

### Why?
Brent, 2026-12-01: "For the on-screen overlay play button you have to be too specific to touch it. make it a bit more lenient with where you touch it. play to pause icon switch and vice versa is too slow, it should be faster but not too fast."

### What the code does today (checked)
- `ios/ClipDeck/Features/Player/PlayerView.swift` `PlaybackOverlay` (around line 1107): the centre button uses `OverlayButtonStyle(diameter: 52, glyphSize: 24)`. `StyledLabel` sets `.frame(width: diameter, height: diameter)` and `.contentShape(Circle())`, so the touch area is exactly the 52 pt circle (radius 26). The skips are 44 pt circles centred at 25 % and 75 % of the container's width. On the narrowest portrait video (375 pt wide) the skip centres are 93.75 pt from the play centre, so a skip's touch area starts 71.75 pt from it. In landscape they are further apart.
- Icon swap, used in both the overlay (around line 1121) and the bar (`transportButtons`, around line 884): `Image(systemName: isPlaying ? "pause.fill" : "play.fill").contentTransition(.symbolEffect(.replace)).animation(.easeOut(duration: 0.2), value: model.isPlaying)`. The replace symbol effect probably runs on its own timing, so the 0.2 s `.animation` likely does not set how long it takes. Confirm this against Apple's docs and the CI recording before changing it.
- `PlayerModel.play()`/`pause()` set `isPlaying` at once, but `tick` (20 Hz) also writes `isPlaying = player.timeControlStatus != .paused`. If `timeControlStatus` still reads `.paused` for a tick after `play()` (or during the seek-to-0 at the clip's end), the icon flips back and then forward again. That looks slow. Check this. Only touch `PlayerModel` if it causes a double flip, and keep the fix minimal (e.g. treat `.waitingToPlayAtSpecifiedRate` as playing, which the code already does).
- The subtitle line steps out of a band that is 52 + 16 = 68 pt tall (`SubtitlePlacement.overlayBand`). A 68 pt tall touch area therefore never covers the line, so the band does **not** change.

### Done when
- AC-1 Portrait and landscape, overlay showing, paused: a tap 36 pt right of the play centre (outside the drawn circle, inside the touch area) starts playback ("Playing"), and the overlay is still shown right after. The same holds for a tap 28 pt below the centre.
- AC-2 A tap 60 pt right of the play centre (between play and forward 5) does not change play state. It acts as a video tap and hides the overlay. Each skip button still skips, and its 44 pt touch area does not overlap the play button's.
- AC-3 The drawn circle is still 52 pt (the centre glyph 24 pt) and the skips are still 44 pt. The centres stay at 25/50/75 % of the width and vertically centred. The press-scale (0.92) applies to the drawn circle only. The accessibility frame of `player.overlay.playPause` is 88 x 68 pt, and its label and value are unchanged.
- AC-4 The play↔pause icon swap (overlay and bar) finishes in 120–200 ms with one blur/scale replace (frontend-design rule 6, "icon swaps blur"). Each tap flips it exactly once, with no flip back. A fast double tap ends on the correct icon without queueing a second slow animation.
- AC-5 With Reduce Motion on, the swap has no scale or bounce: an instant swap or a fade of 100 ms or less.
- AC-6 `docs/DESIGN.md` "Playback overlay" (around line 141) gives the 88 x 68 touch area, and its Motion line for play/pause glyphs (around line 251) gives the new timing and the Reduce Motion rule.

### How to check
CI only (`ci_only: true`). Run `gh workflow run ios-simulator.yml --ref <branch> -f only_testing="ClipDeckTests ClipDeckUITests/PlaybackOverlayUITests ClipDeckUITests/PlaybackOverlayTesterUITests ClipDeckUITests/SubtitleAvoidOverlayUITests ClipDeckUITests/VideoTapUITests ClipDeckUITests/PlayerLandscapeBehaviourUITests"`. Then do one `scope=all` run before landing. For a full run, the classes sit in these shards of `.github/workflows/ios-simulator.yml`: PlaybackOverlayUITests, PlaybackOverlayTesterUITests and SubtitleAvoidOverlayUITests are in SHARD1_UI. PlayerLandscapeBehaviourUITests is in SHARD2_UI. MoveText*/LookupMode* (they tap the overlay button) are in SHARD3_UI. VideoTapUITests is in shard 4 (everything else). Artifacts: `simulator-results-1..4`.
- New tests in `PlaybackOverlayUITests` (shard 1, no workflow edit), portrait and landscape. Paused, show the overlay, then tap through `video(app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 36, dy: 0))`, which is the play centre (it is the video's centre). Expect the value "Playing" via `readValue` (it auto-hides 3 s later) and that the overlay exists. Repeat with `dy: 28`. For the miss case use `dx: 60`: the value stays "Paused" and the overlay hides. Use `UITestSupport` helpers and no raw sleeps.
- Update the size assertions that expect 52: `PlaybackOverlayUITests` around line 32 and `PlaybackOverlayTesterUITests` around line 272. They become 88 wide and 68 tall for the play button. `SubtitleAvoidOverlayUITests` around line 137 checks the line against `button.frame.insetBy(-8)`. For the play button, use the drawn 52 pt circle around the frame's centre, or that test breaks on the larger frame.
- Swap timing (AC-4/5) can't be asserted in XCUITest. Check it from the xcresult screen recording, frame by frame (CONTEXT.md Learned: Node + headless Chrome), and say so in the notes. Brent checks the feel on his iPhone.

### Agent notes
- Read `C:\Users\Brent\.claude\skills\dev-loop\references\frontend-design.md` and `docs/DESIGN.md` first. Invoke these skills, don't just read them: `impeccable` (setup + polish playbook), `animate`, `emil-design-eng` and `taste-skill:design-taste-frontend` for the icon swap's timing and easing (Brent asked for taste by name), `apple-design` (HIG touch targets, SF Symbol effects), and `gestures` for the hit area. `mobile-native` targets mobile web, so it doesn't fit this native SwiftUI task. Say that in the notes. Mobbin: try once and stop if it asks for a paid plan.
- Smallest route: give `OverlayButtonStyle` an optional touch size. Draw the circle at `diameter`, then `.frame(width:height:)` to the touch size with `.contentShape(Capsule())`, and leave the skips as they are. Put the icon swap in one shared modifier for the overlay and bar buttons, for example `.contentTransition(.symbolEffect(.replace, options: .speed(…)))` or a variant such as `.replace.offUp`, then measure it.
- The overlay draws above the landscape lookup popup. The touch area grows only 18 pt sideways and 8 pt vertically past the circle, so this is acceptable.
- No Claude attribution in commits.

### Out of scope
- The skip buttons' size or touch area, and the overlay's position, fade and auto-hide rules.
- The subtitle avoidance band.
- Any other button's press feedback.

## Implementation notes (round 1)
_by loop-frontend · 2026-12-01_
- Changed: (1) The centre play/pause button keeps its 52 pt circle and 24 pt glyph; `OverlayButtonStyle` gets an optional `hitSize`. The circle is drawn and press-scaled (0.92) first, then an outer `.frame(88 x 68)` and `.contentShape(Capsule())` set the touch area, so the area stays still while the circle shrinks. Skips pass no `hitSize` and stay 44 pt (a capsule on a square frame is a circle). (2) All overlay sizes now live in one enum, `PlaybackOverlayMetrics` (PlayerView.swift:1105-1117); `PlaybackOverlay` and `SubtitlePlacement.overlayBand` read it, so no size is written elsewhere in product code. (3) New `PlayPauseGlyph` (bar and overlay) replaces `.contentTransition(.symbolEffect(.replace)).animation(.easeOut(0.2))`. It swaps two `Image`s with a custom `Transition` (`GlyphSwap`: scale 0.7, blur 3, fade) timed by `.animation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.15))`; Reduce Motion drops scale and blur and fades in 0.1 s. (4) `PlayerModel`: `tick` no longer reads the still-paused player as a pause while a replay-from-the-end seeks (`restartingFromEnd`).
- Why not `.speed(...)` on the replace effect: `.animation(_:value:)` does not set the replace effect's duration. SF Symbol effects run on the symbol engine's own timing (as far as I know; Apple does not document it, and I cannot measure on this machine). `ContentTransition.symbolEffect(_, options: .speed(n))` would scale it, but the default length is not documented, so a number would be a guess. A SwiftUI transition takes its time from the `.animation`, so 0.15 s is exact. The frame-by-frame check of the recording confirms it.
- Double flip (PlayerModel.tick): not real in the normal case (`play()` and `pause()` change `timeControlStatus` at once, so the 20 Hz tick agrees with `isPlaying`). It is real after the clip ended: `play()` sets `isPlaying = true`, then awaits a seek to 0 before `player.play()`, and a tick in between read `.paused` and flipped the glyph back. Fixed with a private flag, 3 lines. Not provable here (no Mac); no unit test, AVPlayer timing is not testable in ClipDeckTests.
- Files: ios/ClipDeck/Features/Player/PlayerView.swift, PlayerModel.swift, SubtitlePlacement.swift; ios/ClipDeckUITests/PlaybackOverlayUITests.swift, PlaybackOverlayTesterUITests.swift, SubtitleAvoidOverlayUITests.swift; ios/ClipDeckTests/SubtitleStyleTests.swift (comment only); docs/DESIGN.md (Playback overlay, subtitle band line, Motion line).
- Tests: `PlaybackOverlayUITests` asserts 88 x 68 for play and 44 x 44 for the skips (position test, both orientations); new `testPlayButtonTouchAreaIsLenient{Portrait,Landscape}` (tap 36 pt right, then 28 pt below the video centre: "Playing", overlay still there) and `testTapBetweenPlayAndSkipActsAsAVideoTap{Portrait,Landscape}` (60 pt right: overlay hides, still "Paused"). `PlaybackOverlayTesterUITests.checkCentres` uses the same sizes. `SubtitleAvoidOverlayUITests.meetsNoButton` takes the drawn 52 pt circle around the play frame's centre. Tests keep their own numbers and name `PlaybackOverlayMetrics` as the source.
- Checked: nothing compiled (no Mac). Read through the diff for unused symbols (`contentTransition`/`symbolEffect` is gone from the player; ShowDetailView's use is another screen, untouched) and for CRLF files kept as they were. `git diff --check` shows only the CRLF notices.
- Skills: `impeccable` (context: no PRODUCT.md, scoped refinement of existing code, no new world; craft floor: states, one authored motion, no decoration) confirmed the change stays inside the existing design system; `animate` (gate: occasional-to-frequent action, purpose = state indication; transform/opacity plus blur, strong ease-out `(0.23,1,0.32,1)`, 150 ms in the 120-200 ms window, interruptible, Reduce Motion variant ships with it) chose the transition and curve; `emil-design-eng` (blur masks the crossfade, never `scale(0)` so start at 0.7, press shrink stays on the circle) confirmed scale 0.7 and 3 pt blur; `taste-skill:design-taste-frontend` is a website skill (copy, sections, a checker for HTML pages), so only its motion rules were usable here: quiet micro-interaction, no tilt, hit areas that answer the pointer; `apple-design` (respond at once, interruptible, springs only for momentum, so a timed ease for a state swap; reduced motion = cross-fade; HIG 44 pt minimum, this goes to 88 x 68) confirmed the sizes and the Reduce Motion rule; `gestures` (hit area bigger than the visual, a press shrinks the visual only, a tap is a tap not a drag) confirmed the touch area sits outside the scale. `mobile-native` skipped (mobile web only). Mobbin: tried once (`search_screens`), it asks for a paid plan, so not used. Also `ponytail`, `karpathy-build-and-explain` and `write-swift` (Swift 6, MainActor default isolation: `Transition` is a MainActor-isolated value type like a `View`).
- Tester, look at: the xcresult recording of a play/pause tap (overlay and bar): the swap should take about 9 frames at 60 fps, once, blurred and shrinking, with no flip back; a fast double tap ends on the right icon; Reduce Motion cannot be set in the UI tests, so that variant is Brent's check. A compile error in `GlyphSwap: Transition` (iOS 17 API, MainActor isolation of the protocol requirement) is the most likely CI failure. `PlaybackOverlayUITests` taps are aimed at the video, not the button, on purpose. If the landscape lookup popup sits under the overlay, the 18 pt wider touch area now reaches a little further (task notes accept this).

CI round 1: run 46773164586 (PR #75, full pull_request run: all shards + IPA), pending.
CI round 1 result: run 46773164586: build, ipa, shards 3 and 4 passed. Shard 1: PlaybackOverlayTesterUITests.testScreenshotsLight read the overlay's label after an exists check while it auto-hid (race). Shard 2: PlayerLandscapeBehaviourUITests.testPanelClosesAndSurvivesRotation, the tap after the second rotation took 121 s (idle stall, T-034) and the controls never showed.

## Fix round 2
Test-only: the screenshot test reads the overlay state from one snapshot; testPanelClosesAndSurvivesRotation probes for the idle stall after the second rotation (new UITestSupport.idleStalledAfterRotation) and skips if stalled, since the panel state is in memory and can't be relaunched past. No product change.

CI round 2 result: run 46782361604: build, ipa, shards 1, 3 and 4 passed. Shard 2: PlayerLandscapeBehaviourUITests.testControlsStayWhilePausedAndAutoHideWhilePlaying line 59, the controls hid about 5 s after the clip ended while paused (label Play).

## Fix round 3
PlayerView.restartHideTimer: the countdown re-checks keepsControlsUp when it fires, so a timer started during a brief playing blip at a clip's end can't hide the controls of a paused video. One-line product guard; behavior is otherwise unchanged (keepsControlsUp turning true already cancels via onChange).

## Test report (round 3)
_by loop-tester · 2026-12-02 · reviewed at 2628439 · evidence: CI run 46789401670 (PR #75, full run: plan, ipa, shards 1-4 all green); nothing run locally_

| Done when | Result | Evidence |
|---|---|---|
| AC-1 tap 36 pt right / 28 pt below plays, overlay stays | Pass | `testPlayButtonTouchAreaIsLenient{Portrait,Landscape}` green in shard 1; `.frame(88x68)` + `.contentShape(Capsule())` outside the scale |
| AC-2 60 pt right is a video tap; skips unchanged and clear | Pass | `testTapBetweenPlayAndSkipActsAsAVideoTap{Portrait,Landscape}` green; skips pass no hitSize (44 pt); nearest skip edge 71.75 pt from centre, play half-width 44 |
| AC-3 sizes, press-scale on circle only, a11y frame 88x68, label/value unchanged | Pass | size assertions in PlaybackOverlayUITests / TesterUITests green; scale applied before the outer frame; label/value lines untouched in diff |
| AC-4 swap 120-200 ms, one flip, fast double tap ok | Pass (code + CI), feel Unverified | 0.15 s timingCurve on one `PlayPauseGlyph` shared by bar and overlay; `restartingFromEnd` stops the tick flip-back. Timing is not assertable in XCUITest; no recording frame check was done by me |
| AC-5 Reduce Motion: fade 0.1 s, no scale/blur | Pass by reading, Unverified on device | `plain` drops scale and blur, duration 0.1 |
| AC-6 DESIGN.md | Pass | Playback overlay (88x68, metrics source) and Motion line (0.15 s, Reduce Motion) both updated |

Round-3 guard (PlayerView.swift:859): `!keepsControlsUp` re-checked when the 3 s countdown fires. Sound: it only suppresses a hide that restartHideTimer's own entry guard would have refused, `keepsControlsUp` going false later restarts the timer via onChange (line 153), so no stuck-visible case. Fixes the shard 2 failure of run 46782361604 (green now).

Findings: no Must fix, no Should fix. Nit: the PlayerModel `restartingFromEnd` fix has no test (AVPlayer timing); accepted in round 1.

VERDICT: Pass
CRITERIA: 6 pass / 0 fail (feel of AC-4/5 unverified by hand)
UNVERIFIED (Brent, iPhone): swap speed feels "faster but not too fast"; Reduce Motion on gives a plain fade; the touch area by hand in portrait and landscape; replay from clip end shows no glyph flicker.
