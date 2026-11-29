---
id: T-029b
title: "Dictionary popup: move, resize and reset"
lane: frontend
depends_on: [T-021, T-029a]
status: done
round: 3
base_sha: ad8c444
issue: 35
spec: .loop/specs/player-lookup-timeline.md
model:
---

## Move and resize the dictionary popup, and put it back with one tap

### What are we building?
The popup from T-029a has a fixed place and size. After this task you can move it by its drag handle and resize it from any edge. It never leaves its area (the video in landscape, the screen in portrait), it remembers its place and size for each orientation, and a ↺📄 button in the bar puts it back to the default.

### Why?
You can keep the popup out of the way of the subtitle and the picture.

### Done when
- AC-1 A drag-handle button `lookup.popup.move` sits at the popup's top left, and dragging it moves the popup live.
- AC-2 Pressing and dragging the left, right, top or bottom border (a 16 pt hit zone) resizes the popup from that side. The minimum is the default size (300×200 pt in landscape; the full width minus 32 by 260 pt in portrait). The maximum is the whole allowed area.
- AC-3 Bounds: in landscape the popup stays inside the video column, and it's re-clamped when the panel opens or is resized. In portrait it stays inside the screen's safe area. It never goes off-screen, and a maximum-size popup dragged into a corner stays clamped in the corner. A pure `PopupGeometry` (move, resize by edge, clamp) is unit-tested.
- AC-4 The place and size are remembered per orientation: UserDefaults JSON (for example `lookup.popupFrame.portrait` and `lookup.popupFrame.landscape`), kept across launches and re-clamped when read. `-uiTesting` launches clear them unless `-uiTestingKeepLookupPopup` is passed.
- AC-5 The ↺📄 button `player.lookupReset` (a reset arrow with a document, in `DeckIconButtonStyle`) sits in the bar spot after ✥A, in the portrait row and in every landscape variant. It shows only while a popup is open, and restores the default size and place for the current orientation: T-029a's out-of-the-way default (Q1, Brent 2026-11-22). In portrait that's full width with 16 pt margins over the subtitle list, just above the bottom safe area; in landscape, the top-trailing corner of the video, 16 pt in.
- AC-6 Tests:
  - unit: moves clamped at each edge and corner, a resize from each edge, the minimum and maximum, a maximum-size popup staying put, and a re-clamp into a smaller area;
  - UI, in both orientations, opened with `-uiTestingLookup 元気`: dragging the handle moves the popup by the drag (±3 pt); dragging far off-screen leaves it inside the bounds; resizing from the right edge widens it, and it can't shrink below the minimum; the place survives a relaunch with the keep flag; ↺📄 shows only while the popup is open and restores the default frame; each orientation keeps its own frame across a rotation.
  DESIGN.md is updated.

### How to check
CI only: the orchestrator pushes, then runs `gh workflow run ios-simulator.yml --ref loop/player-lookup-timeline -f scope=all`, watches it and downloads `-p 'simulator-results*'`. Check the `PopupGeometry` unit tests and the popup UI tests, with their frame attachments.
- Unverified for Brent: how dragging and resizing feel on his iPhone.

### Agent notes
- Depends on: T-021 (the bar marker for ↺📄) and T-029a (the popup). Source: spec T-029, "Popup chrome", "Bounds" and the ↺📄 bullet; section G "Popup: …".
- Gesture pattern: the panel handle at PlayerView.swift:364-390 (a GestureState plus a latch, in `.global` coordinates).
- The bars draw above the popup, so the edge hit zones mustn't take taps meant for bar buttons.
- Learned: in landscape, use element screenshots and `app.debugDescription`. Known flakes are in CONTEXT.

### Out of scope
- The popup's content (T-029a), and lookups (T-030a).

## Implementation notes (round 1) · sonnet
_by loop-frontend · 2026-11-28 10:20_
- Changed:
  - `PopupGeometry` (pure): `clamped`, `moved`, `resized(edge:)`, `applied`. The minimum size is the default frame's size, the maximum is the area; when the area is smaller than the minimum the area wins. A resize first clamps the frame, then moves only the dragged edge.
  - `LookupPopupPlacement`: the two UserDefaults keys and `json(for:)` / `frame(fromJSON:)` (a CGRect as JSON; zero, negative or non-finite sizes read as nil).
  - `LookupPopupLayer` (new): turns the remembered frame (a `Binding<String>`, empty = default) into the popup's frame, clamped at every draw, with one `@GestureState` for the handle and the four edge zones; a finished drag writes the string. It also holds the "Dictionary area x y w h" label that `PlayerView` used to build.
  - `LookupPopupView`: new optional `mover` (the gesture per drag kind plus a nudge). It draws the handle (`lookup.popup.move`, with VoiceOver actions Move up/down/left/right, 40 pt) at the top left, and the 16 pt edge zones: left, right and bottom over the body, the top one as a background of the top row, so buttons win over it.
  - `PlayerView`: two `@AppStorage` strings (portrait, landscape); `lookupPopupLayer` makes a `LookupPopupLayer`; ↺📄 (`player.lookupReset`, `LookupResetGlyph`) after ✥A in `transportButtons` (so portrait and every landscape variant), shown while `lookup != nil`, empties the current orientation's string.
  - `ClipDeckApp`: clears both keys on `-uiTesting` launches unless `-uiTestingKeepLookupPopup`.
- Files:
  - New: `ios/ClipDeck/Features/Lookup/{PopupGeometry,LookupPopupLayer}.swift`; `ios/ClipDeckTests/PopupGeometryTests.swift`; `ios/ClipDeckUITests/LookupPopupMoveResizeUITests.swift`.
  - Edited: `LookupPopup.swift`, `LookupPopupPlacement.swift`, `PlayerView.swift`, `ClipDeckApp.swift`, `CLAUDE.md`, `docs/{DESIGN,ARCHITECTURE,DEVELOPMENT}.md`.
- Checked: nothing compiled (Windows). Read every API by hand; scanned the changed Swift files for lines with an odd number of `"` (none); worked every `PopupGeometryTests` expectation through by hand. Not verifiable here: that the container still reports its real frame while the strips sit inside it, that `AnyGesture<DragGesture.Value>` accepts the `.updating(...).onEnded(...)` chain as written, and that `press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)` drives a SwiftUI `DragGesture` with `minimumDistance: 1` on iOS 26.
- Covered by: unit `PopupGeometryTests` (ClipDeckTests); UI `LookupPopupMoveResizeUITests` (a new class, so shard 4), with `LookupPopupUITests` re-run because its default-frame checks run through the new layer.
- Tester, look at:
  - **Drag tolerance**: AC-6 says ±3 pt; the lead's brief and MoveTextUITests say XCUITest drags lag about 7 pt, so a plain drag is checked within 10 pt. Anything the area or minimum decides (a clamp) is checked within 1.5 pt, so the corner, minimum, maximum and persistence checks are tight.
  - **Landscape bars cover the popup's top row**: while the bars show, the top bar (about 60 pt) lies over the popup's handle and ✕ (the popup starts 16 pt down). The tests hide the bars (a tap on the video) before they drag or tap ✕, and show them to reach ↺📄. This is T-029a's "bars draw above the popup" rule, not a new problem.
  - **Portrait covering**: the portrait popup is an overlay on the whole layout, so a popup made as big as the safe area covers the controls row, including ↺📄. ✕, the handle and the edges still work; no test needs the reset button then (a test that reset a maximised portrait popup would fail).
  - **Top zone**: only the part of the top 16 pt that the handle, Use for a card and ✕ don't cover resizes from the top; the corners can't resize diagonally.
  - **Stored frame vs shown frame**: the stored frame is the user's choice and is only clamped when drawn, so a landscape popup pulled in by the side panel opening goes back to its place when the panel closes. A drag or nudge saves the clamped frame.
  - **Relaunch test** does three launches (keep flag, then none); the third checks that `-uiTesting` clears the keys.
- Gotchas:
  - No VoiceOver resize; reset is the way back to the default.
  - T-029a's `LookupPopupUITests` helpers are `private`, so the new class has its own small copies (open, area, attach) instead of editing T-029a's file.
  - Both bar markers rely on `player.panelToggle` being in the landscape top bar (`setBars`).

### Orchestrator gate (round 1)
- +221/-31 product lines, comments 12%: ponytail review and a comment pass after a Pass. Builder checks: odd-quote scan, hand-worked PopupGeometryTests.
- CI: run 46159567593 (c95a502): 478 of 479 passed, every UI test included. One unit test failed: `PopupGeometryTests.theRightEdgeMovesAndTheLeftEdgeStays`, which expected a +50 right-edge drag to give width 350. The area ends at x 410 and the frame starts at x 100, so 310 is the most it can be, as the next line in the same test says. The product was right; the expectation was wrong.

## Fix round 2 · orchestrator
- Test only: the right-edge case drags +5 (width 305), which stays inside the area.
- CI: run 46167978055 (6f625b6, only_testing ClipDeckTests/PopupGeometryTests). Pending, not watched.

## Test report (round 2)
_by loop-tester · 2026-11-28_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 handle `lookup.popup.move` top left, drag moves live | Pass | UI `testHandleMovesThePopupAndStaysInside{Portrait,Landscape}` green in 46159567593; GestureState in `.global` space (LookupPopupLayer.swift) |
| AC-2 16 pt edge zones resize; min = default size; max = area | Pass | `PopupGeometryTests` (all green in 46159567593 except the line fixed in round 2); UI `testEdgesResizeThePopupWithinItsLimits*` green |
| AC-3 bounds, re-clamp, corner, pure `PopupGeometry` tested | Pass | unit move/corner/max/re-clamp tests; clamp runs at every draw from `popupInsets` (panel-open wiring read, maths unit-tested) |
| AC-4 per-orientation JSON, re-clamped on read, `-uiTesting` clears unless keep flag | Pass | UI `testThePlaceSurvivesARelaunch*` (3 launches) and `testEachOrientationKeepsItsOwnFrame` green; ClipDeckApp.swift clears both keys |
| AC-5 ↺📄 after ✥A in portrait + every landscape variant, only while open, restores default | Pass, with Should fix 1 | `testResetPutsThePopupBackAtTheDefault*`, `testResetShowsOnlyWhilePopupIsOpen*` green; in `transportButtons` (used by portrait and both landscape rows) |
| AC-6 unit + UI tests, DESIGN.md | Fail (partly) | unit: round-2 line checked by hand (min(max(305,300), 410−100)=305); verify run 46167978055 pending. UI: drags checked within 10 pt, AC-6 says ±3 pt (Should fix 2). DESIGN.md updated, one stale sentence |
| Feel on Brent's iPhone | Unverified | needs device |

### Findings
Should fix
Where: ios/ClipDeck/Features/Player/PlayerView.swift:238 (portrait `.overlay { lookupPopupLayer(...) }` on the whole layout)
Problem: in portrait the popup draws above the video's centre overlay and the controls row. Once moved up or enlarged it covers Play, Make a Card and ↺📄 itself, and the frame is remembered, so it stays covering on every reopen. The spec says "Bars and the centre overlay always draw above the popup, so every control stays usable" and "Make a Card and every other control work while the popup is open". No Done-when line is broken word for word, but AC-5's reset can't be reached when it's needed most.
Proof: Read it: PlayerView.swift:210-238; builder's own note (round 1).
Trigger: portrait, drag the handle up over the controls row, or drag the top edge up.
Fix (smallest): attach the portrait popup layer to the area under the controls row (e.g. `.overlay` on `CuePanel`, or pass the controls block's measured maxY as `insets.top`, like `videoMaxY`), so the video and controls are never covered. This narrows "portrait lets it use the whole screen", so Brent picks: this fix, or amend the spec to accept the covering. Update DESIGN.md:135 ("clear of the popup") to match either way.

Should fix
Where: ios/ClipDeckUITests/LookupPopupMoveResizeUITests.swift:11
Problem: AC-6 asks "moves the popup by the drag (±3 pt)"; the test allows 10 pt. The "about 7 pt lag" isn't shown anywhere in MoveTextUITests (its straight-drag check uses 3 pt, line 325), and SwiftUI's `translation` is measured from touch-down, so the product should hit ±3.
Proof: Read it.
Fix: read the `lookup-move-{portrait,landscape}-tree` attachments from 46159567593 (frame vs start + (0,−80) / (−80,40)). If within 3 pt, set `tolerance = 3`; if not, Brent amends AC-6.

Could fix
Where: ios/ClipDeckUITests/LookupPopupMoveResizeUITests.swift (openPlayer, popup, popupArea, attach)
Problem: private copies of LookupPopupUITests helpers with slightly different shapes.
Fix: move `popup`/`popupArea` into a shared `UITestSupport` extension when T-030a touches these tests; not worth a round alone.

Geometry read in full and is right: clamp gives size in [min, area] with the area winning, origin inside the area; resize clamps first then moves only the dragged edge; JSON rejects zero, negative and non-finite sizes.

```text
VERDICT: Fail
SPEC: AC-1..AC-5 met; AC-6 partly (UI drag tolerance 10 vs ±3); spec "every control stays usable" broken in portrait
CHECKS_RUN: none locally (Swift can't build on Windows); CI 46159567593 read by orchestrator (478/479, the failure fixed in 6f625b6); 46167978055 pending
UNVERIFIED: drag/resize feel on iPhone; 46167978055 result
REVIEWED_AT: 07c47cd
```

## Fix round 3 · orchestrator
- Brent (2026-11-28): keep the controls clear. The portrait popup layer moved from an overlay on the whole portrait layout to an overlay on `CuePanel`, so its area is the subtitle list under the controls. It can never cover the video, Play, Make a Card or ↺📄. DESIGN.md "Place" and "Move and resize" now say so.
- Tolerance: the move attachments of run 46159567593 show exact moves (portrait (16, 564) → (16, 484) for (0, −80); landscape (496, 16) → (416, 56) for (−80, +40)), so `tolerance` is AC-6's 3 pt and the "7 pt lag" comment is gone.
- Portrait tests fit the smaller area (about 46 pt above the default on the iPhone 17 Pro): `roomyMove` moves up to 6 pt short of the area's top, worked out from the start frame and the reported area, and the top-edge resize drags 30 pt.
- Could fix (the duplicated private helpers) is left for T-030a, which touches these tests next.
- CI: run 46170064287 (a4bbc76, only_testing PopupGeometryTests + LookupPopupMoveResizeUITests + LookupPopupUITests). Pending, not watched.

## Test report (round 3)
_by loop-tester · 2026-11-28_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 handle top left, drag moves live | Pass | `testHandleMovesThePopupAndStaysInside{Portrait,Landscape}` at 3 pt, green in 46170064287 |
| AC-2 edge zones resize; min = default; max = area | Pass | `PopupGeometryTests` green in 46167978055 and 46170064287; UI `testEdgesResizeThePopupWithinItsLimits*` green (portrait top edge +30) |
| AC-3 bounds, re-clamp, corner, pure `PopupGeometry` | Pass (portrait area narrowed to the subtitle list by Brent, 2026-11-28) | unit tests green; far-off-screen drag UI test green with the new area |
| AC-4 per-orientation JSON, keep flag | Pass | relaunch and rotation UI tests green in 46170064287 |
| AC-5 ↺📄 placement, only while open, restores default | Pass | reset UI tests green; portrait default still 16 pt in, full width less 32, bottom 16 pt above the bottom safe area (`testPortraitDefaultFrameAndPlayPauseStaysHittable` green; portrait layout isn't `ignoresSafeArea`, `CuePanel` is full width and ends at the safe area) |
| AC-6 unit + UI tests (±3 pt), DESIGN.md | Pass | `tolerance = 3`, green in 46170064287; DESIGN.md:135-136 updated |
| Feel on Brent's iPhone | Unverified | needs device |

Round 2 findings: both fixed. Portrait popup is an overlay on `CuePanel`, its `GeometryReader` area is the list, and every frame is clamped into it, so the video, controls row, Make a Card and ↺📄 (all above the list in the VStack) can't be under it at any size. Landscape is unchanged (bars and centre overlay above it). Tolerance is 3 pt and passed.

### Findings
Should fix
Where: docs/ARCHITECTURE.md:214, docs/DEVELOPMENT.md (LookupPopupMoveResizeUITests line)
Problem: stale after round 3. ARCHITECTURE says the portrait area is "the safe area (portrait, an overlay on the portrait layout)"; DEVELOPMENT says the handle moves "within 10 pt, the XCUITest drag lag".
Fix: "the subtitle list (portrait, an overlay on `CuePanel`, so the video and controls are never under it)"; "within 3 pt".

Could fix
Where: ios/ClipDeck/Features/Lookup/LookupPopupPlacement.swift:9 (doc comment "or the safe area (portrait)"); ios/ClipDeckUITests/LookupPopupUITests.swift:113,124,130 ("safe area" wording); .loop/specs/player-lookup-timeline.md:185 ("portrait lets it use the whole screen")
Fix: same wording change; no behaviour.

Could fix
Where: ios/ClipDeckUITests/LookupPopupMoveResizeUITests.swift
Problem: nothing asserts the portrait area starts below `player.lookupReset`; it holds by layout only. One `XCTAssertGreaterThanOrEqual(area.minY, app.buttons["player.lookupReset"].frame.maxY)` in a portrait test would pin it. Plus the duplicated helpers (left for T-030a).

```text
VERDICT: Fail
SPEC: AC-1..AC-6 met; both round-2 Should fix resolved; stale docs (ARCHITECTURE, DEVELOPMENT) from round 3
CHECKS_RUN: none locally (Swift can't build on Windows); CI 46170064287 and 46167978055 green (read by orchestrator)
UNVERIFIED: drag/resize feel on iPhone
REVIEWED_AT: 47760ca
```

### Landing changes · orchestrator
- The round 3 report's Should fix was two stale doc lines, so this is folded into landing instead of another round (round 3 = max_fix_rounds): ARCHITECTURE.md now says the portrait area is the subtitle list (an overlay on `CuePanel`), and DEVELOPMENT.md says the handle moves within 3 pt.
- Could fix done too: the LookupPopupPlacement comment, the "safe area" wording in LookupPopupUITests, the spec's Bounds line (records Brent's 2026-11-28 choice), and `checkResetVisibility` now asserts that the portrait area starts below ↺📄 and Make a Card. The landing run proves the new assertion.
- Ponytail review (orchestrator): Ship. Comment pass (12% of added product lines): six comments that restated the code removed or shortened, now 9.7%; only comment lines changed, so no CI.
- CI: landing run 46173271443 (5d9305f, loop branch + T-029b, scope=all): the IPA and shards 2, 3 and 4 green; every T-029b test passed. One failure in shard 1, `PlaybackOverlayUITests.testOverlayHidesWhilePlayingAndStaysWhilePausedLandscape` "The player shows in landscape": its plain tap on "Episode 1" was lost (the episode list was still showing), before any T-029b code ran. Fixed in a separate commit (shared `openSampleEpisode` retries its taps) and checked by the next loop-branch run.
