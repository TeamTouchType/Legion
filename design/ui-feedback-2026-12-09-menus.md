# In-game menu and leave / forfeit prompts (owner feedback, 9 Dec 2026)

Code: `legion/src/ui/game/game_menu.gd` (`GameMenu.leave_plan`, `leave_is_safe`, `row_order`, `confirm_abandon_run`,
`concede_text`), `legion/src/core/series.gd` (`leave_room`), `legion/src/ui/main.gd` (`_watch_room`).
Tests: `legion/tests/integration/ui/ui_game_menu_2026_12_09_test.gd`,
`legion/tests/integration/campaign/campaign_main_flow_test.gd`.
Evidence: `production/qa/evidence/2026-12-09-feedback/game-menu/` (first pass) and
`production/qa/evidence/2026-12-09-feedback3/game-menu/` (colour by consequence, campaign leave rules, seed and cog;
driver `legion/src/dev/game_menu_1209_shots.gd`).

## The menu

- The look of the main menu's cog dropdown and the campaign map's menu (`GiltDropdown`: dark grained panel, gold
  notch under its button, Lucide icon + Cinzel rows lit by the gold wash). It still grows out of the Menu button
  (or a series page's cog). Esc opens and closes it. Up / Down / Enter move through it in the order shown.
- The Menu button on the field is a cog (Lucide `settings`, owner, 9 Dec 2026, second pass; was three lines).
- Top: the series score (series of 2+ games), the campaign run's seed (a line, not a choice: the seed icon and
  `ABCD-EFGH`, as in the campaign map's cog menu), then Settings, View lobby (online), Stop watching (spectator).
- **Colour by consequence** (owner, 9 Dec 2026, second pass): a row is red only when using it forfeits a duel or
  abandons a series or a campaign. Return to menu and Quit to desktop are plain rows in the top section when leaving
  saves or loses nothing; when leaving forfeits they move under the divider into the red group, around Concede game.
  Concede game and Abandon campaign are always red. **Abandon campaign** (it replaced Concede in a campaign) is
  always the last row and always has that name. `GameMenu.leave_is_safe` / `row_order`.
- The seed is no longer on the field (it was in the top strip).
- **One vocabulary, one colour rule** (batch 4, design review M10): every menu says **Main menu** and **Quit** (the
  in-game and draft menu said "Return to menu" and "Quit to desktop"; the tables below keep the old row names). A row
  is red only when using it loses progress the player cannot get back: forfeiting a duel or a series, leaving a
  series' deck choice or draft (the series is abandoned), abandoning a campaign. It is cream when leaving saves (a
  campaign room or its opening draft, a series between duels) or loses nothing (spectator, tutorial, a finished
  series). So in a campaign duel Main menu and Quit are red (leaving forfeits the run, the dialog says "Abandon
  campaign?"), and on the campaign map they are cream. A save-and-leave dialog is titled "Leave for the main menu?"
  or "Quit the game?".

## What leaving actually does

- Series saves (`SeriesStore.save`) happen only between duels (rewards, who goes first), and never for a campaign room.
- A campaign run is saved on the map before each room (`CampaignRun.save`, `current = -1`) and before its opening draft.
- Campaign duel: leaving forfeits the duel and so the run. The run's save is deleted, as Abandon campaign. (Until
  9 Dec 2026 the run came back on the map before the fight, a free retry.)
- Campaign rewards after a won fight, and a rest: leaving ends the room with what was bought so far and the gold
  left (`{"t": "leave_room"}`: the rewards finish as they stand, an offer rolled but not picked is dropped). The
  run takes the room (`CampaignRun.finish_series`, from main.gd `_watch_room`) and is saved, so Continue lands on
  the map with the room burned.
- Campaign opening draft: the run was saved before it, so leaving resumes at the draft with the same offers.
- The tutorial saves nothing, and its own Exit tutorial leaves without asking. Return to menu does the same.

## Situation -> menu -> dialog

Buttons: red = danger, gold = primary, plain = secondary. "leave" becomes "quit" for Quit to desktop and the
window's close button. "Series" becomes "game" in a single game (best of 1). Dialogs have no message line unless one
is shown. Menu rows: plain rows / red rows (under the divider).

| Situation | Menu rows (plain / red) | Return to menu, Quit to desktop, window close | Concede game / Abandon campaign |
|---|---|---|---|
| Bot / hot-seat / LAN / Steam series, duel | Settings (+View lobby online) / Return, Concede, Quit | **Forfeit the series?** - red *Forfeit and leave*, *Keep playing* | **Concede this game?** "The series goes on." (only when it does) - red *Concede*, *Keep playing* |
| Same, deck choice or draft | Settings / Return, Quit | **Abandon the series?** - red *Abandon and leave*, *Keep playing* | - |
| Same, rewards or who goes first (between duels) | Settings, Return, Quit / - | **Leave the series?** - gold *Save and leave*, red *Forfeit and leave*, *Keep playing* | - |
| Online guest between duels | as above | as above (Save: the host keeps the save; resume by joining the host again) | - |
| Online, host gone or series over | Settings, View lobby, Return, Quit / - | leaves at once (nothing to forfeit) | - |
| Online, match paused (Leave match on the pause panel) | - | same as the duel row (forfeiting works while paused) | - |
| Spectator | Settings, View lobby, Stop watching, Quit / - | leaves at once (nothing forfeited) | - |
| Tutorial | Settings, Return, Quit / - | leaves at once (like Exit tutorial) | no Concede (the tutorial refuses it) |
| Campaign opening draft | Seed, Settings, Return, Quit / Abandon campaign | **Leave for the main menu?** "The draft starts over." - gold *Save and leave*, *Keep playing* | **Abandon campaign?** - red *Abandon*, *Keep playing* (deletes the run's save, back to the main menu) |
| Campaign duel | Seed, Settings / Return, Quit, Abandon campaign | **Abandon campaign?** - red *Abandon and leave* / *Abandon and quit*, *Keep playing* (deletes the run's save) | as above |
| Campaign rewards after a won fight | Seed, Settings, Return, Quit / Abandon campaign | **Leave for the main menu?** / **Quit the game?** - gold *Save and leave* / *Save and quit*, *Keep playing* (the room done, the gold kept) | as above |
| Campaign rest | as the rewards | as the rewards | as above |
| Campaign fight over (run won or lost, the end hold) | Seed, Settings, Return, Quit / Abandon campaign | leaves at once (the run's result is already applied and saved) | as above |
| Series over (result page) | Settings, Return, Quit / - | leaves at once | - |

## Judgement calls for the owner

1. **Leaving a campaign room's rewards drops an offer not yet picked.** The beaten deck's card offer (free) or a
   Draft / Upgrade offer already paid for is dropped, not picked for the player; the gold paid for it stays spent
   (the existing rule: an offer's gold is spent when it is rolled). Everything picked and the gold left are kept.
2. **No message line on the rewards / rest Save dialog.** "Save and leave" says it. The opening draft keeps one
   line, "The draft starts over.", because the picks made so far are not kept.
3. **The safe confirm stays.** Return to menu on a campaign stage that saves still asks once (gold Save and leave,
   Keep playing), as the between-duels dialog does, so a stray click does not end a rest early.
4. **Spectator, tutorial, finished series, host gone:** nothing is lost, so the rows are plain and there is no red
   group (no divider) unless Concede is shown.
5. **The opening draft is saved** (lead session, 9 Dec 2026): the run is saved before the draft, so leaving it resumes
   the run at the draft with the same offers (the seed).
6. **Mid-duel title.** "Are you sure?" (owner, 7 Dec) is now "Forfeit the series?" / "Forfeit the game?", so the title
   names what is lost. The buttons are unchanged.
7. **Concede line.** "Your opponent wins this game; the series continues." was wrong in a single game and when the
   loss decides the series. It is now "The series goes on." and shows only when that is true.
8. **Seed placement.** The seed line sits first in the menu, above Settings, as on the campaign map's cog menu.

# Main menu, batch 4 (owner notes, 9 Dec 2026)

| Note | What changed | Where |
|---|---|---|
| One button on a modal is centred | Every Gilt modal (`GiltModal`) centres its footer while the footer's only visible content is one button; spacers fold away, and a second button (or a status line) puts the footer back as it was given. Covers the profile dialog (Save), the campaign Options (Done), Credits (Close), saved series (Close), a one-choice `ConfirmDialog`, and any in-game modal built on `GiltModal`. | `src/ui/gilt/gilt_modal.gd` |
| Campaign panels | *Current campaign* and *New campaign*: centred header, no close button (Esc and the crumb go back), no seed (the run's seed figure and the Options seed chip are gone; the seed lives in Options only), buttons centred. | `src/ui/menu/main_menu.gd` |
| Profile chooser | The cog holds Settings, Credits (and Quit on the main menu). Clicking the profile block opens a small chooser: avatar and name centred, then Profile, Customisation, Statistics (the cog dropdown's row style). Each closes the chooser and opens its panel; closing that panel returns to the menu. | `src/ui/menu/profile_menu.gd`, `menu_cog.gd`, `main_menu.gd` |
| Bigger back labels | Page crumbs and the sub-screens' top-bar back crumb: 17 px (were 14), chevron 17 px. | `GiltTopBar.BACK_PX`, `menu_page.gd` |
| Pennant art | Tutorial: Alasdair the Inventor; Single player: The Lone Warrior; Multiplayer: Kingpin of the Marked Claw; Versus Bot: Akiramari; Campaign: Solomon, the Captain; Join Game: Man's Best Friend; Host Game: The Sweeper. Art is scaled to cover the frame and cut from the top (`GiltBanner.art_focus`). | `main_menu.gd` `BANNERS`, `BANNER_CARDS`; `gilt_banner.gd` |
| Join left, Host right | Multiplayer page order. | `main_menu.gd` |
| "Practice" | The kicker over Versus Bot. | `main_menu.gd` |
| Gems | The menu bars' placeholder count is now `GemBank.total()` with the gem-small art; it refreshes when `GemBank.revision` changes. Campaign gold keeps the coins icon. `PlayerProfile.COINS_TEXT` is gone. | `gilt_top_bar.gd` (`GemCount`), `menu_page.gd` |

Judgement calls:

1. **Chooser header** shows the player's avatar and name (no rank line, no close button): Esc or a click outside
   closes it, like the cog dropdown.
2. **Back from a chosen panel goes to the menu,** not back to the chooser (the chooser behaves like a dropdown).
3. **Statistics: Close centred, the sync line stays at the bottom left** (the sync line and a mirror spacer share
   the spare width, so Close sits mid-panel).
4. **Versus Bot: Start series centred** (as Host Game's Start battle), and the "Choose the bot's deck" check moved
   from the footer into the body under the seats, so Start series never jumps when the check hides for a draft.
5. **Pennant art edges:** the art is drawn 1.2 % in from its sides and top (`GiltBanner.ART_CUT`): The Sweeper's art
   has a pale line down its right edge that showed at full width.
6. **The chooser's rows are left-aligned** (icon then label, as in the cog dropdown) under the centred avatar and
   name.
7. **Host Game, Versus Bot and Lessons** panels keep their left-aligned header and close button (the notes named
   the campaign panels only).
8. **The card fan behind modals.** It was already under the same dim as the rest of the menu (measured: fan pixels
   at 0.26-0.28 of their brightness, the LEGION title at 0.25); it reads brighter only because its art is the
   brightest thing on the menu. Behind the centred sections (Settings, Credits, Customisation, Statistics) it now
   stays shown and dimmed instead of vanishing, and while any modal is open it folds back at once and ignores the
   pointer (`MenuCardFan.paused_when` = `MainMenu.modal_open`).

## Batch 4, design review 1 fixes (menus)

- **One way to close a modal:** the × only. Statistics, Credits, Customisation and Saved series have no bottom
  Close; Customisation's footer is Preview table alone, centred; panels without a footer fit their content.
- **One head pattern:** the title alone, no kicker, on every menu modal and panel (Settings, Credits,
  Customisation, Statistics, Saved series, the chooser, Profile). Statistics is titled "Statistics".
- **Page panels titled by function**, never repeating the page title: Versus Bot > *New series*, Host Game >
  *Lobby*, Tutorial > *Lessons*, Campaign > *New campaign* / *Current campaign*. All four have the centred head
  without × (Esc and the crumb go back). New series and Lobby fit their content, and New series closes up when
  "Choose the bot's deck" hides (Draft).
- **Show, don't tell:** Statistics shows only the trophy and "No duels yet" when empty, with no sync line.
  Settings labels: "Reduced motion", "Fast animations", "Custom cursor", "Privacy screen".
- **Words:** "Main menu" and "Quit". The top level's cog has no Quit (the list beside it has Quit); the pages'
  cogs keep it. In these menus red marks only Abandon (campaign) and Delete (saved series).
- **Layout:** pennant descriptions wrap evenly (`GiltBanner.balanced_lines`, no word alone on a line); the
  chooser's rows are centred as a block; campaign button pairs sit `PAIR_NUDGE` (10 px) right of node centre
  to centre on their visible extents; Settings fits its rows (no dead space above Defaults); the sub-screens'
  back crumb uses the pages' crumb style (17 px, 4 px tracking, parchment, x 56).
- **Friends lines:** with Steam off, `SteamBridge.friends()` is empty unless the dev-only `fake_friends` hook
  is set, so the live build cannot show "4 friends online" beside "Steam is off". The earlier shots used that
  fixture; the driver no longer does.

## Batch 4, design review 2 fixes (menus)

- **Saved series** is a centred modal over the dim like the other sections (title and ×). Each row shows the
  score as numbers only (no pips), "Best of 5 · Game 4" (the mode only when the names do not already say it,
  e.g. Hot-seat), and the date as "9 Dec · 08:05".
- **"Start series"** on both Versus Bot and the host lobby.
- **Join Game** panel: centred title "Friends" (the count at its right when there are friends); with nobody
  online it shrinks to the icon and "No friends online".
- **Campaign button pairs:** `PAIR_NUDGE` is now 18 px (measured: 10 px left the pair 8 px short of centre on its
  visible extents).
