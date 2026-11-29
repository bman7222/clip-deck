---
id: T-031
title: Lookup in Make a Card
lane: frontend
depends_on: [T-030b]
status: testing
round: 1
base_sha: e7a0e44
issue: 38
spec: .loop/specs/player-lookup-timeline.md
model:
---

## Look up words in the Make a Card sentence

### What are we building?
In the card editor, the Sentence is only a text field. After this task a Lookup Mode toggle in the editor's top bar, next to Save card, turns the Sentence into tappable text, with the same tap and press-and-hold lookups as the player. The popup stays inside the editor, and its "Use for a card" fills this card's Word and Definition.

### Why?
Often the word worth learning only stands out while checking the card.

### Done when
- AC-1 The toggle `card.lookupMode` sits in the editor's top bar next to Save card, with the player toggle's icon and colours. It has its own remembered setting, separate from the player's Lookup Mode (Q2, Brent 2026-11-22). It has its own UserDefaults key, is off until first turned on, and is kept across editor openings and app launches. `-uiTesting` launches clear it unless `-uiTestingKeepLookupMode` is passed, the same keep flag as the player's.
- AC-2 While it's on, the Sentence shows as read-only tappable text, using T-030a's `SelectableText` coordinator: the same single tap and press-and-hold behaviour. Nothing pauses, because the editor has no video, and Play clip isn't affected. Turning it off makes the field editable again, with any earlier edits kept.
- AC-3 The popup stays inside the editor sheet. It moves and resizes as in T-029b, and remembers its own place and size, under its own keys, per orientation.
- AC-4 Its Use for a card fills this card's Word and Definition with T-030b's builder, replacing what's there. Both stay editable, and no new draft is made.
- AC-5 UI tests: Make a Card on line 2, turn the editor toggle on, and tap 元気 in the Sentence; the popup shows 元気. Use for a card fills `card.field.word` and `card.field.definition`. Turning the toggle off makes the Sentence editable (type into it). The popup stays inside the sheet. The two settings stay independent: turning the editor toggle on leaves the player's `player.lookupMode` value unchanged, and the reverse. The editor's setting is still on after closing and reopening the editor. Every existing test passes, and DESIGN.md is updated.

### How to check
CI only: the orchestrator pushes, then runs `gh workflow run ios-simulator.yml --ref loop/player-lookup-timeline -f scope=all`, watches it and downloads `-p 'simulator-results*'`. Check the new editor lookup tests, MiningFlowUITests and the timeline tests (the same screen).

### Agent notes
- Depends on: T-030b (the coordinator from T-030a, and the field-text builder). Source: spec T-031; section G "In the editor: the Sentence becomes tappable; the toggle sits next to Save; Use for a card fills this card".
- Q2, answered by Brent on 2026-11-22: the editor keeps its own remembered Lookup setting, separate from the player's (AC-1).
- Code: in CardEditorView.swift the toolbar is at 62-77 (Save card is the `.confirmationAction` item), and the Sentence `TextField` is in `fieldsPanel` at 180-205. T-033 also edits this screen; keep its timeline intact.
- Learned: a `.contain` container reports the union of its children's frames.

### Out of scope
- Lookups in other fields, editing the dictionary entry, new drafts from the editor.

## Implementation notes (round 1) · sonnet
_by loop-frontend · 2026-11-28 18:35_
- Changed:
  - **Shared lookup state** (`Features/Lookup/LookupSession.swift`, new, `@Observable`): the popup state, the highlight, the one running lookup (`start` cancels the older one, a late answer after `close` is dropped) and `handlers(for:dictionaries:isCurrent:willStart:)`, which builds T-030a's `SelectableTextLookup` (tap scans, selection looks up exactly). This is the logic that used to sit in `PlayerView` (`lookup`, `lookupHighlight`, `lookupTask`, `startLookup`, `lookupHandlers`). `PlayerView` now holds a `LookupSession` and keeps only what is about the video: `pauseForLookup` (the `LookupPauseRules` call, passed as `willStart`) and `closeLookup(resuming:)` (session close, then the resume rule). Behaviour is meant to be identical; the `-uiTestingLookup` path calls `pauseForLookup()` then `lookupSession.start`.
  - **Editor** (`CardEditorView`): `card.lookupMode` toggle (same icon, `DeckIconButtonStyle(isActive:)`, label and value as the player's) as a `.confirmationAction` toolbar item declared just before Save card. `@AppStorage(LookupMode.editorKey)` = `cardEditor.lookupMode`. While on, the Sentence field is `SelectableText` (`card.sentence.lookup`, title2 bold, natural alignment, in the same padded box) with the session's highlight and handlers; off, the old `TextField` (`card.field.sentence`) with `values[.sentence]` unchanged. Toggling off closes the popup; a changed Sentence (re-record) clears the highlight.
  - **Popup**: `LookupPopupLayer` as an `.overlay` of the editor's `ScrollView`, so it lies in the sheet's safe area below the top bar; `isLandscape` is `verticalSizeClass == .compact`; own stored frames `cardEditor.popupFrame.portrait` / `.landscape` (`LookupPopupPlacement.editorPortraitKey`, `editorLandscapeKey`). No ↺📄 reset in the editor. While the popup is open the scroll content gets 260 pt of bottom padding, so the Sentence can be scrolled above it.
  - **Use for a card**: sets `values[.word]` and `values[.definition]` from `LookupCardFields` (replacing, even with ""), then closes the popup so the fields can be read. No new draft.
  - **Launch flags**: `ClipDeckApp` clears `cardEditor.lookupMode` with `-uiTesting` unless `-uiTestingKeepLookupMode`, and the two editor popup frames unless `-uiTestingKeepLookupPopup`.
- Files:
  - New: `ios/ClipDeck/Features/Lookup/LookupSession.swift`, `ios/ClipDeckTests/LookupSessionTests.swift`, `ios/ClipDeckUITests/LookupInEditorUITests.swift`.
  - Edited: `ios/ClipDeck/Features/{CardEditor/CardEditorView,Player/PlayerView,Lookup/LookupMode,Lookup/LookupPopupPlacement}.swift`, `ios/ClipDeck/App/ClipDeckApp.swift`; `CLAUDE.md`, `docs/{DESIGN,ARCHITECTURE,DEVELOPMENT,PRODUCT_SPEC}.md`.
- Checked: nothing compiled (Windows). Read every API used by hand against the code in this tree; scanned all changed Swift files for lines with an odd number of `"` (none). Worked the `LookupSessionTests` expectations through by hand.
- Covered by: unit `LookupSessionTests` (ClipDeckTests: open, newest wins, close drops a late answer, highlight only for a tap on the current line); UI `LookupInEditorUITests` (new class, shard 4: tap and Use for a card and toggle off and type; the popup's own place; the two settings independent and kept across reopening; kept across a relaunch). The refactor of `PlayerView` is covered by the classes that already drive it: `LookupModeUITests`, `LookupModeTesterUITests`, `LookupPopupUITests`, `LookupPopupMoveResizeUITests`, `LookupUseForCardUITests`, `PlayerLandscapeBehaviourUITests`, `MiningFlowUITests`, and `SelectableTextLookupTests`.
- Not verified here (needs the CI compile and run):
  - `lookupSession.start { ... }` with a trailing closure: `start(highlightingIn:isCurrent:_:)` has a defaulted closure parameter before the query; I rely on SE-0286 (the trailing closure skips a defaulted parameter when a later one needs it). If it binds to `isCurrent`, name the argument `query:` at the four call sites.
  - That the overlay's `GeometryReader` on the editor's `ScrollView` excludes the navigation bar (safe area), as the popup layer assumes. The UI test asserts the popup lies below Save card's bottom edge.
  - `UITextView` sizing inside the field box (`SelectableText` without `hugsWidth` takes the proposed width; height from `sizeThatFits`), and that a tap 14 pt in hits 元 (title2 bold CJK is about 22 pt wide).
  - `typeText("x")` into the Sentence on a CI simulator (software or hardware keyboard).
  - A toolbar `Button` with `DeckIconButtonStyle` (a 44 pt square with a fill) next to Save card in the iOS 26 glass bar: the look is unchecked, the test only checks that it sits left of Save card on the same row.
- Tester, look at:
  - **Landscape editor**: no UI test (the editor is a sheet; the popup is 300 x 200 top-trailing there). Check it by the recording or a screenshot if you can rotate the editor.
  - **PlayerView refactor**: any change in how Lookup Mode pauses and resumes, the highlight, ✕, the scrubber close, or the Debug `-uiTestingLookup` popup would be a regression.
  - **The popup over the form**: it covers the lower screen, where the Sentence usually is; the extra bottom padding lets the user scroll it clear. A second tap in the Sentence works only when the Sentence is visible above the popup.
  - **Fonts**: the tappable Sentence uses the system title2 bold, not the rounded face of the `TextField` (`deckTitle`), so the text changes shape slightly when the toggle flips.
- Gotchas:
  - Use for a card closes the popup (the spec didn't say). It keeps the fields readable; leaving it open would cover them.
  - Use for a card replaces Word and Definition even when the entry has no senses (Definition becomes empty), the same text the player's button seeds.
  - There is no ↺📄 reset in the editor: the player's one lives in its control bar and the task didn't ask for another.
  - The editor's popup orientation follows the vertical size class (compact = landscape on iPhone), not the screen's width and height.

### Orchestrator gate (round 1)
- +132/-47 product lines (net 85), comments 13.6%: no ponytail review; a comment pass after a Pass. Odd-quote scan of the 8 changed Swift files: clean. `start { … }` binds its trailing closure to `query` (SE-0286 skips the defaulted `isCurrent`).
- CI: run 46202416886 (scope=tests: every test). Pending, not watched.

## Fix round 2 · orchestrator
- Run 46202416886 (990b0e4): 53 of 54 passed; the one failure was `DictionaryManagerUITests.testAReorderSurvivesReopeningTheSheet` (the old drag, snapping back), which the loop branch already replaces with T-037's arrow version (green in 46198477018). Brought T-037's DictionaryManagerUITests, DictionariesView and UITestSupport from the loop branch; nothing else changed.
- CI: run 46208939041 (scope=tests). Pending, not watched.

## Test report (round 2)
_by loop-tester · 2026-11-28 21:10_

Reviewed `git diff e7a0e44 HEAD` (T-037's copied DictionaryManagerUITests, DictionariesView, UITestSupport skipped). Evidence: CI 46202416886 (990b0e4, all: 53/54, the one failure the old reorder drag, replaced) and 46208939041 (029710b, tests: all four shards green), as read by the orchestrator; I ran nothing (Swift can't compile here).

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 toggle next to Save card, own key, off by default, kept, cleared by `-uiTesting` unless keep flag | Pass | LookupInEditorUITests: testTapUseForCardAndTogglingOff (starts Off, left of Save, same row), testEditorAndPlayerSettingsAreIndependent (kept across reopen), testEditorSettingIsKeptAcrossLaunches; ClipDeckApp.swift clears `LookupMode.editorKey` in the same branch as the player's key; icon/style identical to the player's (read) |
| AC-2 Sentence is SelectableText while on, nothing pauses, off makes it editable with edits kept | Pass | testTapUseForCardAndTogglingOff: tap on 元 opens 元気 げんき; off → `card.field.sentence` reads 元気ですか and `typeText("x")` changes it. Both views read/write the same `values[.sentence]`; editor passes no `willStart`, so no pause path (read) |
| AC-3 popup inside the sheet, moves/resizes, own place per orientation under own keys | Pass (landscape Unverified) | testTapUseForCardAndTogglingOff: popup minY ≥ Save card maxY and inside the window; testPopupKeepsItsOwnPlaceInTheEditor: drag moves it >100 pt and a new lookup reopens within 3 pt. Resize is the same `LookupPopupLayer` as T-029b; keys `cardEditor.popupFrame.*` differ from the player's (read). No landscape editor test |
| AC-4 Use for a card replaces Word and Definition, editable, no new draft | Pass | testTapUseForCardAndTogglingOff: Word "元気", Definition "1. healthy; energetic", same editor still open (`card.save` exists) |
| AC-5 UI tests, independence both ways, kept after reopen, existing tests, DESIGN.md | Pass | LookupInEditorUITests (4 tests) green in 46208939041; player Off after editor On, editor Off leaves player On; all other classes green across the two runs; DESIGN.md "In Make a Card" added |

Refactor check (PlayerView → LookupSession), traced against the old code: `pauseForLookup` keeps the `miningRange == nil` + `LookupPauseRules.lookupMade` rule and now runs before `start` (old order cleared the highlight first; no observer depends on it); `closeLookup(resuming:)` still calls `lookupPause.closed()` then resumes only when `resuming && miningRange == nil`, so ✕ and the scrubber/user-play close are unchanged; the highlight's current-line check moved to `isCurrent: { text == model?.currentCue?.text }`; `-uiTestingLookup` now calls `pauseForLookup()` then `start`, as before. LookupModeUITests, LookupModeTesterUITests, LookupPopupUITests, LookupUseForCardUITests, MiningFlowUITests and PlayerLandscapeBehaviourUITests are green in 46208939041; LookupSessionTests covers newest-wins, close dropping a late answer, and highlight only when current.

### Findings
Could fix
Where: ios/ClipDeck/Features/CardEditor/CardEditorView.swift:68
Problem: the extra bottom padding is always `LookupPopupPlacement.portraitHeight`, also in landscape, where the popup sits top-trailing.
Proof: Read it.
Trigger: landscape editor with the popup open: 260 pt of empty scroll room.
Fix: pad only when `verticalSizeClass != .compact`.

Could fix
Where: ios/ClipDeck/Features/CardEditor/CardEditorView.swift:260
Problem: the tappable Sentence uses system title2, the field uses `.deckTitle` (rounded), so the text changes face when the toggle flips (implementer noted it).
Proof: Read it.
Fix: pass the deck font to `SelectableText` if it takes one.

```text
VERDICT: Pass
SPEC: AC-1..AC-5 met; AC-3 landscape unverified
CHECKS_RUN: none locally (ci_only); CI 46202416886 (all, 53/54, the failure replaced by T-037's test), 46208939041 (tests, all 4 shards green), per orchestrator
UNVERIFIED: landscape editor popup (place, size, separate landscape key); the toggle's look in the iOS 26 glass bar; resize in the editor
REVIEWED_AT: 029710b
```
- Comment pass (comment-sicko, sonnet): 8 restating comment lines deleted, comments 12.7% → 8.0%, comment lines only.
