# Campaign mode (owner, 8 Dec 2026)

A single-player run: draft a small deck, then fight across a map of 12 floors to a boss. Design screen:
`~/Pictures/legion/screens/png/campaign-map.png` (and `html/campaign-map.html`), "Gilt Map C · Campaign Table".

## Owner's brief, and how each point is built

| # | Brief | Built |
|---|---|---|
| 1 | Play's Versus Bot banner becomes Solo, which opens Versus Bot and Campaign. The campaign starts with a draft of 1 Unit, 1 Spell, 1 Trap, 1 Power and 4 basics. | `MainMenu` pages `solo` and `campaign`; the Campaign page's panel shows a saved run (floor, HP, gold, seed) with Continue, a seed field and New run. The draft is a Series with `campaign_room.kind = "draft"` (quota and `basic_copies` from `data/mode_config.json` "campaign"), no Extra Deck picks and no bonus card; it ends when the deck is confirmed. |
| 2 | Both draft modes: no basic unit preselected; the deck cannot be confirmed until one is chosen. | `Series._new_draft` starts with `basic = -1`; `draft_confirm` is refused with "Choose your basic unit first."; the draft screen shows an empty slot and Choose, and Confirm deck stays disabled. The bot drafter chooses its own. |
| 3 | A randomly generated map, recreating the designed screen. | `CampaignMapScreen` (1600 x 1000 stage scaled to the window): the table art, candle grade, threads (red ahead, gold taken), pinned cards with badges and brass pins, rest tokens, the boss's full card, the player's map pin, HP and gold pills, the menu, the floor track, the legend, Deck, and the hovered room's preview. |
| 4 | 12 floors plus a boss; mostly combats with a few elites, rests and ? rooms; random links with no dead ends. | `CampaignMap.generate` (see Rules). |
| 5 | At least two starting options; no room over three links; no floor over four rooms. | As above: floors of 2-4 rooms (the last one at most 3, so the boss has at most 3 links in); at most 3 links onward and in. |
| 6 | Clicking a room goes straight to it; every fight is a combat against a deck picked at random for now. | Each fight's encounter is a Structure deck drawn from the run's seed; the bot (v2) plays it. |
| 7 | Combat gives 200 gold, an elite 400; the boss ends the run with the victory screen. Each combat gives a card from the deck. | `campaign.gold`; the card: 1 of 3 cards of the beaten deck (owner's answer: choose 1 of 3), offered first on the rewards page. |
| 8 | After a combat, the rewards page with only Draft a card and Remove a card, 100 gold each. | `campaign.combat_rewards`, `campaign.reward_costs`. |
| 9 | A rest: Duplicate and Upgrade (200 each) and Heal (300, half max HP). | `campaign.rest_rewards`, `heal_share` 0.5; the Heal pane shows the HP now and after. |
| 10 | A ? room: "Reward unlocked" and 200 gold (more kinds later). | `CampaignEventScreen.reward_unlocked`. |
| 11 | HP lost persists between games; HP above 60 does not. | The fight starts at the run's HP; the run keeps the HP the fight ends on, never above `max_hp` 60. |
| 12 | Gold persists between rooms. | The rewards' points are the run's gold; Finish keeps what is left. |
| 13 | Back on the map the room just done burns for a second or two and turns dark grey; rooms left behind fade at once. | `burn.gdshader` (a ragged glowing edge from the bottom up, embers) then charred grey with a tick; passed rooms at 38% opacity. |
| 14 | Clicking the next room walks the player's marker there first. | The pin slides along to the room (0.7 s), then the room opens. |

Later requests the same evening:
- **Seed** (owner: "so that two players can try the same run multiple times"): every random choice of a run comes from its seed code (8 characters, shown as ABCD-EFGH in the map's menu (its cog) and on the end page; typed in the Campaign panel). The map, the encounter decks, the draft's offers, each room's shuffles and reward offers and the card offered after each fight are derived from it (`CampaignRun.derive`). The bot's play is its own thinking and is not.
- **Gold everywhere**: reward points are gold in every series (100 gold per old point: 400 per game, Draft and Remove 100, Duplicate and Upgrade 200, Add 400); the reward rows show their gold and the picks gems became a gold purse. Older saves convert on load.
- **Quit** in the main menu's cog.
- **A wider map that pans**: floors 230 px apart (150 until 9 Dec), the map wider than the screen; the mouse wheel, a trackpad swipe or a click-and-drag pans it left and right (a drag never enters a room); it opens centred on the player.

## Owner's answers (8 Dec 2026)

- Losing a fight ends the run (Defeat page, the save removed).
- A run is saved after every room; Continue (main menu) and the Campaign page resume it on the map. (A room left before it was finished was played again; replaced on 9 Dec 2026, see Leaving a room.)
- Each fight offers 1 of 3 cards of the beaten deck.
- Points 1-14 are the whole brief.

## Rules of the map (`CampaignMap`, `data/mode_config.json` "campaign" > "map")

- 12 floors of 2-4 rooms; the last floor at most 3; then the boss.
- Links join one floor to the next only, never cross, and cover every room both ways (a monotone walk), plus a few extra non-crossing branches (`extra_link_chance` 0.35); at most 3 links onward and in per room.
- Floor 1 is all combats; elites and rests from floor 4 (`elite_from_tier`, `rest_from_tier` 3, counted from 0); two elites or two rests never follow each other on a link; otherwise weighted: combat 0.62, unknown 0.16, elite 0.11, rest 0.11.

## Choices made without the owner (to confirm)

- The map pans rather than fits one screen (owner's later request); floors 230 px apart (owner, 9 Dec 2026).
- The ? room's preview names it "A Strange Altar" (the design's) and a rest "A Quiet Camp"; a fight shows its encounter deck's name. One short line each.
- The Defeat / Victory page shows the floor reached, the gold and the seed, and a Main menu button.
- Leaving mid-room: replaced by the owner's leave rules of 9 Dec 2026 (Leaving a room, below).
- Seed codes use the letters and digits that cannot be mistaken (no 0/O, 1/I/L); anything else typed is ignored.

## Files

`src/core/campaign_map.gd`, `src/core/campaign_run.gd`, `src/core/series.gd` (campaign rooms, gold, basic unchosen),
`src/ui/campaign/` (map screen, burn shader, event page), `src/ui/menu/main_menu.gd`, `src/ui/main.gd`,
`src/ui/menu/session_launcher.gd`, `src/ui/game/game_reward_panels.gd`, `reward_row.gd`, `gold_purse.gd`,
`deck_select_view.gd`, `game_menu.gd`; assets `assets/art/campaign/` (the design's table art and ? card back),
`assets/icons/gilt/flame-kindling.svg`, `bot.svg` (from the design files).

Tests: `tests/unit/campaign/campaign_run_test.gd`; menu, rewards and draft tests updated. Evidence:
`production/qa/evidence/2026-12-08-campaign/` (`src/dev/campaign_shots.gd`, `src/dev/campaign_flow_shots.gd`).

## Owner feedback on the map (9 Dec 2026)

- The floors 230 px apart; inside a floor the rooms keep their order and sit near the rooms they link to (short
  threads), at least 185 px apart, then a small nudge seeded from the run (`derive("layout")`): `MapLayout`.
- Bigger rooms (cards 84 x 126, rest tokens 84, the boss 180 x 270), badges over the card's foot.
- The new parchment map art (`assets/art/campaign/map_background.jpg`, lossy import) fills the map's height and
  covers its whole width; `map_table.jpg` stays for the end page. A light vignette at the edges only.
- The player's marker shows their avatar (`PlayerProfile.avatar()`) in the pin's head.
- Hovering any room outlines it and lifts it a little; only the rooms that can be entered show the pointing hand.
- The seed left the title for the map's menu, which is the main menu's cog and dropdown (the seed as a plain line,
  Main menu, Abandon run). Gold shows with the gem icon.

## Leaving a room (owner, 9 Dec 2026)

The in-game menu's Return to menu, Quit to desktop and the window's close button, per stage of a run (table:
`design/ui-feedback-2026-12-09-menus.md`; code: `GameMenu.leave_plan`):

- **A duel:** leaving forfeits the duel, and so the run. The rows are red, the confirm is "Abandon campaign?" with
  *Abandon and leave* / *Abandon and quit*, and confirming deletes the run's save, as Abandon campaign. This ends the
  free retry (leave a losing fight, replay it from the map at the pre-fight HP).
- **The opening draft:** the run is saved before the draft (`_campaign_draft`); leaving keeps it and it resumes at
  the draft with the same offers. Plain rows; the confirm is *Save and leave*, with "The draft starts over."
- **The rewards after a won fight, and a rest:** leaving keeps the room. The rewards end as they stand (Series
  command `leave_room`: what was bought is kept, an offer rolled but not picked is dropped, the gold left is kept),
  the run takes the room (`CampaignRun.finish_series`) and is saved, so Continue lands on the map with the room
  burned. Plain rows; the confirm is *Save and leave*.
- **Abandon campaign** is always the menu's last row (red), in every room. Its dialog and the map's are titled
  "Abandon campaign?".
- The seed is a line in the in-game menu (as in the map's cog menu), no longer on the field.
