---
id: T-054
title: "Synced cards move to an \"Already synced cards\" section and are locked"
lane: frontend
depends_on: [T-053]
status: building
round: 1
base_sha: 0d28a0604913f520d5defcee95ed114f1e6db87d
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

## Implementation notes (round 1)

What changed
- `CardSections` (Models.swift): pure split, both lists newest first; only `.synced` goes to the second list (duplicates stay in Cards).
- `SyncView`: "Cards" lists `unsynced`, a new section "Already synced cards" (`sync.syncedSection`, hidden when empty) lists `synced`. Synced rows: sentence in InkSoft, no pencil/trash (existing `status != .synced` guard), no swipe action (swipe only on the Cards section). Tap opens T-052's read-only preview (no Edit/Delete there already).
- Motion: `.animation(.easeOut(duration: 0.25), value: synced ids)` on the List and `.transition(.opacity)` on rows, so rows cross-fade between sections when a sync ends. Opacity only, so Reduce Motion needs no second variant.
- Debug flag `-uiTestingSyncedCard` (ClipDeckApp.swift `LaunchFlags`, `UITestSeeder.seedSyncedCard` in RootView.swift, inside `#if DEBUG`); documented in CLAUDE.md and docs/DESIGN.md.
- Tests: `CardSectionsTests` (unit), `SyncSyncedSectionUITests` (new class, shard 4): section order by frame, one Edit and one Delete button only, no Delete on swipe, read-only preview.

Skills used
- impeccable: Operate mode, reused the existing section and row; kept the change inside the Sync list. Synced rows made quieter (InkSoft sentence), nothing new invented.
- animate: gate = occasional (after a sync), purpose = state indication; SwiftUI implicit animation, opacity only, ease-out 0.25 s.
- choreograph: one relationship (rows leave Cards while appearing in the synced section together); no stagger, no sequence.
- emil-design-eng and apple-design: ease-out not ease-in, under 300 ms, interruptible implicit animation, reduced motion = fade only (already all we do).
- gestures: no new gesture; swipe removed from synced rows on purpose (locked).
- taste-skill:design-taste-frontend: a web-site skill, little applies to an iOS list; used to confirm no decoration and a quieter secondary section.
- mobbin:redesign-screen: tried once (search_screens); it asks for a paid plan, so Mobbin was not used and no reference screens are cited.
- Not run: `xcodegen` (not installed) and any compile (Windows). Changed Swift files re-read for brace and quote balance.

16 rules check: 1 no new shapes; 2 alpha borders unchanged; 3 no new colours (Theme.inkSoft); 4 icon stroke unchanged; 5 n/a; 6 no icon swap; 7 existing tokens in dark mode; 8 n/a; 9 n/a; 10 no new numbers; 11 no new shadows; 12 n/a; 13 no menu added; 14 ease-out; 15 rows keep the DeckPressStyle shrink; 16 whole-row hit area unchanged, pencil and trash stay 44 pt.

For the tester
- CI: ClipDeckTests (CardSectionsTests), UI SyncSyncedSectionUITests, SyncDeleteConfirmUITests, SyncCardPreviewUITests, MiningFlowUITests.
- Look closely: the header `sync.syncedSection` is looked up as `descendants(matching: .any)`; unverified that iOS exposes the header Text identifier. The row cross-fade was never seen running (no Mac); a SwiftUI List may move rows with its default move instead.
- Gotchas: a duplicate stays in Cards (agreed 2026-11-30). A real sync can't run in UI tests (needs desktop Anki), so the animated move is covered by reasoning only.
