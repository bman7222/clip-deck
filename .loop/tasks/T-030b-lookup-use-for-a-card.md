---
id: T-030b
title: "Lookup Mode in the player: Use for a card"
lane: frontend
depends_on: [T-030a]
status: done
round: 2
base_sha: af8e5e4
issue: 37
spec: .loop/specs/player-lookup-timeline.md
model:
---

## Make a card straight from the dictionary popup, with Word and Definition filled in

### What are we building?
After a lookup you'd still have to type the word and its meaning into the card yourself. After this task "Use for a card" in the popup makes a card for the current line, exactly like Make a Card, and fills in Word (the dictionary form) and Definition (the first dictionary's senses as a numbered list). The popup stays open behind the editor.

### Why?
One tap from "what does this mean?" to a finished card.

### Done when
- AC-1 `lookup.popup.useForCard` appears at the top right of the player's popup, next to ✕, whenever the popup shows an entry. It runs the same path as Make a Card for the current line (`cueForCard`, the recording playback, the extraction). The popup stays open during the recording (spec G default 1) and behind the editor.
- AC-2 When the draft is ready, the editor opens with:
  - Word = the top entry's expression, in dictionary form;
  - Definition = the top entry's section from the first enabled words dictionary (in priority order) that has one, as plain text: "1. …", then "2. …" on the next line, one line per definition. Each definition's glossary items are flattened to text and joined with "; ", and ruby readings are dropped.
  Both fields stay editable. Sentence, audio, screenshot and Source are filled as today.
- AC-3 Make a Card and every other control keep working while the popup is open. After Save or Discard, the popup is still there.
- AC-4 Unit tests for the field-text builder: plain strings; structured content with ruby, lists and tags; several definitions numbered; a single definition ("1. …"); a higher-priority dictionary without that entry skipped; no definitions → an empty field.
- AC-5 A UI test with `-uiTestingDictionary` and Lookup Mode on: tap 元気, then Use for a card. The recording badge shows while the popup stays open. The editor opens with `card.field.word` "元気" and `card.field.definition` starting with "1. ". Save works, and the popup is still open after the editor closes. DESIGN.md and PRODUCT_SPEC are updated (auto-filling Word and Definition is no longer "not implemented").

### How to check
CI only: the orchestrator pushes, then runs `gh workflow run ios-simulator.yml --ref loop/player-lookup-timeline -f scope=all`, watches it and downloads `-p 'simulator-results*'`. Check the builder unit tests, the new UI test and MiningFlowUITests.
- Unverified for Brent: a card made this way arriving in desktop Anki with the right Word and Definition fields.

### Agent notes
- Depends on: T-030a (lookups in the player). Source: spec T-030, "Use for a card"; section G "Use for a card = Make a Card plus Word and Definition", "Definition as a plain numbered list", default 1.
- Code: `makeCard(_:)` is at PlayerView.swift:739-774; the draft is created at 763-770. Give `CardDraft` (CardDraft.swift) optional starting values for word and definition. CardEditorView's init (32-46) seeds `values` from the draft. `CardField` has `.word` and `.definition` (Models.swift:67-86).
- Flatten structured content with T-029a's parsed model, so there's one tree walk. T-031 reuses this builder.

- Carried over from T-030a's review (orchestrator, 2026-11-28):
  - A lookup while Make a Card's recording plays calls `pause()`, which ends the recording preview early (PlayerView.swift, the lookup's pause path). Use for a card runs the Make a Card path with the popup open, so make sure a lookup or the popup never stops the recording.
  - `lookupHighlight` also reaches the Move-Text sample line, and the highlight stays after Lookup Mode is turned off; clear it when the mode turns off.
- T-030a's verify-only run (SelectableTextLookupTests, LookupModeTesterUITests) is still pending; if it needs a fix in Components.swift, it will be merged into this branch.

### Out of scope
- Lookups in the editor (T-031), choosing among several entries, adding the reading or pitch, changing the Anki field mapping.

## Implementation notes (round 1) · sonnet
_by loop-frontend · 2026-11-28 15:40_
- Changed:
  - **Use for a card** (`PlayerView.useForCardAction(for:)`): the popup's existing `lookup.popup.useForCard` button now has a handler. It is Nil (button hidden) unless the popup shows `.entries`; it does nothing while `miningRange != nil`. It calls `makeCard(_:from:)`, the Make a Card path with the shown `LookupResult` (captured at the tap, so a later lookup can't change the card). `LookupPopupLayer` passes the handler through; `LookupPopupView` shows the button only for `.entries`.
  - **Fields**: `CardDraft` gets `var word`/`var definition` (default ""), `CardEditorView` seeds `.word`/`.definition` from them. `LookupCardFields` (pure) builds them: Word = top entry's expression; Definition = the first section (priority order) with any text, one "n. …" line per definition, a single definition is "1. …", no text anywhere gives "".
  - **Text walk**: `GlossaryHTML.plainText(_:)` (next to the HTML walk, same `maxDepth`, `dropped` tags): text items and block tags (ul/ol/li/table parts/details/summary/div/p/br) are pieces, joined with "; ", whitespace collapsed; `rt`/`rp` (ruby readings), `img`, `script`, `style` give nothing; unknown tags (a link) keep their text.
  - **Carried over**: `startLookup` skips the pause while `miningRange != nil` (pausing ended the recording early); ✕ doesn't `play()` while recording either. `lookupHighlight` is not passed to the Move-Text sample line, and is cleared when Lookup Mode turns off (`onChange(of: lookupMode)`).
- Files:
  - New: `ios/ClipDeck/Features/Lookup/LookupCardFields.swift`, `ios/ClipDeckTests/LookupCardFieldsTests.swift`, `ios/ClipDeckUITests/LookupUseForCardUITests.swift`.
  - Edited: `ios/ClipDeck/Features/{Player/PlayerView,Lookup/LookupPopup,Lookup/LookupPopupLayer,CardEditor/CardDraft,CardEditor/CardEditorView}.swift`, `ios/ClipDeck/Services/Dictionary/GlossaryHTML.swift`, `ios/ClipDeckUITests/UITestSupport+Lookup.swift` (new `lookUpGenki`); `docs/{DESIGN,PRODUCT_SPEC,ARCHITECTURE,DEVELOPMENT}.md`.
- Checked: nothing compiled (Windows). Read every API by hand; scanned the changed Swift files for lines with an odd number of `"` (none outside raw strings); worked each `LookupCardFieldsTests` expectation through by hand against `plainText` and `definition` (a mistake in the first draft, a `"rt"` string where an rt tag was meant, was found this way).
- Covered by: unit `LookupCardFieldsTests` (ClipDeckTests); UI `LookupUseForCardUITests` (new class, shard 4: Save and Discard variants). Regression: `LookupModeTesterUITests.testMakeACardRecordingKeepsThePopup`, `LookupModeUITests`, `MiningFlowUITests` (Make a Card path, editor seeding), `MoveTextUITests` (the sample line's highlight).
- Not verified here (needs the CI compile and run):
  - `.accessibilityElement` / identifier lookup of `card.field.word` and `card.field.definition` by `descendants(matching: .any).matching(identifier:).firstMatch` (a `TextField(axis: .vertical)` may report as text field or text view); the value is read as the field's text.
  - That the "Recording clip" badge is seen before it vanishes (the clip is 2 s plus padding); the check polls every 0.2 s inside `UITestSupport.tap`.
  - `popup.exists` while the editor sheet is closing; the test waits 10 s.
- Tester, look at:
  - A lookup or ✕ during the recording, in landscape and portrait (code only; no UI test taps a word while Use for a card records).
  - Landscape: the bars cover the popup's top row, so Use for a card is reachable only with the bars hidden; the UI test is portrait only.
  - "Both fields stay editable" is true by construction (the same `TextField` bindings as Sentence); no test types into them (keyboard on CI).
  - Use for a card hidden for "No entries"/"No dictionaries yet"/failed states: code only.
- Gotchas:
  - T-029a has no parsed glossary model (its HTML is rendered straight from the JSON), so "one tree walk" became a second small walk in the same file, with the same tag lists, instead of rewriting the tested HTML renderer.
  - The Definition leaves out dictionary tags (like "adj-na") and term tags; the senses only, as AC-2 reads.
  - After Use for a card, if the lookup had paused a playing video, ✕ still resumes it (`pausedByLookup` stays set); only ✕ during the recording itself is ignored.
  - A card recorded from Use for a card keeps the line that was current when the button was tapped (`cueForCard`), which can differ from the word's line if the video moved on; a lookup pauses, so normally it is the same.

### Orchestrator gate (round 1)
- +87 product lines, comments 12.6%: no ponytail review (under 150); a comment pass after a Pass. Odd-quote scan of the 10 changed Swift files: clean.
- CI: run 46182797318 (d13ae49): shards 2 and 3 green. Shard 1: T-030a's SelectableTextLookupTests double-tap failure (fixed in T-030a round 2). Shard 4, 67 of 70: T-030a's hold-after-tap edit menu (fixed in T-030a round 3), and LookupPopupUITests portrait and landscape asserting T-029a's "no Use for a card without a handler", which T-030b now gives.

## Fix round 2 · orchestrator
- Merged T-030a rounds 2 and 3 (tap installed last; highlight changed in place). LookupPopupUITests now expects Use for a card on an entry.
- CI: run 46192341412 (74a92fd): shards 1 and 2 green (T-030a's fixes work here). Shard 3, 36 of 37: `MoveTextUITests.testDraggingTheOutlineMovesTheLinePortrait` moved the line 64.7 pt for an 80 pt drag (a fast-drag start loss). Shard 4 hit the 60 min job limit. Both fixed on the loop branch (4ce0e45 moves two long classes out of shard 4; 6060d5e drags the outline slowly with a hold) and cherry-picked here.
- CI: run 46198193053 (fcb5fa3, scope=tests, rebalanced shards): all four shards green.

## Test report (round 2)
_by loop-tester · 2026-11-28 18:31_

Scope: `git diff af8e5e4 d13ae49` + `git show 74a92fd` (T-030a merge and the cherry-picks left out). Swift can't compile here, so the evidence is CI 46198193053 (fcb5fa3, scope=tests, four shards, all green), as the orchestrator read it. The step that reverts code to watch the test fail wasn't possible here (no compiler). Instead, run 46182797318 is the before/after: the old LookupPopupUITests check, "no Use for a card", went red once the handler existed.

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 `lookup.popup.useForCard` appears at the top right of the player's popup, next to ✕, whenever the popup shows an entry. It runs the same path as Make a Card for the current line (`cueForCard`, the recording playback, the extraction). The popup stays open during the recording (spec G default 1) and behind the editor. | Pass | LookupPopup.swift:65 (Spacer, button, ✕); `useForCardAction` calls `makeCard(model, from:)`, so it goes through the same `cueForCard`, `playSegment` and `recordMedia`; it is ignored while `miningRange != nil`. LookupPopupUITests (portrait and landscape, button on an entry) and LookupUseForCardUITests (sawBadge and popupDuringRecording) passed in 46198193053 |
| AC-2 When the draft is ready, the editor opens with: Word = the top entry's expression, in dictionary form; Definition = the top entry's section from the first enabled words dictionary (in priority order) that has one, as plain text: "1. …", then "2. …" on the next line, one line per definition. Each definition's glossary items are flattened to text and joined with "; ", and ruby readings are dropped. Both fields stay editable. Sentence, audio, screenshot and Source are filled as today. | Pass | LookupCardFieldsTests (13); LookupUseForCardUITests: Word "元気", Definition "1. healthy; energetic". The fields use the same `values` bindings as Sentence (CardEditorView.swift:41-46); MiningFlowUITests is green (Sentence/Source/media unchanged) |
| AC-3 Make a Card and every other control keep working while the popup is open. After Save or Discard, the popup is still there. | Pass | LookupModeTesterUITests.testMakeACardRecordingKeepsThePopup; LookupUseForCardUITests Save and Discard (popup still reads "元気 げんき"); LookupModeUITests, all in 46198193053 |
| AC-4 Unit tests for the field-text builder: plain strings; structured content with ruby, lists and tags; several definitions numbered; a single definition ("1. …"); a higher-priority dictionary without that entry skipped; no definitions → an empty field. | Pass | LookupCardFieldsTests covers each listed case (plainStrings…, rubyReadings…, listItems…, tagsKeepTheirText…, severalDefinitions…, aSingleDefinition…, aDictionaryWithNothingToSay…/onlyTheFirst…, noDefinitions…), green in 46198193053 |
| AC-5 A UI test with `-uiTestingDictionary` and Lookup Mode on: tap 元気, then Use for a card. The recording badge shows while the popup stays open. The editor opens with `card.field.word` "元気" and `card.field.definition` starting with "1. ". Save works, and the popup is still open after the editor closes. DESIGN.md and PRODUCT_SPEC are updated (auto-filling Word and Definition is no longer "not implemented"). | Pass | LookupUseForCardUITests.testUseForACardFillsWordAndDefinitionAndSaveKeepsThePopup (46198193053); DESIGN.md "Use for a card" bullet added; PRODUCT_SPEC: the "not implemented" line removed and a flow line added |
| Carried: a lookup or ✕ during Make a Card's recording doesn't stop it | Pass (traced) | PlayerView.swift:950 and :969 guard on `miningRange == nil`; `lookupPause.closed()` still runs first, so ✕ mid-recording clears the pause flag. No UI test taps a word mid-recording (Could fix below) |
| Carried: the highlight stays off the Move-Text sample and clears when Lookup Mode turns off | Pass (traced) | `highlight: isSample ? nil : lookupHighlight`; `onChange(of: lookupMode)` clears it. MoveText classes are green. The highlight colour can't be seen through XCUITest |

Review notes (Part 1/2):
- `GlossaryHTML.plainText`/`collect` shares `maxDepth` and `dropped`, and both walks count depth the same way. Tags without a "tag" key (the structured-content wrapper, image objects) are walked through for their content, so images give no text. `pieces` always starts as `[""]`, so the index can't go out of range. Bad JSON gives no text instead of a crash (`try?`).
- Plain Make a Card: `makeCard(model)` uses `from: nil` by default, so Word and Definition stay "". `CardDraft`'s new `var` fields default to "", so the memberwise init still compiles everywhere (CI built).
- Use for a card stays hidden for loading/noEntries/noDictionaries/failed (`case .entries = state` in both places), checked by reading only. That is beyond what the AC asks.

### Findings
Could fix
Where: ios/ClipDeckUITests (no test)
Problem: the carried-over "a lookup mid-recording doesn't pause it" guard has no test that runs it.
Proof: Read it, PlayerView.swift:950
Trigger: tapping a word while the "Recording" badge shows
Fix: in LookupModeTesterUITests, tap 元気 during the recording and assert the editor opens with the full range. Optional, since the guard is one condition.

Could fix
Where: ios/ClipDeck/Features/Player/PlayerView.swift:270-274
Problem: two taps on Use for a card before the first Task sets `miningRange` would both start makeCard. Make a Card's button already has the same race, so this is not a regression.
Proof: Read it
Fix: none needed now.

```text
VERDICT: Pass
SPEC: AC-1..AC-5 met; carried-over items met (traced)
CHECKS_RUN: CI 46198193053 (fcb5fa3, scope=tests, 4 shards) success, read by the orchestrator; no local build possible (ci_only)
UNVERIFIED: a card made with Use for a card arriving in desktop Anki with the right Word and Definition (Brent); Use for a card in landscape with the bars up (no UI test)
REVIEWED_AT: e7a0e44 (T-030b change = af8e5e4..d13ae49 + 74a92fd)
```
- Comment pass (orchestrator): one restating comment deleted and three two-line docs shortened to one line; added comments now about 8%, comment lines only, so no CI. 87 product lines: no ponytail review (under 150).
- Landing: applied as a patch (from T-030a's branch head 26f998f) onto the loop branch after T-030a and T-037 landed; ARCHITECTURE.md kept T-029b's portrait wording with T-030b's popup line. T-030a's comment pass and the AboutUITests split were already on the loop branch.
