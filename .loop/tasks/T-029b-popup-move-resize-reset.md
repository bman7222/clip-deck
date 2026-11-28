---
id: T-029b
title: "Dictionary popup: move, resize and reset"
lane: frontend
depends_on: [T-021, T-029a]
status: testing
round: 1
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
