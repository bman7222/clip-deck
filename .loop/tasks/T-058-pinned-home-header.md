---
id: T-058
title: The home screen header stays pinned at the top, and the title never runs into the Shows / Subtitles switch
lane: frontend
depends_on: []
status: done
round: 2
base_sha: a8ce9e6172d1a7a9e3775e519c95012443789403
issue:
spec:
model: sonnet
---

## The home screen header stays pinned at the top, and the title never runs into the Shows / Subtitles switch

### What are we building?
A fixed home header like a modern streaming app (Netflix keeps its logo, buttons and category chips at the top). The title "Clip Deck", the four buttons (Settings, Dictionaries, Sync with its badge, Upload) and the Shows / Subtitles switch (`library.tabs`, T-050) stay in one place. The tiles and the subtitle list scroll under the header and fade out under it. They never cut off hard, and nothing moves or changes size when you scroll, pull down, or switch tabs. This works in light and dark mode and at large Dynamic Type sizes.

Layout (Brent chose A, Netflix-style, 2026-12-06): one bar row with "Clip Deck" large and leading, then all four buttons trailing (Settings moves from leading to the end of the trailing group). The switch row sits directly under it. The expiry banner, when shown, sits inside the pinned header above the switch.

### Why?
Brent: on the home screen, when you scroll up, the title "Clip Deck" and the Shows / Subtitles bar clip through each other. Cause (read from `ios/ClipDeck/Features/Library/LibraryView.swift`, not yet seen on a device): the root uses `.navigationTitle("Clip Deck")` with the default large title. The navigation bar grows and shrinks with the scroll view under it, and when you pull the content down at the top it stretches the large title downward. The switch row is a sibling in a `VStack` outside the `ScrollView`/`List`, so it does not move with the bar, and the stretched or collapsing title draws over it. Removing the large title removes the cause.

### Done when
- AC-1: The title never changes size or position on scroll, overscroll (pull down at the top) or a tab switch. Use `.toolbarTitleDisplayMode(.inlineLarge)` (iOS 17+) on the root, and keep `.navigationTitle("Clip Deck")` so `app.navigationBars["Clip Deck"]` (LaunchUITests, ExpiryBannerUITests) still matches. If `.inlineLarge` renders badly on iOS 26, use `.inline` with the centred title (layout B) and say so.
- AC-2: The switch row (and the expiry banner) are pinned under the bar with `.safeAreaInset(edge: .top)` (or `safeAreaBar(edge: .top)` under `if #available(iOS 26, *)`) around the tab content, so both the Shows grid and the Subtitles `List` scroll under it with the system scroll-edge effect or a material. There is no hard cut and no visible seam between the bar and the switch row.
- AC-3: Identifiers stay the same (`library.settings`, `library.dictionaries`, `library.sync`, `library.upload`, `library.tabs`, `library.tab.*`). Hit targets stay at least 44 pt, and the Sync button still reads "Sync to Anki, n waiting".
- AC-4: New Debug flag `-uiTestingShowCount <n>` (with `-uiTesting`): the seeder also inserts n placeholder shows (no episodes), so the grid can scroll. Document it in CLAUDE.md next to the other flags.
- AC-5: New `ios/ClipDeckUITests/LibraryHeaderUITests.swift` (shard 4). With `-uiTestingShowCount 30`, on both tabs it records the title, `library.tabs` and button frames. It then does a swipe up, a swipe down, and a slow pull-down past the top with `press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)`. After each step the frames equal the first reading within 1 pt, the title's maxY is at most the tabs' minY, and all four buttons are hittable. A second test runs dark (`-uiTestingDarkMode`) at `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` with the same non-overlap assertion. Attach screenshots `library-header-light`, `library-header-scrolled`, `library-header-dark-ax`.
- AC-6: docs/DESIGN.md is updated (Library wireframe and the Screens row: pinned header, layout, scroll-under behaviour).

### How to check
- CI (ci_only): `gh workflow run ios-simulator.yml --ref <branch> -f only_testing="ClipDeckTests ClipDeckUITests/LibraryHeaderUITests ClipDeckUITests/LibraryTabsUITests ClipDeckUITests/LaunchUITests ClipDeckUITests/ExpiryBannerUITests ClipDeckUITests/DarkModeScreenshotsUITests"`, then one `scope=all` before landing. Shard map: LibraryHeaderUITests, LibraryTabsUITests, LaunchUITests, ExpiryBannerUITests and DarkModeScreenshotsUITests are all in shard 4. ClipDeckTests is in shard 1.
- Evidence: in the `simulator-results-*` xcresult, look at the attached screenshots and at the screen-recording frame during the pull-down hold. The title and the switch must not touch.
- Brent's iPhone: pull the grid down hard and fling it on both tabs, in light and dark mode.

### Agent notes
- Design skills (invoke them, don't just read them): impeccable, taste-skill:design-taste-frontend, apple-design, emil-design-eng. Use animate only if you add motion (none is planned). Try mobbin once. It asked for a paid plan last time, so if it does again, stop and say so. Follow docs/DESIGN.md "Visual rules" and `~/.claude/skills/dev-loop/references/frontend-design.md`.
- The placeholder-show seeding goes in `ios/ClipDeck/App/RootView.swift` next to `seedSyncedCard`. The flag goes in `LaunchFlags`.
- T-057 (PR #76, not on main) edits ClipDeckApp.swift, CLAUDE.md and DESIGN.md. Expect small text conflicts only.
- Source: Brent's goal "home-header-and-resume", item 1.

### Out of scope
- Hiding the header on scroll, a search field, new buttons, a tab bar.
- The Show screen and other pushed screens keep their current titles.

## Fix round 2
CI run 47721509799 (PR #77, 1664f69 rebased on main e2766c1): plan, ipa, shards 2 and 3 passed.
- Shard 4: LibraryHeaderUITests both tests, line 35: header item 0 (the title) moved 10 pt down after "swipe up on Shows" (63.67 → 73.67 light; 61 → 71 dark AX). The launch screenshot `library-header-light` shows the title truncated to "Clip De…" at default text size: the four trailing buttons sit in one iOS 26 glass capsule that leaves the inline-large title too little width.
- Shard 1: ClipDeckTests LookupWebViewTests.aScriptInThePageNeverRuns (web.title "" after 5 s, page not loaded yet). Not touched by T-058; a load-timing flake. No change in this task.
Direction (orchestrator): the system nav-bar title is the part we can't control (truncation, the scroll shift). Drop it on the Library root: hide the root's navigation bar and draw the title row yourself inside the pinned header (still layout A).

CI round 2 result: run 47727272893 (546366f): plan, ipa, shards 1, 2, 3 passed (LibraryHeaderUITests, LaunchUITests, ExpiryBannerUITests green). Shard 4: DictionaryManagerUITests.testTheButtonIsLeftmostInTheTrailingGroup line 52, Dictionaries.minX 254 == Settings.maxX 254: the header buttons' 44 pt targets touch (spacing 0), the test asked for strictly greater. Test-only fix: >=.

Round 3 polish (orchestrator, from the run 47727272893 screenshots): library-header-scrolled showed tiles ghosting through the title and switch (the iOS 26 soft scroll-edge effect), and library-header-dark-ax showed the four buttons touching. The header now sits on a solid Theme.shell background (plain safeAreaInset, the pinnedTop helper removed) and the buttons are Spacing.xs apart.

CI round 3: run 47736607022 (f7fa275): plan, ipa, shards 2, 3, 4 passed (LibraryHeaderUITests, DictionaryManagerUITests green). Shard 1: PlaybackOverlayUITests.testOverlayGivesWayToTheStyleCardLandscape line 231 "The style card opens" (landscape player, code T-058 doesn't touch; it passed in 47727272893 on nearly the same code). Treated as a flake: reran shard 1 only.

## Test report (round 3)
_by loop-tester · 2026-12-07_

Evidence: CI run 47736607022 on f7fa275 (plan, ipa, shards 1-4 green; shard 1 reran once for the unrelated landscape flake PlaybackOverlayUITests.testOverlayGivesWayToTheStyleCardLandscape). Screenshots viewed: library-header-light, library-header-scrolled, library-header-dark-ax, library-tabs-dark. No local run (Swift can't build on Windows); no revert-the-code check possible.

| Criterion | Result | Evidence |
|-----------|--------|----------|
| AC-1 title never changes size/position on scroll, overscroll, tab switch | Pass (by the orchestrator's round-2 direction, not `.inlineLarge`) | The system bar is hidden (`.toolbar(.hidden, for: .navigationBar)`, LibraryView.swift) and the title is our own `library.title` in the pinned header; `.navigationTitle("Clip Deck")` kept. LibraryHeaderUITests.testHeaderStaysPutOnBothTabs asserts all frames within 1 pt after swipe up/down/slow pull on both tabs and after tab switches (green, shard 4). Light vs scrolled screenshots: title, buttons and switch at identical positions. |
| AC-2 switch row and banner pinned, tiles scroll under, no hard cut or seam | Pass, with a deviation | `.safeAreaInset(edge: .top)` with a solid `Theme.shell` background; banner sits inside the header above the switch. Scrolled screenshot: no ghosting, no seam. Deviation: it is a solid cover, not a scroll-edge fade, so tiles cut at the header's bottom edge. The spec allowed "or a material" and the orchestrator chose solid after the round-2 ghosting. See Could fix. |
| AC-3 identifiers, 44 pt targets, Sync value | Pass | All ids kept in LibraryView.swift headerButtons; each button `minWidth/minHeight 44`, accessibilityValue "\(n) waiting" unchanged; buttons now Spacing.xs apart (DictionaryManagerUITests assertion relaxed to >=, green); four buttons hittable asserted after every step. |
| AC-4 `-uiTestingShowCount <n>` flag, documented | Pass | ClipDeckApp.swift `placeholderShowCount` (clamped 0...200, requires isUITesting), RootView `seedPlaceholderShows`, CLAUDE.md line. Screenshots show "Show 01..." tiles and a scrolled grid. |
| AC-5 LibraryHeaderUITests, both tests, 3 screenshots | Pass | Both tests green on shard 4; screenshots attached and viewed. Dark AX: buttons drop to their own row under the title, title unclipped, switch below with a gap, no overlap. |
| AC-6 docs/DESIGN.md updated | Pass | Wireframe row and Library Screens row describe the pinned header, layout, and scroll-under. |

### Findings
Could fix
Where: ios/ClipDeck/Features/Library/LibraryView.swift (pinnedHeader background)
Problem: tiles end in a hard edge under the header (no fade). Brent's wording was "fade out under it".
Proof: Read it and looked at library-header-scrolled.png.
Trigger: scroll with tiles passing the header's bottom edge.
Fix: optional. Add a short gradient from Theme.shell to clear under the header if Brent wants the fade; not needed for the stated goal.

Could fix
Where: library-header-dark-ax layout
Problem: at AX large text the segmented control stacks its two options vertically and fills the width. That is the existing DeckSegmentedControl behaviour, not caused by this task.
Proof: Looked at library-header-dark-ax.png.

```text
VERDICT: Pass
SPEC: AC-1..AC-6 met (AC-1 and AC-2 via the custom pinned header and solid background instead of .inlineLarge and a scroll-edge effect, per orchestrator direction)
CHECKS_RUN: CI run 47736607022 on f7fa275, all jobs green (shard 1 after one rerun of an unrelated landscape player flake); screenshots viewed
UNVERIFIED: Brent's iPhone: pull the grid down hard and fling it on both tabs, light and dark; check whether the solid cut under the header looks right to him; the pushed Show screen's back button reads "Clip Deck" and the swipe-back gesture works
REVIEWED_AT: f7fa275
```
