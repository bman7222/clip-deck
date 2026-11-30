---
id: T-054
title: "Synced cards move to an \"Already synced cards\" section and are locked"
lane: frontend
depends_on: [T-053]
status: todo
round: 0
base_sha:
issue: 62
spec:
model:
---

## Synced cards move to an "Already synced cards" section and are locked

### What are we building?
On the "Sync to Anki" screen, cards already in Anki move out of "Cards" into their own section below it, titled "Already synced cards". In that section a card can't be edited or deleted. Today synced and waiting cards are mixed in one list, newest first.

### Why?
Brent wants to see at a glance what still has to go to Anki, and he never wants to change or delete a card by mistake after it is in Anki. Edits never reach Anki.

### Done when
- AC-1 "Cards" lists only cards that are not synced (waiting, failed and already-in-Anki duplicates), each with its Edit (T-052) and Delete (T-053) buttons. A new section below it, "Already synced cards" (`sync.syncedSection`), lists every card whose status is synced. An empty section is not shown.
- AC-2 Synced rows have no Edit button, no Delete button and no swipe action. Tapping one opens T-052's preview read-only, with no Edit and no Delete, and its "Already in Anki" line.
- AC-3 When a sync finishes, the cards it added animate from "Cards" into "Already synced cards" (a short ease-out move or crossfade; under Reduce Motion, a fade only). The waiting count and the summary stay as today.
- AC-4 Both sections keep their order (newest first) and the existing row look. The synced section may use a quieter style, as the design skills suggest.
- AC-5 Tests:
  - A unit test for the split: a small pure function, given cards with mixed statuses, returns the two lists and their order.
  - A new UI test class `SyncSyncedSectionUITests` needs a synced card without desktop Anki. Seed one with a new Debug launch flag `-uiTestingSyncedCard` (with `-uiTesting`, it inserts one synced `PendingCard`, documented in CLAUDE.md like the other flags) or the nearest existing seeding route.
  - With one waiting card from the mining flow, the test checks:
    - the synced card is under `sync.syncedSection`, and the waiting card is under "Cards";
    - the synced row has no `sync.card.edit` or `sync.card.delete`, and a swipe shows no Delete;
    - tapping the synced row opens `sync.preview` without `sync.edit…` controls.

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/SyncSyncedSectionUITests ClipDeckUITests/SyncDeleteConfirmUITests ClipDeckUITests/SyncCardPreviewUITests ClipDeckUITests/MiningFlowUITests"`. It must be green for the pushed headSha.
- Evidence: a screenshot of the Sync screen with both sections.

### Agent notes
- Depends on: T-053, and through it T-052. All three edit `Features/Sync/SyncView.swift`, so build them one after another.
- Brent (2026-11-30): there is no Move button ("move" was a typo for "remove"). Synced cards are read-only, and edits never go to Anki.
- Duplicates ("Already in Anki") stay in "Cards", because T-052 lets you edit one and send it again. Only the synced status goes to the new section (Brent agreed, 2026-11-30).
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `choreograph`). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- The Debug seeding flag goes in `App/` next to the other `-uiTesting` flags. It is test-only and must stay behind `#if DEBUG`.

### Out of scope
- Deleting or editing synced cards, or notes in Anki.
- Clearing or archiving the synced section.
