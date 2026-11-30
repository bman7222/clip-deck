---
id: T-046
title: "New look and feel for things you can move, starting with the Move-Text outline"
lane: frontend
depends_on: []
status: todo
round: 0
base_sha:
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
