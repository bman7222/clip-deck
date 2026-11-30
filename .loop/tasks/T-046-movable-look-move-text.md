---
id: T-046
title: "New look and feel for things you can move, starting with the Move-Text outline"
lane: frontend
depends_on: []
status: review
round: 1
base_sha: 88f4288
issue: 54
spec:
model: opus
---

## New look and feel for things you can move, starting with the Move-Text outline

### What are we building?
A redesigned, shared way for movable objects to show that they can move, how to move them, and how they react. It is built once and used on the Move-Text subtitle outline first. Today the outline's arrows only react after the finger has moved 3 pt, so pressing and holding the box does nothing visible. After this task, touching the box gives an immediate, clearly "grabbed" response, the line follows the finger, and the drop settles softly.

### Why?
Brent pressed the Move-Text box and the arrows didn't expand, so it didn't feel grabbable. One shared design also keeps the dictionary popup (T-047) consistent with the outline.

### Done when
- AC-1 A new shared piece in `ios/ClipDeck/DesignSystem/` (for example a `Movable…` view modifier or view) owns the movable look in three states: idle (shows it can move), pressed or lifted (shows it is grabbed), and settling after release. Its motion respects Reduce Motion (no scale or travel, only opacity or stroke changes).
- AC-2 The Move-Text outline (`moveText.outline`, portrait sheet and landscape card) uses it. A touch that has not moved yet already shows the pressed state within one frame (the arrows push outward or otherwise visibly react) with a light haptic; lifting without moving returns to idle and leaves the line where it was.
- AC-3 Dragging still moves the line live through `SubtitlePlacement.dragged` and saves on release. A plain tap on the outline still does nothing, and a tap elsewhere on the video still closes the menu.
- AC-4 The old outline-only visuals (`MoveTextOutline`'s lift and arrow code) are replaced, not layered on top. The identifiers `moveText.outline` and `moveText.arrows`, and the outline's VoiceOver adjustable action and Move left/right actions, are kept.
- AC-5 A Debug-only probe `moveText.pressCount` (like `lookup.popup.moveCount`) counts how often the pressed state has shown. A new UI test class `MoveTextPressUITests` presses the outline for 0.6 s without moving and checks that the count rose and that `moveText.down`'s value is unchanged. It also drags the outline and checks that the value changed.
- AC-6 docs/DESIGN.md gets a "Movable objects" section describing the three states, timings and haptics. The "Move-Text menu and outline" section points to it.

### How to check
- Scan the changed Swift files for lines with an odd number of `"` before pushing.
- CI: push the task branch, then run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/MoveTextPressUITests ClipDeckUITests/MoveTextUITests ClipDeckUITests/MoveTextTesterUITests ClipDeckUITests/MoveTextEntryUITests"`. It passes when that run is green for the pushed headSha.
- Evidence: the xcresult screen recording in `simulator-results-1`. The tester checks frames for the pressed state before any movement.

### Agent notes
- Depends on: None.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `choreograph`, `animation-performance`, `review-animations`, `find-animation-opportunities`). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- Brent asked for a redesign, not a tweak: "Don't keep the current system." Pick the direction with the skills, and use the animation principles (anticipation, follow-through, ease-out or spring).
- The cause of the bug: `lifted` is `lineDrag != nil` (PlayerView.swift around line 746), and the GestureState only becomes non-nil after `DragGesture(minimumDistance: 3)` moves. Pressed needs its own touch-down signal, for example a `DragGesture(minimumDistance: 0)` on the outline only. That is safe because a tap on the outline already does nothing.
- Code: `Features/Player/MoveTextMenu.swift` (`MoveTextOutline`), `Features/Player/PlayerView.swift` (the overlay around lines 740-760).
- T-047 will apply the shared piece to the dictionary popup, so keep its API general (a frame, an `isPressed` state and an `isLifted` state, with no Move-Text types).
- Learned: XCUITest can't read state mid-gesture, so use the probe counter.

### Out of scope
- The dictionary popup (T-047).
- The Move-Text arrow buttons in the sheet and card (`moveText.left|up|down|right`).
- Changing how far a drag or tap moves the line.

## Implementation notes (round 1)
Builder: loop-frontend (opus), branch `loop/T-046-movable-look`, base 88f4288. Nothing compiled here (Windows); CI only.

### What changed
- New shared piece `ios/ClipDeck/DesignSystem/Movable.swift`:
  - `MovableLook` view modifier, `.movableLook(isPressed:isLifted:cornerRadius:gripsIdentifier:)`. No Move-Text types. States: idle (2 pt accent frame, four 22 pt accent grip discs with white heavy arrows, 4 pt outside each edge), pressed/lifted (grips push 6 pt out, stroke crossfades to 3 pt, 14 % accent tint, light haptic; lifted adds a 1.03 grow), settling (spring back 0.35 s bounce 0.15, soft haptic on a drop after a move). Reduce Motion: no push or grow, only the stroke, tint and fades (0.15 s ease-out).
  - `MovableTouch` (nonisolated value type): a finger measured from its touch-down point, with a 3 pt slop latch (`hasMoved`).
- `MoveTextOutline` (MoveTextMenu.swift): the old lift (1.06 scale after movement), the old arrow drawing and the Reduce-Motion 3 pt stroke are removed and replaced by `.movableLook`. It takes `pressed` and `lifted`. Kept: `moveText.outline`, `moveText.arrows` (now the grips), label/value, adjustable action, Move left/right, the 6 pt gap, the soft haptic on open. New Debug probe `moveText.pressCount` (UI-test launches only), counted on each rise of `pressed`.
- PlayerView: the outline's `DragGesture(minimumDistance: 3)` plus `GestureState lineDrag` became one `DragGesture(minimumDistance: 0, coordinateSpace: .global)` updating `GestureState lineTouch: MovableTouch?`. pressed = `lineTouch != nil` (touch-down, within one frame); lifted = `hasMoved`. The line follows `SubtitlePlacement.dragged` only once `hasMoved`; on release it saves only if the final translation is past the slop, so a still press leaves the line in place. `.onTapGesture {}` kept as before.
- docs/DESIGN.md: new "Movable objects" section (states, timings, haptics, tracking rule, Reduce Motion, accessibility). "Move-Text menu and outline" now points to it, plus a probe line.
- Tests: `ClipDeckTests/MovableTouchTests.swift` (3 Swift Testing cases). `ClipDeckUITests/MoveTextPressUITests.swift` (portrait: press 0.6 s, count rises, `moveText.down` value unchanged, menu still open; then a slow 80 pt drag changes the value).

### Coordinator input: 1:1 tracking for hold-to-move (for T-047)
The popup's body move (`LongPressGesture(0.3).sequenced(before: DragGesture(minimumDistance: 0))`) loses the movement made during the hold, because the sequenced drag's translation starts where the hold ended (main CI run #171: 40 pt drag, 32.3 pt move). The shared rule is now `MovableTouch`: measure from the touch-down point of a `DragGesture(minimumDistance: 0)` (its `startLocation`). For T-047: keep the long press only to decide "lifted", and track the move with `MovableTouch.tracking(touch, start: drag.startLocation, location: drag.location)` from a min-0 drag that starts at touch-down (for example a `simultaneousGesture` beside the hold), then move by `touch.translation`. The outline already works this way (no hold).

### Skills invoked (Skill tool) and what each changed
- `impeccable`: ran `impeccable context` (no PRODUCT.md; scoped redesign inside DESIGN.md tokens, no new tokens). Native path: followed its iOS motion rule (Reduce Motion = crossfade, no travel) and the craft floor (one material idea: the frame and grips; layered shadows with offset).
- `animate`: gate = occasional use, purpose = feedback + state indication. Press spring 0.18 s (inside the 100-160 ms press band in feel), release spring 0.35 s, no ease-in, interruptible springs.
- `gestures`: track phase 1:1 with no animation on the line (the line follows the finger directly); bounce only at the end of a drag; small elements get more bounce (grips 0.3 on press). Led to `MovableTouch` and the slop latch.
- `emil-design-eng`: no scale(0) (grips enter from 0.85), transitions that retarget (springs, not keyframes), stroke crossfade instead of a jump.
- `apple-design`: respond on touch-down, not after movement (the root cause of the bug); "hint in the direction of the gesture" gave the grips pushing outward; haptics on the causal frames only (press, drop).
- `taste-skill:design-taste-frontend`: invoked; it targets marketing pages, so only its anti-slop checks applied (no decorative glow or gradient; one look, one system). Nothing in the code came from its web kit.
- `mobbin:redesign-screen`: invoked. Mobbin `search_screens` answered "Mobbin MCP requires a paid plan", so Mobbin was not used again for this task. No Mobbin evidence is claimed.
- Also: `ponytail` (one gesture instead of two, no new options), `karpathy-build-and-explain` (surgical diff, tests for the new branchy logic).

### Brent's 16 rules
1. Concentric radius: partial. The frame keeps `Radius.chip` 6 pt outside a line that has no radius; the optional subtitle panel (radius 10, 8/4 pt padding) is not nested concentrically (pre-existing; the 6 pt gap is pinned by tests).
2. Alpha borders: pass (grip ring white 35 %; the accent frame is a state stroke, not a grey border).
3. oklch: n/a (only the existing `Theme.accent` token; no new colours).
4. Icon stroke matches type: pass (heavy arrows beside bold subtitle text).
5. Fade, don't cut: n/a.
6. Icon swaps blur: n/a (no icon swaps).
7. Depth in dark mode: pass (grips are accent discs with a light ring; they do not rely on shadow).
8. dvh: n/a.
9. Multiply: n/a.
10. Tabular numbers: n/a.
11. Layered shadows: pass (three faint layers on each grip).
12. Balanced wrapping: n/a.
13. Menus grow from trigger: n/a (unchanged).
14. Ease, don't stop dead: pass (springs for press and settle; ease-out under Reduce Motion).
15. A press is a shrink: partial. The frame cannot shrink without touching the text (6 pt gap), so the press shows as grips pushing out, a tint and a thicker stroke (top-highlight equivalent), then a grow on lift.
16. Bigger hit areas: partial. The outline's hit area is the whole line plus 6 pt; the 22 pt grips take no touches (as the old arrows), so a tap on a grip closes the menu.

### How I checked
- Quote-parity scan and bracket counts on the 5 changed Swift files: clean.
- Not run: any Swift build or test (Windows, `ci_only: true`).

### Tester: look closely at
- A tap on the outline must still not close the menu, and a tap elsewhere must close it, now that the outline gesture is min-distance 0 (MoveTextUITests, MoveTextTesterUITests).
- The recording: the pressed look (grips out, tint) must show before any movement in the 0.6 s press.
- Outline frame tests (6 pt gap) and `moveText.arrows` existence (MoveTextEntryUITests): the look moved into an overlay inside the negative padding.
- Landscape is not covered by the new press test (same code path as portrait).

### Gotchas
- A drag that goes past 3 pt and comes back within 3 pt of the start saves nothing (the release only sees the final translation); the line snaps back at most 3 pt.
- Grips are not hit-testable, by choice: making them grabbable could take taps from card buttons near the line in landscape.
