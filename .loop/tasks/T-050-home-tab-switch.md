---
id: T-050
title: "A tidy, good-looking Shows / Subtitles switch on the home screen"
lane: frontend
depends_on: []
status: review
round: 1
base_sha:
issue: 58
spec:
model:
---

## A tidy, good-looking Shows / Subtitles switch on the home screen

### What are we building?
A redesigned switch between Shows and Subtitles at the top of the Library. Today it is the system segmented picker (`.pickerStyle(.segmented)`). On iOS 26 it stretches across the screen and its selection blob over-expands when touched, which looks odd next to the app's own tiles and chips.

### Why?
It is the first control on the home screen. Brent wants it to look deliberate and match the rest of the app's design.

### Done when
- AC-1 The system segmented picker is replaced by a house control in `DesignSystem/` (for example `DeckSegmentedControl`). It sizes to its two labels plus padding (not edge to edge) and sits centred or leading as the design pass decides. It is at least 44 pt tall, and its height and width don't change while it is pressed.
- AC-2 The selected segment is a pill that slides to the tapped segment with a spring (a `matchedGeometryEffect` or similar), with a press shrink and top highlight on the tapped label (rule 15). Under Reduce Motion the pill moves without a spring or crossfades. Colours come from Theme tokens only, with an alpha border (rule 2) and concentric radii (rule 1).
- AC-3 It works in light and dark mode, and at the largest accessibility text size the labels don't truncate (it may grow taller).
- AC-4 VoiceOver reads it as tabs: each segment is a button labelled "Shows" or "Subtitles" with the selected trait on the current one. The container keeps `library.tabs`, and the segments are `library.tab.shows` and `library.tab.subtitles`.
- AC-5 Switching shows the same content as today (the shows grid or `SubtitleBrowserView(folder: "Subtitles")`), and the choice still starts on Shows at launch.
- AC-6 A new UI test class `LibraryTabsUITests` checks that `library.tabs` is narrower than 80 % of the window width. It taps `library.tab.subtitles`, checks the subtitle browser shows and the segment is selected, taps back to Shows and checks that the Sample Show tile shows. It attaches light and dark screenshots of the Library (dark via `-uiTestingDarkMode`).

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/LibraryTabsUITests ClipDeckUITests/LaunchUITests ClipDeckUITests/MiningFlowUITests ClipDeckUITests/DarkModeScreenshotsUITests"`. It must be green for the pushed headSha.
- Evidence: the light and dark Library screenshots in `simulator-results-1`.

### Agent notes
- Depends on: None.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `pick-ui-library` if a reference helps). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- Code: `Features/Library/LibraryView.swift` (around lines 39-45). No existing UI test reads `library.tabs`, so nothing else breaks.
- Reuse the existing chip look (`deckChip`, `DeckPressStyle`, Theme tokens) instead of inventing new colours, and record the new component in docs/DESIGN.md "Components".

### Out of scope
- Swiping between the two tabs.
- Changing the shows grid or the subtitle browser.
- The navigation bar buttons.

## Implementation notes (round 1)

Built `DeckSegmentedControl` (new, `ios/ClipDeck/DesignSystem/DeckSegmentedControl.swift`) and swapped it into `LibraryView` in place of the system segmented `Picker`. Leading-aligned (matches the large title and tile edge), width = labels + 16 pt padding each, track 44 pt tall (4 pt padding + 36 pt segments). Pill is aqua with white text, slides with a matched-geometry spring (0.3 s, bounce 0.15); 0.15 s ease-out under Reduce Motion. Press = `DeckPressStyle` (0.96 shrink + top highlight + faint wash); scale doesn't touch layout, so size is constant while pressed. Both labels share one weight so a selection change never shifts width. At accessibility text sizes the segments stack (`AnyLayout`) at full width, no truncation. Each segment is a Button with `.isSelected` trait; ids `library.tabs` (container), `library.tab.shows`, `library.tab.subtitles`. Content switch and the Shows-at-launch default are unchanged. No existing UI test used the picker (grepped all of `ClipDeckUITests`: no `segmentedControls`, `"Shows"`, `"Subtitles"` or `library.tabs`), so nothing to migrate.

Files: `ios/ClipDeck/DesignSystem/DeckSegmentedControl.swift` (new), `ios/ClipDeck/Features/Library/LibraryView.swift`, `ios/ClipDeckUITests/LibraryTabsUITests.swift` (new: narrower than 80 % of the window, Subtitles then Shows round trip, selected state, light and dark screenshots), `docs/DESIGN.md` (Components entry, wireframe).

Checks: Windows, no Mac, nothing compiled. Read the Swift by eye and scanned for odd quote counts. CI only: ClipDeckTests, LibraryTabsUITests, LaunchUITests, MiningFlowUITests, DarkModeScreenshotsUITests (not run by me; the push does not trigger it on a non-main branch per CONTEXT, but the orchestrator said the push starts CI).

Skills invoked (Skill tool) and what each changed:
- impeccable: Operate-mode brief: precision over expression; reuse the existing chip look and tokens, no new colours; record the component in DESIGN.md.
- animate: gate = occasional, purpose = state indication plus feedback; chose a spring (interruptible, retargets mid-flight) for the pill, 0.3 s, bounce 0.15, ease-out fallback under Reduce Motion; transform-only press.
- emil-design-eng: press scale 0.96 as in the other controls, no scale(0), nothing animated on layout properties other than the matched pill; same weight on both labels so width never jumps.
- apple-design: pill is driven by a spring that carries velocity if the user taps again mid-slide (interruptible); highlight on press-down; Reduce Motion becomes a short fade-ish ease, not zero feedback.
- taste-skill:design-taste-frontend: web-page oriented; used only its "one system, equal edges, plain labels, no caption" rules: one control style, leading edge equals tile edge, plain "Shows"/"Subtitles" labels.
- mobbin:redesign-screen: invoked; its first Mobbin search (search_screens, iOS segmented control) returned "Mobbin MCP requires a paid plan", so Mobbin was not used for the rest of the task and no reference screens were cited. Decisions rest on the existing app components and the skills above.

The 16 rules:
1 Concentric radius: pass (track 14 = pill 10 + 4 padding).
2 Alpha borders: pass (`DeckSurfaceEdge`, Ink 10 %).
3 oklch: n/a (no new colours; Theme tokens only).
4 Icon stroke matches type: n/a (no icons).
5 Fade, don't cut: n/a (no scrolling strip).
6 Icon swaps blur: n/a.
7 Depth in dark mode: pass (track is a lighter Ink layer; pill is a solid accent, shadow is a bonus only).
8 dvh: n/a (native).
9 Multiply: n/a.
10 Tabular numbers: n/a (no numbers).
11 Layered shadows: pass (`layeredShadow` on the pill).
12 Balanced wrapping: partial (labels are single words; at accessibility sizes they are stacked so they never wrap).
13 Menus grow from trigger: n/a.
14 Ease out: pass (spring; ease-out under Reduce Motion).
15 A press is a shrink: pass (`DeckPressStyle`: 0.96 plus top highlight).
16 Bigger hit areas: partial (control 44 pt tall, segments 36 pt tall plus the 4 pt rim of the track that does not take taps; the tap area is the full label width).

What the tester should look at: the pill's slide on CI screenshots is static, so check the unselected InkSoft label contrast on the track, white on aqua in dark mode (same pairing as the active icon chips), the stacked layout at an accessibility size, and that `library.tabs` frame (union of the two segments) is under 80 % of the window.

Gotchas: XCUITest reports the container's frame as the union of its children, so the 44 pt track height cannot be asserted; the test checks the segment height (36) instead. `AnyLayout` swap changes layout identity at the accessibility threshold, so the pill may jump once when the text size changes live; not animated. Unverified API: none beyond iOS 17 (`AnyLayout`, `matchedGeometryEffect`, `spring(duration:bounce:)`).

## Fix round 2

Finding: shard 4 of CI run 46407820422 failed LookupModeUITests.testHoldingAWordThenDraggingAHandleUpdatesThePopupLandscape (popup stayed on "元気 げんき" after the end-handle drag).

Diagnosis (no product change; nothing in T-050 reaches that screen):
- The run did not fail twice on this test. Attempt 1 failed only this test (every other shard-4 test passed, including the portrait twin and every other LookupMode test). Attempt 2 never ran tests: its shard-4 log stops at "xcodebuild: error: Could not resolve package dependencies ... RPC failed; curl 56 Recv failure: Operation timed out", an infrastructure failure.
- I downloaded simulator-results-4 for the failing run and for T-048's passing run 46407927624 and compared the `lookup-mode-selection-tree` attachment. Geometry is identical in both: window 874x402, `player.subtitle` {278.7,250.3,97x24}, `lookup.popup` {276.7,76,300x150.3}, bottom bar from y 282.3, side panel and handle in the same place. Only the outcome differs (passing run: popup value became "No entries for 元気です", so the drag moved the selection handle; failing run: the drag did not grab the handle). So the popup, bars and line are not covering the handle, and the layout did not change.
- In the failing tree the Library is not in the accessibility hierarchy while the player is pushed (only the player's views), so `DeckSegmentedControl` (matchedGeometryEffect, `layeredShadow`, `DeckPressStyle`) is not present in the screen being driven. It runs no animation unless tapped, and it is created in the Library only. `git diff 88f4288` touches no player, popup, gesture or shared style code: the only shared files are the new `DeckSegmentedControl.swift` (unused outside the Library) and `LibraryView`'s switch.
- Test order: LibraryTabsUITests (portrait; dark launch uses a launch-argument-only colour scheme, nothing written to defaults or the simulator) runs first alphabetically in shard 4 but six launches and many classes before LookupModeUITests, each a fresh app launch.
- The drag is `press(forDuration: 0.3, thenDragTo:)` on a 97 pt line at the handle's pixel position, a timing-sensitive UIKit selection-handle grab, the same family as the "lost taps" flakes in CONTEXT.md.

Result: no root cause found in T-050, so no code change and the LookupMode test is untouched. This push is notes only, so CI runs again on the same code. If this test fails again with the same geometry, it is a flake on main's code path, not this PR.
