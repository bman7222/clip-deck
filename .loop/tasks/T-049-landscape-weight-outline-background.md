---
id: T-049
title: "Change weight, outline and background from the landscape style card"
lane: frontend
depends_on: [T-048]
status: review
round: 1
base_sha:
issue: 57
spec:
model:
---

## Change weight, outline and background from the landscape style card

### What are we building?
A button on the landscape subtitle style card (the "Aa" card) that opens a second page of controls: font weight, outline width and colour, and background darkness. Today these exist only in the portrait sheet, so in landscape you can only toggle Bold and change the font and size.

### Why?
Brent watches in landscape and wants to adjust the font weight there without rotating the phone. The card is missing Outline and Background too, so they come along.

### Done when
- AC-1 The card's first page gains one button (a clear icon of the builder's choice, label "Weight and outline", identifier `subtitleStyle.card.more`) in every `ViewThatFits` layout. Tapping it swaps the card's content to a second page with a short transition that grows from the button (rule 13). Tapping Back (`subtitleStyle.card.back`) returns to the first page. Done still closes the card from either page.
- AC-2 The second page has Weight minus/plus with its value (Regular to Heavy), Outline minus/plus with its value and the four colour swatches (disabled while the outline is 0), and Background minus/plus with its value. Every control uses the same identifiers, labels and spoken values as the portrait sheet (`subtitleStyle.weightDown|weightUp|weightValue`, `outlineDown|outlineUp|outlineValue`, `outlineColor.<name>`, `backgroundDown|backgroundUp|backgroundValue`) and T-048's press feedback.
- AC-3 Each value is visible as short text beside its stepper, because minus and plus alone don't say what they change. Every change shows on the line above at once.
- AC-4 The second page fits the bars' look and insets (`Color.black.opacity(0.55)`, dark scheme, safe area and panel-handle insets) with 44 pt targets. Use `ViewThatFits` so it also fits with the side panel open. The line stays visible above the card.
- AC-5 Rotating, Done, or tapping the video closes the card as today. The card always reopens on the first page.
- AC-6 A new UI test class `SubtitleStyleCardMoreUITests` rotates to landscape with `UITestSupport.rotateToLandscape` and opens the card. It opens the second page, steps Weight up and checks `subtitleStyle.weightValue`. It steps Outline down to 0 and checks the swatches are disabled. It steps Background up and checks the value. It goes Back and checks that the first page's `subtitleStyle.sizeUp` is hittable. It reopens the card and checks it starts on the first page. `SubtitleStyleCardUITests` and `SubtitleStyleCardTesterUITests` still pass.

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/SubtitleStyleCardMoreUITests ClipDeckUITests/SubtitleStyleCardUITests ClipDeckUITests/SubtitleStyleCardTesterUITests"`. It must be green for the pushed headSha.
- Evidence: in landscape, use `XCUIElement.screenshot()` of `subtitleStyle.card` on both pages, plus `app.debugDescription` frames (see CONTEXT.md Learned about landscape screenshots).

### Agent notes
- Depends on: T-048 (the shared stepper feedback in `StyleIconButton`).
- Brent's idea: "a button on the landscape style card that opens a weight customizer". A second page on the same card follows it and keeps one menu at a time. Don't add a sheet over the video.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `choreograph`). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- Code: `Features/Player/SubtitleStyleCard.swift`; the stepper logic is in `SubtitleStyle` (`stepWeight`, `stepOutline`, `stepBackground`, `can…` flags, `…Text`/`…Spoken`). Reuse it, and lift the sheet's `outlineSwatch` into a shared view if both need it.
- Identifiers are shared with the portrait sheet, but only one of the two is ever on screen, so tests can't see duplicates.
- The card height changes the line's bottom obstruction. Check that the line still clears the card on the second page (the player measures the card).
- Update docs/DESIGN.md "Landscape card", and remove the "doesn't have them yet" sentence.

### Out of scope
- Any change to the portrait sheet.
- The Move-Text card.

## Implementation notes (round 1)
What changed: `SubtitleStyleCard` has a `Page` state (`.style`, `.more`). The first page gains `subtitleStyle.card.more` (`slider.horizontal.3`, label "Weight and outline") in both ViewThatFits layouts (row of 10; rows of 5 and 5). The second page is Back, Weight, Outline + swatches, Background, Done in four ViewThatFits layouts (1 row, 2, 3, 4 rows). `StyleValueText` and `OutlineSwatchButton` were lifted out of the portrait sheet into `SubtitleStyleSheet.swift` and the sheet now uses them (same identifiers, behaviour, haptics, ring). The card is destroyed on close, so it always reopens on page 1.
Files: ios/ClipDeck/Features/Player/SubtitleStyleCard.swift, SubtitleStyleSheet.swift, ios/ClipDeckUITests/SubtitleStyleCardMoreUITests.swift (new), docs/DESIGN.md.
Checked: read the Swift by eye; nothing compiled (Windows). CI only: all Swift, UI tests (only_testing in the task).
Skills invoked: impeccable (Operate mode; keep the card's native dark bar look, no new tokens, value shown as text so a stepper says what it changes), animate (page swap: occasional tier, purpose spatial consistency, 0.3 s spring from the bottom, opacity-only under Reduce Motion), emil-design-eng (origin-aware scale 0.94 not 0, interruptible spring not keyframes, press feedback reused), gestures (no drag added; rule: springs for interruptible taps, so a quick Back mid-swap retargets), apple-design (spatial consistency, same path in and out, 44 pt targets), taste-skill:design-taste-frontend (web-oriented; used only for the anti-generic check: no extra decoration, one system, no captions), mobbin:redesign-screen (tried once via search_screens: "requires a paid plan"; not used further).
Rules: 1 concentric radius n/a (reused chips); 2 alpha borders pass (swatch ring/border alpha); 3 oklch n/a (Theme tokens); 4 icon stroke pass (bold rounded icons like the other buttons); 5 fade ends n/a; 6 icon swaps blur partial (pages cross-fade, no blur); 7 dark depth pass (lighter chips on the 55% bar); 8 dvh n/a (safe-area insets); 9 multiply n/a; 10 tabular numbers pass (`monospacedDigit`); 11 layered shadows n/a; 12 balanced wrapping n/a (single-line labels); 13 grow from trigger partial (anchor is the bottom near the button, not its measured centre); 14 ease pass (spring / ease-out); 15 press shrink pass (T-048 strongPress); 16 44 pt pass.
For the tester: check the 4 layouts at 50 % panel on iPhone 17 Pro (widest row is Outline + 4 swatches, about 350 pt), the line clearing the card on page 2, a quick Back/More double tap, VoiceOver values, Reduce Motion.
Gotchas: swatch row spacing is 0 (44 pt buttons already space the circles). Transition anchor is a fixed UnitPoint(0.6, 1).
