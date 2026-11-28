---
id: T-029a
title: "Dictionary popup: formatted entries"
lane: frontend
depends_on: [T-027, T-028]
status: done
round: 1
base_sha: 51e88b2
issue: 34
spec: .loop/specs/player-lookup-timeline.md
model:
---

## Show a word's dictionary entries, nicely formatted, in a popup over the player

### What are we building?
The engine can find entries, but nothing shows them. After this task a popup over the player shows a word's entries: the headword with furigana, frequency badges, and each dictionary's definitions in its own section, formatted like Yomitan and fully offline. It has ✕ to close it, and a slot for "Use for a card", which T-030b wires up. For now it opens only through a test launch flag: tapping words comes in T-030a, and moving and resizing in T-029b.

### Why?
Readable definitions are the point of the dictionary. This proves the formatting and the offline guarantees before the tap flow is built on top.

### Done when
- AC-1 A pure converter turns Yomitan glossary items (plain strings, `text` items and `structured-content`) into safe HTML:
  - every piece of text is escaped;
  - only these tags are allowed: ruby/rt/rp, ul/ol/li, table/thead/tbody/tr/th/td, details/summary, div/span and br; a link is shown as plain text;
  - a small set of styles is allowed (font weight and style, text decoration, font size in em, list style, vertical align);
  - images are dropped.
  Unit tests cover ruby, nested lists, a table, details, a link (text only), a `script` or `onclick` attempt (it ends up as inert text or is dropped), an image (dropped) and HTML special characters (escaped).
- AC-2 The popup view `lookup.popup`:
  - a native top row: ✕ (`lookup.popup.close`) at the top right, and a slot for Use for a card (`lookup.popup.useForCard`) that shows only when a handler is given (none yet);
  - the body is one scrolling WKWebView showing every entry: the headword with its reading as furigana, frequency badges (dictionary title + display value) when a frequency dictionary has data, and one section per dictionary, in priority order;
  - colours come from the Theme tokens, in light and dark mode;
  - the popup's accessibility value is the top entry's "expression reading", for tests.
- AC-3 The web view can't reach the network: JavaScript is off, the data store is non-persistent, a Content-Security-Policy allows inline styles only, and a navigation delegate cancels every navigation except the initial inline load (about:blank).
- AC-4 Empty states: "No entries for <text>", and "No dictionaries yet" with a pointer to the Dictionaries button in the Library when the store is empty.
- AC-5 Placement: in landscape the default size is 300×200 pt, inside the video column; in portrait it's the full width minus 32 by 260 pt, inside the safe area. The default position keeps it out of the way (Q1, Brent 2026-11-22):
  - portrait: full width with 16 pt side margins, over the subtitle list, its bottom edge just above the bottom safe area (16 pt gap);
  - landscape: the top-trailing corner of the video column, 16 pt in from its top and trailing edges (and inside the safe area).
  Keep this default in one place, because T-029b's ↺📄 resets to it. Bars and the centre overlay always draw above the popup, so every control stays usable.
- AC-6 `-uiTestingLookup <text>` (Debug, with `-uiTesting -uiTestingDictionary`) runs an exact lookup of `<text>` when the player appears and opens the popup. It's documented in CLAUDE.md. UI tests in both orientations:
  - `-uiTestingLookup 元気` shows `lookup.popup` with the value "元気 げんき", the definition text in the web view, and a frequency badge;
  - ✕ closes the popup;
  - a word with no entry shows "No entries for …", and an empty store shows "No dictionaries yet";
  - the popup lies inside the video column (landscape) or the safe area (portrait), and `player.playPause` stays hittable;
  - the default frame matches AC-5 within 1 pt: in portrait x = 16, width = screen width − 32, and bottom = safe-area bottom − 16; in landscape it's 16 pt in from the video column's top and trailing edges (inside the safe area).
  DESIGN.md describes the popup.

### How to check
CI only: the orchestrator pushes, then runs `gh workflow run ios-simulator.yml --ref loop/player-lookup-timeline -f scope=all`, watches it and downloads `-p 'simulator-results*'`. Check the renderer unit tests, the popup UI tests and the screenshots in light and dark mode.
- Unverified for Brent: real JMdict entries in the popup, and an airplane-mode check.

### Agent notes
- Depends on: T-027 (the result contract) and T-028 (`-uiTestingDictionary`). Source: spec T-029; section G "Formatted popup".
- Q1, answered by Brent on 2026-11-22: the default position is out of the way, as in AC-5. It's also the ↺📄 reset target (T-029b).
- XCUITest sees the text inside a WKWebView as `app.webViews.staticTexts`. Give ids to the native top row and the container, and don't rely on the web view's element frames.
- Code: the landscape stack that draws the bars over the video is at PlayerView.swift:263-293, and the portrait layout at 179-203.
- Learned: in landscape, use element screenshots and `app.debugDescription`. Known flakes are in CONTEXT.

### Out of scope
- Moving, resizing, remembering and resetting the popup (T-029b).
- Tapping words, pausing and highlighting (T-030a), Use for a card (T-030b).
- Images, and the dictionaries' own `styles.css`.

## Implementation notes (round 1) · sonnet
_by loop-frontend · 2026-11-28 09:35_
- Changed:
  - `GlossaryHTML` (pure): glossary items to safe HTML. Text escaped; tags ruby/rt/rp, ul/ol/li, table parts, details/summary, div/span, br; a link is its text; `img`, `script` and `style` give nothing; unknown tags keep only their text; only `style` survives as an attribute, from word lists (weight, style, decoration, size in em 0.1 to 5, list style, vertical align); depth capped at 24.
  - `LookupPage` (pure): the popup's HTML document (furigana headword, reasons, frequency badges, one section per dictionary, CSP `default-src 'none'; style-src 'unsafe-inline'`), `summary` (the "expression reading" value) and `headword`.
  - `LookupPopupView` / `LookupWebView` / `LookupPopupState`: native top row (✕ `lookup.popup.close`, Use for a card `lookup.popup.useForCard` only with a handler) over one WKWebView (JS off, non-persistent store, only `about:blank` navigation allowed). Empty states "No entries for <text>" and "No dictionaries yet" (+ pointer), plus a failed state.
  - `LookupPopupPlacement.defaultFrame(in:isLandscape:)`: the one place for AC-5.
  - `PlayerView`: `lookup` state; landscape draws the popup from `videoScreen` (under the centre overlay, and so under the bars), portrait overlays the portrait layout. `-uiTestingLookup <text>` (`LaunchFlags.lookupText`) opens it from `setUp()` (Debug).
  - `DictionaryManagerModel.makeEngine()`; `popup-frequency.zip` fixture (a frequency row for 元気, because the existing `frequency` fixture has none and its entry counts are asserted elsewhere); seeded only when `-uiTestingLookup` is passed.
- Files:
  - New: `ios/ClipDeck/Services/Dictionary/GlossaryHTML.swift`; `ios/ClipDeck/Features/Lookup/{LookupPage,LookupPopup,LookupPopupPlacement}.swift`; `ios/ClipDeckTests/{GlossaryHTMLTests,LookupPageTests}.swift`; `ios/ClipDeckUITests/LookupPopupUITests.swift`; `scripts/fixtures/dictionaries/popup-frequency.zip`.
  - Edited: `PlayerView.swift`, `ClipDeckApp.swift` (LaunchFlags), `RootView.swift` (seeder), `DictionaryManagerModel.swift`, `scripts/make-dictionary-fixtures.py` (the other zips rebuild byte-identical), `CLAUDE.md`, `docs/{DESIGN,ARCHITECTURE,DEVELOPMENT}.md`.
- Checked: nothing compiled (Windows). Read every API by hand; scanned the changed Swift files for lines with an odd number of `"` (none); rebuilt the fixture zips and compared them with the checked-in ones.
- Tester, look at:
  - **Landscape place**: "16 pt in from the video column's top and trailing edges (inside the safe area)" is measured from the column edges inset by the safe area (`barInsets`: the safe trailing inset, or the 32 pt handle clearance with the side panel open). With no inset it is exactly 16 pt from the column edge.
  - **Test hook**: in UI-test launches the popup's accessibility label is "Dictionary area x y w h" (screen points), so the frame tests don't need to know the device's safe area. A normal launch says "Dictionary".
  - **Container frame**: `lookup.popup` is an `.accessibilityElement(children: .contain)` with a background, so XCUITest should report its real frame (CONTEXT, T-016). If it reports the union of its children, the frame checks in `testPortraitDefaultFrame…` and `testLandscapeDefaultFrame…` fail on a few points at the top edge; the attached `…-frame` text shows the numbers.
  - **Value on a container**: the value "元気 げんき" is set on the same container. If XCUITest doesn't expose it there, every popup test fails at `waitForEntry`.
  - Web text: the tests read `app.webViews.staticTexts` with a label CONTAINS match (the badge may arrive as one text or two).
  - Light and dark: the page colours come from `Color.resolve(in:)` at build time; CI can't switch to dark (CONTEXT), so dark is unchecked.
- Gotchas: the popup reloads its page when the layout flips between portrait and landscape (a new web view). A link in a dictionary is plain text, so nothing in the web view is tappable.

### Orchestrator gate (round 1)
- 388 added product lines across 8 Swift files, comments 8%: no comment pass; ponytail review after a Pass (over 150 lines). Fixture script compiles; the builder rebuilt the 11 existing zips byte-identical.
- CI: run 46155569943 (3379643, only_testing ClipDeckTests + LookupPopupUITests + DictionaryManagerUITests). Pending, not watched.

## Test report (round 1)
_by loop-tester · 2026-11-28 10:40_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 converter: escaped text, tag and style allow-lists, link as text, images dropped; tests for ruby, nested lists, table, details, link, script/onclick, image, special characters | Pass | GlossaryHTMLTests (15 tests) green in CI 46155569943; read GlossaryHTML.swift: only `style` is emitted as an attribute, its values come only from allow-lists (em parsed to Double, 0.1–5) |
| AC-2 popup: ✕ and the Use for a card slot, one WKWebView with furigana, badges, sections in priority order, value "expression reading" | Pass | LookupPopupUITests checkEntryAndClose (portrait + landscape: value "元気 げんき", "healthy", "energetic", "1,234", "Popup Frequency", "Clip Test Words", no useForCard); LookupPageTests (section order, summary, furigana) |
| AC-2 Theme colours, light and dark | Unverified (dark) | `thePageUsesThePaletteColours`; the palette is resolved from Theme in the environment. CI can't switch to dark, and I didn't look at the screenshots |
| AC-3 JS off, non-persistent store, CSP inline styles only, delegate allows only about:blank | Blocked (verify-only) | CSP string: `thePageBlocksEverythingButInlineStyles` (green). Config + delegate have no run evidence yet: new LookupWebViewTests (3 tests) decides it |
| AC-4 "No entries for <text>", "No dictionaries yet" + pointer | Pass | testAWordWithNoEntryShowsNoEntriesFor, testAnEmptyStoreShowsNoDictionariesYet (CI 46155569943) |
| AC-5 default sizes and places, in one place; bars and overlay above | Pass | `LookupPopupPlacement.defaultFrame` is the only rule (3 unit tests). Landscape popup is a `videoScreen` overlay before the centre overlay, badge and bar overlays, so all of them draw above it; both default-frame UI tests green, including play/pause hittable |
| AC-6 `-uiTestingLookup`, documented; UI tests in both orientations; frames within 1 pt; DESIGN.md | Pass | 6/6 LookupPopupUITests green in 46155569943; CLAUDE.md and DESIGN.md "Dictionary popup" updated |

### Findings
Could fix
Where: ios/ClipDeckUITests/LookupPopupUITests.swift:120-127
Problem: the portrait test checks the frame against the area the app reports, and only that the area is inside the window, so "bottom = safe-area bottom − 16" rests on the portrait layout being the safe area (it is today: only landscape calls `ignoresSafeArea`).
Proof: Read it, PlayerView.swift:203-235, :388
Trigger: a later `ignoresSafeArea` on the portrait layout would still pass.
Fix: also assert `area.maxY < window.maxY` on a device with a home indicator.

Could fix
Where: ios/ClipDeck/Features/Player/PlayerView.swift:906-912
Problem: the Debug lookup Task writes `lookup` after it resolves, so ✕ tapped while "Looking up" is undone. Debug-only; T-030a replaces this path.
Proof: Read it.
Fix: none needed now; T-030a should cancel the task on close.

Notes (no finding):
- Landscape "16 pt in" is measured from the safe-area-inset column edge (62 pt trailing inset, or the 32 pt handle clearance with the panel open). This is the only reading where "16 pt in" and "inside the safe area" can both hold. DESIGN.md says the same.
- Network/script: glossary text can never become markup (everything is escaped, only allow-listed tags, `style` is the only attribute and no value can hold `url(`), and the CSP is `default-src 'none'`. The page has no links, so nothing can trigger a navigation.
- The label hook ("Dictionary area …") sits under `#if DEBUG` and `LaunchFlags.isUITesting`. Release and normal launches say "Dictionary".
- Fixture: `popup-frequency` is imported only when `-uiTestingLookup` is passed. Unit tests load zips by name, and `make-test-media.sh` only copies them. Rebuilding with `python -I scripts/make-dictionary-fixtures.py` leaves `git status` clean (every zip byte-identical). DictionaryManagerUITests 6/6 green.

```text
VERDICT: Blocked
NEEDED: verify-only pass — ClipDeckTests/LookupWebViewTests (javaScriptIsOffAndTheStoreKeepsNothing, aScriptInThePageNeverRuns, onlyTheInlineLoadIsAllowed)
SPEC: AC-1, AC-4, AC-5, AC-6 met; AC-2 met except dark (unverified); AC-3 waits for LookupWebViewTests
CHECKS_RUN: CI 46155569943 (read by the orchestrator: 453/453); fixture rebuild locally → byte-identical. Not run here: test-ios.sh (no Mac); the revert-to-fail check of the new test (can't compile)
UNVERIFIED: dark-mode colours, real JMdict entries, airplane mode
REVIEWED_AT: ad8c444 (+ uncommitted ios/ClipDeckTests/LookupWebViewTests.swift)
```
- CI: verify-only run 46159011178 (33f28f4, only_testing ClipDeckTests/LookupWebViewTests): green.

### Round 1 addendum · orchestrator
- The verify run 46159011178 is green: the tester's three LookupWebViewTests pass (JavaScript off, a store that keeps nothing, a script in the page never runs, only about:blank allowed). That was the only missing evidence, and the report has no Must or Should fix, so the verdict is Pass.
- Ponytail review (net product lines over 150): Ship. Nice to have, moved to T-030a: `makeEngine()` re-reads the bundled deconjugation rules on every lookup, so cache the engine when taps start doing lookups. Comments are 8%, so no comment pass.
- Could fix moved to T-030a: cancel the lookup Task when ✕ closes the popup (today a slow Debug `-uiTestingLookup` lookup can reopen it).
- CI: landing run 46168146519 (ca55339, scope=all: loop branch + T-028 + T-029a): every shard and the IPA green.
