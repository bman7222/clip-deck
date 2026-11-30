---
id: T-048
title: "Plus and minus buttons in the subtitle style menu clearly react to every tap"
lane: frontend
depends_on: []
status: todo
round: 0
base_sha:
issue: 56
spec:
model:
---

## Plus and minus buttons in the subtitle style menu clearly react to every tap

### What are we building?
Stronger feedback for the stepper buttons in the portrait Subtitle style sheet: the minus and plus of Size, Weight, Outline and Background, and the outline colour swatches. Today a tap gives only a slight 0.92 shrink, and the value changes quietly, so it's hard to tell that a tap registered.

### Why?
Brent found the plus and minus buttons gave too little visual feedback. Every tap should be visible on the button and on the value it changed.

### Done when
- AC-1 A press on a stepper button is clearly visible: a deeper shrink, a top highlight and a fill change (rule 15). The release springs back with an ease-out or spring, not a stop.
- AC-2 Each change visibly reacts on its value (`subtitleStyle.<id>Value`): for example the digits roll in the direction of the change and the value briefly emphasises (scale or colour pulse). Each change plays a matching haptic (`.sensoryFeedback(.increase/.decrease)` or similar).
- AC-3 Reaching a limit is felt, not just shown: the last allowed tap gives a distinct cue (for example a firmer haptic or a small "bump"), then the button dims as it does today.
- AC-4 The outline colour swatches show selection with an animated ring or check that moves to the tapped swatch (respecting Reduce Motion), plus the same press feedback.
- AC-5 The new feedback lives in the shared style-menu control (`StyleIconButton` and/or a new stepper button style in `DesignSystem/Components.swift`), so the landscape card (T-049) gets it for free. It doesn't change `DeckIconButtonStyle` for buttons outside the style menus. Under Reduce Motion there is no scale or movement, only opacity or colour.
- AC-6 Identifiers, labels, spoken values and limits are unchanged. A new UI test class `SubtitleStepperFeedbackUITests` opens the sheet and, for Weight and Background, taps plus to the limit and back. It checks that each value text changes on every tap and that the button disables exactly at the limit. `SubtitleWeightOutlineUITests`, `SubtitleStyleSheetTesterUITests` and `SubtitleStyleUITests` still pass.

### How to check
- Scan the changed Swift files for odd `"` counts before pushing.
- CI: run `gh workflow run ios-simulator.yml --ref <branch> -f scope=tests -f only_testing="ClipDeckTests ClipDeckUITests/SubtitleStepperFeedbackUITests ClipDeckUITests/SubtitleWeightOutlineUITests ClipDeckUITests/SubtitleStyleSheetTesterUITests ClipDeckUITests/SubtitleStyleUITests ClipDeckUITests/MoveTextUITests"`. It must be green for the pushed headSha. MoveTextUITests is in the list because the Move-Text arrows also use `StyleIconButton`.
- Evidence: the xcresult screen recording shows the press and value reaction. Brent checks the haptics on his iPhone.

### Agent notes
- Depends on: None.
- Design (Brent's global rule for every UI and animation task): **invoke** these skills; reading them is not enough. Use `/impeccable`, Emil Kowalski's skills (`/animate`, `emil-design-eng`, `gestures`), `/taste-skill:design-taste-frontend`, `/mobbin:redesign-screen` and the other `mobbin:*` skills, plus the other front-end skills that fit (`apple-design`, `find-animation-opportunities`, `review-animations`). Mobbin: try it once. If it asks for a paid plan, stop using Mobbin for the rest of this task and say so in the Implementation notes. Follow docs/DESIGN.md and `~/.claude/skills/dev-loop/references/frontend-design.md` (all 16 rules). In the Implementation notes, name each skill used and what it changed.
- Code: `Features/Player/SubtitleStyleSheet.swift` (`StyleIconButton`, `stepperSection`, `outlineSwatch`), `DesignSystem/Components.swift` (`DeckIconButtonStyle`, `deckChip`).
- The sheet already animates `stored` with a 0.18 s ease-out and uses `.contentTransition(.numericText())`. Build on these rather than adding a second animation that fights them.
- `StyleIconButton` is also used by the Move-Text arrows and the landscape card. The new feedback may show there too, and that is intended.
- Update docs/DESIGN.md "Subtitle style menu" with the feedback rules.

### Out of scope
- Hold-to-repeat on the steppers.
- New controls in the landscape card (T-049).
- Changing step sizes or limits.
