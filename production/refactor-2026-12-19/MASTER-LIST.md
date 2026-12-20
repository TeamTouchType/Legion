# Refactor master list (19 Dec 2026)

Status: done, see [REPORT.md](REPORT.md). Section 4 is open for the owner.

Details of every item are in `findings/*.md` under the same id. The test for keeping an item: it removes real duplication or
dead code, prevents a class of bug, or puts a responsibility in one place. "Tidier to look at" alone was cut.

Order: structure first, with the behaviour proof unchanged (rules fingerprint, 42 fixed screens, save files of 0.8.26, full
suite); bug fixes after it in their own step, each with a test that failed first, because they change the proof on purpose.

## 1. Bugs to fix

| Id | What the player gets |
|---|---|
| CORE-22 | Looking at a draft no longer moves the series' random sequence (offers are drawn when the draft starts) |
| CORE-09 | An opponent's card in a forced pick shows its real cost |
| CREST-02 | Tyrant's Lantern's Fire Type goes when the unit leaves the Field |
| CORE-01 | The bot sees the right Race with two Mirrors of Metamorphosis |
| CREST-01, 03, 06 | The bot reads Paralyse, the Carnivore Plant's Earth immunity and Sneaky Snunday correctly |
| CREST-05 | Tried and left out: the forecast that uses up Burn, Shield, Pierce and the guard won 120 of 260 games, no gain |
| CREST-04 | The bot's draft and reward choices leave the main thread (up to 0.3 s blocked today) |
| Campaign gems | A crash while a run's gems are paid can no longer pay them twice |
| CREST-11, SERV-04 | No save, deck, statistic or gem balance can be lost to a crash while it is written |
| MATCH-01, MENUS-28 | A repeated message stays its full time |
| MENUS-01, 25, 26 | Reduced motion: the deck builder message goes; gem counts never jump back |
| MENUS-27 | A locked border chip does not drift |
| MENUS-29 | Decks no longer opens on a deck saved earlier from a lobby |
| MSCR-01 | The gem amount does not come back while the post-game screen fades out |
| MSCR-02 | A second shake never leaves a button or tile out of place (with MENUS-27) |
| MSCR-03 | Clicking the next room during a burn does not start the burn again |
| MSCR-07 | Folded cards of an offer stay folded |
| MSCR-08 | The second click of a double click on Claim does not skip the gems (confirm in a window first) |
| MKIT-01 | History: a series of five or more games scrolls sideways; its buttons stay in the window |
| MKIT-02 | History ignores keys while Settings is open over it |
| MKIT-03 | Scrolling reaches the very end of a list, and the "more below" fade goes |
| MKIT-04 | Turning the mouse wheel beside a popup no longer closes it |
| MKIT-06, 07 | A taken lobby seat loses its gold light; Up in the small menu starts at the last row |
| MKIT-11, 13 | A closing dialog takes no second click; Statistics logs no errors while it counts |
| MKIT-12 | Reduced motion: dialogs fade without growing |
| MFX-01 | Cards flying to a pile have the right size in small windows |
| MFX-18 | A retried match starts its clock at zero (confirm first) |
| History leak and scroll error (test agent) | A game without events leaks nothing; changing the History filter logs no error |
| MCARD-02 | Shapeshifter Loak shows "?" for its varying stats on the card face, as the details pane does |
| MCARD-03, MATCH-17, MATCH-28 | No engine errors from empty tweens and freed cards; an answer only goes to the prompt it was picked for |
| SERV-01 | Downloads lose 19 MB of test-report logos and 231 dev scripts |
| SERV-02 | Statistics carry the true version (they all say 0.9.1) |
| SERV-07 | A guest's name is cleaned before it reaches the game log |
| TESTS-03, 10, 11, 12 | Tests never touch the player's files, share no state or port, and fail on new engine errors |

## 2. Work packages (structure, no change to behaviour)

| Package | Items | Owns |
|---|---|---|
| A Foundations | MFX-07 + CORE-11 + MENUS-08 + MCARD-10 + SERV-17 + TESTS-10 (one RunMode, one UserSettings), SERV-04 (AtomicFile), MENUS-22 | src/core/run_mode, user_settings, atomic_file and every store's load and save |
| B Rules engine | CORE-02, 03, 04 (a, b), 05 (1), 06, 08, 12, 13, 14, 15, 17, 20, 21, 24, 25, 27, 28, 29, 30; CREST-09, 14, 15, 16 | src/core |
| C Bot | CORE-07 + CREST-12, CORE-16, CORE-26, CREST-07, 08, 13 | src/ai |
| D Services | SERV-03, 06, 07, 08 (constants, dead parts), 09, 10, 15 (id checks) ; MENUS-18 | src/net, stats, telemetry, tutorial |
| E Project | SERV-01, 02, 05, 10, 12 (warnings), 16; TESTS-16 to 21; MENUS-12 | export, project settings, tools, src/dev, main.gd flags |
| F Kit | MKIT-08, 09 (same timings), 10, 14, 16, 17 (openings), 19, 20 and the merges its map marks "nothing"; MENUS-02, 03 (step 1), 05, 09, 10, 11, 15, 16, 20, 21, 33; MATCH-11, 12 (same numbers), 13; MCARD-08, 09 | src/ui/gilt, widgets, ui_style |
| G Screens | MSCR-04, 05, 06, 09, 10, 11, 12, 13; MENUS-04, 06, 07, 13, 19, 23, 30, 31 | src/ui/menu, collection, campaign, series, inspect |
| H Match | MFX-02 to 06, 09, 11, 12, 13, 14, 15, 17, 19, 20, 22, 24, 25, 28; MATCH-02, 03, 04, 05, 06, 08, 09, 10, 18 (same behaviour), 19, 20, 22, 25, 26, 27; MCARD-01, 04, 11, 12, 13, 15 | src/ui/game, board, card, fx, cursor, audio |
| I Tests | TESTS-13, 14, 21 and what A to H move | tests |

## 3. Cut: not worth it

| Id | Why |
|---|---|
| CORE-05 (2) | A hand-kept table of ops would be a second list to maintain; the new "every op resolves" test gives the same safety |
| CORE-10 | Merging the play checks changes which refusal shows first, or needs so many switches that nothing is gained |
| CORE-19 | The card dictionary is cloned and saved as it is; listing its keys in one place is done with CORE-26, removing every default is churn |
| CORE-23 | Merging the preview with the engine rewords the notes on attack targets |
| MATCH-14 | Roles instead of labels would change the network view; the labels are constants and covered by tests |
| MATCH-15, 29 | Event-driven hover and a common sleep rule: feel would be at risk for microseconds |
| MATCH-16 | Not a bug when tried; one guard is enough |
| MATCH-23, MENUS-24 | Mass edits of box builders and long functions only for length |
| MATCH-24 | No trigger was found; the guards exist. The rule goes into the coding notes |
| MCARD-06 | ZoneMesh is measured first; it stays unless it saves nothing |
| MCARD-14 | Records produced and read in the same file |
| MFX-08, 10, 23, 26, 27 | Typed records and enums for data that stays inside two files, or rewrites of hover and slot marking: risk without a fault to point at |
| MKIT-18 | Translation is not planned; the rule is marked as not applied |
| MENUS-17 | Comments are brought to the present only where code is touched |
| SERV-08 (split), SERV-18 (frame work) | Moves statics around without preventing anything |
| TESTS-15 | Renaming hundreds of suites hides real changes; new suites follow the naming rule |

## 4. For the owner (would change something you see or feel)

| Id | Choice |
|---|---|
| MENUS-03 (2, 3), MENUS-14 | One gold, one red and one scroll feel everywhere: small colour and scroll differences on some screens |
| MATCH-07 | A long prompt in a small window would stay in the left column instead of jumping to the top strip |
| MATCH-18 | A resumed series would not deal the opening hand again |
| MKIT-05 | Gamepad accept and cancel do nothing today: support them, or say pads are not supported |
| MKIT-15 | Settings, menus and dialogs usable by keyboard, with focus rings |
| MKIT map | Merging the older buttons, scroll bars, labels and tips into the Gilt ones: small visible changes, listed there |
| MFX-16, 29 | Captions that repeat what the board shows (attack outcome sentence, spotlight and clock labels) |
| MATCH-21 | Remove the "click a card" hint in the empty Card details pane |
| Effects | No card seems to trigger the Divine Serpents' joint strike any more: remove its drawing code (two files), or bring the card effect back |
| Button labels | Two card buttons are cut off on screen: "Draw a card, then…" (169) and "Switch ATK/DEF of…" (143). They need a short label from you |
| Prompt pane placing | MATCH-07 and 08 belong together: placing the pane once instead of in steps moves or resizes 4 to 13 of 177 recorded prompts a little |
| Very small window | At 1280x720 (below the smallest supported size) picking cards for an exact cost squeezes the pane to half its width |
| Gold buttons | Their hover was meant to ease in softly, but the setting never took effect: turn it on, or keep today's look |
| In-match menu scoreboard | A point just won shows at once and then pops in: it was probably meant to wait |
| Tutorial arrow | Meant to avoid the sidebar's text, but never has: fixing it moves the arrow on some steps |
| Pile list | An empty 12 px line above it, left from a removed hint: close the gap? |
| Fusion picker | Explains itself in a sentence ("Each of these can Fusion Summon it now…"): remove it? |
| History | In a long series with many rewards the final deck row is partly scrolled out of view: smaller reward tags would avoid it |
| MCARD-05 | Remove the stand-in drawings for upgrades and buttons whose picture is missing |
| MENUS-32 | Pressing Done within 0.2 s of Spin Again: ignored today, the paid spin plays (proven) |
| CORE-18 | The bot thinking to a fixed depth instead of a time limit: the same moves on every computer |
| CREST-02 (question) | May a unit that attacked, left and came back in the same Battle Phase attack again? Today it may not |
| CREST-08 | Should the bot's drafter value cards that name each other? The code for it never worked and is removed |
| SERV-12 | The renderer: the project says Compatibility, the game runs Forward+. Left as it runs today |
| SERV-13 | 2.8 GB of old test screenshots in the repository: archive or keep |
| SERV-14 | Card art is 57% of the download; smaller art would be slightly softer in the close-up |
| TESTS-05 | A version check when two players connect |
