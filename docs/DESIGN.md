# Clip Deck: design

Produced with the `frontend-design` skill, translated to native iOS.

## Subject, audience, primary job

- **Subject:** a pocket study player for anime and drama episodes.
- **Audience:** language learners who already mine with asbplayer and Yomitan on a computer.
- **Primary job:** get from "I want that line" to a saved card in two taps, while the video stays the star.

## Visual direction

The user asked for a feel like the Nintendo 3DS home menu: clear, friendly icons that pop, and rounded squares.

**The memorable element is the player's dual-screen layout.** In portrait the video is the "top screen". Below it, a raised "bottom screen" panel with rounded top corners holds:
- the scrubber and transport (play/pause, offset, subtitles, style);
- the big **Make a Card** button;
- the tap-to-seek subtitle list.

In landscape the video fills the whole screen with no navigation bar. The controls always start hidden, whether you rotate into landscape or open the player with the phone already in landscape. Tapping the video shows translucent controls over it (top bar: back and title; bottom bar: scrubber, transport, Make a Card). The bars lie over the video column and never widen it: with the panel wide, Make a Card goes icon only, and when even that doesn't fit the bottom bar becomes two rows (`⏯ ±0.0s Subs Aa` above an icon-only Make a Card on the trailing side). While playing they fade after 3 s; they stay up while paused, scrubbing, in a sheet, with the subtitles dialog or the subtitle style card (and its font picker) open, or with VoiceOver. The "Aa" button swaps the bottom bar for the style card, and the line moves above it. The subtitle line moves above the bottom bar while the controls show. A button in the top-right of the top bar (`sidebar.right`) opens the subtitle list as a side panel: the video shrinks to the left (about 70 % on a notched iPhone) and the panel takes the right: content width starts at 25 % of the usable width (never under 180 pt) plus the trailing safe-area inset as padding. A grip on the divider (`player.panelHandle`, 44 pt touch area) drags the panel between 180 pt and 50 % of the usable width, double-tap resets it to 25 %, a single tap shows or hides the controls like a tap on the video, and the width is remembered across launches. It holds the problem banner, a compact Make a Card (icon only if too narrow) and the cue list with compact rows (time above the text). The panel stays open when the controls fade, and its open state survives a rotation to portrait and back. The subtitles button in landscape opens a dialog ("Load different subtitles") instead of a menu, so its open state can be tracked and the auto-hide never closes it. Make a Card keeps the controls up while it records. Boldness also goes into the library's glossy rounded-square show tiles, one bright hue each. Everything else is quiet:
- a cool console-grey shell;
- white panels;
- no decorative gradients beyond the single top highlight on tiles.

Choices that avoid the generic defaults: no cream/serif look and no black/acid-green. Colour carries meaning:
- aqua = current/selected/primary action;
- sunflower = waiting to sync;
- red = recording or errors.

## Tokens

| Token | Light | Dark | Use |
|---|---|---|---|
| Shell | #EEF1F4 | #16191E | Screen background (console grey) |
| Panel | #FFFFFF | #23272E | Bottom screen, editor panels, rows |
| Ink | #1D2733 | #E9EDF2 | Primary text |
| InkSoft | #5B6673 | #9AA4B0 | Secondary text, timestamps |
| AccentColor (aqua) | #1A8BC4 | #3DB2E8 | Current line, primary buttons, links |
| Pending (sunflower) | #E0A400 | #F5C02E | Sync badge, "waiting" icons only |
| Danger | #C9302C | #FF6B6B | Recording chip, errors, Re-record |

The show tile hues are the same in both modes: coral, tangerine, leaf, aqua, grape and rose. They are assigned in creation order. They are set in oklch (`Color(oklch:)` in `Theme.swift`) at nearly the same lightness (0.64 to 0.72), so no tile looks heavier than another.

Two alpha tokens come from Ink, so they adapt to light and dark: `Theme.controlFill` (Ink at 7 %, the idle icon-button fill: Shell-like on a light panel, a lighter layer on a dark one) and `Theme.hairline` (Ink at 10 %, every control's border and the landscape bars' inner edge).

**Type roles:** SF Rounded throughout, scaled with Dynamic Type (`Font.system(_:design: .rounded, weight:)`):
- large title: heavy;
- titles and headlines: bold;
- body: regular;
- times: rounded with monospaced digits.

Subtitles default to the system font (Hiragino Sans for Japanese), bold, with a black outline on video. They scale with Dynamic Type through `UIFontMetrics`, times the chosen size (60% to 200%). The font, weight (Regular to Heavy), size, outline (width 0 to 8 % of the point size, in black, grey, navy or wine), an optional black panel behind the line (0 to 100 % opacity, off by default) and place can be changed from the subtitle style menu (see "Subtitle style menu" below).

**Spacing scale:** 4 / 8 / 12 / 16 / 24.

**Corner radii by hierarchy:**
- tiles: 26 (scaled with tile size);
- panels: 22;
- controls: 14;
- chips and icon buttons: 10.

**Code:** `ios/ClipDeck/DesignSystem/` (`Theme.swift`, `Components.swift`) and `Resources/Assets.xcassets` colour sets.

## Clip timeline (Make a Card)

`ClipTimelineView` (`card.timeline`) sits above the Start and End nudge rows. Every rule (window, snapping, handle limits and choice) lives in `ClipTimeline`; the view only draws and passes touches on.

- **Overview strip:** 8 pt tall, the whole episode in Shell, with the clip as an aqua (`Theme.accent`) block. Decorative, hidden from VoiceOver.
- **Zoomed track:** a 28 pt rounded Shell track, full width of the panel minus the handle radius at each end. Solid `Theme.accent` 2×10 pt notches at line edges, a 25 % accent fill between the handles (the notches stay visible inside it), and two 28 pt white handles with a 3 pt accent border and 44 pt hit areas (`card.timeline.start`, `card.timeline.end`). Labels under it show the window's start and end (m:ss.t).
- **Dragging:** one drag on the whole track; `ClipTimeline` picks the handle (nearest, then drag direction), clamps it and snaps it. A bubble (Ink fill, Panel text) above the handle shows its time and stays inside the track's edges. The window re-centres with a 0.2 s ease (none under Reduce Motion) when a drag ends at the window's edge or the range leaves the window, for example after a nudge.
- **Snap chip** (`card.timeline.snap`, value On or Off): on by default, remembered in the standard defaults (`cardEditor.timelineSnap`). With no subtitle lines there are no notches and the chip is disabled.
- **Zoom:** minus and plus buttons (`card.timeline.zoomOut`, `card.timeline.zoomIn`, 44 pt, press-shrink) either side of the Snap chip halve or double the window, held between 1 s (or 1.5 times the clip, so both handles stay on the track) and the whole episode and re-centred on the clip; a button dims at its limit. Snapping works at any zoom (the 10 pt hold is in points, so zoomed in it is a finer time). Pinch is not built.
- **Top bar:** Discard on the left, the Lookup Mode toggle and Save (label "Save", VoiceOver "Save card") grouped on the right so the title keeps its room.
- **One range:** handles and nudge rows both write the editor's `range`, so a drag leaves Save disabled and shows Re-record exactly like a nudge.
- **VoiceOver:** each handle is adjustable by 0.1 s, labelled "Clip start" or "Clip end", with its m:ss.t as the value.

## Components

- `DeckTile`: a rounded-square show icon with a big initial glyph, a top highlight (inset 3 pt, radius 3 pt smaller, so the corners stay concentric), a black 8 % hairline and a layered hue-tinted shadow (three faint shadows, `layeredShadow`). In the Library it is pressed with `DeckPressStyle` (a 0.96 shrink and a top highlight, the same press as the controls). The full-width episode rows use it with `scale: 0.98` (a 0.96 shrink would pull a wide row in by about 7 pt a side) and `wash: 0.06` (a faint Ink tint, because a white top highlight alone doesn't show on a light row). The portrait Subtitles chip is a system `Menu`: its label has no pressed state and gestures on a Menu don't fire on iOS 26, so it keeps the system menu feedback, a documented exception to "A press shrinks".
- `DeckPrimaryButtonStyle`: a filled aqua (or red) block button with a press-scale, a layered tinted shadow and `DeckSurfaceEdge`. Used for Make a Card, Sync, Play clip and Re-record.
- `DeckIconButtonStyle`: a 44×44 rounded-square control on a panel (`deckChip`). Idle = `controlFill` and Ink glyph; active = aqua fill and a white glyph; disabled = 0.45 opacity (the same value as `DeckPrimaryButtonStyle`). The press-scale is skipped under Reduce Motion. The portrait subtitles Menu draws the same chip. The Show screen's per-episode subtitles button uses it too (aqua once subtitles are assigned).
- `DeckSegmentedControl` (T-050, `library.tabs`; segments `library.tab.shows` and `library.tab.subtitles`): the Library's Shows / Subtitles switch, replacing the system segmented picker. It sizes to its labels (16 pt side padding each) and sits at the leading edge, in line with the tiles. Track = `controlFill` with a `DeckSurfaceEdge` alpha hairline, radius `Radius.control` (14); selected pill = aqua with white text, radius `Radius.chip` (10), so 14 = 10 + the track's 4 pt padding (concentric); segments are 36 pt tall, 44 pt with the track, and both labels use one weight so a selection change never moves the width. The pill slides between segments with a matched-geometry spring (0.3 s, bounce 0.15; a 0.15 s ease-out under Reduce Motion). A press is `DeckPressStyle` (0.96 shrink, top highlight, faint wash). At an accessibility text size the segments stack vertically at full width so no label truncates. VoiceOver: each segment is a button with the selected trait on the current one.
- `DeckSurfaceEdge`: every control's edge: a 1 pt `hairline` border and, while pressed, a white top highlight (28 % fading to clear at the middle). The overlay circles use it with a white 18 % border.
- Episode rows (Show screen): on iOS 26 the system disclosure chevron is hidden and the row draws its own bold rounded `chevron.right` in InkSoft, matching the bold title beside it; earlier systems keep the system chevron. Long episode titles wrap in full and are never truncated; the file-status line under them truncates in the middle at 2 lines.
- Counts and times use tabular digits (`monospacedDigit`): episode counts, the pending badge, the offset button, the recording badge and every time label.
- `PendingBadge`: a sunflower count capsule on the Sync button.
- `ErrorBanner`: a red-tinted inline message with an optional fix action.
- `ImportProgressView`: "Converting… n%" in bold rounded type with monospaced digits, an aqua bar and a red Cancel, plus "Keep Clip Deck open until it finishes." Shared by the upload sheet and Missing video.
- `Toast`: a dark capsule confirmation at the bottom ("Card saved. 3 cards waiting to sync.").
- `SelectableText`: outlined or plain selectable text for subtitles (Look Up). With Lookup Mode on it also reports a single tap and a selection, and can draw a highlight behind a range (see "Lookup Mode").
- Empty states use `ContentUnavailableView` with a single action.

## Subtitle style menu

The player's controls row has a `textformat` ("Aa") button, `player.subtitleStyle`, right after the subtitles button. It is a Button (not a Menu) that presents a sheet, idle until the style changes from the default, then aqua like the timing offset button. Landscape shows the same button in the bottom bar, next to the subtitles button in all three `ViewThatFits` rows; it opens the card described below instead of the sheet.

The portrait sheet (`SubtitleStyleSheet`, `presentationBackground(Theme.panel)`) has a first detent sized from the room under the portrait video (window height minus the video's bottom, an 8 pt gap and the system's sheet rise, so it never covers the video; the content scrolls when the room is small, never below 120 pt) plus `.large`. The rise is the OS's, not the app's (about 20 pt for iOS 26's floating sheet; edge-to-edge sheets differ), so the sheet measures its own top once it has settled at the first detent, corrects the detent once (both the detent set and the selection), and keeps the measured rise in `player.styleSheetRise` so later opens are right from the start (landscape: `.large` only), and the navigation back button is hidden while it is open, no background dimming at the first detent so the line can be judged while it changes, and scrolling content under a pinned header (title and Done). Top to bottom:
- Font: one row per preset (Sans, Rounded, Serif), the name and the sample "Aa あア漢字" drawn in that font and in the current weight, so both scripts can be judged. The selected row is aqua with white text, the others Shell with Ink. Under them the "More fonts…" row (`ellipsis.circle`, `subtitleStyle.font.more`) opens the iPhone's own font picker (families only) as a sheet. A picked font takes the place of the preset: the row turns aqua, shows the font's name and the same sample drawn exactly as the line draws it, and "This font has no bold weight." shows under it when the family has no real bold (no faux bold is ever drawn). A face counts as bold by its weight trait (0.3 or more) when it reports a non-zero weight, or by the bold symbolic trait; when the weight is missing or exactly 0.0 (Arial Rounded MT Bold reports 0.0), its name ("Bold", "Heavy", "Black") decides. So a light face (negative weight) named "...Black" is not bold. Japanese always falls back to the Hiragino face closest to the picked font (Sans, Rounded or Mincho; W6 with Bold, Maru Gothic one weight), so there are no boxes. A saved font that is no longer installed quietly becomes Sans. VoiceOver: "More fonts", value the picked name or "None".
- Bold: a toggle icon control, a shortcut over the weight: on while the weight is Semibold or heavier; tapping it picks Bold or Regular.
- Size: smaller, the value ("130%", InkSoft) and larger.
- Weight: minus, the value ("Semibold", InkSoft) and plus, from Regular through Medium, Semibold and Bold (the default) to Heavy (`subtitleStyle.weightDown|weightUp|weightValue`). The preset rows' samples use it. A picked font has only regular and bold faces, so Semibold and heavier draw its bold face.
- Outline: a preview (`subtitleStyle.preview`) of "Aa あア漢字" drawn exactly as the line (font, weight, outline, panel) over a sky-to-night oklch gradient in a 14 pt box with an alpha border, so it can be judged on bright and dark frames even with no line on screen; then minus, the width ("3" or "Off") and plus (`subtitleStyle.outlineDown|outlineUp`); then four colour swatches (`subtitleStyle.outlineColor.black|grey|navy|wine`, all dark in oklch so white text keeps its contrast, disabled while the outline is off).
- Background: minus, the panel opacity ("40%" or "Off") and plus, in 10 % steps (`subtitleStyle.backgroundDown|backgroundUp`). The panel is a black rounded rectangle (`Radius.chip`) drawn 8 pt beyond the line's sides and 4 pt above and below it, without changing the line's layout or placement.
- A full-width Reset (`subtitleStyle.reset`, "Reset to default"): restores font, weight, size, outline and panel and leaves the position alone. Disabled, with value "Default", while the font group is at its default; otherwise the value is "Changed". The position lives in the Move-Text menu.

A family whose only face is bold (for example Arial Rounded MT Bold) is drawn bold whatever the Bold control says, so "This font is always bold." shows under the More fonts row (`subtitleStyle.font.alwaysBold`) and the Bold control's spoken value says the same; a family with no bold at all keeps "This font has no bold weight."

**Stepper feedback (T-048).** `StyleIconButton` (so the sheet, the landscape card and the Move-Text arrows) uses `DeckIconButtonStyle(strongPress: true)`: a press shrinks to 0.84 (the other icon buttons keep 0.92), an aqua wash fills the chip (darker aqua on an active one) with the top highlight, and release springs back (0.32 s, bounce 0.4). A tap plays `.selection`, or `.decrease`/`.increase` on a stepper's minus and plus; the tap that reaches a limit disables the button and adds a heavy impact. Each stepper value (`subtitleStyle.<id>Value`) rolls its digits in the direction of the change (`numericText(countsDown:)`), swells to 1.14 and flashes aqua for about 0.45 s. One white ring (a matched-geometry circle) slides to the tapped outline swatch. Under Reduce Motion nothing scales or slides: the press and the value flash change colour only and the ring jumps.

Every icon is different: `textformat` (opener), `bold`, `textformat.size.smaller`, `textformat.size.larger`, `arrow.counterclockwise` (Reset) and `checkmark` (Done). The Weight, Outline and Background rows use `minus` and `plus` under their own section titles. The landscape card doesn't have them yet; the values set in portrait show there too. Colours come only from the Theme tokens: idle Shell and Ink, on or selected Accent with white, values and captions InkSoft. A control at its limit is disabled.

**Landscape card** (`SubtitleStyleCard`, `subtitleStyle.card`). Tapping the "Aa" button in the bottom bar swaps the bottom bar for a card docked to the bottom of the video column; the top bar stays. It has the bars' look (`Color.black.opacity(0.55)`, `.dark` colour scheme, the same safe-area and panel-handle insets), so it never leaves the video column or the safe area. It holds the Font sheet's controls (no arrows) with the same identifiers, icon only, built from the same `StyleIconButton` as the sheet: the three preset chips, each showing "Aあ" in its own font and the current weight (`subtitleStyle.font.sans|rounded|serif`), More fonts (`ellipsis.circle`, `subtitleStyle.font.more`, aqua while a font is picked, VoiceOver value the picked font's name or "None"), Bold, size smaller and larger, Reset (`arrow.counterclockwise`; font group only, like the sheet's) and Done (`checkmark`). `ViewThatFits` lays them out as one row of 9, otherwise rows of 5 (Sans, Rounded, Serif, More, Bold) and 4 (size smaller, larger, Reset, Done), so with the panel at 50 % on an iPhone 17 Pro every control is still reachable. The line is pushed above the card through the same placement as for the bars, with the card's measured height (plus `Spacing.s`) as the bottom obstruction, so the line shows at its saved place, lifted above the card while it is open, and goes back to its real styled place when the card closes. More fonts opens the system font picker over the card; cancelling or choosing returns to the open card. The card and the picker both keep the controls up. Done, a tap on the video (which only closes the card and doesn't also hide the controls) and a rotation close it, and closing restarts the 3 s hide countdown.

## Move-Text menu and outline

A button right after Aa, in portrait and in every landscape bar row: an "A" with four small outward arrows (`MoveTextGlyph`, drawn in SwiftUI), `player.moveText`, label "Move subtitles", value the place in words (`positionText`), `DeckIconButtonStyle` (aqua when the place isn't the default). Like Aa it is a Button with a presented state, never a Menu. It moves only the place; the Font menu (Aa) has no arrows and its Reset leaves the place alone. The Aa button is aqua only while the font group is changed, so a moved line lights this button, not Aa. One menu at a time: the button does nothing while the Aa menu is open.

- **Portrait sheet** (`MoveTextSheet`, `moveText.sheet`): a short sheet whose first detent is fitted under the video with `SheetFit` and the cached rise, like the Aa sheet (no dimming, so the video and the line stay visible), plus `.large`. Title "Move subtitles", Done (`moveText.done`), the four arrows `moveText.left|up|down|right` (each 5 % of the region per tap, dimmed at the limit, spoken values as in the Aa menu), the value line `moveText.value` ("Up 20% · Left 10%" or "Default place") and Reset (`moveText.reset`, `arrow.counterclockwise`), which restores the position only and is disabled at the default place.
- **Landscape card** (`MoveTextCard`, `moveText.card`): the same controls in one compact row (arrows, value text, Reset, Done), in the bars' look, in place of the top bar, with the bottom bar hidden. The value text is the first thing to drop out when the row doesn't fit. The line is kept under the card (card height plus `Spacing.s` as the top obstruction, no bottom obstruction, `up` counted from the video's bottom). Up dims with the value "Highest" when one more step wouldn't visibly move the line; the first Down from above the highest reachable place lands one step below it.
- **Pausing and the overlay:** opening the menu pauses a playing video. Done, a swipe down of the sheet, or a tap on the video closes it, and playback resumes only if opening the menu paused it; a rotation closes it without resuming. The centred overlay is hidden while the menu is open (both orientations), so its avoidance never moves the line while you position it, and returns on close by its normal rules (it stays while paused, hides 3 s after playback resumes). The controls stay up while the card is open.
- **Outline** (`moveText.outline`): while the menu is open, the movable look (see "Movable objects" below) on a frame 6 pt outside the line's own frame; its grips are `moveText.arrows`. With no line on screen, a one-line sample "あいう Abc" in the current font and size at 50 % opacity (`moveText.sample`) takes its place and the outline frames that. It goes when the menu closes.
- **Dragging the outline (T-045, T-046):** no long press. Opening Move-Text closes the dictionary popup and clears the word highlight (`closeLookup(resuming: false)`; the video stays paused), then the outline is there at once in the idle look, and a soft haptic plays. The touch-down itself shows the pressed look (one `DragGesture(minimumDistance: 0)`, global coordinates, measured from the touch-down through `MovableTouch`); a still press and release leave the line where it was. Past 3 pt of movement the outline is lifted and the line follows the finger live, through `SubtitlePlacement.dragged` (the inverse of `frame`: `up` and `right` move by the points over the region height and width, clamped to 0...0.90 and ±0.40 and to what keeps the whole line in the region under the card), so the text and the outline always move together. Letting go writes the style once; a cancelled gesture puts the line back (`@GestureState`). The arrow buttons then step 0.05 from the dragged place. In portrait the Up arrow only dims at 0.90, so the drag's limit can be reached before it dims. VoiceOver: the outline is an adjustable element "Subtitle position" (value `positionText`; increment and decrement move 5 % up and down) with the actions "Move left" and "Move right"; the arrow drawing has no label. With the menu closed there is no outline.
- **A tap on the outline** doesn't close the menu (the outline takes the tap, and the line's text can't be selected while the menu is open). A tap anywhere else on the video still closes it, a tap on a grip too (the grips don't take touches).
- **Test probe:** in UI-test launches, `moveText.pressCount` (label: a number) counts how often the pressed look has shown.

## Movable objects

One look for anything the user can drag (T-046): `.movableLook(isPressed:isLifted:cornerRadius:showsIdle:gripsInside:gripsIdentifier:)` in `DesignSystem/Movable.swift`, drawn on the object's frame. The Move-Text outline and the dictionary popup (T-047) use it. It replaces the earlier outline-only lift (a 1.06 scale after the drag had moved).

- **Options (T-047):** `showsIdle: false` draws nothing until the object is held, for an object with its own idle look (the popup has a "Hold to move" footer and edge grips instead); the held look then fades in and out with the same springs. `gripsInside: true` puts the grips 8 pt inside the frame instead of 4 pt outside, for an object that can sit flush with a screen edge; held, they still push 6 pt outward. The Move-Text outline uses the defaults.

- **Idle (it can move):** a 2 pt `Theme.accent` rounded rectangle (`Radius.chip` by default) and four grips: 22 pt accent discs with a white 10 pt heavy arrow, a 1 pt white 35 % ring and three faint layered shadows, centred on each edge, 4 pt outside it. The discs keep the arrows readable on bright and dark video. On appear the grips ease in (0.85 to 1 and a fade, spring 0.3 s, bounce 0.2).
- **Pressed or lifted (it is held):** from the touch-down, before any movement (anticipation): the grips push 6 pt further out (they point the way it can go), the stroke crossfades to 3 pt and the frame fills with accent at 14 %, with one light impact haptic. Lifted (moved past the 3 pt slop) the object, its frame and its grips grow to 1.03 together. The press springs in at 0.18 s, bounce 0.3 (small grips need a little overshoot to read).
- **Settling (released):** everything springs back at 0.35 s, bounce 0.15 (the follow-through), and a soft impact haptic marks the drop after a move. A press with no move gets no second haptic.
- **Tracking:** while held, the object follows the finger 1:1, measured from the touch-down point (`MovableTouch`, from a `DragGesture(minimumDistance: 0)`'s `startLocation`). Never measure from a drag sequenced after a hold: its translation starts where the hold ended, so movement during the hold is lost (the popup body lost 7.7 of 40 pt, main CI run #171). A hold that decides the lift (the popup body) times it on that same drag (0.3 s from the touch-down, with a timer redraw for a still finger) and keeps everything in its one gesture state, which resets on every release and cancel. Never compose a `LongPressGesture` with the drag for this: sequenced, the popup stayed lifted after a hold with no drag; simultaneous, after a hold and drag (T-047 rounds 2 and 3).
- **Reduce Motion:** nothing travels or scales (no grip push, no 1.03); the stroke, the tint and the grips' fade still change, in 0.15 s ease-out.
- **Accessibility:** the grips are one element with only a test identifier, so VoiceOver skips them; the object itself carries the label, value and adjust actions.

## Playback overlay

Both orientations show a centred overlay on the video, like a normal video player: back 5 s (`gobackward.5`, `player.overlay.back5`), play/pause (`player.overlay.playPause`) and forward 5 s (`goforward.5`, `player.overlay.forward5`). Each glyph is white on a translucent black circle (50 % black) so it stays readable on bright scenes: 52 pt for the centre, 44 pt for the skips. The centres sit at 25 %, 50 % and 75 % of the **video container's** width, vertically centred. The container is the 16:9 video in portrait and the video column in landscape, so the overlay re-centres when the side panel opens or is resized. The play/pause value reads "Playing" or "Paused".

- **Landscape:** it shows and hides with the controls (a tap on the video, 3 s auto-hide while playing, always up while paused or with a sheet or dialog open; see "Style menus" below).
- **Portrait:** it has its own state. It starts hidden; a tap on the video shows or hides it (a tap no longer plays or pauses), and a real pause (playing to paused) shows it. It auto-hides 3 s after playing starts and stays while paused.
- **Style menus (one rule, both orientations):** the overlay hides for everyone while the subtitle style menu is open, VoiceOver included: the landscape card (Aa) or the portrait style sheet. It comes back when the menu closes (Done), so the menu never cuts through it and the line shows at its true saved place while the user steps it (the Move-Text menu follows the same rule). A tap on the video closes the portrait sheet, as Done does, and leaves the overlay as it was (landscape already did this with the card).
- **Both:** a 0.2 s fade (opacity only, so Reduce Motion needs nothing else); always shown under VoiceOver, except while a style menu is open; hidden after a rotation; a skip tap restarts the 3 s countdown; a tap on an overlay button does not also toggle the overlay. Z-order: video, subtitle line, overlay, recording badge; the landscape bars lie above it.
- **The subtitle line steps aside:** while the overlay shows, `SubtitlePlacement.frame(avoid:)` gets a band computed from the layout rule above (not from measured views): from back 5's left edge to forward 5's right edge, 52 pt tall and centred, plus 8 pt on every side. A line whose placed frame meets the band moves just above it (bottom = band top) or just below it (top = band bottom), whichever is the smaller move and still fits the active region (between the top and bottom bars); if neither fits it goes below, kept inside the region by the usual clamps; a line that doesn't meet the band stays put. It moves with the same 0.2 s ease, and goes back when the overlay hides. The band is a display-only input: `player.subtitleStyle` is never written.

**Bar play/pause colour rule:** the bar's `player.playPause` is plain (Shell fill, Ink glyph) while playing and aqua while paused (`DeckIconButtonStyle(isActive: !isPlaying)`). Its accessibility value is "Playing" or "Paused"; its label stays "Play" or "Pause". The ±5 s skips are not in any bar.

**Bar order** (later buttons are inserted at the marked places): portrait `⏯ ±0.0s Subs Aa ✥A [↺📄]` then `📄🔍` and Make a Card on their own row; landscape `⏯ ±0.0s Subs Aa ✥A [↺📄] … 📄🔍 Make a Card` with three `ViewThatFits` variants (full label, icon-only Make a Card, two rows).

## Dictionary popup

A panel over the player that shows a word's dictionary entries, offline (`LookupPopupView`, `lookup.popup`). Built in T-029a. T-029b added moving, resizing and the reset button; T-030a opens it from Lookup Mode (below). The Debug flag `-uiTestingLookup <text>` still opens it on an exact lookup.

- **Look:** a Panel-coloured card with `Radius.panel` corners, a thin InkSoft outline at 30 % and three faint layered shadows (on the card's shape only). A native top row holds the move handle (`lookup.popup.move`, top left, an arrows glyph on a Shell chip), Use for a card (`lookup.popup.useForCard`, a text button in the accent colour, shown only while the popup shows an entry) and ✕ (`lookup.popup.close`, a `DeckIconButtonStyle`, label "Close dictionary"). Under it is one scrolling web view, whose text fades out over its last 12 pt (fade, don't cut), then the hint.
- **"Hold to move" hint (T-047):** a footer strip at the bottom of the popup, `lookup.popup.moveHint`: the handle's arrows glyph and "Hold to move" in caption type (SF Rounded semibold) in InkSoft, centred on one line (Dynamic Type capped at xxxLarge, shrinks to 80 % before it would wrap). It is always shown whenever the popup has a mover (the player and Make a Card, both orientations; Brent, 2026-11-30: it never hides after use). It takes its own room under the definition, so the web view gets shorter and the hint never covers dictionary text. Its bottom padding is the 16 pt bottom resize zone, so the hint itself is body (holding it moves the popup) and the bottom grip sits under it. VoiceOver skips it (the handle's actions are the VoiceOver way to move); UI-test launches expose it.
- **Web view content:** the headword at 1.7 em with its reading as furigana (kana the word and reading share at the start and end stay outside the ruby); the conjugation reasons in small InkSoft type ("past · negative"); frequency badges (Shell chip, dictionary title in Ink, value in InkSoft); then one section per dictionary in priority order, headed by its title in the accent colour. Tags show as small Shell chips. Several definitions in one dictionary are numbered. Text follows Dynamic Type (`font: -apple-system-body`) and the colours are the Theme tokens, resolved for the current light or dark mode when the page is built.
- **Definition formatting:** Yomitan structured content as safe HTML: ruby, lists, tables and `details`; a link is plain text; images are left out; only weight, style, decoration, size in em, list style and vertical align survive from a dictionary's own styles. Dictionary stylesheets are not used.
- **Empty states** (native text): "No entries for <text>"; "No dictionaries yet" with "Add one with the Dictionaries button in the Library."; and "The lookup failed" with the reason.
- **Offline:** JavaScript off, a non-persistent data store, a Content-Security-Policy that allows inline styles only, and every navigation but the first inline load cancelled.
- **Place:** the default is one rule, in `LookupPopupPlacement` (the reset button goes back to it). Landscape: 300 x 200 pt in the top-trailing corner of the video column, 16 pt in from the safe-area-inset top and trailing edges. Portrait: the subtitle list's width less 32 pt by 260 pt (less if the list is shorter), its bottom 16 pt above the list's bottom. In landscape the centre overlay and the bottom bar draw above the popup; the top bar does not (T-039): while the bars show, the popup's area starts at the top bar's bottom edge (the Move-Text card's, while it is open), so the move handle and ✕ are never covered. While the bars show, the area also ends `Spacing.s` above the subtitle line, so the popup never covers the words being looked up; it shrinks to fit (its default height is capped by the room) and grows back when the bars hide. A line placed so high that less than 120 pt would be left keeps the full area. With the area ending above the line, the close circle sits at the area's bottom. The area's top moves down in 220 ms ease-out when the bars appear (the popup is pulled in by the clamp, its remembered place kept) and back up when they hide; Reduce Motion snaps. In portrait the popup's area is the whole safe area (T-040, Brent, 2026-11-29), so it can be dragged over the video and the controls.
- **Move and resize (T-029b):** dragging the handle moves the popup live; pressing and dragging the left, right or bottom border (a 16 pt zone just inside it) or the top border (the 16 pt at the top of the top row, between the buttons) resizes it from that side, the opposite side staying put. The minimum size is the default size, the maximum is the whole allowed area, and the popup is clamped inside the area at every step (a maximum-size popup dragged into a corner stays put). The area is the video column inside the safe area in landscape (so it is re-clamped when the side panel opens or is resized, and goes back to where the user left it when there is room again) and the whole safe area in portrait. The logic is the pure `PopupGeometry`.
- **Edges and body (T-041):** every draggable edge shows a grip: a 32 x 4 pt capsule, Ink at 25 %, centred 6 pt inside the border (left, right, top and bottom). While an edge is being resized its grip lengthens to 48 x 5 pt and turns accent (160 ms ease-out). A long press (0.3 s) on empty body space (the definition and the hint) lifts the popup and then drags it like the handle: the web text is not selectable, so the whole body counts as empty, and a quick drag still scrolls. The 16 pt edge zones sit above the body, so a hold that starts on an edge resizes. The move is measured from the touch-down point (`MovableTouch`), so the popup follows the finger exactly, including any movement during the hold (T-047). While lifted the web view doesn't scroll.
- **Held states (T-047, "Movable objects"):** the popup's pressed, lifted and settle states are the shared movable look with `showsIdle: false` and `gripsInside: true` (grips `lookup.popup.moveIndicator`), on the panel's own corners. **Body hold:** from the touch-down the popup gives a little: it shrinks to 0.97 and an accent 2 pt border fades in, both linear over the 0.3 s hold (time passing); if the finger strays 10 pt first it is a scroll and the cue lets go in 0.15 s ease-out, leaving nothing behind. At 0.3 s it lifts: the movable look springs in (pressed and lifted at once, one light haptic), the popup grows to 1.03 and follows the finger. **Handle:** the touch-down shows the pressed look and the handle chip shrinks to 0.92 (a press is a shrink) and turns accent; past the 3 pt slop the popup lifts and follows. **Release:** the shared settle spring and a soft haptic. The edge grips hide while held. **Reduce Motion:** no shrink, grow or grip push; the border, tint and grips still crossfade. The 16 pt zones are the one place below the 44 pt target rule: a thicker border would eat the content, and the body long press and the handle are full size.
- **Drag to close (T-040):** while the popup is lifted by the handle or a body hold (not while resizing), a 64 pt circle with a Panel fill, an alpha Ink outline and an xmark (`lookup.popup.dismissTarget`) fades and grows in (0.8 to 1, 180 ms ease-out) at the bottom-middle of the area, 16 pt above its bottom (in landscape, above the bottom bar while the bars show, because the bars draw over the area). When the finger (not the popup's frame) is within 16 pt of the circle's edge it is armed: the circle fills with the Danger colour, the xmark turns white, a "Release to close" label shows above it, the popup dims to 55 % and shrinks to 94 %, and one light haptic fires. Letting go while armed closes the popup; dragging back out disarms it, and letting go anywhere else just moves the popup. One radius arms and releases, so what looks armed is what a release does. A cancelled handle drag closes nothing; a cancelled body hold counts as a release (it ends with its gesture state). Reduce Motion drops the scales and keeps the fades. The circle never takes touches. Chosen over a trash can because nothing is deleted (a familiar close-X, as in Picture in Picture and chat bubbles), and over a swipe-past-the-edge because that dismissed with no warning. VoiceOver can read the circle, but the way to close without a drag is the handle's "Close dictionary" action, or ✕.
- **Memory:** the frame is kept per orientation in UserDefaults as JSON (`lookup.popupFrame.portrait`, `lookup.popupFrame.landscape`), written when a drag ends and clamped to the area every time it is drawn. `-uiTesting` launches clear both unless `-uiTestingKeepLookupPopup` is passed.
- **Reset:** ↺ and the Lookup Mode icon (`player.lookupReset`, a reset arrow beside `doc.text.magnifyingglass` in `DeckIconButtonStyle`, label "Reset dictionary position and size") sits right after ✥A in the portrait row and in every landscape variant, and shows only while a popup is open. It clears the current orientation's remembered frame, which puts the popup back at the default size and place.
- **Accessibility:** the popup is one container labelled "Dictionary", and its value is the top entry's "expression reading". The handle is a button ("Move dictionary") with the custom actions Move up, down, left and right (40 pt each) and Close dictionary; its Make larger and Make smaller actions grow or shrink the popup by 40 pt at the right and bottom edges (limits as for a drag), and the reset button puts the default back. The grips, the held look's grips and the hint are hidden from VoiceOver.

## Lookup Mode

The 📄🔍 toggle turns the subtitle line on the video into a dictionary lookup. It is one setting (`player.lookupMode` in the standard defaults, kept across launches) with three buttons that share it. Turning it off clears the word highlight.

- **Toggle:** `doc.text.magnifyingglass` in `DeckIconButtonStyle`, plain while off and aqua while on; label "Lookup Mode", value "On" or "Off". It sits immediately left of Make a Card in the portrait row (`player.lookupMode`), the landscape bar (`player.lookupMode`) and the side panel (`player.panel.lookupMode`, like `player.panel.makeCard`). `-uiTesting` launches clear it unless `-uiTestingKeepLookupMode` is passed.
- **Off:** the line is plain selectable text, as before (iOS Look Up in the edit menu).
- **Tap a word:** one tap (it waits for the text view's double-tap to fail) finds the character under the finger, scans the line there, highlights the matched word (`Theme.accent` at 35 % behind the text), pauses a playing video and opens the popup or replaces its content. A tap that finds nothing shows "No entries for <the tapped character>". A tap elsewhere on the video still shows or hides the controls. In landscape, a pause the lookup made does not bring the bars up, so they don't cover the popup.
- **Press and hold:** the normal iOS selection handles. Every change of the selection runs an exact lookup of the selected text and updates the popup (the highlight goes away; the selection stays). The video pauses if it is playing. Copy and Look Up stay in the edit menu.
- **Closing:** ✕ closes the popup and clears the highlight, and resumes the video only when the lookup paused it. A video the user had paused stays paused. Playback the user starts (the centre or bar play button, or lifting the scrubber) closes the popup and leaves the video as it is. The recording playback of Make a Card does not close it. The highlight also clears when the line changes. A lookup that is still running is cancelled by a newer one and by ✕.
- **Use for a card:** the popup's button runs Make a Card for the current line (the same path, so the recording badge shows and the editor opens when the clip is ready). The popup stays open during the recording and behind the editor, and is still there after Save or Discard. The editor then opens with **Word** = the top entry's expression (the dictionary form) and **Definition** = the top entry's senses from the first dictionary, in priority order, that has any: one numbered line per definition ("1. healthy; energetic"), each definition's glossary items joined with "; ", ruby readings, images and styles left out. Both stay editable. A lookup or ✕ while the recording plays doesn't pause or resume the video, so it never ends the recording early.
- **Not in Move-Text:** while the Move-Text menu is open the line is only a draggable outline, so it does no lookups.

### In Make a Card

A second Lookup Mode toggle (`card.lookupMode`, the same `doc.text.magnifyingglass` icon and aqua-when-on look, label "Lookup Mode", value "On" or "Off") sits in the editor's top bar just left of Save card. Its setting is the editor's own (`cardEditor.lookupMode` in the standard defaults), separate from the player's, kept across editor openings and launches; `-uiTesting` launches clear it unless `-uiTestingKeepLookupMode` is passed.

- **On:** the Sentence is read-only tappable text (`card.sentence.lookup`, `SelectableText`, left aligned) in the same field box, with the same single tap, press and hold, and highlight as the player. Nothing pauses (the editor has no video) and Play clip works as before. **Off:** the Sentence is the editable field again (`card.field.sentence`) with its text kept. Turning the toggle off closes the popup; changing the Sentence (Re-record) clears the highlight.
- **Popup:** the same popup and the same move and resize as the player, drawn over the editor sheet's safe area (below the top bar). It remembers its own place and size per orientation (`cardEditor.popupFrame.portrait` and `.landscape`; cleared on `-uiTesting` launches unless `-uiTestingKeepLookupPopup`). There is no ↺📄 reset button in the editor. While it is open the form gets extra room at the bottom, so the Sentence can be scrolled clear of it.
- **Use for a card:** fills Word and Definition of this card with the same text as the player's button (`LookupCardFields`), replacing what is there, then closes the popup so the fields can be read. Both stay editable; no new draft is made.

## Screens

```
Library                         Player (portrait)               Card editor
┌──────────────────────────┐    ┌──────────────────────────┐    ┌──────────────────────────┐
│ ⚙   Clip Deck    ⟳③  +   │    │ ‹  Episode 3             │    │ Discard  Make a Card Save│
│ [Shows|Subtitles]        │    │┌────────────────────────┐│    │ ┌──────────────────────┐ │
│                          │    ││        video           ││    │ │     screenshot       │ │
│ ▢▢▢   ▢▢▢   ▢▢▢          │    ││   待って、行かないで    ││    │ └──────────────────────┘ │
│ ▢A▢   ▢F▢   ▢K▢          │    │└────────────────────────┘│    │ ▶ Play clip   1:45.0–1:53│
│ Attack Frieren K-On      │    │╭────── bottom screen ───╮│    │ Start −.5 −.1 +.1 +.5    │
│ 3 eps  1 ep   2 eps      │    ││ 1:47 ━━━━●───── 23:40  ││    │ End   −.5 −.1 +.1 +.5    │
└──────────────────────────┘    ││ ▶  +0.3s  💬  Aa         ││    │ ← previous   next →      │
                                ││ [ Make a Card        ] ││    │ Sentence ______________  │
Show                            ││ 1:40 前の行             ││    │ Word ____  Definition __ │
┌──────────────────────────┐    ││▐1:45 待って、行かないで▌││    └──────────────────────────┘
│ ▢A▢ Attack on Titan      │    ││ 1:53 お願い              ││
│ ▢1▢ Episode 1  ep1.ass 💬│    │╰────────────────────────╯│
│ ▢3▢ Episode 3  No subs 💬│    └──────────────────────────┘
└──────────────────────────┘
```

| Screen | Purpose | Loading | Empty | Error |
|---|---|---|---|---|
| Library | Pick a show; Sync; Upload | — | "Your library is empty" + Upload episode | — |
| Subtitles tab | Browse Subtitles/Show/Episode folders, preview lines | — | "No subtitle files here" | Parse errors shown on preview |
| Show | Episodes; subtitle icon per row; swipe to delete | — | — | Row says "Video file missing" in red |
| Upload sheet | Show, name, video (MP4, MOV, M4V or MKV), optional subtitles. For an MKV with two or more audio tracks, an Audio picker (`upload.audioTrack`, "jpn · Original · AAC", the file's default preselected). For an MKV with text subtitle tracks, an Embedded subtitles picker (`upload.embeddedSubtitle`: "None" plus each text track as "language · title · format", the default-flagged or first text track preselected). Picture tracks are listed below it greyed out as "image-based, can't be used", and text formats Clip Deck can't write (for example mov_text) as "format not supported"; neither can be chosen; with no text tracks the row is hidden. A subtitle file chosen below wins, and the footer says the embedded tracks are still saved) | After picking: a status row (`upload.preparing`) with "Downloading from iCloud…" or "Reading the video…". After Add episode: a progress section at the top, "Converting… n%" with a bar for an MKV or "Adding…" for a copy (`upload.progress`), and Cancel (`upload.cancelConvert`); the fields lock, the screen stays on, and the toolbar shows a spinner | — | Inline banner under the video (`upload.videoError`: unsupported type, unsupported video or audio track, not enough space, unreadable file; Add episode stays disabled) and at the bottom (`upload.error`: import failed, background time ran out). Cancel shows nothing and keeps the sheet. Import notes (e.g. damaged audio skipped) show in an "Episode added" alert before the sheet closes |
| Player | Watch, offset, switch subtitles, subtitle style (sheet), list, Make a Card | Spinner until the player is ready | "No subtitle lines" in the list | Banner: no subtitles, missing subtitle file (with expected location), parse error |
| Missing video | Explains which file and where; Choose the video again (MP4, MOV, M4V or MKV; an MKV uses its default audio track) | The same status row (`missing.preparing`) and progress panel with Cancel (`missing.progress`, `missing.cancelConvert`) as the upload sheet, below the button; back is hidden while it runs | — | Banner (`missing.videoError`, `missing.error`), with Try again when the file is still open |
| Card editor | Replay, range, re-record, fields, save | "Recording…" | — | Banner (export failed) |
| Sync sheet | Waiting count, Sync, per-card status. A row opens the card preview (`sync.card.row`); a pencil (`sync.card.edit`, 44 pt) on every card not yet in Anki opens it in edit mode (see "Card preview") | "Syncing 2 of 5…" | "Everything is in Anki." | Setup problem banner; summary in red; per-card error |
| Anki settings | Address, test, deck/note type, field map, padding, setup steps | Spinner on Test connection | Free-text fields until connected | Error text under Test connection |
| Dictionaries sheet | Library toolbar, `character.book.closed.ja` (`library.dictionaries`), leftmost of the trailing group. A List: an error banner (`dictionaries.error`); while a run is on, a progress section (`dictionaries.progress` "Downloading… 42%" or "Importing… 42%", a bar, Cancel `dictionaries.cancel`); "Installed" rows (`dictionaries.row.<id>`: title, "Words · 9 entries · 2 KB", an enable switch `dictionaries.enabled.<id>`; swipe left for Delete, which asks "Delete dictionary" in a dialog; the Reorder button turns on drag handles and, in place of each switch, up and down arrows (`dictionaries.moveUp.<id>`, `dictionaries.moveDown.<id>`, off at the ends; a List drag to the top can occasionally snap back on iOS 26, T-037), the order is the priority and is saved at once; VoiceOver gets Move up and Move down); Import from Files (`dictionaries.import`) and Download JMdict English (`dictionaries.downloadJMdict`), both off while a run is on; Sources (`dictionaries.sources`: EDRDG text and links, then each dictionary's attribution) | Progress section with Cancel; a dictionary with no known size shows an indeterminate bar | "No dictionaries yet…" (`dictionaries.empty`) | Banner (`dictionaries.error`): not a Yomitan zip, unsupported format, already installed, download failed. Cancel shows nothing |
| About and licences | Settings › About and licences: versions, Clip Deck licence, FFmpeg notice with source links, a Dictionary sources link (`about.dictionarySources`), full LGPL-2.1 text, other components. One scrolling list; monospaced footnote text that follows Dynamic Type | — | "Licence text missing: <name>" in place of a file that is not bundled | — |

### Card preview (T-052)

`CardPreviewView` (`Features/Sync/`, `sync.preview`), a sheet over the Sync sheet. It shows a card the way it will arrive in Anki, but in Clip Deck's own look, offline; it does not render the note type's template.

- **One raised card** (Panel, `Radius.tile` 26, alpha hairline, one faint layered shadow) on the Shell. Everything inside sits 12 pt in, so inner corners are `Radius.control` 14 (26 - 12). Order: Screenshot, Sentence (title size, bold rounded, the largest text), Sentence audio (Play clip in `DeckPrimaryButtonStyle` and the range in tabular digits), a hairline, then Word, Definition, Translation, Notes, Source.
- **Every part has a header:** its name in InkSoft, and on the right the Anki field it goes to in an aqua capsule (aqua 12 % fill; `settings.anki.target(for:)`, `sync.preview.anki.<field>`), or "not sent to Anki" in soft ink. A long field name truncates in the middle.
- **Empty is shown:** an empty field reads "Empty" in soft ink; a missing or deleted screenshot is a "No picture" placeholder (Control fill, photo glyph, hairline); no audio disables Play clip and reads "No audio". Long text wraps (no clamp); the picture is capped at 360 pt tall.
- **Status line** under the card, with the status icon: Waiting; Failed with the error in red; Already in Anki (saving a change sends it again); synced: "Already in Anki. Edit it there."
- **Edit** (`sync.preview.edit`, top left; hidden for synced cards) turns the values into text fields in Shell boxes (`sync.edit.<field>`, radius 14, alpha hairline) with a 0.2 s ease-out cross-fade (none under Reduce Motion); Cancel (`sync.edit.cancel`) and Save (`sync.edit.save`) take the bar, and the sheet can't be swiped away while editing. Save trims, drops empty fields, sets Failed and Already-in-Anki cards back to Waiting (`PendingCard.applyEdit`) and gives a success haptic. Edits never reach Anki.
- **Rows:** the row is a press-shrink button (0.98 and a soft wash); the pencil is a separate 44 pt `DeckIconButtonStyle` button, off while a sync runs. Next to the pencil sits a trash button (`sync.card.delete`, 44 pt, `DeckIconButtonStyle(isDestructive: true)`: Danger glyph), only on cards not yet in Anki. Synced cards have no Delete anywhere.
- **Delete asks first (T-053):** the trash button, the swipe action (`allowsFullSwipe: false`, so a long swipe still asks) and the preview's "Delete card" button (`sync.preview.delete`, Danger label, 48 pt, below the status line) all raise one `confirmationDialog` "Delete this card?" (`View.deleteConfirmation`) with the card's sentence as the message, a destructive Delete (`sync.delete.confirm`) and Cancel. It is attached to the row's trash button, so it grows from there. Confirming removes the media (`CardDraft.discardMedia`), then the row with a 0.25 s ease-out; from the preview the card goes after the sheet has closed. No undo.

## Interaction and motion

Motion is used only where something changes:
- **Make a Card:** a red "recording" chip shows the clip range over the video while the segment plays.
- **Subtitle list:** auto-scrolls to keep the current line centred.
- **Offset value:** animates with `.numericText()`.
- **Buttons:** press-scale.
- **Playback overlay:** a 0.2 s opacity fade in and out (no movement, so it is the same under Reduce Motion).
- **Toasts:** slide up.
- **Subtitle style and Move-Text cards (landscape):** grow from their buttons (scale 0.94 to 1 from the bottom-leading corner, where Aa and Move-Text sit in the bottom bar) while fading in, and leave the same way (0.25 s ease-out); under Reduce Motion they only fade. The bars and the centre overlay fade with a 0.2 s ease-out.
- **Play/pause glyphs** (bar and overlay) swap with the symbol replace transition (a short blur and scale), 0.2 s ease-out.
- **Subtitle style sheet:** rises with the system sheet animation, which follows Reduce Motion. The size value animates with `.numericText()` and the selection colour fades in 0.15 s, both skipped under Reduce Motion.
- **Landscape side panel:** slides in from the trailing edge with the standard spring; content 25 % of the usable width by default (minimum 180 pt, maximum 50 %), plus the trailing inset; resizable with the divider grip, remembered as a fraction.

Saving a card plays a success haptic. There are no ambient or entrance animations. SwiftUI's springs respect Reduce Motion.

## Accessibility

- Text contrast in both modes:
  - Ink on Shell/Panel is above 12:1;
  - InkSoft is about 5.8:1 on Panel (light).
- Aqua buttons carry white text; the light value #1A8BC4 was chosen to reach AA for bold large text.
- Icon-only buttons have spoken labels; the Sync button reads "Sync to Anki, 3 waiting".
- Hit targets are at least 44 pt.
- The subtitle style menu: every control has a spoken label and value ("Larger text, 130 percent", "Move subtitles up, 20 percent up", "Bold, On"); the selected font reads as selected; a control at its limit is dimmed and VoiceOver says so; the sheet scrolls, and at an accessibility text size the font rows stack their name over the sample, so Reset can always be reached.
- Type is Dynamic Type throughout, including subtitles.

Still to check on the simulator or device: AX3 text size on the player's bottom screen, and dark-mode screenshots (see the handoff notes in CLAUDE.md).

## Visual rules for every screen

Brent's rules, applied to every new or changed screen. The dev loop's front-end agents read them from `~/.claude/skills/dev-loop/references/frontend-design.md`.

- **Concentric radius.** An inner radius equals the outer radius minus the padding between them. Corners nested inside corners never share a radius.
- **Alpha borders.** Borders are translucent (a colour with alpha), not solid grey or hex, so they blend into the background.
- **oklch colour.** Colours are chosen in oklch, not hsl, because lightness reads more evenly. A gradient that looks grey in the middle uses `in oklch`.
- **Stroke matches type.** An icon's stroke weight matches the weight of the text beside it.
- **Fade, don't cut.** Carousels and scrolling menus fade their ends with a mask, so the edge says there is more to see.
- **Icon swaps blur.** A changed icon crossfades with a short blur, not a hard cut.
- **Depth in dark mode.** Dark surfaces use lighter layers for depth, because shadows barely show.
- **dvh, not vh or dh.** Full-height layout uses `dvh` (Safari's `100vh` misbehaves).
- **Multiply for white product images.** Images with white backgrounds blend with `multiply`.
- **Tabular numbers.** Counters, times and other changing numbers use tabular figures so they don't shift width.
- **Layered shadows.** Three or four faint shadows, not one big one.
- **Balanced headings.** Short headings and lonely last words use `text-wrap: balance`.
- **Menus grow from their trigger.** A menu opens from the button that opened it.
- **Ease out, don't stop dead.** Linear motion feels robotic. Start fast and end soft.
- **A press shrinks.** A press shrinks the control slightly and adds a top highlight. A colour change alone is not a press.
- **Big hit areas.** Important targets are at least 44 pt.
