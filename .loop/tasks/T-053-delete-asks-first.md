---
id: T-053
title: "Deleting a card on the Sync screen asks \"Are you sure?\" first"
lane: frontend
depends_on: [T-052]
status: todo
round: 0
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
