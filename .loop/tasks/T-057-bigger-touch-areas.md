---
id: T-057
title: The overlay's play and skip buttons answer in much bigger touch areas
lane: frontend
depends_on: []
status: done
round: 3
base_sha: cf4bc6ee48563d0151652de46c4cddb07a35c8d0
issue:
spec:
model:
---

## Make the play, back 5 and forward 5 buttons hit from a press-length away

### What are we building?
Bigger invisible touch areas for the three overlay buttons; the drawn circles stay the same.

| Button | Circle (unchanged) | Touch area before | Touch area now |
|--------|--------------------|-------------------|----------------|
| Play/pause | 52 pt | 88 x 68 pt | 96 x 88 pt |
| Back 5 / forward 5 | 44 pt | 44 x 44 pt | 88 x 88 pt |

Brent asked for about 100 x 88 for play. On the narrowest video (375 pt portrait) the skip centres are 93.75 pt from the play centre, so 100 wide (50 + 44 = 94) would overlap the skip areas by 0.25 pt. 96 wide (48 + 44 = 92) leaves 1.75 pt. That is why play is 96, not 100. Skip areas reach 49.75 pt from the video's left edge at 375 pt wide and 44 pt above/below the centre of a 211 pt tall video: inside in both orientations.

The subtitle line does not move: `SubtitlePlacement.overlayBand` still comes from the drawn circles. The overlay is already drawn above the line (PlayerView `.overlay` order), so where a touch area overlaps the line the button wins.

### Why?
Brent wants a press that lands one press-length off still to hit the button.

### Done when
- AC-1 `PlaybackOverlayMetrics` has `playHitWidth` 96, `playHitHeight` 88 and a new `skipHitSize` 88; both skip buttons pass it as `hitSize`; the comment that said to keep `playHitHeight` inside the band now says the touch area may reach past it.
- AC-2 The buttons report frames of 96 x 88 and 88 x 88 (centres unchanged), play and skip areas do not overlap at 375 pt, and the skips stay inside the video column in portrait and landscape.
- AC-3 A tap on the subtitle line inside a touch area presses the button, not the line.
- AC-4 Lenient-touch tests aim 44 pt right and 40 pt below the play centre; the "between play and skip" test now taps 60 pt above the centre (no gap remains between play and skip at 375 pt).
- AC-5 `SubtitleAvoidOverlayUITests.meetsNoButton` takes the drawn circle (52 / 44) around each frame's centre, so the line's avoidance is still checked against the circles.

- AC-6 (added by Brent) Settings has a "Touch areas" section: three sliders (play width 52-120, play height 52-110, skip size 44-110, step 2) with live "N pt" readouts and a Reset that restores 96 / 88 / 88. Stored with @AppStorage as `overlay.playHitWidth`, `overlay.playHitHeight`, `overlay.skipHitSize`; the overlay reads them live; circles and subtitle band stay fixed. A footer notes that big values can overlap (later button wins). Every `-uiTesting` launch clears the keys. `TouchAreaSettingsUITests` (new, lands in shard 4) moves a slider, checks the readout and Reset. CLAUDE.md and DESIGN.md updated.

### How to check
- CI (`ci_only`): dispatch `ios-simulator.yml` with only_testing `ClipDeckTests ClipDeckUITests/PlaybackOverlayUITests ClipDeckUITests/PlaybackOverlayTesterUITests ClipDeckUITests/SubtitleAvoidOverlayUITests ClipDeckUITests/VideoTapUITests ClipDeckUITests/TouchAreaSettingsUITests`. PlaybackOverlayUITests, PlaybackOverlayTesterUITests and SubtitleAvoidOverlayUITests are all in SHARD1_UI; VideoTapUITests lands in shard 4. Then one scope=all run.
- New tests: `SubtitleAvoidOverlayUITests/testTapOnTheLineInsideATouchAreaHitsTheButton{Portrait,Landscape}`.
- Brent on iPhone: press well off a button and confirm it still hits.

### Agent notes
- Skills: impeccable, taste-skill:design-taste-frontend, gestures, apple-design; docs/DESIGN.md already updated by the planner for the new sizes (check wording).
- Sizes only in `PlaybackOverlayMetrics` (ios/ClipDeck/Features/Player/PlayerView.swift). Tests, DESIGN.md and these edits were drafted by the planner; the implementer verifies them and finishes anything CI shows is wrong.
- Source: Brent's request 2026-12-02.

### Out of scope
Moving the subtitle line, changing the circles, other buttons.

## Scope addition (Brent, 2026-12-02, after planning)
Brent wants to try sizes on his iPhone: "add a customize ability setting in the settings from the home menu so I can work out which pixel size works best? nothing complicated visually, just an easy way for me to test different sizes".
- A "Touch areas" section in the Settings screen opened from the home screen gear (`library.settings`): three native Sliders with a live "NN pt" readout — play touch width (52–120), play touch height (52–110), skip touch size (44–110, square, both skips) — step 2, and a Reset button back to the defaults. Plain Form look.
- Stored with @AppStorage (keys `overlay.playHitWidth`, `overlay.playHitHeight`, `overlay.skipHitSize`); defaults are `PlaybackOverlayMetrics` (96, 88, 88), kept in that one place. The overlay reads the stored values live.
- Only the invisible touch areas change; the drawn circles and `SubtitlePlacement.overlayBand` stay fixed. A footer line says large values can make neighbouring areas overlap (the later button wins).
- Every `-uiTesting` launch clears the three keys (as with the other player settings), so tests see the defaults; note it in CLAUDE.md's `-uiTesting` notes. docs/DESIGN.md mentions the setting.
- Done-when additions: the section shows in Settings with the three defaults; moving a slider changes its readout; Reset restores the defaults; a new UI test covers that (name the class and its shard). Accessibility identifiers `settings.touch.playWidth`, `settings.touch.playHeight`, `settings.touch.skip`, `settings.touch.reset`.

## Implementation notes (round 1)
_by loop-frontend · 2026-12-02 02:55_
- Reviewed the planner's drafts (sizes, tests, DESIGN.md, Settings section, `-uiTesting` clearing, TouchAreaSettingsUITests). Sizes and size tests are right: play 52 circle in 96 x 88, skips 44 circle in 88 x 88; at 375 pt play half-width 48 + skip half-width 44 = 92 < 93.75.
- Fixed: (1) the skip slider id was `settings.touch.skipSize`; the task says `settings.touch.skip` (code, test, DESIGN.md). (2) the readout truncated (`Int(119.99)` = 119); it now rounds, and the slider has an `accessibilityValue` in points (VoiceOver otherwise reads a percentage). (3) `checkLineTapHitsButton` assumed the line sits above the band; it can sit below, so the tap point is now the middle of the line-and-touch-area overlap, which is asserted non-empty. (4) TouchAreaSettingsUITests scrolls until the slider is hittable (not just present) and accepts a readout of at least 118 pt after `adjust(toNormalizedSliderPosition: 1)` (the range ends at 120, step 2, but the adjust's last step is not guaranteed exact).
- Kept: `@AppStorage` is `Double` (CGFloat is not an AppStorage type) with `CGFloat(...)` at the use site; defaults stay CGFloat in `PlaybackOverlayMetrics`; keys and ranges live there too; `PlaybackOverlayMetrics` and `SubtitlePlacement` stay nonisolated. The `private extension AnkiSettingsView` slider helper is fine (file-private, MainActor default).
- Skills used: dev-loop frontend-design.md and DESIGN.md visual rules read; apple-design / gestures / impeccable: native Form + Slider, readout `monospacedDigit`, 44 pt rows, footer explains the overlap rule, no custom chrome; write-swift: Swift 6 isolation and AppStorage typing checked by reading; ponytail: no new files except the one UI test class.
- Files: ios/ClipDeck/Features/Player/PlayerView.swift, ios/ClipDeck/Features/Player/SubtitlePlacement.swift (comment), ios/ClipDeck/Features/Settings/AnkiSettingsView.swift, ios/ClipDeck/App/ClipDeckApp.swift, ios/ClipDeckUITests/{PlaybackOverlayUITests,PlaybackOverlayTesterUITests,SubtitleAvoidOverlayUITests,TouchAreaSettingsUITests (new)}.swift, docs/DESIGN.md, CLAUDE.md.
- Checked: nothing compiles locally (no Mac); read-through only. `ci_only`: everything needs CI.
- Tester, look at: TouchAreaSettingsUITests (new class, shard 4): slider reachable by scrolling in the sheet, readout after adjust, Reset. SubtitleAvoidOverlayUITests line-tap tests (the tap point is computed from frames). PlaybackOverlay frame asserts (96 x 88 / 88 x 88). Landscape: skip areas reach 44 pt left of the 25 % centre, fine while the video column is at least 176 pt wide.
- only_testing: `ClipDeckTests ClipDeckUITests/PlaybackOverlayUITests ClipDeckUITests/PlaybackOverlayTesterUITests ClipDeckUITests/SubtitleAvoidOverlayUITests ClipDeckUITests/VideoTapUITests ClipDeckUITests/TouchAreaSettingsUITests`, then one scope=all.

CI round 1: run 46836274924 (PR #76, full pull_request run: all shards + IPA), pending.

CI round 1 result: run 46836274924: build, ipa, shards 2 and 3 passed. Shard 1: SubtitleAvoidOverlayUITests.testLineAvoidsTheOverlayPortrait line 68, its hide tap at 0.15 of the video width landed inside back 5's new 88 pt touch area. Shard 4: TouchAreaSettingsUITests, Reset wasn't in the tree (the Form is lazy and the test only scrolled the slider into view).

## Fix round 2
Test-only: SubtitleAvoidOverlayUITests.tapVideo taps at 0.05 of the width (clear of every touch area); TouchAreaSettingsUITests scrolls slowly until Reset is on screen, then checks the slider too.

CI round 2 result: run 47709462291: build, ipa, shards 2, 3 and 4 passed (TouchAreaSettingsUITests green). Shard 1: SubtitleAvoidOverlayUITests landscape setups (line 38 and 140): the round-2 tap spot (0.05, 0.5) is 44 pt from landscape's camera-side edge and didn't show the controls.

## Fix round 3
Test-only: SubtitleAvoidOverlayUITests.tapVideo taps at (0.35, 0.2) of the video, above every touch area in both orientations and with the panel open.

## Test report (round 3)
_by loop-tester · 2026-12-06 · reviewed b21e542 (diff cf4bc6e..b21e542), evidence: CI run 47714859962 on b21e542, conclusion success (plan, ipa, simulator shards 1-4). No local run (Swift can't build on Windows); the revert-the-code check was not possible for the same reason._

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 metrics 96 / 88 / new skipHitSize 88; skips pass hitSize; comment updated | Pass | PlayerView.swift `PlaybackOverlayMetrics` and both skip `OverlayButtonStyle(... hitSize:)`; comment now says the area may reach past the band. Builds in CI. |
| AC-2 frames 96x88 / 88x88, centres unchanged, no overlap at 375, skips inside column | Pass | `PlaybackOverlayUITests.checkOverlayPosition` (portrait and landscape) and `PlaybackOverlayTesterUITests` assert the new frames and centres at 25/50/75 %; green in shard 1. Arithmetic: 48 + 44 = 92 < 93.75. |
| AC-3 tap on line inside a touch area hits the button | Pass | `SubtitleAvoidOverlayUITests.testTapOnTheLineInsideATouchAreaHitsTheButton{Portrait,Landscape}` (tap at the middle of the line / touch-area overlap, which is asserted non-empty); green in shard 1 after the round-3 tapVideo fix. |
| AC-4 lenient taps 44 right / 40 below; "between" test taps 60 above | Pass | `PlaybackOverlayUITests` `checkLenientTouchArea` (dx 44, dy 40) and `checkTapBetweenPlayAndSkip` (dy -60); green. |
| AC-5 `meetsNoButton` uses drawn circles 52 / 44 around frame centres | Pass | SubtitleAvoidOverlayUITests diff; the avoid tests are green with the band unchanged. |
| AC-6 Settings "Touch areas": 3 sliders with ranges, readouts, Reset, AppStorage keys, live read, footer, `-uiTesting` clearing, UI test, CLAUDE.md, DESIGN.md | Pass | AnkiSettingsView section and `touchSlider` helper; PlaybackOverlay reads the same keys through @AppStorage; ClipDeckApp clears the three keys; `TouchAreaSettingsUITests` (shard 4) checks the 96 pt default, slider to the end (>= 118), Reset back to 96/88/88; green. CLAUDE.md and DESIGN.md match the code (identifiers, ranges, defaults). |

Checks: CI run 47714859962 all five jobs success. Round-2 shard-1 failure (landscape tap spot) is fixed by tapVideo at (0.35, 0.2), test-only.

### Findings
- Must fix: none.
- Should fix: none.
- Nit (no action): the "Reset to defaults" label differs from the task's "Reset"; identifier `settings.touch.reset` is as specified.
- Not checked: the "revert the code and see the new test fail" step (no Mac; CI is the only runner).

### Unverified (Brent, on iPhone)
Press well off each button and confirm it still hits; try the sliders in Settings > Touch areas, including large values where areas overlap (forward 5 wins); VoiceOver reads the slider in points.

VERDICT: Pass
