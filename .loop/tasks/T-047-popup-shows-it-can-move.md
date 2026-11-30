---
id: T-047
title: "Dictionary popup clearly shows it can be moved, with a \"Hold to move\" hint"
lane: frontend
depends_on: [T-046]
status: todo
round: 0
base_sha:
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
