---
id: T-037
title: Find why the dictionary reorder sometimes snaps back
lane: frontend
depends_on: [T-028]
status: done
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
- CI: diagnostic run 46185702553 (cf546b2): all green; 8 open-Reorder-drag-close cycles plus the regular test, 9 drops, each with a correct `onMove`. Across both diagnostic runs, 20 drops and no snap-back.

## Round 1 result · orchestrator
- Not reproduced with logging on: 20 drags to the top over two runs all worked, and the logs show nothing reloads or redraws mid-drag. Without logging the single-drag test failed in 3 of about 10 runs, so the logging may change the timing enough to hide it. Brent (2026-11-28) chose: remove the logging, add Move buttons, close.
- Product: in reorder mode each row shows up and down arrows in place of its switch (`dictionaries.moveUp.<id>`, `dictionaries.moveDown.<id>`, off at the ends), using the same `move(_:by:)` as the VoiceOver actions. The drag stays.
- Tests: `testAReorderSurvivesReopeningTheSheet` reorders with the arrows (two Up taps take row 3 to the top) and checks the ends are off and the order survives a reopen. `testDraggingARowToTheTop` keeps a drag check: a snap-back is dragged once more and logged as `reorder-snapback-guard`, which `test-ios.sh` turns into a "Dictionary reorder snapped back" warning on the run page (`UITestSupport.logGuard` is now internal).
- AC-2 changed by Brent's choice: the fix is the always-working arrows, not a fix of the drag itself.
- CI: run 46193218890 (2090ea4, only_testing DictionaryManagerUITests): green.

## Test report (round 1)
_by loop-tester · 2026-11-28_

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 cause found | Unverified (not met; accepted by Brent) | 20 logged drops all correct, no cause isolated; Round 1 result says so |
| AC-2 fix in product | Pass (changed by Brent): arrows always work | DictionariesView.swift:127-162; CI 46193218890 green, `testAReorderSurvivesReopeningTheSheet` taps Up twice, checks ends disabled, switch gone, order survives reopen |
| AC-3 logging and repeat test removed; reorder test passes with no retry | Pass | `git diff e71c829 HEAD` has no print/_printChanges/diag code; CI 46193218890 |

Checks: `bash -n scripts/test-ios.sh` ok; heredoc Python compiles (`python -I -m py_compile`); CI run not re-run (orchestrator's evidence).
Read: arrows only in `editMode.isEditing`, switch otherwise; `.disabled` at index 0 / last; both call existing `model.move(_:by:)`, which guards bounds and persists. Row-inset buttons use `DeckIconButtonStyle` (Button style, not row tap); Up taps proven in CI, Down uses the same construction but no test taps it. Labels "Move <title> up/down" are fine. `logGuard` is internal, name prefix `reorder-snapback-guard` matches the script's `titles` map. DESIGN.md row updated and matches ids.

### Findings
Could fix
Where: DictionaryManagerUITests.swift (testAReorderSurvivesReopeningTheSheet)
Problem: `moveDown` is never tapped, so a broken Down would pass.
Fix: one Down tap in the same test after the Up taps.

Could fix
Where: DictionariesView.swift:139-162
Problem: in reorder mode VoiceOver gets both the row actions "Move up/down" and the new labelled buttons; harmless duplication.

```text
VERDICT: Pass
SPEC: AC-2 met by arrows (Brent's choice), AC-3 met, AC-1 not met (cause unknown, accepted)
CHECKS_RUN: bash -n test-ios.sh ok; py_compile of heredoc ok; CI 46193218890 green (orchestrator-read)
UNVERIFIED: real-device feel of arrow tap targets next to the drag handle; whether the drag snap-back still occurs (CI warning "Dictionary reorder snapped back" will show it)
REVIEWED_AT: working tree on e71c829 (HEAD 2090ea4 plus task file)
```
- Could fix done at landing: the arrow test now taps Down too (row 2 below row 3, then Up takes row 3 to the top). The landing run proves it.
- Landing run 46198477018 (72ce39c, loop branch + T-037 + T-030a, scope=all): the IPA and shards 1, 3 and 4 green, every T-037 test green. Shard 2: `AboutUITests` timed out bringing Clip Deck back from Safari (`app.activate()`), not T-037; fixed in a separate commit.
