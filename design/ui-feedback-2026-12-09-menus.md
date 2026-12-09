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
| Campaign opening draft | Seed, Settings, Return, Quit / Abandon campaign | **Return to menu?** "The draft starts over." - gold *Save and leave*, *Keep playing* | **Abandon campaign?** - red *Abandon*, *Keep playing* (deletes the run's save, back to the main menu) |
| Campaign duel | Seed, Settings / Return, Quit, Abandon campaign | **Abandon campaign?** - red *Abandon and leave* / *Abandon and quit*, *Keep playing* (deletes the run's save) | as above |
| Campaign rewards after a won fight | Seed, Settings, Return, Quit / Abandon campaign | **Return to menu?** / **Quit to desktop?** - gold *Save and leave* / *Save and quit*, *Keep playing* (the room done, the gold kept) | as above |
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
