---
id: T-052
title: "Tap a card on the Sync screen to preview it as an Anki card and edit its text"
lane: frontend
depends_on: []
status: review
round: 1
base_sha: 88f4288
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

## Implementation notes (round 1)

**What changed.** Tapping a Sync row opens `CardPreviewView` (`sync.preview`), a Clip Deck-styled card that shows each part under its Anki field. A pencil (`sync.card.edit`) on every card that is not synced opens the same sheet in edit mode. Edits go through `PendingCard.applyEdit` (trim, drop empty, Failed or Already-in-Anki goes back to Waiting, synced refused). Edits never go to Anki. Synced cards open read-only with "Already in Anki. Edit it there." and no Edit.

**Files.** `ios/ClipDeck/Features/Sync/CardPreviewView.swift` (new), `ios/ClipDeck/Features/Sync/SyncView.swift` (row is now a Button plus a pencil; `preview` state and `.sheet(item:)`; `CardStatus.icon/tint/label` moved to an extension so T-054 can reuse them), `ios/ClipDeck/Models/Models.swift` (`applyEdit`), `ios/ClipDeckTests/CardEditTests.swift` (new), `ios/ClipDeckUITests/SyncCardPreviewUITests.swift` (new), `docs/DESIGN.md` (Card preview section, Sync row). XcodeGen picks up the new files (directory sources).

**Extending (T-053, T-054).** `CardStatusRow` takes `onOpen`/`onEdit` closures and shows the pencil for `status != .synced`; T-053 can add its Delete next to it or in the preview toolbar; T-054 splits `cards` by status in `SyncView.body` and reuses `CardStatusRow` and `CardStatus` styling.

**Skills invoked (with the Skill tool) and what each changed.**
- `impeccable`: Operate-mode surface, so precision over expression: one raised card in the existing tokens, hierarchy sentence > fields > labels, no new colours or fonts; read-only state explained in a plain status line. Its launcher scripts are not run here (Windows, no shell `sh`); I read PRODUCT/DESIGN by hand (docs/DESIGN.md) and recorded the direction there.
- `animate`: gate result: occasional (a few times a day), purpose = state indication (preview to edit). One 0.2 s ease-out opacity cross-fade between the two modes, none under Reduce Motion; no motion on row taps beyond the press shrink.
- `emil-design-eng`: press = shrink (0.98 on the wide row, so edges move about 4 pt, plus a wash), buttons keep the 0.96 and 0.92 shrinks of the house styles, strong ease-out, no `scale(0)`, success haptic on save.
- `apple-design`: direct response on press-down, interruptible state (the mode is plain state, so a tap during the fade just retargets), typography by role (sentence is the largest and heaviest, field names small and soft), reduced-motion fallback, "agency": Cancel always available and swipe-dismiss off while editing so a swipe can't lose work.
- `taste-skill:design-taste-frontend`: its page/marketing scope does not apply to a native sheet; used only for its rules "no caption under a picture" (the screenshot has none, only a field header above it), equal edges (every block on the same 12 pt inset), and no fabricated content (empty fields say Empty).
- `break-ui`: worst case reasoned from the code, not run (no Mac): long sentence wraps with no clamp; long definition wraps in the scroll view; one-character word fine; missing picture shows a placeholder; missing audio disables Play and says "No audio"; long Anki field name truncates in the middle; very tall screenshot capped at 360 pt; empty fields say Empty; long show or episode name in the row wraps to 2 lines. Not built: a dev "Worst case" toggle (nothing can be viewed locally; the unit and UI tests cover empty and edited values instead).
- `write-swift`: read for Swift 6 and MainActor default isolation: no `@MainActor` annotations, no new concurrency, value-typed request struct, `@preconcurrency import AVFoundation` as `CardEditorView` does, `Sendable` enum used for the Swift Testing arguments. `ponytail` principles: reuse `FileStore`, `DeckPrimaryButtonStyle`, `DeckPressStyle`, `DeckIconButtonStyle`, `TimeFormat`, `settings.anki.target(for:)`, `CardField.editable`; no new tokens or components.
- `mobbin:redesign-screen`: tried once (`search_screens`, iOS, "flashcard app card preview screen"). Mobbin answered "requires a paid plan", so I stopped using Mobbin for this task. No reference screens were used.

**The 16 rules.**
1. Concentric radius: pass (card 26, inner picture/boxes 14 = 26 - 12).
2. Alpha borders: pass (`Theme.hairline`, Ink at 10 %).
3. oklch: n/a (no new colours; existing tokens only).
4. Icon stroke matches type: pass (pencil and play glyphs bold, beside bold rounded text; play uses the primary button's headline weight).
5. Fade, don't cut: n/a (no carousel or scrolling menu).
6. Icon swaps blur: n/a (no icon changes in place; modes cross-fade).
7. Depth in dark mode: pass (Panel is lighter than Shell in dark; shadow is only a faint extra, strength 0.6).
8. dvh: n/a (native; the sheet scrolls, nothing is full-height).
9. Multiply for white images: n/a (video screenshots, not white-background product images).
10. Tabular numbers: pass (the clip range uses `monospacedDigit`).
11. Layered shadows: pass (`layeredShadow`).
12. Balanced wrapping: partial (no native balance in SwiftUI; headings are single words, the sentence wraps naturally).
13. Menus grow from their trigger: n/a (system sheet; no custom menu).
14. Ease, don't stop dead: pass (ease-out cross-fade, spring press from the house styles).
15. A press is a shrink: pass (row 0.98 with wash and top highlight; icon and primary buttons from the house styles).
16. Bigger hit areas: pass (row is full width and taller than 44 pt, pencil 44 x 44, Play clip 48 pt; system toolbar buttons are the platform's size).

**Checks run.** Quote scan of the changed Swift files (no odd counts). Nothing else can run on Windows. **Not run (CI only):** build, `CardEditTests`, `SyncCardPreviewUITests`, `MiningFlowUITests`; no visual check of the screenshots yet.

**What the tester should look at.** (1) The row: a tap opens the preview, the pencil opens edit mode, neither starts a sync, swipe Delete still works, and a Button inside the List row doesn't fire the row tap with the pencil. (2) The preview screenshot (light): concentric corners, field chips, empty Word shown as "Empty", status line. (3) Typing in `sync.edit.word` (text field vs text view type). (4) Save, then the preview shows the new word; Cancel keeps the old one. (5) Dark mode and large Dynamic Type by eye if a run provides them.

**Gotchas.** The pencil is disabled while a sync runs (so an edit can't race the syncer); opening the preview still works. A synced card has no UI test here: it needs T-054's `-uiTestingSyncedCard` seed, so AC-4 is covered by the code path (`applyEdit` refuses synced; Edit hidden when `status == .synced`) and the unit test only. T-051's field-name check was not shown (T-051 not landed).
