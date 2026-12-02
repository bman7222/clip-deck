---
id: T-057
title: The overlay's play and skip buttons answer in much bigger touch areas
lane: frontend
depends_on: []
status: todo
round: 0
base_sha:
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

### How to check
- CI (`ci_only`): dispatch `ios-simulator.yml` with only_testing `ClipDeckTests ClipDeckUITests/PlaybackOverlayUITests ClipDeckUITests/PlaybackOverlayTesterUITests ClipDeckUITests/SubtitleAvoidOverlayUITests ClipDeckUITests/VideoTapUITests`. PlaybackOverlayUITests, PlaybackOverlayTesterUITests and SubtitleAvoidOverlayUITests are all in SHARD1_UI; VideoTapUITests lands in shard 4. Then one scope=all run.
- New tests: `SubtitleAvoidOverlayUITests/testTapOnTheLineInsideATouchAreaHitsTheButton{Portrait,Landscape}`.
- Brent on iPhone: press well off a button and confirm it still hits.

### Agent notes
- Skills: impeccable, taste-skill:design-taste-frontend, gestures, apple-design; docs/DESIGN.md already updated by the planner for the new sizes (check wording).
- Sizes only in `PlaybackOverlayMetrics` (ios/ClipDeck/Features/Player/PlayerView.swift). Tests, DESIGN.md and these edits were drafted by the planner; the implementer verifies them and finishes anything CI shows is wrong.
- Source: Brent's request 2026-12-02.

### Out of scope
Moving the subtitle line, changing the circles, other buttons.
