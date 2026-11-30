---
id: T-051
title: "The card's screenshot lands in the Picture field in Anki"
lane: backend
depends_on: []
status: todo
round: 0
base_sha:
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
