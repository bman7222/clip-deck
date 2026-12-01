---
id: T-056
title: The centre play button is easier to hit, and its play/pause icon swaps quickly
lane: frontend
depends_on: []
status: todo
round: 0
base_sha:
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
