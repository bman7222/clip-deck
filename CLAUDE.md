# Clip Deck: notes for Claude Code

Created with the `iphone-app-setup-skill` skill. Stack: SwiftUI, iOS 17.0+, XcodeGen; backend: none.
Read `docs/ARCHITECTURE.md` before structural changes and `docs/DESIGN.md` before UI changes.

## Commands

```bash
./scripts/run-ios.sh
./scripts/test-ios.sh
cd ios && xcodegen generate   # after adding files or editing project.yml
```

## Conventions

- Bundle id `dev.brent.clipdeck`; scheme / target `ClipDeck`.
- `ios/project.yml` is the source of truth; the `.xcodeproj` is generated (`cd ios && xcodegen generate`). Never edit the `.xcodeproj`.
- Feature code in `ios/ClipDeck/Features/<Feature>/` (View + `@Observable` model); shared UI in `DesignSystem/`; non-UI logic (subtitles, media, Anki, files) in `Services/`; SwiftData models in `Models/`.
- App target uses Swift 6 with MainActor default isolation.
- Every interactive element gets an `accessibilityIdentifier` named `feature.element`.
- Server secrets live only in `.env` (git-ignored) on the backend. Never put them in app code or xcconfig.
- Sample/mock data only in tests or behind an explicit, documented switch.
- Claude is never a contributor: no `Co-Authored-By: Claude …` trailer in any commit and no "Generated with Claude Code" line in any PR or release. The `No Claude attribution` workflow fails any push or PR that has one.

## Verifying changes

- Use the `ios-simulator-skill` skill to build, launch, drive and screenshot the app; check light and
  dark mode and a large Dynamic Type size for UI changes.
- Run the full test suite before committing; report only results you actually ran.
- CI runs the simulator tests as four parallel jobs: shard 1 = `ClipDeckTests` + a listed set of UI classes (`SHARD1_UI` in the workflow), shards 2 and 3 = other listed sets (`SHARD2_UI`, `SHARD3_UI`), shard 4 = everything else (`-skip-testing` of the rest, so new classes and targets land there). Artifacts: `simulator-results-1` to `-4`, `ClipDeck-ipa`. `only_testing` runs one filter in a single job. Details: docs/DEVELOPMENT.md (Tests).
- After structural changes run `python3 ~/.claude/skills/iphone-app-setup-skill/scripts/verify_project.py .`
- To resume setup or re-verify on a new machine: `/iphone-app-setup-skill verify`.

## Project-specific notes

- No backend. The only network code is `Services/Anki/AnkiConnectClient.swift` (AnkiConnect on the user's PC) and the JMdict download in
  `Features/Dictionaries/DictionaryManagerModel.swift` (a user-started HTTPS GET of the JMdict English zip from GitHub). Dictionary lookups never use the network.
- File paths in SwiftData are relative to Documents (`FileStore`); never store absolute paths.
- Card media names are fixed per card (`CardMediaNames`), so Sync retries are idempotent; keep it that way.
- `-uiTesting` launch argument (Debug): in-memory library + generated "Sample Show". `-uiTestingNoSeed` skips the sample.
  `-uiTesting -uiTestingMKV` instead imports MKV fixture 4 through `EpisodeImporter` as "MKV Show / Episode 1" (with the
  sample SRT) and fixture 1 as "Episode 2" (its embedded SRT; the ASS track is saved too); it needs `CLIPDECK_FIXTURES` in the app's environment (UI tests forward it through `launchEnvironment`).
- `-uiTestingShowCount <n>` (Debug, with `-uiTesting`): also inserts n placeholder shows ("Show 01"..., no episodes, 0 to 200), so the Shows grid can scroll (`LibraryHeaderUITests`).
- `-uiTestingDarkMode` (Debug, with `-uiTesting`): forces the app to dark (`preferredColorScheme(.dark)`); `DarkModeScreenshotsUITests` attaches dark screenshots of the Library, the Show screen and the portrait player.
- `-uiTestingSyncedCard` (Debug, with `-uiTesting`): also inserts one card already synced to Anki (sentence "Seeded synced card"), so the Sync screen's "Already synced cards" section can be tested without desktop Anki (`SyncSyncedSectionUITests`).
- `-uiTestingSampleSeconds <n>` (Debug, with `-uiTesting`): the seeded "Sample Show" video is n seconds long (1 to 600) instead of 6;
  the subtitles don't change. Tests that play the video use it (for example 30) so a slow runner can't play the clip to its end.
- Every `-uiTesting` launch (Debug) also starts `UITestAnimationWatch` (App/), which only prints: any animation that stays on a
  layer for 3 s or more, to find the cause of the UI-test idle stall (T-034). UI tests rotate the player to landscape in their
  setup with `UITestSupport.rotateToLandscape`, which relaunches the app once if that stall hits (docs/DEVELOPMENT.md, Tests).
- Subtitle style (`player.subtitleStyle` in the standard defaults): every `-uiTesting` launch clears it, unless
  `-uiTestingKeepSubtitleStyle` is passed. `-uiTestingSubtitleStyle <json>` then seeds one, for example
  `{"font":"serif","weight":"medium","sizeStep":5,"up":0.2,"right":-0.2,"outlineWidth":4,"outlineColor":"navy","backgroundOpacity":40}`; the old forms `"bold":false` (Regular; true is Bold) and `"upSteps":4,"rightSteps":-4` (steps x 0.05) are read too, and the new keys win when both are given (a missing or invalid field takes the default; an invalid new `weight`/`up`/`right` key falls back to a valid old `bold`/`upSteps`/`rightSteps`, then the default).
- `-uiTestingDictionary` (Debug, with `-uiTesting`) imports `$CLIPDECK_FIXTURES/dictionaries/` words-v3, words-second, then frequency
  (the zips of `scripts/fixtures/dictionaries`, copied there by `make-test-media.sh`) through the real importer before the library shows.
  Every `-uiTesting` launch uses a new empty temporary dictionary database, never the real one. UI tests never download JMdict.
- `-uiTestingLookup <text>` (Debug, with `-uiTesting`; add `-uiTestingDictionary` for fixtures): the player runs an exact lookup of `<text>` when it appears and opens the dictionary popup
  (`lookup.popup`). With `-uiTestingDictionary` it also imports the `popup-frequency` fixture (a frequency badge for 元気). In UI-test launches the popup's accessibility label is
  "Dictionary area x y w h" (the area it may use, in screen points); its value is the top entry's "expression reading".
- Lookup Mode (`player.lookupMode` in the standard defaults, the 📄🔍 toggle) is cleared on every `-uiTesting` launch unless `-uiTestingKeepLookupMode` is passed.
  `-uiTestingLongLine` (Debug, with `-uiTesting`; use it with `-uiTestingSampleSeconds 30`) keeps the sample's line 元気ですか on screen from 0:02 to 0:25, so a test can tap a word while the video plays.
  Make a Card has its own toggle (`card.lookupMode`, `cardEditor.lookupMode` in the standard defaults), cleared by the same launch rule and kept by the same flag.
- The dictionary popup's place and size (`lookup.popupFrame.portrait` and `.landscape` in the standard defaults) are cleared on every `-uiTesting` launch unless `-uiTestingKeepLookupPopup` is passed.
  The editor's popup keeps its own (`cardEditor.popupFrame.portrait` and `.landscape`), cleared and kept by the same flag.
- The overlay touch sizes (`overlay.playHitWidth`, `overlay.playHitHeight`, `overlay.skipHitSize` in the standard defaults, set by Settings > Touch areas; defaults 96 / 88 / 88 pt) are cleared on every `-uiTesting` launch; there is no keep flag (`TouchAreaSettingsUITests`).
- The Make a Card timeline's Snap chip (`cardEditor.timelineSnap` in the standard defaults) is cleared on every `-uiTesting` launch unless `-uiTestingKeepTimelineSnap` is passed.
- `-uiTestingExpiry <ISO-8601 date>` (Debug, with `-uiTesting`) overrides the install-expiry date from the signing profile,
  so the library's expiry banner and the Anki settings expiry line can be tested. `-uiTestingKeepExpiryDismissal` keeps the
  banner's dismissal day across a relaunch (the "uiTesting" defaults are otherwise cleared on every launch).
- Every video import goes through `Services/EpisodeImporter.swift`: it stages in `tmp/Converting/`, moves into Documents
  only on success and rolls back on a failed save. Don't copy videos into Documents directly.
- The developer works on Windows with no Mac: Swift is compiled only by GitHub Actions (`.github/workflows/ios-simulator.yml`),
  which also uploads UI-test screenshots and an unsigned `ClipDeck.ipa` for Sideloadly. Check run results before claiming anything builds.

## Current status

- 2026-11-09: v1 features implemented (library, upload, subtitle files/browser, player with offset + cue list + Look Up,
  Make a Card with partial ranges and re-record, offline queue, AnkiConnect settings and Sync).
- 2026-11-10: **verified in CI** (GitHub Actions run 42740461564, iPhone 17 Pro simulator, iOS 26.5): app builds (Debug +
  Release/unsigned .ipa); all unit tests pass (parsers, clip math, AnkiConnect client, syncer, files, real clip extraction);
  UI tests pass (launch; full mining flow: seek via list, Make a Card, add next line + re-record, save, 1 waiting to sync).
  Screenshots reviewed: library, show, player, card editor, sync sheet.
- 2026-11-20: dev loop (`.loop/`, branch `loop/mkv-landscape-sideload`) built and **verified in CI** (last green run
  44833382185, 251/251 tests + IPA):
  - full-screen landscape player with tap controls; a pop-out subtitle panel (default 25% of the usable width) with a
    resizable divider; controls always start hidden in landscape;
  - MKV import: converted on import to MP4 with FFmpeg (FFmpegBuild 3.16.0, LGPL; backup fork bman7222/FFmpegBuild), staged and
    rolled back by `EpisodeImporter`, plus built-in text subtitles extracted to .srt/.ass;
  - Settings › About and licences; root LICENSE (all rights reserved + LGPL §6 exception);
  - SideStore install guide (docs/INSTALL_ON_IPHONE.md), GitHub Releases (`release.yml` on `v*` tags) and a SideStore
    source (`releases/latest/download/apps.json`); a daily expiry reminder banner.
  - Repo made public 2026-11-20 (free Actions minutes). First release v0.2.0 (before the expiry banner and built-in subtitles).
- 2026-11-30: player-lookup-timeline goal done on main and released as v0.6.0, every task **verified in
  CI** on its own PR: T-031 Lookup in Make a Card; T-038 a tap on a playing video paused it (undone by T-055: a tap only shows or hides the controls); T-039 the landscape top bar
  never covers the popup (its area also ends above the line while the bars show); T-040 drag the popup anywhere in portrait,
  drop on the close circle to dismiss; T-041 edge grips and a long press on the body to move; T-042 Make a Card top layout and
  zoomable timeline; T-043 font weight and outline controls; T-044 design pass (long episode titles wrap); T-045 entering
  Move-Text closes the popup and shows the arrows at once.
- 2026-12-01: polish-sync-cards goal done on main (released as v0.7.0), every task **verified in CI** on its own PR:
  T-046 new look for things you can move (Move-Text outline); T-047 the popup shows it can move, with a "Hold to move" hint;
  T-048 style-menu plus and minus react to every tap; T-049 weight, outline and background in the landscape style card;
  T-050 Shows / Subtitles switch on the home screen; T-051 the card's screenshot lands in Anki's Picture field; T-052 tap a
  card on the Sync screen to preview it as an Anki card and edit its text; T-053 deleting a card asks first; T-054 synced
  cards sit in a locked "Already synced cards" section.
- 2026-12-01: v0.7.1 hotfix (T-055, PR #74): a tap on the video only shows or hides the controls and never pauses;
  only the play/pause buttons play or pause.
- 2026-12-02: v0.7.2 (T-056, PR #75): the centre play button answers in an 88 x 68 pt touch area (sizes in
  `PlaybackOverlayMetrics`, PlayerView.swift), the play/pause glyph swaps in 0.15 s (0.1 s fade with Reduce Motion), and the
  controls' auto-hide never hides them while paused.
- 2026-12-07: v0.7.3, every task **verified in CI** on its own PR: T-057 (PR #76) the overlay's touch areas grow to play
  96 x 88 pt and skips 88 x 88 pt, adjustable in Settings > Touch areas; T-058 (PR #77) the Library has its own pinned header
  ("Clip Deck" title row, the four buttons, the Shows / Subtitles switch) on a solid background, the system bar hidden there;
  T-059 (PR #78) the playback position is saved to the store on pause, leave, background and every 5 s of playback, never
  before the resume seek finishes (`PlaybackResume`, PlayerModel.swift).
- 2026-12-07: v0.7.4 (T-060, PR #79): the dictionary popup's text can be selected and copied (system menu; copies leave out
  the furigana); holding anything that isn't text still moves it (hint "Hold empty space to move"). The app's text check
  (`LookupTextProbe`) runs in an isolated `.defaultClient` world; page JavaScript stays off. The close circle arms only after
  the finger moves 10 pt.
- Not yet verified on a real iPhone: SideStore install and the daily refresh, landscape and the panel, MKV import from Files
  (incl. iCloud, multiple audio tracks, HEVC 10-bit, ASS styles), the expiry banner date, VoiceOver, sync with desktop Anki,
  the popup gestures (edge grips, hold-to-move with scrolling, drop-on-close, haptics),
  and the Picture field and synced-cards section with desktop Anki.
- Not in v1: see docs/PRODUCT_SPEC.md "Not yet implemented". Blocked: T-007 TestFlight (needs a paid Apple Developer account).
