---
id: T-050
title: "A tidy, good-looking Shows / Subtitles switch on the home screen"
lane: frontend
depends_on: []
status: todo
round: 0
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
