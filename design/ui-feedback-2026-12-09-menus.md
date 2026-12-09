# In-game menu and leave / forfeit prompts (owner feedback, 9 Dec 2026)

Code: `legion/src/ui/game/game_menu.gd` (`GameMenu.leave_plan`, `confirm_abandon_run`, `concede_text`).
Tests: `legion/tests/integration/ui/ui_game_menu_2026_12_09_test.gd`.
Evidence: `production/qa/evidence/2026-12-09-feedback/game-menu/` (driver `legion/src/dev/game_menu_1209_shots.gd`).

## The menu

- The look of the main menu's cog dropdown and the campaign map's menu (`GiltDropdown`: dark grained panel, gold
  notch under its button, Lucide icon + Cinzel rows lit by the gold wash). It still grows out of the Menu button
  (or a series page's cog). Esc opens and closes it. Up / Down / Enter move through it.
- Top: the series score (series of 2+ games), then Settings, View lobby (online), Stop watching (spectator).
- Bottom, under a divider, the red group (Danger family): **Return to menu**, **Concede game** (or **Quit campaign**),
  **Quit to desktop**. In every mode: in a duel each one forfeits the game.
- Campaign: the run's seed (seed icon + `ABCD-EFGH`) in the top strip, top right beside the tool buttons.

## What leaving actually does

- Series saves (`SeriesStore.save`) happen only between duels (rewards, who goes first), and never for a campaign room.
- A campaign run is saved on the map before each room (`CampaignRun.save`, `current = -1`). A room left midway is
  not saved: the run comes back on the map before that room (HP, gold and deck as they were). A won fight left on
  its rewards loses the win and the rewards. The room is played again (or another reachable one is picked).
- The campaign run is saved before its opening draft (owner, 9 Dec 2026): leaving the draft keeps the run, which resumes at the draft with the same offers.
- The tutorial saves nothing, and its own Exit tutorial leaves without asking. Return to menu does the same.

## Situation -> menu -> dialog

Buttons: red = danger, gold = primary, plain = secondary. "leave" becomes "quit" for Quit to desktop and the
window's close button. "Series" becomes "game" in a single game (best of 1). Dialogs have no message line unless one is shown.

| Situation | Menu rows (top / red group) | Return to menu, Quit to desktop, window close | Concede game / Quit campaign |
|---|---|---|---|
| Bot / hot-seat / LAN / Steam series, duel | Settings (+View lobby online) / Return, Concede, Quit | **Forfeit the series?** - red *Forfeit and leave*, *Keep playing* | **Concede this game?** "The series goes on." (only when it does) - red *Concede*, *Keep playing* |
| Same, deck choice or draft | Settings / Return, Quit | **Abandon the series?** - red *Abandon and leave*, *Keep playing* | - |
| Same, rewards or who goes first (between duels) | Settings / Return, Quit | **Leave the series?** - gold *Save and leave*, red *Forfeit and leave*, *Keep playing* | - |
| Online guest between duels | as above | as above (Save: the host keeps the save; resume by joining the host again) | - |
| Online, host gone or series over | as above | leaves at once (nothing to forfeit) | - |
| Online, match paused (Leave match on the pause panel) | - | same as the duel row (forfeiting works while paused) | - |
| Spectator | Settings, View lobby, Stop watching / Quit | leaves at once (nothing forfeited) | - |
| Tutorial | Settings / Return, Quit | leaves at once (like Exit tutorial) | no Concede (the tutorial refuses it) |
| Campaign opening draft | Settings / Return, Quit campaign, Quit | **Return to menu?** "The run resumes at its opening draft." - red *Leave*, *Keep playing* | **Abandon run?** - red *Abandon*, *Keep playing* |
| Campaign fight (duel or its rewards) | Settings / Return, Quit campaign, Quit | **Return to menu?** / **Quit to desktop?** "The run resumes on the map, before this fight." - red *Leave* / *Quit*, *Keep playing* | **Abandon run?** - red *Abandon*, *Keep playing* (deletes the run's save, back to the main menu) |
| Campaign rest | Settings / Return, Quit campaign, Quit | as the fight, "...before this rest." | as above |
| Campaign fight over (run won or lost, the end hold) | - | leaves at once (the run's result is already applied and saved) | - |
| Series over (result page) | Settings / Return, Quit | leaves at once | - |

## Judgement calls for the owner

1. **The red group in every mode.** For a spectator, in the tutorial and after a series is over, Return to menu and
   Quit to desktop forfeit nothing but still sit in the red group, so the menu looks the same everywhere.
2. **Leaving a campaign room is red.** It keeps the run but throws away the room in progress (a won fight's rewards
   too), so it uses danger, not primary, and it never says "Save". The old dialog said "Save and leave", which was
   not true.
3. **Leaving a campaign fight is a free retry.** A player who is losing can leave and replay the fight from the map
   at their pre-fight HP. This is the existing save design, not changed here.
4. **The opening draft is saved** (lead session, 9 Dec 2026): the run is saved before the draft, so leaving it resumes
   the run at the draft with the same offers (the seed), and the dialog says so.
5. **Mid-duel title.** "Are you sure?" (owner, 7 Dec) is now "Forfeit the series?" / "Forfeit the game?", so the title
   names what is lost. The buttons are unchanged.
6. **Concede line.** "Your opponent wins this game; the series continues." was wrong in a single game and when the
   loss decides the series. It is now "The series goes on." and shows only when that is true.
7. **Seed placement.** "Top right, across from the Menu button" was read as top right in the top strip, left of the
   rules book and Menu buttons, level with them.
