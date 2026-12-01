---
id: T-053
title: "Deleting a card on the Sync screen asks \"Are you sure?\" first"
lane: frontend
depends_on: [T-052]
status: review
round: 1
base_sha:
issue: 61
spec:
model:
---

## Deleting a card on the Sync screen asks "Are you sure?" first

### What are we building?
A confirmation step before a card is deleted on the "Sync to Anki" screen, and a visible Delete button so deleting doesn't depend on knowing about the swipe. Today a swipe and a tap on Delete remove the card and its media at once, with no undo.

### Why?
A mined card (its clip and screenshot) can't be made again without going back to the episode. One stray swipe shouldn't destroy it.

### Done when
- AC-1 Each card that isn't synced has a Delete button on its row (`sync.card.delete`, a trash icon in the Danger colour, at least a 44 pt target), next to T-052's Edit button. The card preview has one too.
- AC-2 Every way to delete (the row button, the swipe action and the preview button) first asks "Delete this card?" with the sentence as the message, a destructive "Delete" button (`sync.delete.confirm`) and Cancel. The prompt grows from the button that opened it (a `confirmationDialog` anchored to the row or an alert).
- AC-3 Only confirming deletes the card and its media (`CardDraft.discardMedia`) and saves the context. The list removes the row with an animation. Cancel changes nothing.
- AC-4 Synced cards still can't be deleted (as today): no Delete button on the row or in the preview, and no swipe action.
- AC-5 A new UI test class `SyncDeleteConfirmUITests` makes one card, opens Sync, and taps Delete. It checks the prompt shows, cancels, and checks the card is still listed and "1 card waiting to sync" still shows. It then deletes and confirms, and checks the row is gone and "Everything is in Anki." shows.

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/SyncDeleteConfirmUITests ClipDeckUITests/SyncCardPreviewUITests ClipDeckUITests/MiningFlowUITests"`. It must be green for the pushed headSha.

### Agent notes
- Depends on: T-052. It owns the row layout (Edit button) and the preview sheet, and this task adds Delete to both. Build on its branch, or after it lands, to avoid two rewrites of `SyncView.swift`.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- iOS 26 note (CONTEXT.md Learned): use `Button` + `confirmationDialog(isPresented:)`, not a Menu.
- Code: `Features/Sync/SyncView.swift` (`delete(_:)`, the swipe action).

### Out of scope
- Undo after deleting.
- Deleting synced cards, or notes in Anki.
- The "Already synced cards" section (T-054).

## Implementation notes (round 1)
- Changed: `Features/Sync/SyncView.swift` (row trash button, one `deleteConfirmation` modifier, swipe without full swipe, delete refuses synced, animated removal, delete-after-preview-closes), `Features/Sync/CardPreviewView.swift` (Delete card button, `onDelete`), `DesignSystem/Components.swift` (`DeckIconButtonStyle.isDestructive`), `ClipDeckUITests/SyncDeleteConfirmUITests.swift`, `docs/DESIGN.md`. Delete code stays one place (`delete(_:)`), so T-054 can add a synced section without touching it.
- Checked: read the Swift by eye, quote counts; nothing compiled (Windows). CI only.
- Skills invoked: impeccable (Operate mode: precision, reuse existing tokens/styles, no new look); animate (delete is occasional: row removal 0.25 s ease-out, press shrink from existing styles, nothing else animated); emil-design-eng (press shrink, origin-aware prompt, fast ease-out); gestures (swipe must not full-swipe delete, so it always asks); apple-design (destructive confirmation only for an irreversible action; Danger glyph, trash metaphor); taste-skill:design-taste-frontend (read; it targets marketing sites, nothing applied); mobbin:redesign-screen (invoked; Mobbin search returned "requires a paid plan", so Mobbin was not used further).
- 16 rules: 1 concentric pass (no new nested radii; button uses the existing chip); 2 alpha borders pass (existing hairline); 3 oklch n/a (no new colours, tokens only); 4 icon stroke pass (bold 18 pt glyph matches bold label); 5 fade n/a; 6 icon blur partial (not added: trash is never swapped); 7 dark depth pass (existing tokens); 8 dvh n/a; 9 multiply n/a; 10 tabular n/a (no new numbers); 11 layered shadows n/a; 12 balance n/a; 13 prompt grows from trigger pass (dialog attached to the trash button; iOS decides the final look on iPhone); 14 ease pass (0.25 s ease-out removal); 15 press shrink pass (DeckIconButtonStyle 0.92, DeckPressStyle 0.98); 16 hit areas pass (44 pt icon, 48 pt preview button).
- Tester: confirmationDialog on iPhone may show as a bottom sheet; check the Delete and Cancel buttons are findable by identifier (`sync.delete.confirm`); swipe-then-Delete path is untested by UI test; a preview delete removes the card only after the sheet closes.
