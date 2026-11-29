---
id: T-030a
title: "Lookup Mode in the player: tap or hold a word"
lane: frontend
depends_on: [T-021, T-029b]
status: done
round: 3
base_sha: 47760ca
issue: 36
spec: .loop/specs/player-lookup-timeline.md
model:
---

## Turn on Lookup Mode, then tap or hold a word in the subtitle to look it up

### What are we building?
Today the subtitle line can only be selected for Copy and the iOS Look Up. After this task a Lookup Mode button (📄🔍) next to every Make a Card turns on Yomitan-style lookups. A single tap on a word finds it, highlights it, pauses the video and opens the popup. Press and hold selects text you can widen or narrow, and the popup follows the selection. ✕ resumes playback only if the lookup paused it, and playing again closes the popup.

### Why?
This is the core mining loop: pause on a line, read the word, keep watching.

### Done when
- AC-1 The toggle `player.lookupMode` (`doc.text.magnifyingglass` in `DeckIconButtonStyle`: idle when off, aqua when on; label "Lookup Mode", value "On"/"Off") sits immediately left of all three Make a Card buttons: portrait, the landscape bar and the side panel, at T-021's markers. All three share one state, remembered across launches. `-uiTesting` launches clear it unless `-uiTestingKeepLookupMode` is passed.
- AC-2 `SelectableText` gets a coordinator, and stops resetting `attributedText` unless the text or the style changed, so a selection survives re-renders. With Lookup Mode off, the line behaves exactly as today.
- AC-3 With Lookup Mode on, a single tap on the line (which waits for the double-tap to fail):
  1. finds the character index;
  2. scans with the engine (T-027);
  3. highlights the matched range on the line, with a `Theme.accent` background at about 35 %;
  4. pauses, remembering that the lookup paused it;
  5. opens the popup, or replaces its content.
  A tap that finds nothing shows the "No entries" popup. A tap elsewhere on the video still shows or hides the overlay and controls.
- AC-4 Press and hold brings up the normal iOS selection handles. Each selection change runs an exact lookup of the selected text, updates the popup, and pauses if the video is playing. Copy and Look Up stay in the edit menu.
- AC-5 Closing: ✕ closes the popup, clears the highlight, and resumes only if the lookup paused the video. Playback the user starts (the centre or bar play button, or releasing the scrubber) also closes the popup. The recording playback (`playSegment` while `miningRange != nil`) doesn't. The highlight also clears when the line changes.
- AC-6 Tests:
  - unit: the "paused by lookup" rules, kept in a small state type;
  - UI, both orientations, with `-uiTestingDictionary` and Lookup Mode on: a tap on 元気 in 元気ですか opens the popup with the value "元気 げんき" and `player.playPause` reads "Paused"; a tap on こんにちは replaces the content; ✕ resumes ("Playing") when the video was playing, and leaves it paused when it was paused before; play closes the popup; press and hold, then dragging a selection handle, updates the popup; with Lookup Mode off a tap opens nothing; the toggle's state survives a relaunch with the keep flag.
  DESIGN.md and PRODUCT_SPEC are updated.

### How to check
CI only: the orchestrator pushes, then runs `gh workflow run ios-simulator.yml --ref loop/player-lookup-timeline -f scope=all`, watches it and downloads `-p 'simulator-results*'`. Check the new lookup UI tests (screenshots of the highlight and the popup) and the existing MiningFlow and SubtitleStyle suites.
- Unverified for Brent: tap and long-press selection with real Japanese subtitles, and lookups in airplane mode.

### Agent notes
- Depends on: T-021 (the bar markers) and T-029b (the finished popup). Source: spec T-030; section G "Pause on lookup; press and hold adjusts the selection", "No lookup in the subtitle list", and defaults 1 and 4.
- Code: `SelectableText` is at Components.swift:163-236, and its `updateUIView` (215-218) resets the text on every pass. In PlayerView.swift: `subtitleLine` at 540-562, `makeCardButton` at 684-698, `sidePanel` at 408-432, and the Scrubber at 826-857 (a release is `onEditingChanged(false)`). PlayerModel's `togglePlay`, `play` and `playSegment` are at 86-128.
- Character index: `UITextView.closestPosition(to:)` plus `offset(from:to:)`. The tap recognizer must `require(toFail:)` the text view's own double-tap recognizer.
- To tap one word in a UI test, tap cue row 2 while paused, then tap at a normalised x inside `player.subtitle`. 元気 is the first two of the five characters in 元気ですか, so x ≈ 0.2.
- Learned: in landscape, use element screenshots and `app.debugDescription`. Known flakes are in CONTEXT.

- Carried over from T-029a and T-029b reviews (orchestrator, 2026-11-28):
  - Cache the lookup engine: `DictionaryManagerModel.makeEngine()` re-reads the bundled deconjugation rules on every call; taps now do a lookup each, so keep one engine (and rebuild it only if the store changes).
  - Cancel the lookup Task when ✕ closes the popup (or a new tap replaces it), so a slow lookup can't reopen a closed popup (PlayerView's `-uiTestingLookup` path has this today).
  - LookupPopupUITests and LookupPopupMoveResizeUITests duplicate small private helpers (openPlayer, popup, popupArea, attach); if you touch them, share them through a `UITestSupport` extension.
  - In portrait the popup lives on the subtitle list under the controls (Brent, 2026-11-28: keep the controls clear); in landscape it's inside the video column, under the bars and the centre overlay.

### Out of scope
- Use for a card (T-030b), lookups in the subtitle list (not planned), the editor (T-031).

## Implementation notes (round 1) · sonnet
_by loop-frontend · 2026-11-28 13:10_
- Changed:
  - **Toggle** (`lookupModeButton` in `PlayerView`): `doc.text.magnifyingglass` in `DeckIconButtonStyle(isActive:)`, label "Lookup Mode", value "On"/"Off", `@AppStorage(LookupMode.key)` = `player.lookupMode`. It sits just left of Make a Card in the portrait row, the landscape bar (both `ViewThatFits` variants and the stacked rows) and the side panel. Ids: `player.lookupMode`; the panel uses `player.panel.lookupMode`, like `player.panel.makeCard`, because the bar and the panel are on screen together (two elements with one id would make `app.buttons[...]` ambiguous). `ClipDeckApp` clears the key on `-uiTesting` launches unless `-uiTestingKeepLookupMode`.
  - **`SelectableText`** (Components.swift): a `Coordinator` (the text view's delegate) plus `highlight: NSRange?` and `lookup: SelectableTextLookup?`. `updateUIView` keeps the last applied `NSAttributedString` and sets `attributedText` only when the new one isn't `isEqual`; if only the look changed (the highlight clearing as a selection starts) the selection is put back, and `isApplying` keeps that from counting as a selection. One `UITapGestureRecognizer` (enabled only while `lookup != nil`) `require(toFail:)` every double-tap recognizer the text view already has. Character index: `closestPosition(to:)`, then the character box before that gap if the point lies in it (`closestPosition` snaps to a gap between characters, so the tapped character is on one side or the other). A selection of length > 0 reports its trimmed text through `textViewDidChangeSelection`.
  - **Pure types** (`Features/Lookup/LookupMode.swift`): `LookupPauseRules` (a lookup while playing sets "paused by lookup"; `closed()` returns it and clears it), `LookupText.index(utf16Offset:in:)` and `LookupText.selectedText(in:range:)`, `SelectableTextLookup` (the two callbacks), `LookupMode.key`.
  - **`PlayerView`**: `startLookup` (cancels the running lookup, pauses a playing video and records it, opens the popup as `.loading` or keeps the old content, then shows the answer; a tap also highlights `result.range` when the line is still the same), `closeLookup(resuming:)` (✕ resumes only if the lookup paused it), the highlight state, and the rules: the `isPlaying` `onChange` closes the popup on false to true when `miningRange == nil`; the scrubber's new `onRelease` closes it; `currentCueIndex` changing clears the highlight. A pause the lookup made doesn't bring the landscape bars up (they would cover the popup's ✕). The `-uiTestingLookup` path now goes through `startLookup` too, so it is cancellable.
  - **Carried over**: `DictionaryManagerModel.makeEngine()` builds the engine once (the store is a `let`, so there is nothing to invalidate; the engine reads the store on every call). `LookupPopupState.resolve(scan:at:with:)` and `resolve(exact:with:)` share one private path. The lookup `Task` is cancelled by ✕ and by a newer lookup. The shared UI-test helpers went into `UITestSupport+Lookup.swift` (`lookupPopup`, `setLandscapeBars`) and are used by the new class only; `LookupPopupUITests` and `LookupPopupMoveResizeUITests` are untouched, so their private copies stay (the item said "if you touch them").
  - **Debug flags**: `-uiTestingKeepLookupMode`, and `-uiTestingLongLine` (new, in CLAUDE.md): the sample SRT's 元気ですか runs 0:02 to 0:25 instead of 0:02 to 0:04. The sample's lines last 1.5 to 2 s, less than one slow tap, so no test could tap a word of a playing video without it.
- Files:
  - New: `ios/ClipDeck/Features/Lookup/LookupMode.swift`; `ios/ClipDeckTests/LookupModeTests.swift`; `ios/ClipDeckUITests/LookupModeUITests.swift`; `ios/ClipDeckUITests/UITestSupport+Lookup.swift`.
  - Edited: `ios/ClipDeck/DesignSystem/Components.swift`, `Features/Player/PlayerView.swift`, `Features/Lookup/LookupPopup.swift`, `Features/Dictionaries/DictionaryManagerModel.swift`, `App/ClipDeckApp.swift`, `App/RootView.swift`, `Services/Media/TestMediaFactory.swift`; `CLAUDE.md`, `docs/{DESIGN,PRODUCT_SPEC,ARCHITECTURE,DEVELOPMENT}.md`.
- Checked: nothing compiled (Windows). Read every API by hand; scanned the changed Swift files for lines with an odd number of `"` (only the two triple-quoted SRT blocks); worked every `LookupModeTests` expectation through by hand (the mutating calls are read into a `let` first, per CONTEXT).
- Covered by: unit `LookupModeTests` (ClipDeckTests); UI `LookupModeUITests` (a new class, so shard 4). `LookupPopupUITests`, `LookupPopupMoveResizeUITests` (shared popup code now has `startLookup`), `PlayerLandscapeBehaviourUITests`, `PlaybackOverlayUITests` and `MiningFlowUITests` re-run through the changed bars and the changed `SelectableText`; `SubtitleStyle*` and `MoveText*` classes use `SelectableText`.
- Not verified here (needs the CI compile and run):
  - `UITextView.gestureRecognizers` holding the text view's double-tap recognizer at `makeUIView`. If it doesn't, the single tap fires at once and a double-tap looks up the tapped word, then the selected word (the selection lookup replaces it). Not harmful, but the "waits for the double-tap to fail" part would be untrue.
  - That `UITextView.firstRect(for:)` of one character returns that character's box (the half-of-the-character fix).
  - Whether iOS's press and hold on 元気ですか selects exactly 元気 (the test expects the popup to read "元気 げんき"), and whether a touch at the right edge of that selection grabs its end handle (`checkHold` drags from 0.4 of the line's width to 0.75).
  - That `String.rangeOfComposedCharacterSequence(at:)` is available on `StringProtocol` in this SDK (it is a Foundation method).
- Tester, look at:
  - **Portrait replace uses です, not こんにちは**: the portrait popup lies on the cue list and is 260 pt of its ~310 pt, so the cue rows are under it and `showLine` can't tap them while it is open. The portrait test asserts the value changes from "元気 げんき" (to "です", or to "No entries for …" if NLTokenizer joins です to 元気); landscape opens the side panel and replaces with こんにちは as the AC says.
  - **Playing tests** use `-uiTestingLongLine -uiTestingSampleSeconds 30` (the line stays up 23 s). `play()` reads the state first and taps only a "Paused" button, so a late tap is never repeated. In landscape every read shows the bars again if they hid.
  - **Highlight**: only a screenshot of the line (`lookup-mode-highlight-*`) shows it; no assertion reads the background.
  - **Lookup pause and the bars**: in landscape a lookup pause leaves the bars hidden; ✕ and the play button are reached by a tap on the video first.
  - **Selection and re-renders**: the popup opening re-renders the line; `updateUIView` must not reset the text (the attributes are equal), or the selection would drop. Look at `lookup-mode-selection-*` and `lookup-mode-selection-tree`.
- Gotchas: tap with Lookup Mode on and no dictionaries gives "No dictionaries yet" and still pauses the video (the lookup ran). A popup opened by the Debug flag has no pause to undo, so ✕ doesn't resume.

### Orchestrator gate (round 1)
- +234/-20 product lines across 8 Swift files, comments 18%: ponytail review and a comment pass after a Pass. Builder checks: odd-quote scan, hand-worked LookupModeTests.
- This branch started from T-029b 47760ca, before T-028's reorder test fix; that 3-line test change is taken (3a50580) so the run doesn't trip on the old drop point. T-030a lands later as a patch of its own diff onto the loop branch.
- CI: run 46174294333 (3a50580, scope=tests: every test, no IPA). Pending, not watched.

## Test report (round 1)
_by loop-tester · 2026-11-28 14:38_

Reviewed `git diff 47760ca HEAD` (minus 3a50580). Evidence: CI 46174294333 as relayed by the orchestrator (LookupModeTests, all 12 LookupModeUITests and the regression classes green; the one red test, DictionaryManagerUITests reorder, is pre-existing, T-037). Nothing compiled here. Attachments not opened.

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 toggle left of all three Make a Card, one shared state, kept across launches, cleared on -uiTesting unless keep flag | Pass | testToggleSitsLeftOfMakeCard…Portrait/Landscape (bar, panel, sync both ways), testTheToggleSurvivesARelaunchOnlyWithTheKeepFlag (46174294333). Panel id is `player.panel.lookupMode` (two elements on screen together; matches `player.panel.makeCard`), documented in DESIGN.md. Aqua look: code only |
| AC-2 coordinator, attributedText set only when text/style changes, selection survives re-renders; off = as today | Pass | testHolding…Portrait/Landscape: the handle drag after the popup opened changed the popup, so the selection survived that re-render. Off: SubtitleStyle*/MoveText*/MiningFlow green. Restore-after-highlight-clear path: decided by the new LookupModeTesterUITests.testHoldAfterATapShowsCopyAndLookUp |
| AC-3 tap waits for double-tap to fail; index, scan, highlight, pause, popup; "No entries"; tap elsewhere toggles overlay | Blocked | testTapOpensReplacesAndCloses…, testALookupPausesAPlayingVideo… green. Not proven: the `require(toFail:)` (installTap runs before isEditable/isSelectable; whether a 2-tap recognizer exists then is decided by new SelectableTextLookupTests.theSingleTapWaitsForADoubleTapTheTextViewStillHas). Highlight: only the `lookup-mode-highlight-*` screenshots (not opened, Unverified). "No entries": code only |
| AC-4 hold → handles, each selection change looks up, pauses if playing, Copy/Look Up stay | Blocked | Hold + drag green both orientations. Copy and Look Up: new testHoldShowsCopyAndLookUp / testHoldAfterATapShowsCopyAndLookUp. Pause-on-selection while playing: same `startLookup` path as the tap (code only) |
| AC-5 ✕ closes, clears, resumes only if lookup paused; user play/scrubber release closes; recording playback doesn't; highlight clears on line change | Blocked | ✕ resume / stay paused and play-closes: green. Scrubber release: new testAScrubberReleaseClosesThePopup. Recording keeps popup: new testMakeACardRecordingKeepsThePopup (traced: miningRange set at PlayerView.swift:1017 before playSegment). Highlight on line change: code only (onChange currentCueIndex) |
| AC-6 tests + docs | Pass (with deviation) | LookupModeTests (pause rules, index, selection) and LookupModeUITests both orientations. Deviation accepted: portrait "replace" taps です on the same line, because the portrait popup covers the cue rows (Brent's 2026-11-28 placement); landscape taps こんにちは as written. DESIGN/PRODUCT_SPEC/ARCHITECTURE/DEVELOPMENT/CLAUDE.md updated |
| Carried: cached engine | Pass | `store` is a `let` (DictionaryManagerModel.swift:34), so there is nothing to invalidate; the engine reads the store per call. LookupPopup tests green |
| Carried: Task cancelled on ✕ / new lookup | Pass (traced) | closeLookup and startLookup cancel; the check-and-set after the await runs on the main actor, so a cancelled task can't write `lookup` |
| Carried: shared UI helpers | Pass | `UITestSupport+Lookup.swift`; the old classes weren't touched, so the "if you touch them" condition doesn't apply |
| `-uiTestingLongLine` Debug/uiTesting only | Pass | `LaunchFlags.longLine` requires `-uiTesting`; `longLineSRT` and `UITestSeeder` are inside `#if DEBUG` |

### Findings
Could fix
Where: ios/ClipDeck/DesignSystem/Components.swift:188 (`installTap` before `isEditable = false` / `isSelectable = true`)
Problem: the double-tap recognizers are collected before the text view is configured; if UIKit installs or replaces them on configuration or on window attach, `require(toFail:)` never takes. Pending the new unit test; if it fails, this becomes Must fix (AC-3). Fix: install the tap last in makeUIView, or in `didMoveToWindow`/first `updateUIView`.
Proof: Read it.

Could fix
Where: ios/ClipDeck/Features/Player/PlayerView.swift:688
Problem: `highlight: lookupHighlight` is passed to the Move-Text sample and stays on after Lookup Mode is turned off, until the line changes.
Proof: Read it. Fix: pass the highlight only when `lookup` is non-nil.

Could fix
Where: ios/ClipDeck/Features/Player/PlayerView.swift:932
Problem: a lookup during Make a Card's recording playback calls `model.pause()`, which ends the preview segment early (`finishSegment`) and marks it "paused by lookup", so ✕ then starts normal playback.
Proof: Read it (PlayerModel.pause → finishSegment). Fix: skip the pause when `miningRange != nil`.

```text
VERDICT: Blocked
SPEC: AC-1, AC-2, AC-6 and the carried items met; AC-3, AC-4, AC-5 partly (each remaining part has a named test)
CHECKS_RUN: CI 46174294333 (relayed): 63/64 in shard 4, only failure pre-existing reorder snap-back (T-037); shards 1-3 green. Nothing run locally (Windows). The new tests have not run, and the revert-to-fail step was not done (no compiler here)
NEEDED: verify-only pass: ClipDeckTests/SelectableTextLookupTests and ClipDeckUITests/LookupModeTesterUITests (only_testing)
UNVERIFIED: highlight colour (lookup-mode-highlight-* screenshots), real device + real JMdict, VoiceOver, airplane mode
REVIEWED_AT: ca74c53
```
- CI: verify-only run 46182284919 (edc23c7): 5 of 6 passed (the hold and edit-menu, scrubber, recording and selection tests). `theSingleTapWaitsForADoubleTapTheTextViewStillHas` failed: installTap saw no double-tap, because the text view adds its `UITextTapRecognizer` (2 taps) only once it is selectable. The tester's Could fix 1 was right, and it is a Must fix for AC-3.

## Fix round 2 · orchestrator
- `SelectableText.makeUIView` installs the tap last, after `isEditable`/`isSelectable`, so `require(toFail:)` finds the text view's double-tap. The tester's helper follows the same order and reads the double-taps just before the install.
- CI: run 46185554925 (7071a0c): 14 of 15 passed, SelectableTextLookupTests included (the double-tap fix works). `testHoldAfterATapShowsCopyAndLookUp` failed with no edit menu. Its tree shows the hold's selection lookup ran ("No entries for か"), just as in the passing plain-hold test, which did show Copy and Look Up. The difference is the earlier tap's highlight: the selection clears it, and `updateUIView` applied that by replacing `attributedText`, which closes the edit menu.

## Fix round 3 · orchestrator
- `SelectableText` builds its attributed text without the highlight and replaces `attributedText` only when the text or its style changes. The highlight is added or removed in place on `textStorage` (the coordinator remembers the applied range), so a selection and its edit menu survive the highlight going away.
- CI: run 46192286513 (only_testing SelectableTextLookupTests + LookupModeUITests + LookupModeTesterUITests). Pending, not watched.

### Round 3 addendum
_by loop-tester · 2026-11-28 · reviewed `git diff edc23c7 HEAD -- ios` (7071a0c, f4b1094)_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-3 tap waits for the double-tap to fail | Pass | SelectableTextLookupTests.theSingleTapWaitsForADoubleTapTheTextViewStillHas failed in 46182284919 (no 2-tap recognizer before the view is selectable), so the test catches the bug. It passed in 46185554925 and 46192286513 after round 2 moved `installTap` after the setup. The test helper follows the same order as `makeUIView` |
| AC-4 Copy and Look Up stay, also after a tap's highlight | Pass | testHoldAfterATapShowsCopyAndLookUp failed in 46185554925 (replacing `attributedText` closed the menu) and passed in 46192286513 after round 3. testHoldShowsCopyAndLookUp is green |
| AC-5 scrubber release closes, recording keeps the popup | Pass | testAScrubberReleaseClosesThePopup and testMakeACardRecordingKeepsThePopup green (46185554925, 46192286513) |
| AC-2 selection survives re-renders | Pass | as round 1. The text is set only when the clean string changes, and the highlight is changed in `textStorage` |
| AC-3 highlight colour | Unverified | screenshot only |

Regression checks (round 3, Components.swift updateUIView, traced):
- A style change still re-applies the highlight: a new clean string sets `highlighted = nil`, so the `highlighted != highlight` branch adds it again.
- A highlight that no longer fits the new text is guarded by `NSMaxRange <= storage.length`, so it can't crash. One harmless edge remains: an old range that does fit the new line can show for one pass, until PlayerView's `currentCueIndex` onChange clears it.
- `isApplying` now covers both the text replacement and the `textStorage` edit. Changing attributes doesn't move the selection, so no lookup can come from it.

Could fix items from round 1 still open, and neither blocks: the highlight reaches the Move-Text sample and stays after the mode is turned off (PlayerView.swift:688), and a lookup during the recording ends the preview early (PlayerView.swift:932).

```text
VERDICT: Pass
SPEC: AC-1..AC-6 met; carried items met
CHECKS_RUN: CI 46182284919 (verify, caught the double-tap bug), 46185554925 (14/15, caught the edit-menu bug), 46192286513 (f4b1094, only_testing SelectableTextLookupTests + LookupModeUITests + LookupModeTesterUITests: all green); 46174294333 round-1 full run. All as relayed by the orchestrator; not run or downloaded by me
UNVERIFIED: highlight colour (lookup-mode-highlight-* screenshots), real device + real JMdict, VoiceOver, airplane mode
REVIEWED_AT: 6dedc14
```
- Ponytail review (orchestrator): Ship. Comments 18%: one comment pass for T-030a and T-030b together at landing.
- Comment pass (comment-sicko, sonnet): added comments 16.7% → 6.4%, comment lines only. Landing: applied as a patch onto the loop branch with T-037 (its copy of T-028's reorder-test fix gave way to T-037's test; ARCHITECTURE and DEVELOPMENT kept T-029b's wording plus T-030a's new lines).
- Landing run 46198477018 (72ce39c, loop branch + T-037 + T-030a, scope=all): the IPA and shards 1, 3 and 4 green, every T-030a test green. Shard 2: `AboutUITests` timed out bringing Clip Deck back from Safari, not T-030a; fixed in a separate commit.
