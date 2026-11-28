---
id: T-037
title: Find why the dictionary reorder sometimes snaps back
lane: frontend
depends_on: [T-028]
status: building
round: 1
base_sha: e71c829
issue: 42
spec: .loop/specs/player-lookup-timeline.md
model:
---

## A dragged dictionary should stay where it's dropped

### What are we building?
A fix for the Dictionaries sheet's reorder. Today a dictionary dragged to the top sometimes slides back to where it was about 0.3 s after the drop.

### Why?
The order is the lookup priority, so a reorder that quietly undoes itself leaves the wrong dictionary first. CI hit it in 3 of 7 runs (46150787593, 46153784207, 46174294333). The screen recordings show the row lift, move and drop at the top, then return. The model's `move(fromOffsets:toOffset:)` is right whenever it runs (46157296089 logged `from [2] to 0: [1, 2, 3] -> [3, 1, 2]`), and no error banner shows, so the store write isn't failing. In two failing runs the app log has an unrelated "keyboard will hide" notice at the moment of the drop.

### Done when
- AC-1 The cause is found from evidence: whether SwiftUI skipped `onMove`, called it with offsets that change nothing, or a redraw or reload put the old order back.
- AC-2 The fix is in the product code, not only in the test, and a drag to the top keeps its order in at least 10 attempts in a row in one CI run.
- AC-3 The temporary logging and the repeat test are removed. `testAReorderSurvivesReopeningTheSheet` passes with one drag and no retry.

### Agent notes
- Brent (2026-11-28): investigate rather than add a test retry or Move buttons.
- Diagnostic round 1 (orchestrator): `-uiTesting`-only prints with `Date().timeIntervalSinceReferenceDate` (the same clock as the xcresult Activities) in `move(fromOffsets:toOffset:)`, in `reload()`, and `Self._printChanges()` in `DictionariesView.body`; a temporary test drags the bottom row to the top 10 times in one launch and records each attempt.
- CI: diagnostic run 46181841080 (32aef6a): the test target failed to build. My edit had put a real line break inside two `log.joined(separator: "\n")` literals ("unterminated string literal"). Fixed; the odd-quote scan now runs on every changed Swift file before a push.
- CI: diagnostic run 46182730121 (ea65fc1): all green, no snap-back. 11 drops all called `onMove` correctly, about when the finger lifted, and nothing reloaded the list mid-drag. The sheet redraws only for edit mode and the new order during a reorder (plus `_dismiss` redraws when it opens). The "keyboard will hide" notices come at each lift, healthy ones too, with no redraw. AboutUITests green (the Safari screenshot fix works). All three failures so far were the first drag after opening the sheet and entering reorder mode, but this run dragged 10 times after one Reorder.
- Diagnostic round 2 (orchestrator): `testDiagReorderCycles` repeats the failing sequence 8 times in one launch (open the sheet, Reorder, one drag of the bottom row to the top, Stop reordering, close), with the same logging.
- CI: diagnostic run 46185702553 (only_testing DictionaryManagerUITests). Pending, not watched.
