# Board: clip-deck
Goal: select and copy the dictionary popup's text; holding empty space still moves it · Branch: loop/popup-text-select · Updated: 2026-12-07

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-060 | Select and copy the dictionary popup's text; holding empty space still moves it | frontend | — | done | 2 | PR (pending) |

## History (earlier goals)

Goal: a pinned home header (title never overlaps the Shows / Subtitles switch) and episodes always resume where you left off · Branch: loop/home-header-and-resume · Updated: 2026-12-06

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-058 | The home screen header stays pinned at the top, and the title never runs into the Shows / Subtitles switch | frontend | — | done | 3 | PR #77 (f7fa275) |
| T-059 | An episode always reopens where you left off, even after the app is closed or killed | backend | — | done | 1 | PR #78 (afa44cb) |

Goal: bigger touch areas for the overlay's play and skip buttons · Branch: loop/bigger-touch-areas · Updated: 2026-12-02

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-057 | The overlay's play and skip buttons answer in much bigger touch areas | frontend | — | done | 3 | PR #76 (b21e542) |

Goal: the centre play button is easier to hit and its play/pause icon swaps quickly · Branch: loop/overlay-button-feel · Updated: 2026-12-01

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-056 | The centre play button is easier to hit, and its play/pause icon swaps quickly | frontend | — | done | 3 | #75 |

Goal: a tap on the video shows the overlay and never pauses (fix for v0.7.0, release v0.7.1) · Branch: loop/tap-shows-overlay · Updated: 2026-12-01

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-055 | A tap on the video shows the controls and never pauses; only the play button plays or pauses | frontend | — | done | 2 | #74 |

Goal: polish movable objects and style menus, home tabs, Anki picture fix, card preview and edit on Sync · Branch: loop/polish-sync-cards · Updated: 2026-12-01

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-046 | New look and feel for things you can move, starting with the Move-Text outline #54 | frontend | — | done | 1 | c3802b5 |
| T-047 | Dictionary popup clearly shows it can be moved, with a "Hold to move" hint #55 | frontend | T-046 | done | 1 | f5babea |
| T-048 | Plus and minus buttons in the subtitle style menu clearly react to every tap #56 | frontend | — | done | 1 | 3080958 |
| T-049 | Change weight, outline and background from the landscape style card #57 | frontend | T-048 | done | 1 | 9cbe1e2 |
| T-050 | A tidy, good-looking Shows / Subtitles switch on the home screen #58 | frontend | — | done | 1 | 6c2078e |
| T-051 | The card's screenshot lands in the Picture field in Anki #59 | backend | — | done | 1 | f32bdc4 |
| T-052 | Tap a card on the Sync screen to preview it as an Anki card and edit its text #60 | frontend | — | done | 1 | 57b763c |
| T-053 | Deleting a card on the Sync screen asks "Are you sure?" first #61 | frontend | T-052 | done | 1 | 0d28a06 |
| T-054 | Synced cards move to an "Already synced cards" section and are locked #62 | frontend | T-053 | done | 1 | 9fbf75e |

Goal: player controls, Move-Text, offline dictionary, clip timeline · Branch: loop/player-lookup-timeline · Updated: 2026-11-30

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-019 | New app icon #21 | frontend | — | done | 1 | aa89224 |
| T-020 | Split the simulator job #22 | backend | — | done | 3 | 9f73098 |
| T-021 | Centred playback overlay, plain bottom pause button, new bar layout #23 | frontend | — | done | 3 | e845306 |
| T-034 | Harden the known flaky tests #39 | backend | T-021 | done | 2 | d3c4fa2 |
| T-022 | Subtitles avoid the overlay #24 | frontend | T-021 | done | 2 | 3400e19 |
| T-023 | Continuous position plus separate resets #25 | backend | T-022 | done | 1 | cdf3df8 |
| T-024a | Move-Text button and menu with the blue outline #26 | frontend | T-021, T-023 | done | 2 | 1adb3e9 |
| T-024b | Font menu without arrows, with its own Reset #27 | frontend | T-024a | done | 2 | 465649d |
| T-035 | Find and remove the invisible layer over the landscape player (a system banner) #40 | frontend | — | done | 2 | f9f896f |
| T-036 | Let the CI simulator settle before the UI tests start #41 | backend | — | done | 2 | 07be1ab |
| T-037 | Find why the dictionary reorder sometimes snaps back #42 | frontend | T-028 | done | 1 | 0eef1f4 |
| T-025 | Drag the outline #28 | frontend | T-024a | done | 2 | 7e905f1 |
| T-032 | Timeline maths #29 | backend | — | done | 2 | c2531f5 |
| T-033 | Timeline view in Make a Card #30 | frontend | T-032 | done | 1 | 93c8c67 |
| T-026 | Dictionary store and Yomitan importer #31 | backend | — | done | 1 | 748f6d1 |
| T-027 | Deinflection and lookup engine #32 | backend | T-026 | done | 2 | 1949022 |
| T-028 | Dictionary manager #33 | frontend | T-026 | done | 3 | 54e9cf0 |
| T-029a | Dictionary popup: formatted entries #34 | frontend | T-027, T-028 | done | 1 | c2eb079 |
| T-029b | Dictionary popup: move, resize and reset #35 | frontend | T-021, T-029a | done | 3 | 62a3248 |
| T-030a | Lookup Mode in the player: tap or hold a word #36 | frontend | T-021, T-029b | done | 3 | fcd59bc |
| T-030b | Lookup Mode in the player: Use for a card #37 | frontend | T-030a | done | 2 | 4f7d0b8 |
| T-031 | Lookup in Make a Card #38 | frontend | T-030b | done | 2 | 83edb33 |
| T-038 | Pause always wins a tap on the video #48 | frontend | — | done | 1 | a62b554 |
| T-039 | Landscape: the top banner never blocks the dictionary popup #50 | frontend | T-040 | done | 1 | 48e1f59 |
| T-040 | Dictionary popup: drag anywhere (portrait), never offscreen, easy dismiss #46 | frontend | — | done | 1 | 9741a87 |
| T-041 | Popup edges: visible resize, long-press body to move, reset icon #51 | frontend | T-040 | done | 1 | a833219 |
| T-042 | Make a Card: clean top layout and zoomable timeline #47 | frontend | — | done | 1 | f65dcf3 |
| T-043 | Change font: weight and border controls #45 | frontend | — | done | 1 | 2681428 |
| T-044 | Design pass on every screen #44, #49 | frontend | — | done | 1 | 6c36cb8, d1f9f96 |
| T-045 | Move-Text: entering closes the popup and highlights at once #52 | frontend | T-041 | done | 1 | cc69cd3 |

Goal: subtitle style controls (font, bold, offset, size, reset) · Branch: loop/subtitle-style · Updated: 2026-11-22

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-014 | Draw the on-video subtitle line in a saved style that always stays inside the video #15 | frontend | — | done | 1 | 93d3c08 |
| T-015 | Adjust the subtitle style from a menu in the portrait player #16 | frontend | T-014 | done | 3 | fab9468 |
| T-017 | Pick any installed font for subtitles, with Japanese that always renders cleanly #18 | frontend | T-015 | done | 1 | 31bc513 |
| T-016 | Adjust the subtitle style in landscape from a card in the bottom bar #17 | frontend | T-015, T-017 | done | 2 | c713b66 |
| T-018 | Stop Up when the line can't go higher, and trust a font's weight over its name #19 | frontend | T-016 | done | 2 | df44e8b |

Goal: MKV import, full-screen landscape player with resizable subtitle panel, SideStore refresh without a computer · Branch: loop/mkv-landscape-sideload · Updated: 2026-11-20

| ID | Title | Lane | Depends on | Status | Round | Result |
|----|-------|------|------------|--------|-------|--------|
| T-001 | Watch in landscape full screen, with controls that appear on tap #1 | frontend | — | done | 4 | ab238b4 |
| T-002 | Pop the subtitle list out on the right in landscape #2 | frontend | T-001 | done | 2 | dbe6201 |
| T-011 | Drag the divider to resize the landscape subtitle panel #11 | frontend | T-002 | done | 4 | 3f38205 |
| T-012 | Add the FFmpeg libraries, the test MKVs and the licence notices #12 | fullstack | — | done | 2 | 1489506 |
| T-004 | Convert an MKV file into a playable MP4 inside the app #4 | backend | T-012 | done | 2 | a2483ee |
| T-006 | Add an MKV episode from the upload sheet #6 | fullstack | T-004 | done | 1 | 428e97c |
| T-005 | Optional: use the subtitles built into an MKV #5 | fullstack | T-006 | done | 2 | ee09056 |
| T-013 | Tidy up the loose ends from the loop's reviews #13 | backend | T-005 | done | 2 | ad12371 |
| T-003 | Write the SideStore guide so Clip Deck refreshes itself without a computer #3 | backend | — | done | 3 | 9a66a4a |
| T-009 | Publish each Clip Deck build as a GitHub Release #9 | backend | — | done | 1 | e6138e1 |
| T-010 | Let SideStore find and install Clip Deck updates on its own #10 | backend | T-009, T-012 | done | 1 | 46fa8aa |
| T-008 | Remind me once a day to refresh in SideStore before the app expires #8 | fullstack | — | done | 2 | 0adca02 |
| T-007 | Upload a build to TestFlight from GitHub Actions #7 | backend | T-003 | blocked |  | Needs a paid Apple Developer account; Brent is staying on the free account for now |
