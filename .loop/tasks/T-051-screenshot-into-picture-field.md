---
id: T-051
title: "The card's screenshot lands in the Picture field in Anki"
lane: backend
depends_on: []
status: review
round: 1
base_sha: 88f4288
issue: 59
spec:
model: opus
---

## The card's screenshot lands in the Picture field in Anki

### What are we building?
A fix so that every card made in Clip Deck arrives in desktop Anki with its screenshot in the "Picture" field of Brent's note type "sentence mining 1". Today the cards sync, but the Picture field stays empty, and nothing in the app says why.

### Why?
The screenshot is half the value of a mined card. When a part goes missing, the app must either deliver it or say clearly what went wrong, never drop it silently.

### Done when
- AC-1 Root cause found and written in the Implementation notes, with proof (a failing test before the fix, or the traced code line). Suspects, in order:
  - (a) `CardDraft.recordMedia` swallows any `exportScreenshot` error and returns false, so the card is saved with `imageFileName: nil`.
  - (b) `CardSyncer.uploadMedia` returns nil without a word when the jpg isn't on disk, so no Picture value is sent.
  - (c) The Screenshot mapping (`fieldMap["image"]`) isn't "Picture", or the note type has no field of that name. AnkiConnect silently ignores fields the note type lacks.
- AC-2 A unit test syncs a card with a real jpg on disk, using settings note type "sentence mining 1" and a `FakeAnki` whose `modelFieldNames("sentence mining 1")` includes "Picture". It checks that `addNote` got model "sentence mining 1" and `fields["Picture"] == "<img src=\"clipdeck_<id>.jpg\">"`, and that the jpg was stored with `storeMediaFile`. No existing test syncs a card that has an image.
- AC-3 A unit test runs the real path end to end: `CardDraft.recordMedia` on the test video (as in `ClipExtractorTests`), then a `PendingCard` built the way `CardEditorView.save` builds it, then `CardSyncer`. It checks that Picture is filled. If (a) is the cause, a screenshot at a time where the exact frame fails (for example near the end of the clip) still succeeds with a relaxed-tolerance retry.
- AC-4 Before the first card, sync checks the note type's fields (`modelFieldNames`, one call). If a mapped field isn't in the note type (compare trimmed and case-insensitive, and send the note type's own spelling), sync stops with a clear message that names the part and the field. For example: `"sentence mining 1" has no field "Picture" (Screenshot). Choose its field in Anki settings.` Cards stay queued.
- AC-5 A card whose screenshot is missing (no `imageFileName`, or the file is gone) while Screenshot is mapped still syncs, as today, but the summary says so: "1 added to Anki (1 without a screenshot)." The Sync screen already shows `summary.message`.
- AC-6 Every existing `CardSyncerTests` test still passes. Update `FakeAnki`'s field list so the default mapping (Sentence, Expression, MainDefinition, SentenceAudio, Picture, MiscInfo) matches.

### How to check
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/MiningFlowUITests"`. It must be green for the pushed headSha. The unit tests are in `ClipDeckTests/AnkiTests.swift` and `MediaAndFileTests.swift`.
- Real check (Brent only): make a card on the iPhone from a real (MKV-converted) episode, sync it to desktop Anki, and see the image in Picture.

### Agent notes
- Depends on: None.
- Brent (2026-11-30): the note type is "sentence mining 1", written as he wrote it, and the screenshot field is called exactly "Picture". The note type name is `AnkiSettings.noteType`, picked from AnkiConnect's `modelNames` in Anki settings (free text when never connected). The Screenshot mapping defaults to "Picture" (`AnkiSettings.defaultFieldMap`, unchanged since v1), so (c) is the least likely cause unless his saved mapping differs.
- Files: `Services/Anki/{CardSyncer,AnkiSettings,AnkiConnectClient}.swift`, `Features/CardEditor/{CardDraft,CardEditorView}.swift`, `Services/Media/ClipExtractor.swift`, and `ClipDeckTests/AnkiTests.swift` (`FakeAnki`, `CardSyncerTests.makeCard` always passes `imageFileName: nil` today).
- Keep media names fixed per card (`CardMediaNames`); sync retries must stay idempotent.
- If the cause turns out to be the screenshot export, keep the error reason. A one-line "No screenshot: <reason>" in the editor is allowed but not required. T-052's preview will show an empty Picture anyway.
- This is a bug fix: find the root cause before you change code (`diagnosing-bugs` skill). Run every caller of a changed function through its tests.

### Out of scope
- Re-sending pictures for cards that were already synced without one.
- Auto-guessing field names.
- UI redesign of Anki settings.

## Implementation notes (round 1)
_by loop-backend · 2026-11-30 06:20_

### Root cause (AC-1)
Proof is by traced code lines. There is no Mac here, so no test could go red locally, and I had no device logs.
All three suspects are real silent-drop paths. Each one ends with no "Picture" key in `addNote` and a plain "1 added to Anki.":
- (a) `CardDraft.swift:34-36` `catch { return false }` throws away the screenshot error. `CardEditorView.swift:322` then saves `imageFileName: nil`, and `CardSyncer.noteFields` skips the image (`guard !value.isEmpty`). What triggers it, traced: `ClipExtractor.exportScreenshot` asked for the frame at `range.midpointMs` with ±100 ms tolerance and no fallback. When no frame lies within 100 ms of that time (a range that runs to or past the end of the video), `AVAssetImageGenerator` throws.
- (b) `CardSyncer.swift:72` `guard let data = try? Data(contentsOf:) else { return nil }`: a jpg that is gone sends nothing and says nothing.
- (c) `noteFields` sent the mapped name unchecked. AnkiConnect's `addNote` copies only the field names the note type has and skips the rest without an error, so a wrong Screenshot mapping also left Picture empty while the sync reported success.
- Why nothing caught it: no test ever synced a card that had an image (`makeCard` always passed `imageFileName: nil`), and `FakeAnki` never checked field names.
- Not proven: which path hits Brent's phone. The default mapping is "Picture", so (c) needs his saved mapping or the note type's field to differ. After this fix, the next real sync tells us which: Picture is filled, or sync stops naming the field (c), or the summary says "(n without a screenshot)" (a or b).

### What changed
- `ClipExtractor.exportScreenshot`: if the ±100 ms request fails, it retries once with any tolerance at the requested time, clamped to 0…(duration − 100 ms). The same generator settings now live in one `frame(of:at:tolerance:)` helper.
- `CardSyncer.sync` (AC-4): when cards are queued, it calls `modelFieldNames(noteType)` once before the first card. The new `CardSyncer.targets(settings:noteFieldNames:)` matches each mapped field trimmed and case-insensitive, and sends the note type's own spelling. A missing field stops sync with `"<note type>" has no field "<field>" (<part>). Choose its field in Anki settings.`, and the cards stay queued. If that call fails (unreachable, or the model isn't found), sync also stops and the cards stay queued. With nothing queued, Anki isn't contacted.
- `SyncSummary.withoutScreenshot` (AC-5): it counts added cards with no uploaded image while Screenshot is mapped. The message reads "1 added to Anki (1 without a screenshot).".
- `noteFields(for:targets:audioName:imageName:)` now takes the resolved targets. `CardSyncer` is its only caller.
- docs/ARCHITECTURE.md Communication: the field check and the screenshot count.

### Files
ios/ClipDeck/Services/Anki/CardSyncer.swift, ios/ClipDeck/Services/Media/ClipExtractor.swift, ios/ClipDeckTests/AnkiTests.swift, docs/ARCHITECTURE.md

### Tests (ClipDeckTests/AnkiTests.swift, CardSyncerTests)
- AC-2 `screenshotLandsInPicture`: note type "sentence mining 1", a jpg on disk. Checks that model "sentence mining 1" was asked for its fields and got the note, that the jpg bytes were stored, and that `fields["Picture"] == "<img src=\"clipdeck_<id>.jpg\">"`.
- AC-3 `recordedScreenshotReachesPicture(startMs:endMs:)`: real `CardDraft.recordMedia` on a 6 s `TestMediaFactory` video, then a `PendingCard` built like `CardEditorView.save`, then sync. It runs for 2.0–4.0 s and for 5.0–8.0 s; the second puts the screenshot time at 6.5 s, past the end, which exercises the retry.
- AC-4 `missingNoteFieldStopsBeforeAnyCard` and `noteFieldsMatchTrimmedAndCaseInsensitiveInTheNoteTypesSpelling` (" picture" and "sentence" are sent spelled as the note type spells them).
- AC-5 `goneScreenshotStillSyncsAndIsCounted` and `unmappedScreenshotNeedsNoFieldAndIsNotCounted`. `syncsPendingCardsWithMediaAndMapping` now expects `withoutScreenshot: 1` and the new message, because that card has no screenshot. This is the AC-5 change, not a weaker test.
- AC-6: `FakeAnki.noteFieldNames` defaults to the default mapping's six fields. `FakeAnki` also records `addedModels`, `storedData` and `fieldNamesAsked`.

### Checked
- Nothing compiled here (Windows, ci_only). I scanned the changed Swift for lines with an odd number of quotes: none. CI runs on the PR push.

### Tester, look at
- `recordedScreenshotReachesPicture` (5000, 8000): it checks the retry outcome, not that the first try failed. If AVFoundation already returns the last frame at 6.5 s with ±100 ms, the case passes without the retry.
- `CMTime` arithmetic in `exportScreenshot` (`-`, `CMTimeMinimum`, `CMTimeMaximum`, `.positiveInfinity`) compiles only on CI.
- The new field check adds one AnkiConnect call per sync. A note type renamed in Anki now stops sync with "Anki said: model was not found…" before any card.
- Skipped (allowed, not required): a "No screenshot: <reason>" line in the editor. `recordMedia` still returns Bool, so the editor doesn't show the reason.
