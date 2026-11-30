---
id: T-047
title: "Dictionary popup clearly shows it can be moved, with a \"Hold to move\" hint"
lane: frontend
depends_on: [T-046]
status: review
round: 1
base_sha: c3802b5
issue: 55
spec:
model: opus
---

## Dictionary popup clearly shows it can be moved, with a "Hold to move" hint

### What are we building?
The dictionary popup gets the new shared movable look built in the Move-Text task, plus clearer signs that it can be dragged: visual affordances, plus a short line of text at its bottom saying you can hold to move it. Today the only signs are a small handle glyph and faint edge grips, and the Move-Text look appears only once a move has started.

### Why?
Brent couldn't tell that the popup moves. A visible hint and a consistent "grabbable" look across the popup and the subtitle outline make both easier to discover.

### Done when
- AC-1 The popup's idle state shows it can move (the shared idle affordance from T-046, restyled handle or grips as the skills suggest). Its pressed, lifted and settle states during a handle drag or a body hold come from the same shared piece as the Move-Text outline. The popup's own one-off move border and arrows (`moveArrows`, the `isMoving` border in `LookupPopup.swift`) are replaced by it.
- AC-2 A footer strip at the bottom of the popup reads "Hold to move" (wording may add "· drag edges to resize"). It uses caption type in InkSoft, never covers dictionary text (the web view gets shorter), and has the identifier `lookup.popup.moveHint`. It shows whenever the popup has a mover (the player and Make a Card), in both orientations.
- AC-3 During the 0.3 s body hold there is a visible anticipation cue before the lift. A quick drag still scrolls the definition with no cue left behind.
- AC-4 Nothing else changes: edge resizing, drop-on-close (`lookup.popup.dismissTarget`), clamping, the remembered frame, the reset button, the VoiceOver actions, `lookup.popup.moveCount`, and every existing identifier.
- AC-5 A new UI test class `LookupPopupHintUITests` opens the popup with `-uiTestingLookup 元気 -uiTestingDictionary` and checks that `lookup.popup.moveHint` exists, sits inside the popup's frame near its bottom, and reads "Hold to move…". It holds the body for 0.6 s and checks that `lookup.popup.moveCount` rose. `LookupPopupMoveResizeUITests`, `LookupPopupEdgesUITests` and `LookupPopupUITests` still pass.
- AC-6 docs/DESIGN.md "Dictionary popup" is updated (look, hint, states) and refers to "Movable objects".

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/LookupPopupHintUITests ClipDeckUITests/LookupPopupMoveResizeUITests ClipDeckUITests/LookupPopupEdgesUITests ClipDeckUITests/LookupPopupUITests ClipDeckUITests/LookupPopupTopBarUITests ClipDeckUITests/LookupInEditorUITests"`. It must be green for the pushed headSha.
- Evidence: screenshots of the popup in portrait and landscape (light), and the screen recording for the hold cue.

### Agent notes
- Depends on: T-046, which owns the shared movable piece and the "Movable objects" DESIGN.md section. Use it as it is. If it needs an extra option, add the option there without changing how Move-Text behaves.
- Order decision for Brent's items 3 and 4: the system redesign (item 4) lands first in T-046 on Move-Text, and this task applies it to the popup and adds item 3's hint, so the two never fight over the popup's code.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `choreograph`, `animation-performance`, `review-animations`). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- Code: `Features/Lookup/LookupPopup.swift` (`LookupPopupView`), `Features/Lookup/LookupPopupLayer.swift` (gestures, `holdGesture`). The editor's popup uses the same view.
- Brent (2026-11-30): the hint always shows. It never hides after use.

### Out of scope
- New gestures, size limits, or popup placement rules.
- The Move-Text outline (T-046).

## Implementation notes (round 1)
_by loop-frontend · 2026-11-30 12:27 (opus)_
- Changed:
  - Shared piece (`DesignSystem/Movable.swift`): `MovableLook` gains `showsIdle` (default true; false = nothing until held, the held look fades in and out with the same springs, its grips hidden from accessibility while idle) and `gripsInside` (default false; true = grips 8 pt inside the frame, still pushing 6 pt outward when held). The 1.03 lift now scales the object together with its look (for the Move-Text outline the object is a clear frame, so it looks the same). `MovableTouch.location` added. Move-Text calls are unchanged and use the defaults.
  - Popup (`LookupPopup.swift`): the one-off `moveArrows` and the `isMoving` border/1.02 scale are gone. `isMoving: Bool` is replaced by `move: MovePhase?` (`anticipating`, `pressed`, `lifted`); the held look is `.movableLook(showsIdle: false, gripsInside: true, cornerRadius: Radius.panel, gripsIdentifier: "lookup.popup.moveIndicator")`. Anticipation cue during the body hold: scale to 0.97 and an accent 2 pt border fading in, both linear over 0.3 s; a scroll lets go in 0.15 s ease-out. The handle chip shrinks to 0.92 on press. New footer `lookup.popup.moveHint` "Hold to move" (handle glyph + caption, InkSoft, Dynamic Type capped at xxxLarge, one line) under the definition; its bottom padding is the 16 pt bottom resize zone. The web view's last 12 pt fade out (mask), and it stops scrolling while lifted (`LookupWebView.scrolls`). Single shadow replaced by three layered shadows on the panel shape only.
  - Gestures (`LookupPopupLayer.swift`): `Live` now holds a `MovableTouch` and a phase. Body: `LongPressGesture(0.3, maximumDistance: 10).sequenced(before: DragGesture(0))` only decides "lifted"; a simultaneous `DragGesture(minimumDistance: 0)` from the touch-down gives the move, so it is 1:1 from the press point (the fix for CI losing 8 of 40 pt). Handle: `DragGesture(minimumDistance: 0)`, pressed at touch-down, lifted past `MovableTouch.slop` (3 pt); a still press saves nothing. Edges: unchanged behaviour (min 1, translation from the start). The layer's own move haptic is removed (the shared look fires it). Drop-on-✕ arms only while lifted.
  - Tests: new `LookupPopupHintUITests` (hint in portrait and landscape: exists, reads "Hold to move", inside the popup near its bottom, web view ends above it; 0.6 s body hold raises `lookup.popup.moveCount`, held look gone after release). `LookupPopupEdgesUITests.testHoldingTheBodyMovesThePopupWithTheIndicator` tolerance back to 4 pt, `shortcut:` comment removed.
  - docs/DESIGN.md: "Movable objects" (options, popup uses it, hold-plus-drag rule) and "Dictionary popup" (look, hint, held states, drop target while lifted, VoiceOver).
- Files: ios/ClipDeck/DesignSystem/Movable.swift, ios/ClipDeck/Features/Lookup/LookupPopup.swift, ios/ClipDeck/Features/Lookup/LookupPopupLayer.swift, ios/ClipDeckUITests/LookupPopupHintUITests.swift (new, shard 4), ios/ClipDeckUITests/LookupPopupEdgesUITests.swift, docs/DESIGN.md
- Checked: odd-`"` scan of every changed Swift file → none. Nothing compiled (Windows). CI not dispatched by me.
- Skills invoked (Skill tool):
  - `impeccable` (context + polish + craft floor + iOS reference): scoped refinement inside the incumbent world; caption floor and Dynamic Type for the hint, SF Symbol glyph matching the handle, layered depth instead of one shadow.
  - `animate`: gate = tens of times a day, purpose = state indication/feedback; hold cue linear over 0.3 s (progress), cancel 0.15 s ease-out, 0.97 not lower.
  - `gestures`: track phase strictly 1:1 from the touch-down (no animation on the offset), release on the shared spring; hold asymmetric (linear hold, fast cancel).
  - `emil-design-eng`: a press is a shrink (handle 0.92, popup 0.97 during the hold), asymmetric hold/release timing, subtle scales.
  - `apple-design`: feedback on touch-down, respect the grab offset, one haptic per causal event (removed the duplicate layer haptic), scroll-edge fade instead of a hard cut, content doesn't scroll under a lifted panel.
  - `taste-skill:design-taste-frontend`: copy check (verb + object, no caption chatter); kept one system (existing tokens, no new radius or colour). Most of it is web-site specific and did not apply.
  - `mobbin:redesign-screen`: tried once; `search_screens` answered "Mobbin MCP requires a paid plan". Not used again.
- Brent's 16 rules:
  1. Concentric radius: partial. The held frame uses the panel's own 22 pt corners; the incumbent handle chip (10 pt, 4 pt in from a 22 pt corner) was left as it is.
  2. Alpha borders: pass (InkSoft 30 % hairline; accent strokes are state, not borders).
  3. oklch: n/a (no new colour; Theme tokens only).
  4. Icon stroke matches type: pass (hint glyph is drawn in the same caption semibold font as its text).
  5. Fade, don't cut: pass (web text fades over its last 12 pt above the hint).
  6. Icon swaps blur: n/a (no icon swaps).
  7. Depth in dark mode: n/a (Panel token already lighter than Shell in dark).
  8. dvh: n/a (native).
  9. Multiply for white images: n/a.
  10. Tabular numbers: n/a (no changing numbers).
  11. Layered shadows: pass (three faint shadows on the panel shape).
  12. Balanced wrapping: n/a (one-line hint).
  13. Menus grow from their trigger: n/a.
  14. Ease, don't stop dead: pass (springs for lift/settle, ease-out for cancel; linear only for the hold's progress, by design).
  15. A press is a shrink: pass (handle 0.92 on press, popup 0.97 during the hold, then the lift).
  16. Bigger hit areas: partial (unchanged: the 16 pt edge zones are the documented exception; the hint and the whole body are holdable).
- Gotchas:
  - The hint is hidden from VoiceOver (UI-test launches expose it), because VoiceOver moves the popup with the handle's actions.
  - A min-0 `DragGesture` runs alongside the web view from touch-down (the brief's design). If CI or a device shows the definition no longer scrolls on a quick drag, that is the first place to look.
  - At the lift the popup catches up with any movement made during the hold (under 10 pt), which is what 1:1 from the press point means.
- Tester, look at:
  - CI: `gh workflow run ios-simulator.yml --ref loop/T-047-popup-move -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/LookupPopupHintUITests ClipDeckUITests/LookupPopupMoveResizeUITests ClipDeckUITests/LookupPopupEdgesUITests ClipDeckUITests/LookupPopupUITests ClipDeckUITests/LookupPopupTopBarUITests ClipDeckUITests/LookupInEditorUITests"`, plus the Move-Text classes because `Movable.swift` changed: `MoveTextPressUITests MoveTextUITests MoveTextTesterUITests MoveTextEntryUITests`.
  - Swift 6 compile risks: `switch` over `MovePhase?` with `.anticipating?`, the `SimultaneousGesture` value patterns (`case .second?`, `case .first? where`), `nonisolated enum MovePhase` nested in a MainActor view.
  - Screenshots `popup-hint-portrait` / `popup-hint-landscape` (LookupPopupHintUITests) for the footer; the recording of LookupPopupEdgesUITests for the hold cue.

## Fix round 2
_by loop-frontend · 2026-11-30 (opus) · on 178d002_
- Finding (CI 46520719913, shard 4): LookupPopupHintUITests.testHoldingTheBodyLiftsThePopup:73, after a still 0.6 s hold and release, `lookup.popup.moveIndicator` still existed, so the popup stayed lifted.
- Root cause (read, not run): the body gesture was `LongPressGesture(0.3).sequenced(before: DragGesture(min 0))` alongside the tracking drag, and "lifted" came from the sequence's `.second` state. After the long press succeeds, the sequenced drag waits for movement. A finger that lifts without moving never starts it, so the composite gesture never ends and `@GestureState live` is never reset. A hold followed by a drag starts that inner drag, so it ended normally, which is why LookupPopupEdgesUITests passed. The T-041 code had the same latent bug; no test covered it.
- Fix (`LookupPopupLayer.swift`): no sequence. `LongPressGesture(0.3, maximumDistance: 10).onEnded { bodyLifted = true }` runs simultaneously with the min-0 tracking drag. A `@State bodyLifted` turns the body touch's `.anticipating` phase into `.lifted` (`phase(of:)`). The composite's `onEnded` reads and clears it, and saves the move only if the touch lifted. `.onChange(of: live == nil)` also clears it, so a cancelled touch returns to idle too. Straying 10 pt before the lift sets the Live phase to nil, a scroll with no cue, for the rest of that touch. The design decisions are kept: 1:1 from the press point, the anticipation cue, edges win, drop-on-✕ while lifted, handle and VoiceOver unchanged.
- Test unchanged (not weakened).
- Checked: odd-`"` scan of LookupPopupLayer.swift → none. Nothing compiled locally.
- Tester, look at: LookupPopupHintUITests (all 3), LookupPopupEdgesUITests (hold+drag still 4 pt, a quick drag doesn't move), LookupPopupMoveResizeUITests. Compile risk: reading `@State bodyLifted` in the `updating` closure (MainActor, like the round 1 `Live` init there).

## Fix round 3
_by loop-frontend · 2026-11-30 (opus) · on 1695f16_
- Finding (CI 46528546176, shard 3): LookupPopupEdgesUITests.testHoldingTheBodyMovesThePopupWithTheIndicator:74. After a hold and drag, `lookup.popup.moveIndicator` still existed. Lines 69-73 passing doesn't prove a save: a stuck gesture state also draws the popup at the dragged place.
- Root cause (read, not run): the indicator needs `live` (the `@GestureState`) to be non-nil, so the body gesture never ended. Both rounds composed a `LongPressGesture` with drags. Sequenced (round 1), the popup stuck after a hold with no drag. Simultaneous with `onEnded` setting `@State bodyLifted` (round 2), it stuck after a hold and drag. A long press that finishes mid-touch and then sees the finger move past `maximumDistance` evidently leaves the composite unfinished. The handle's lone min-0 `DragGesture` always resets.
- Fix (`LookupPopupLayer.swift`): the body is one `DragGesture(minimumDistance: 0)`, like the handle, with everything in its one gesture state. `Live.began` is `Date.now` at the first event (the same clock as the timer). An event at 0.3 s or later lifts the touch; straying 10 pt before that makes it a scroll (phase nil, no cue). A still finger sends no events, so `.task(id: live?.began)` sleeps 0.32 s and sets `@State holdClock`, and `phase(of:)` lifts an anticipating touch whose `began` is 0.3 s or more before it. A stale clock never matches a later touch, so nothing needs resetting. The save happens in `.onChange(of: live)` when a body Live goes to nil while lifted, finishing with its last touch (drop-on-✕ or save). `bodyLifted` and the `LongPressGesture` are gone.
- Behaviour change: a system-cancelled body hold now counts as a release (saved, or closed if the finger was on ✕), because a gesture-state reset can't tell a cancel from an end. Handle and edges keep `onEnded`, so a cancel there still puts the popup back. DESIGN.md updated ("Movable objects" tracking rule, "Drag to close").
- Kept: 1:1 from the press point, the anticipation cue, edges winning, drop-on-✕, handle, VoiceOver, Reduce Motion. No test changed.
- Checked: odd-`"` scan of LookupPopupLayer.swift → none. Nothing compiled locally.
- Tester, look at: LookupPopupEdgesUITests (all 4), LookupPopupHintUITests (all 3), LookupPopupMoveResizeUITests, LookupPopupUITests. Compile risks: the `.task(id:)` closure writing `@State` (same pattern as SubtitleBrowserView), the two-parameter `onChange(of: live)`, and the local `var phase` inside `updating` beside the method `phase(of:)`.
