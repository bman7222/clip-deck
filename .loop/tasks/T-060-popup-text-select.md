---
id: T-060
title: Select and copy the dictionary popup's text; holding empty space still moves it
lane: frontend
depends_on: []
status: done
round: 3
base_sha: 679c84e
issue:
spec:
model: sonnet
---

## Select and copy the dictionary popup's text; holding empty space still moves it

### What are we building?
Today nothing in the dictionary popup can be selected: a long press anywhere on the definition lifts the popup to move it. After this task a long press on the popup's text selects it with the normal iOS handles and menu (Copy, Look Up, and so on), so a definition can be copied and pasted. Holding anything that is not text (the margins, the gaps between entries and sections, the empty space beside a short line such as the headword, the empty part of the top row, the "Hold to move" footer) still lifts and moves the popup as today. The same holds in the Make a Card editor's popup.

### Why?
Brent wants to copy definitions into cards, notes and other apps. Today the move gesture claims every long press, so the text can't be copied at all.

### Done when
- AC-1 In the player (portrait and landscape) and in Make a Card, a 1 s press on a definition word selects it, shows the selection handles, and opens the edit menu with Copy. The popup does not lift: `lookup.popup.moveCount` stays 0 and the frame is unchanged. Dragging a handle extends the selection without moving the popup.
- AC-2 Copy works end to end. In Make a Card, select a word in the popup, tap Copy, then paste into a card field (for example `card.field.notes`). The field now contains the copied word (for 元気, the fixture gloss "healthy").
- AC-3 A hold of 0.3 s or more on non-text space lifts and moves the popup exactly as today: the anticipation cue, the held look, 1:1 follow, and drop-on-close. This covers the empty space right of the headword, the body margins and gaps, the empty part of the top row between the handle and the buttons, and the hint. A hold on ✕ or Use for a card never lifts it. The edges still resize, the handle still moves, and a quick swipe still scrolls with no cue.
- AC-4 Any selection is cleared when the popup lifts, so no edit menu floats over a moving popup. A hold on empty space never leaves a selection behind.
- AC-5 The page itself still runs no script. `allowsContentJavaScript` stays false, the CSP and the navigation rule are unchanged, and the existing `LookupWebViewTests` pass. The only script is the app's own fixed text-hit test, run in an isolated content world with no message handler. New unit tests: it answers true on a text point, false on a blank point and false outside the web view, and a `<script>` in the page still never runs.
- AC-6 The "Hold to move" hint reads as Brent chose (Q1). Copying follows Q2. VoiceOver is unchanged: the same popup label, value and handle actions, and the web text is still read. docs/DESIGN.md "Dictionary popup" (the Offline and Edges and body bullets) and docs/ARCHITECTURE.md (the `LookupWebView` line) describe the new rule.

### How to check
- Before pushing, scan the changed Swift files for lines with an odd number of `"`.
- CI: `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/LookupPopupTextSelectUITests ClipDeckUITests/LookupInEditorUITests ClipDeckUITests/LookupPopupHintUITests ClipDeckUITests/LookupPopupEdgesUITests ClipDeckUITests/LookupPopupMoveResizeUITests ClipDeckUITests/LookupPopupUITests ClipDeckUITests/LookupPopupTopBarUITests ClipDeckUITests/LookupUseForCardUITests"`. When it is green for the pushed headSha, run one `-f scope=all` (the new class lands in shard 4).
- Evidence: an attached screenshot of the popup with a selection and the edit menu, in portrait and landscape.
- Brent, on the iPhone: select and copy, paste into another app, hold the margins and gaps to move, and try VoiceOver's double-tap-and-hold on a word.

### Agent notes
- Depends on: none. Brent: Opus plans, Sonnet builds.
- Why it can't select today: `LookupPage.css` sets `-webkit-user-select:none;-webkit-touch-callout:none` on `body` (T-041 did this "so the press is free"). `LookupPopupView.holdable` adds `mover.hold`, a `DragGesture(minimumDistance: 0)` from `LookupPopupLayer.holdGesture`, simultaneously over the whole web view, and it lifts at 0.3 s. That is before WebKit's own long press selects anything (about 0.5 s).
- How to tell text from empty space: with JavaScript off for content, no public native API reports what sits under a point. `WKContentView`'s UITextInput is private and unreliable, so don't use it. Instead, at a body touch-down, run one fixed script with `evaluateJavaScript(_:in: nil, contentWorld: .defaultClient)`. The point is converted into the web view's own coordinates (`convert(_:from: nil)`, since the layer's gestures are `.global`; zoom is 1). Only the two numbers are put into the script, never page text. The script returns true when the point lies within 4 pt of a client rect of a selectable, non-blank text node (`caretRangeFromPoint`, then `Range.getClientRects` on that node). It also returns true within 24 pt of either end of a live, non-collapsed selection, so pressing a selection handle never lifts the popup. A failed call or a point outside the web view counts as not text (today's behaviour). On lift, the same world runs `getSelection().removeAllRanges()`.
- Security trade-off: page JS stays off, so sanitised dictionary HTML still can't run anything. The isolated world shares only the DOM. There is no `WKScriptMessageHandler`, so the page has no path back to native code. Isolated-world scripts aren't bound by the page CSP. The cost is one constant app-owned script. Turning content JS on (even behind a CSP `script-src`) was rejected. If CI shows a client-world script can't run with content JS off, stop and report Blocked. Don't loosen the page rule.
- Gesture: a body touch stays "not yet lifted" until both 0.3 s have passed and the probe has answered "not text". An answer of "text" makes the touch phase nil, the same path a scroll takes today, so no cue and no lift. Keep the single-GestureState design (see the `holdGesture` doc comment and its CI history). Feed the answer in through `@State`, keyed by the touch's `began`, like `holdClock`. Add the same hold under the top row's empty space as a background beneath the buttons and beneath the 16 pt top resize zone.
- CSS: drop both `body` properties. Consider 16 px side padding so no text sits under the 16 pt edge zones (edges win there). Give the selection the accent tint (`tintColor`).
- Images: `GlossaryHTML` drops `img` and the CSP blocks images, so there are none. Nothing to keep.
- Tests: add a new class `LookupPopupTextSelectUITests`, using `-uiTestingLookup 元気 -uiTestingDictionary` as `LookupPopupHintUITests` does. Find the gloss with `app.webViews.staticTexts` CONTAINS "healthy" and look for the menu item by label "Copy", as `LookupModeTesterUITests` does. Put AC-2 in `LookupInEditorUITests`, which uses its private helpers. Three existing body holds press the popup's centre, which may now be text. Move them to a blank point (right of the headword) or the hint: `LookupPopupHintUITests.testHoldingTheBodyLiftsThePopup` and `LookupPopupEdgesUITests.testHoldingTheBodyMovesThePopupWithTheIndicator` / `testADragWithoutAHoldDoesNotMoveThePopup`.
- Design: invoke (don't just read) `gestures`, `apple-design`, `emil-design-eng`, `/impeccable`, and the others in `~/.claude/skills/dev-loop/references/frontend-design.md`. Follow docs/DESIGN.md. Name each skill used in the Implementation notes.
- Code: `Features/Lookup/LookupPopup.swift` (view, `LookupWebView`), `LookupPopupLayer.swift` (`holdGesture`, `phase(of:)`), `LookupPage.swift` (css). Make a Card uses the same layer (`CardEditorView.swift` `lookupPopupLayer`), so it changes with it.
- No Claude attribution in commits or PRs.

### Out of scope
- A Clip Deck lookup of text selected inside the popup, or an extra menu item for it (Q3).
- Making the native message states ("No entries for …") selectable.
- New VoiceOver actions. Changes to moving, resizing, placement or the reset button.

### Open questions (answered by Brent 2026-12-07)
- Q1 The hint wording, now that holding text selects it. A "Hold empty space to move" (recommended). B Keep "Hold to move". C "Hold a blank spot to move".
- Q2 Furigana when copying. A Copy the word without its reading (元気). The reading can't be selected, so holding it moves the popup (recommended). B Copy the reading too, as WebKit joins it.
- Q3 Selecting text in the popup: A The system menu only: Copy, Look Up, Translate, Share (recommended). B Also add a "Look up" item that searches Clip Deck's dictionaries, in a later task.
- Answers: Q1 A, the hint reads "Hold empty space to move". Q2 A, copies leave out the reading (元気). Q3 A, the system menu only (Copy, Look Up, Translate, Share); no Clip Deck look-up item.

## Implementation notes (round 1) · sonnet
_by loop-frontend · 2026-12-07 10:00_
- Changed: the popup's body hold now asks the web view whether the touch is on text. New `LookupTextProbe` (Features/Lookup) runs one fixed script with `evaluateJavaScript(_:in: nil, contentWorld: .defaultClient)`: true within 4 pt of selectable text (`caretRangeFromPoint` plus the text node's client rects) or within 24 pt of an end of a live selection; a failed call, no web view or a point outside the web view is false. `LookupPopupLayer` owns the probe (`@State`), runs it from a second `.task(id: live?.began)` and keeps the answer in `probed`, keyed by `began`. `phase(of:)` now returns `nil` for text (no cue, no lift), `.anticipating` until the answer arrives, and `.lifted` at 0.3 s on "not text". `holdGesture` no longer promotes to `.lifted` itself and only turns a stray into a scroll before 0.3 s. Lifting calls `getSelection().removeAllRanges()` in the same world (`onChange(of: isMoving)`). `LookupPopupView` adds the hold gesture as a background under the top row (behind the top edge zone and the buttons). CSS: both `body` user-select/touch-callout properties dropped, side padding 12 to 16 px, `rt` not selectable (copy is 元気, Q2 A). Web view `tintColor` = accent. Hint reads "Hold empty space to move" (Q1 A). No system menu changes (Q3 A).
- Security: `allowsContentJavaScript` stays false, CSP and navigation rule untouched, no `WKScriptMessageHandler`. The script is a constant with two numbers put in. Not run here: if a client-world script can't run with content JS off, CI's `LookupWebViewTests.theProbeTells...` fails; then this is Blocked, don't loosen the page. Apple documents `allowsContentJavaScript` as not affecting the app's own `evaluateJavaScript`.
- Files: ios/ClipDeck/Features/Lookup/LookupTextProbe.swift (new), LookupPopup.swift, LookupPopupLayer.swift, LookupPage.swift; tests ios/ClipDeckTests/LookupWebViewTests.swift (+2 tests, `hosted` takes a probe), ios/ClipDeckUITests/LookupPopupTextSelectUITests.swift (new, 4 tests), LookupInEditorUITests.swift (+`testCopyingADefinitionWordPastesIntoANotesField`), LookupPopupHintUITests.swift (hint text; the body-hold test now holds the hint); docs/DESIGN.md, docs/ARCHITECTURE.md.
- Edges tests left as is: `LookupPopupEdgesUITests` launches without `-uiTestingDictionary`, so its body is the native "No dictionaries yet" message with no web view; the probe answers "not text" and the holds still lift.
- Skills used: ponytail, andrej-karpathy-skills:karpathy-build-and-explain, write-swift, gestures, apple-design, emil-design-eng, impeccable (read for rules; no new visuals, only the hint wording and selection tint).
- Checked: scanned all changed Swift files for odd `"` lines (only the multi-line string delimiters). Nothing compiles or runs here.
- Tester, look at: (1) a text hold of 1 s selects with the menu and `moveCount` stays 0, (2) the hint, margins and headword-side blank still lift, (3) a selection is gone after a lift, (4) quick swipe over text still scrolls with no cue, (5) selection handles drag without moving the popup, (6) the test page in `theProbeTellsTextFromBlank...`, which depends on "Hello" at 20 px being under the 10,10 point.
- Gotchas / risks: the cue shows for a few ms until the probe answers on a text touch; a probe that never answers would leave the cue on (evaluateJavaScript always replies or errors). `caretRangeFromPoint` on a point over furigana may return the nearby base text; if CI shows a reading hold selecting 元気, tighten the 4 pt slack. A touch that strays 10 pt only before 0.3 s is a scroll, as before; after 0.3 s and before the answer it is not.

### CI (round 1)
Run 47849741989, scope tests, only_testing: ClipDeckTests + the 8 Lookup popup UI classes (TextSelect, InEditor, Hint, Edges, MoveResize, Popup, TopBar, UseForCard). Pending.
CI run 47849741989 result: failure. Unit tests all pass (both probe tests, aScriptInThePageNeverRuns). Copy and paste into Notes, portrait select, and the hold right of the headword pass. Three UI tests fail.

## Fix round 2
Out of CI run 47849741989 (orchestrator diagnosis from the xcresult trees):
1. **Product: a still hold on the hint closes the popup.** testHoldingTheBodyLiftsThePopup and testLiftingDropsTheSelection: after the hint hold the popup is gone (no `lookup.popup*` in the tree). Portrait geometry from the passing hint tree: area (0,116,402,724), so the close circle's centre is (201, 792) and it arms within 48 pt. The hint is at (113.3,792.7,176.5,14.7) with its centre at (201.5, 800), 8 pt from the circle's centre. A lift there arms at once, and letting go without moving closes the popup. The hint now tells users to hold there, so this is a real bug and not only a test problem. Fix: the close target arms (`isArmed` and the release check near LookupPopupLayer.swift:136/197) only once the finger has moved at least `holdSlop` from its touch-down during this move. A still hold-and-release never closes. Add a unit test if the arming rule moves into PopupGeometry, or cover it with the existing hint UI test, which holds the hint.
2. **Test: landscape select pressed off-screen text.** testHoldingADefinitionWordSelectsItInLandscape: in landscape the web view is (496,64,300,115.7), and the "healthy" gloss is at y 203, scrolled below the web view's visible bottom (179.7), under the hint. Scroll the gloss into the web view's visible frame before pressing (for example, a slow swipe up on the web view until gloss.frame.maxY <= web.frame.maxY, a few tries at most), or assert that it is visible first.

## Implementation notes (round 2) · sonnet
_by loop-frontend · 2026-12-07_
- Finding 1 (product): new pure `PopupGeometry.armsDismissTarget(from:to:minTravel:in:clearance:)`: over the circle AND travelled at least `minTravel` from touch-down. `LookupPopupLayer.isArmed` and `finish` use it with `holdSlop` (10 pt), so the arming display and the release check stay one rule. A still hold on the hint never arms or closes. Handle and body drags to the circle travel far, so they still arm; the only UI test that checks the target (`LookupPopupMoveResizeUITests`, dismissTarget) drags from the handle. New unit test `aStillHoldOnTheDismissTargetNeverArmsIt` (PopupGeometryTests).
- Finding 2 (test): `selectGloss` now swipes the web view up slowly (up to 4 tries) until `gloss.frame.maxY <= web.frame.maxY`, then asserts it is in view.
- Skills used: ponytail, andrej-karpathy-skills:karpathy-build-and-explain, gestures (arming needs real travel, not just location).
- Not run: nothing compiles here; read the Swift for balanced quotes and types.
- Tester: hint hold stays open and lifts; drag from the handle onto the circle still closes.

### CI (round 2)
Run 47858998032, scope tests, only_testing: ClipDeckTests + LookupPopupTextSelectUITests, LookupPopupHintUITests, LookupPopupMoveResizeUITests, LookupPopupEdgesUITests. Attempt 1 cancelled (no macOS runner, GitHub capacity); attempt 2 success.

## Test report (round 2)
_by loop-tester · 2026-12-07 12:40_

Reviewed `git diff 679c84e` at bb88fa5 (round 2 delta: `PopupGeometry.armsDismissTarget`, its use in `LookupPopupLayer.isArmed`/`finish`, the `selectGloss` scroll). Evidence: CI 47858998032 attempt 2 (582/582 Success in the xcresult, scope ClipDeckTests + TextSelect, Hint, MoveResize, Edges) and CI 47849741989 for the classes not re-run (InEditor, Popup, TopBar, UseForCard; the round 2 delta doesn't touch their paths). Screenshots read: popup-selection-portrait (handles, accent tint, Copy / Look Up / Translate menu over "healthy"), popup-selection-landscape (rotated and cropped as Learned says; its tree shows MenuItem Copy, moveCount 0, popup at the default 496,16,300,200, gloss scrolled to y 123 inside the web view).

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 In the player (portrait and landscape) and in Make a Card, a 1 s press on a definition word selects it, shows the selection handles, and opens the edit menu with Copy. The popup does not lift: `lookup.popup.moveCount` stays 0 and the frame is unchanged. Dragging a handle extends the selection without moving the popup. | Partly: select part Pass; handle drag pending | testHoldingADefinitionWordSelectsItInPortrait/InLandscape pass (47858998032; Copy, moveCount 0, frame within 1.5 pt); popup-selection-portrait screenshot shows both handles; Make a Card: testCopyingADefinitionWordPastesIntoANotesField (47849741989, Copy + moveCount 0). Handle drag: no test existed; added `testDraggingASelectionHandleDoesNotMoveThePopup` (not run yet). |
| AC-2 Copy works end to end. In Make a Card, select a word in the popup, tap Copy, then paste into a card field (for example `card.field.notes`). The field now contains the copied word (for 元気, the fixture gloss "healthy"). | Pass | LookupInEditorUITests/testCopyingADefinitionWordPastesIntoANotesField, CI 47849741989 |
| AC-3 A hold of 0.3 s or more on non-text space lifts and moves the popup exactly as today: the anticipation cue, the held look, 1:1 follow, and drop-on-close. This covers the empty space right of the headword, the body margins and gaps, the empty part of the top row between the handle and the buttons, and the hint. A hold on ✕ or Use for a card never lifts it. The edges still resize, the handle still moves, and a quick swipe still scrolls with no cue. | Partly: pending for top row and ✕ / Use for a card | Pass (47858998032): right of the headword (testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup), the hint (testHoldingTheBodyLiftsThePopup), the held look and 1:1 follow (Edges testHoldingTheBodyMovesThePopupWithTheIndicator), edges resize (testHoldingAnEdgeResizesAndDoesNotMove), drop-on-close (four MoveResize close-target tests), a drag without a hold doesn't move (testADragWithoutAHoldDoesNotMoveThePopup), a slow swipe scrolls the gloss into view with moveCount 0 (landscape select test). Top row (new `holdArea`) and ✕ / Use for a card holds had no running evidence: added `testHoldingTheTopRowLiftsButItsButtonsNeverDo`. |
| AC-4 Any selection is cleared when the popup lifts, so no edit menu floats over a moving popup. A hold on empty space never leaves a selection behind. | Partly: first half Pass, second pending | testLiftingDropsTheSelection pass (47858998032). The second half was unchecked: the right-of-headword hold (0.8 s, inside the web view, where WebKit's own ~0.5 s long press also runs) never looked for a menu afterwards. Tightened it to assert no Copy after the lift; also `testHoldingTheReadingLiftsThePopup` checks no selection. |
| AC-5 The page itself still runs no script. `allowsContentJavaScript` stays false, the CSP and the navigation rule are unchanged, and the existing `LookupWebViewTests` pass. The only script is the app's own fixed text-hit test, run in an isolated content world with no message handler. New unit tests: it answers true on a text point, false on a blank point and false outside the web view, and a `<script>` in the page still never runs. | Pass | LookupPopup.swift:351 `allowsContentJavaScript = false`; CSP LookupPage.swift:18 and the navigation delegate untouched by the diff; no `WKScriptMessageHandler`/`userContentController` anywhere in ios/ClipDeck (grep); both `evaluateJavaScript` calls use `.defaultClient` (LookupTextProbe.swift:47,53) with only two Doubles interpolated. CI 47858998032: javaScriptIsOffAndTheStoreKeepsNothing, aScriptInThePageNeverRuns, scriptsAndEventHandlersAreInert, theProbeTellsTextFromBlankAndOutsideWithoutRunningThePage (also asserts the page's `<script>` didn't change the title), theProbeCountsTheEndsOfASelectionAsText all Success. |
| AC-6 The "Hold to move" hint reads as Brent chose (Q1). Copying follows Q2. VoiceOver is unchanged: the same popup label, value and handle actions, and the web text is still read. docs/DESIGN.md "Dictionary popup" (the Offline and Edges and body bullets) and docs/ARCHITECTURE.md (the `LookupWebView` line) describe the new rule. | Partly: Q1 and docs Pass; Q2 pending; VoiceOver Unverified | Q1: checkHint asserts the label equals "Hold empty space to move" (both hint tests pass, 47858998032). Q2: `rt{-webkit-user-select:none}` (LookupPage.swift) is the only mechanism and had no running evidence; added `testHoldingTheReadingLiftsThePopup` (DESIGN.md says a hold on the reading moves the popup). VoiceOver: label/value/actions code unchanged in the diff and the web text is in the tree; a real VoiceOver check is Brent's. Docs: both bullets and the ARCHITECTURE line updated (read). |

Revert check: not possible here (no Swift compiler). The round 1 run serves for the round 2 fix: testHoldingTheBodyLiftsThePopup and testLiftingDropsTheSelection failed in 47849741989 without `armsDismissTarget` and pass in 47858998032 with it.

### Findings
Could fix
Where: ios/ClipDeck/Features/Lookup/LookupPopupLayer.swift:136 (`isArmed`), :198 (`finish`); PopupGeometry.swift:77
Problem: in portrait the hint's centre is 8 pt from the close circle's centre (geometry from the round 1 tree), and the circle arms within 48 pt. A hint hold now survives a still release, but a short nudge (10 to about 50 pt, e.g. moving the popup up a little) arms the circle and a release closes the popup. The hint now tells users to hold right there.
Proof: Traced it: start (201.5, 800), move up 20 pt to (201.5, 780): travel 20 >= 10 and 12 pt from the centre (201, 792) <= 48, so `armsDismissTarget` is true. The red circle and "Release to close" do warn first.
Trigger: hold "Hold empty space to move" in the default portrait place and drag up 20 to 40 pt, let go.
Fix: arm only after the finger has been outside the arming radius once during this move (a touch that starts inside must leave and come back), or move the circle away from the hint. Brent's call; worth trying on the iPhone.

Could fix
Where: ios/ClipDeck/Features/Lookup/LookupPopupLayer.swift:120 (`phase(of:)`)
Problem: every touch on text shows the anticipation cue (shrink, accent border) until the probe answers, a few ms, then drops it. Noted by the builder; not visible in CI. Brent may see a flicker on text holds and swipes.
Proof: Read it.
Fix: none needed unless Brent sees it; then start the cue only after the answer.

```text
VERDICT: Blocked
NEEDED: verify-only pass. Run ClipDeckUITests/LookupPopupTextSelectUITests (one class) on the commit with the tightened tests. Deciding tests: testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup (AC-4 no selection left), testHoldingTheReadingLiftsThePopup (Q2 / AC-3), testHoldingTheTopRowLiftsButItsButtonsNeverDo (AC-3 top row, ✕, Use for a card), testDraggingASelectionHandleDoesNotMoveThePopup (AC-1 handle; also read its "popup-selection-handle-dragged" screenshot for the extended selection).
SPEC: AC-2, AC-5 met; AC-1, AC-3, AC-4, AC-6 partly (pending the tests above; VoiceOver is Brent's)
CHECKS_RUN: CI 47858998032 attempt 2 (xcresult 582/582 Success, read locally); CI 47849741989 for InEditor/Popup/TopBar/UseForCard (from the orchestrator's evidence); odd-quote scan of the changed test file (clean). No local Swift build or test (Windows).
UNVERIFIED: real iPhone: select and copy into another app, holds on margins and gaps, VoiceOver double-tap-and-hold on a word, the cue flicker on text, the hint-nudge close above.
REVIEWED_AT: bb88fa5 (plus uncommitted test edits in ios/ClipDeckUITests/LookupPopupTextSelectUITests.swift)
```

### Round 2 addendum
_by loop-tester · 2026-12-07 23:20_

Verify-only run 47881800808 attempt 2 (attempt 1 had no macOS runner), on c64b6a3, only_testing LookupPopupTextSelectUITests. I read the xcresult myself: 7 of 7 Success, 0 TestIssues.
- testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup (tightened): lifts and leaves no Copy menu. AC-4 second half: Pass.
- testHoldingTheReadingLiftsThePopup: a hold on げんき lifts and selects nothing. Q2 A and the reading part of AC-3: Pass.
- testHoldingTheTopRowLiftsButItsButtonsNeverDo: the top row's empty space lifts; ✕ and Use for a card, held 0.8 s then dragged off, never lift or move the popup. AC-3: Pass.
- testDraggingASelectionHandleDoesNotMoveThePopup: moveCount 0 and the frame is unchanged after a press-and-drag from the end handle. "Without moving the popup": Pass. "Extends the selection": the screenshot `popup-selection-handle-dragged` still shows only "healthy" selected, with the menu back. The drag ended about 15 pt from where it started, on the same line once WebKit's handle offset is counted, so this is inconclusive. It is not evidence of a bug, but it doesn't prove the selection extends either. This part is Unverified (Brent on the iPhone).

Final criteria: AC-1 Pass (except handle extension: Unverified), AC-2 Pass, AC-3 Pass, AC-4 Pass, AC-5 Pass, AC-6 Pass (VoiceOver: Unverified). Both Could fix findings above stay open (not blocking).

```text
VERDICT: Pass
SPEC: AC-1..AC-6 met; AC-1 handle-drag extension and AC-6 VoiceOver unverified (device)
CHECKS_RUN: CI 47858998032 attempt 2 (582/582); CI 47881800808 attempt 2 (LookupPopupTextSelectUITests 7/7, 0 issues); CI 47849741989 (InEditor, Popup, TopBar, UseForCard)
UNVERIFIED: on the iPhone: dragging a selection handle extends the selection; VoiceOver double-tap-and-hold on a word; copy into another app; holds on margins and gaps; the cue flicker on text holds; the hint nudge arming the close circle (Could fix)
REVIEWED_AT: c64b6a3
```

## Fix round 3
Out of the PR #79 landing run, CI 47955510590 (shards 1–3 and ipa green; shard 4 failed):
1. **Product, intermittent: a blank-space hold can leave a word selected with its Copy menu.** `testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup` failed at line 86 ("A hold on blank space leaves no selection behind"). It passed in 47881800808, so it depends on timing. Likely cause: `LookupPopupLayer.swift:112` clears the selection only when the lift starts (0.3 s), but WebKit's own long press (about 0.5 s) still runs inside the web view and selects a word after that clear. Fix: no stray selection or menu survives a move. At least, clear on both edges of `isMoving` (lift and release). Better, if it can be done reliably, also stop WebKit's long press from selecting while the popup is lifted, so no menu flashes during the drag. Don't break text holds: those never lift.
2. Unrelated (T-057's test, untouched code): `TouchAreaSettingsUITests.testSliderMovesTheReadoutAndResetRestoresTheDefault` line 33, "slider stayed at 96 pt". Treated as a flake and rerun in the next full run. No change needed unless it fails again.

## Implementation notes (round 3) · sonnet
_by loop-frontend · 2026-12-07_
- Finding 1: `LookupPopupLayer` now clears the selection on both edges of `isMoving` (lift and drop), not only the lift. WebKit's own long press (about 0.5 s) can select a word after the 0.3 s lift while the finger is still down; the drop clears it, so no selection or Copy menu outlives a move. One line changed (LookupPopupLayer.swift:111-112).
- Not done: stopping WebKit's long press while lifted (the "better" option). Disabling the web view's interaction or its private recognizers mid-touch can cancel the touch that moves the popup, and nothing here compiles to prove it doesn't. A menu may still flash during a drag, then goes on drop. Brent to judge on the iPhone.
- Finding 2: flake, left alone.
- Skills used: ponytail, andrej-karpathy-skills:karpathy-build-and-explain, gestures (read for the touch-cancel risk).
- Not run: nothing compiles here. Tester: testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup, a few repeats.

### Round 3 test report
_by loop-tester · 2026-12-07 23:21_

Reviewed `git diff c64b6a3 2e4321f`. The only product change is LookupPopupLayer.swift:111-112: `.onChange(of: isMoving) { textProbe.clearSelection() }`, which now clears on both the lift and the drop.

**Is it correct and safe for text holds?** Yes (Traced it).
- `isMoving` is `move == .lifted`, and `move` only comes from a `.move` drag, that is, the handle or a body hold.
- A hold on text never gets to `.lifted`. `phase(of:)` returns `.anticipating` until the probe answers for that `began`, even when the answer comes after 0.3 s. It returns nil once the answer is "text". So `isMoving` never changes on a text hold, and neither clear runs.
- A selection-handle drag starts within 24 pt of the selection's end, so the probe answers "text" and nothing is cleared. testDraggingASelectionHandleDoesNotMoveThePopup and both select tests pass.
- Scrolls (nil phase) and resizes (`.resize`, not a move) never change `isMoving`.
- Order of the drop clear: on touch-up, WebKit handles its own long-press end during touch dispatch. SwiftUI's `onChange` runs on the next update, and `clearSelection` then starts a Task. The `removeAllRanges` call therefore reaches the web process after WebKit's selection messages on the same ordered channel. The selection change also takes down the edit menu.
- A drop on the close circle clears a web view that is being closed. The Task holds it only briefly, which is harmless.
- `onChange` doesn't fire on appear.

**Evidence:** CI 47963524130 on 2e4321f (headSha checked; every job success after the shard 3 rerun). I read the shard 4 xcresult myself: 71/71 Success. That includes testHoldingBlankSpaceRightOfTheHeadwordLiftsThePopup (the line-86 check), testLiftingDropsTheSelection, testHoldingTheReadingLiftsThePopup, testHoldingTheTopRowLiftsButItsButtonsNeverDo, testDraggingASelectionHandleDoesNotMoveThePopup, both select tests, testCopyingADefinitionWordPastesIntoANotesField, testHoldingTheBodyLiftsThePopup, and TouchAreaSettingsUITests/testSliderMovesTheReadoutAndResetRestoresTheDefault. Caveat: the failure was intermittent (pass in 47881800808, fail in 47955510590), so one green run is weak alone. The ordering above is why I accept it. If more certainty is wanted, run the class with `-test-iterations 5`.

**Shard 3 failure (LookupModeUITests.testHoldingAWordThenDraggingAHandleUpdatesThePopupLandscape): not related to T-060.**
- The test presses and drags in the subtitle line's `SelectableText` (a UITextView) in the landscape side panel's cue list (LookupModeUITests.swift:265-300).
- The popup sits in the video column, whose area ends above the line (T-039). None of the test's touches land on the popup, so its hold gesture, probe and `clearSelection` never run, and `isMoving` never changes.
- `clearSelection` only runs `removeAllRanges` inside the popup's web view DOM and never touches a UIKit responder.
- It is the same symptom as T-050's CI 46407820422, from before T-060 existed. It passed in 47955510590 (T-060 minus this one line) and on the shard 3 rerun. Treat it as the known flake. I didn't read that shard's xcresult.

### Findings
Could fix
Where: ios/ClipDeck/Features/Lookup/LookupPopupLayer.swift:112
Problem: a blank-space hold kept past about 0.5 s lets WebKit's own long press select a word after the lift. That word can stay highlighted under the finger while the popup is dragged; it is cleared on the drop. The finger stays still relative to the web view while the popup follows it, so the selection shouldn't grow. iOS shows the edit menu on touch-up, so no menu should show mid-drag. This is the "better" option the builder skipped.
Proof: Read it. CI can't see mid-drag frames.
Fix: only if Brent sees it on the iPhone.

The two earlier Could fix findings (a small nudge from the hint arms the close circle; the cue flickers for a few ms on text) are still open.

```text
VERDICT: Pass
SPEC: AC-1..AC-6 met; AC-1 handle-drag extension and AC-6 VoiceOver unverified (device)
CHECKS_RUN: CI 47963524130 on 2e4321f (scope all; all jobs green after the shard 3 rerun; shard 4 xcresult read, 71/71); earlier 47858998032, 47881800808
UNVERIFIED: on the iPhone: dragging a selection handle extends the selection; VoiceOver double-tap-and-hold on a word; copy into another app; a long blank hold then drag (word highlight under the finger until the drop); the hint nudge arming the close circle; the cue flicker on text
REVIEWED_AT: 2e4321f
```
