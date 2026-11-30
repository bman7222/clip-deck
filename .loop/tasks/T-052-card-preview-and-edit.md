---
id: T-052
title: "Tap a card on the Sync screen to preview it as an Anki card and edit its text"
lane: frontend
depends_on: []
status: todo
round: 0
base_sha:
issue: 60
spec:
model:
---

## Tap a card on the Sync screen to preview it as an Anki card and edit its text

### What are we building?
On the "Sync to Anki" screen, tapping a card under "Cards" opens a preview of how it will arrive in Anki: the picture, the sentence, the word, the definition and the other fields, each under the Anki field it goes to. An Edit button on each row (and in the preview) lets you change the text fields and save. Today a row only shows the sentence and a status icon, and nothing can be changed after Make a Card.

### Why?
Brent wants to check and fix a card (a typo in the word, a better definition) before it reaches Anki, without remaking it.

### Done when
- AC-1 Tapping a row opens a sheet (`sync.preview`) that looks like a finished flashcard, in the app's design. It shows the screenshot (or a clear "No picture" placeholder), the sentence large, then Word, Definition, Translation, Notes and Source, and a play button for the audio clip. Each part is labelled with the Anki field it is sent to (from `settings.anki.target(for:)`), or "not sent to Anki". Empty fields show as empty, not hidden, so a missing Picture is visible.
- AC-2 Each row of a card that isn't synced gets an Edit button (`sync.card.edit`, a pencil icon, at least a 44 pt target) that opens the same sheet in edit mode. The preview also has Edit. In edit mode the five text fields plus Source are text fields with identifiers `sync.edit.<field rawValue>`, and Save (`sync.edit.save`) and Cancel (`sync.edit.cancel`) are shown.
- AC-3 Save writes the fields to the `PendingCard` (trimmed; empty fields removed, as `CardEditorView.save` does) and saves the context. The row and the preview update at once. Cancel discards the changes. Saving a Failed or Already-in-Anki card sets it back to Waiting, so it is sent again. That rule is a small model function with a unit test.
- AC-4 Cards already in Anki (status synced) open read-only: there is no Edit on their row or in their preview, and a line reads "Already in Anki. Edit it there."
- AC-5 Tapping the row or Edit never starts a sync, and the row's swipe Delete keeps working.
- AC-6 Tests: a unit test for the edit rule (trim, drop empty, failed or duplicate becomes pending, synced is refused). A new UI test class `SyncCardPreviewUITests` makes a card through the mining flow (reuse `MiningFlowUITests`' steps or `UITestSupport`), opens Sync, taps the row and checks that `sync.preview` shows the sentence. It edits Word, saves, and checks the preview shows the new word. It cancels a second edit and checks the word didn't change. It attaches a screenshot of the preview.

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/SyncCardPreviewUITests ClipDeckUITests/MiningFlowUITests"`. It must be green for the pushed headSha.
- Evidence: the preview screenshot (light) in `simulator-results-1`.

### Agent notes
- Depends on: None. T-051 changes `CardSyncer` but not this screen. If T-051 lands first, show its field-name check result in the preview if that is easy; otherwise leave it.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `break-ui` for long sentences and missing parts). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed. Brent asked for "excellent visuals".
- Brent (2026-11-30): the preview is a Clip Deck-styled card that shows each part under its Anki field name and works offline. It doesn't render his note type's own template. Edits never go to Anki; synced cards are read-only.
- Code: `Features/Sync/SyncView.swift` (`CardStatusRow`); fields in `Models/Models.swift` (`PendingCard.fields`, `CardField.editable`, `CardField.label`); the media path is `FileStore.live.cardMediaURL(name)`; audio playback as in `CardEditorView.playClip`.
- Buttons inside a List row need their own button style (for example `.borderless`), or the row tap and the button fire together.
- Put the new view in `Features/Sync/` (for example `CardPreviewView.swift`) and check that `ios/project.yml` picks it up.

### Out of scope
- Changing a card's audio, picture or clip range here.
- Pushing edits to notes already in Anki (`updateNoteFields`).
- The Delete button and its confirmation (T-053), and the "Already synced cards" section (T-054).
