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
| 9 | A rest: Duplicate and Upgrade (200 each) and Heal (300, half max HP). | Superseded 10 Dec 2026 (b): the rest site, see "Rest site and boss / elite intro" below. |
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

## Owner feedback, 9 Dec 2026 (batch 4)

| # | Owner | Built |
|---|---|---|
| 1 | "The campaign menu should have a quit option too." | The map's cog menu: the seed (a line), Main menu, **Quit**, Abandon campaign. Quit saves the run and quits the game (as the main menu's Quit). Consequence colours as the in-game menu: Main menu and Quit keep the run, so they are plain; Abandon campaign is red. `CampaignMapScreen.menu_items`, `quit_requested`. |
| 2 | "...when you confirm your campaign deck and go to the map, I see the defeat modal appear for a second..." | Root cause: confirming the opening draft ends its Series (`STAGE_OVER`), and the game screen drew every finished Series as the series result modal; the draft had no game, so 0-0 read as a loss: "SERIES OVER · BEST OF 1 / DEFEAT" until the fade reached the map. It happened on every run (the owner noticed it after abandoning one). A campaign room's end is no longer drawn as a series result (`GameSeriesOverlay.render`): the screen stays as it is while the run moves on to its own pages. The same modal no longer shows between a lost or won fight and the run's end page either. Regression: `tests/integration/campaign/campaign_end_flow_test.gd`. |
| 3 | "When you hover a card on the map it should not go in front of your player icon." | A hovered room rises over its neighbours by tree order (last child of PinnedNodes), never by `z_index`, so the marker (drawn after PinnedNodes) stays above it, and the HUD stays above both. |
| 4 | "The campaign defeat page shows up too quickly after the defeat animation..." | The run's end waits for the victory / defeat presentation to finish, then `CAMPAIGN_END_PAUSE` (2.75 s, `main.gd`) on the field. In a campaign the presentation reads "Victory" / "Defeat" with no series wording or score line. |
| 5 | "The defeat screen should have a try again button as well as a main menu button." | Defeat page: Main menu (Gilt secondary) and Try again (primary), centred, in the order of the game's two-button dialogs. Try again: a new run with a new random seed, straight into its draft. The Victory page keeps Main menu alone. The page's floor is the floor reached (the floor of the fight lost). |
| 6 | "...pick 1 of three card options, the main card from the deck (in the center) and then randomly pick two other cards from the deck (excluding basics)." | `CampaignRun.spoils(foe, seed, main_card)`: [other, main, other], the others distinct non-basic offerable cards of the beaten deck, seeded per room. Fewer cards: [main, other] or [main]. A main card that cannot be offered (an old save's Structure deck room) falls back to three random cards. |
| 7 | "The question mark icon on the campaign map looks strange and misaligned..." | See the ? room below. |
| 8 | Campaign enemy decks (`data/campaign_decks.json`): "randomly assign them to the enemy options on the campaign map matching the correct tier". | `CampaignDecks` (loader, `pick`): each combat / elite / boss room of a new run gets a deck of its floor (room tier + 1; bosses tier 13) and kind, drawn from the run's seed, not repeated on a floor while another fits; a floor without one of that kind uses the nearest lower floor (then higher, then elite -> combat, boss -> elite -> combat). The room's map card is the deck's `main_card`; the fight plays the deck under its name. Starter decks stay for everything else, and for maps drawn without the file. Save version 2 (room `deck_id`, run `gems`); a version 1 save keeps its Structure decks (room `deck` index) and loads with 0 gems. A `deck_id` no longer in the file is replaced by a deck of its floor and kind (seeded). |
| 9 | Gems: 50 per combat, 80 per elite, 250 for the boss, 10 per rest or ? room. | `CampaignRun.gems` (saved), from `GemBank.amount` (`mode_config.json` "gems"): paid on winning a fight (the room finished, rewards included), on finishing a rest and on a ? room. Not shown during the run. When the run ends (won or lost; a lost run keeps its gems) and it earned any, the post-game gem screen (`PostGameScreen`, kicker "FLOOR n OF 12", "You" vs the last opponent's deck) shows before the Victory / Defeat page; it pays the gems. A run left during the end pause still pays them. An abandoned run pays nothing. |

### The ? room (batch 4)

The "?" was a Label: it centred the font's line box (Cinzel's tall ascent put the glyph a little off), and its glow
was a font shadow with an outline, offset one pixel, so it drew lopsided, heavier at the right and the bottom.
It is now `CampaignMapScreen.UnknownGlyph`: a soft violet halo and the Cinzel "?" in pale gold with a thin dark
outline, both centred on the card back's medallion (the star's centre in `unknown_back.webp`), the glyph by its
ink bounds (its outline points). Once the room is entered the mark greys and dims with its charred card. Test:
`campaign_map_screen_test.gd`.

### Choices made without the owner (batch 4, to confirm)

- The map menu's Quit uses the in-game menu's Quit icon (an x); Main menu keeps the exit icon. Abandon campaign is
  now red on the map too, as in the in-game menu.
- Try again is offered on the Defeat page only; the Victory page keeps Main menu alone.
- A run left during its end pause (Return to menu from the field) still pays its gems, with no gem screen.
- With two cards to offer, the main card comes first (a pair has no centre).
- In a campaign the game-end presentation says "Victory" / "Defeat" with no series line (a run has no series).
- Evidence: `production/qa/evidence/2026-12-09-batch4/campaign/` (`src/dev/campaign_batch4_shots.gd`).

### Design review 1 (9 Dec 2026, `production/qa/evidence/2026-12-09-batch4/design-review-1.md`)

- M3: the gem screen's kicker reads "FLOOR 1 OF 12" (no middle dot).
- M11: a run's end says VICTORY / DEFEAT once in the game's presentation and once on the gem screen, not again: the
  result page is kicker CAMPAIGN, title "Run over" / "Run complete", the outcome's icon (skull / trophy), the floor
  and the gold, the same whether the gem screen was shown or skipped (0 gems). The game's DEFEAT presentation (every
  mode) uses the gem screen's grey-rose DEFEAT gradient and glow; its band lines the same rose.
- M10: the map menu already uses Main menu and Quit; red only for Abandon campaign (it loses the run); Quit saves the
  run, so it is cream.
- m17: the hovered room's preview has no sentence: kind, name and reward chips. Its foot sits on the Deck button's line.
- m18: a visited room's tick sits 8 px further right, clear of the pin and the marker.
- m19: no seed on the result pages; the seed is in the map's menu only.
- The battle sidebar between duels shows "Campaign" and the floor (crown, "1 / 12"), never "Series · Best of 1".
- m20 not changed: the rewards footer's Skip is greyed while an offer must be answered on every rewards screen (series
  and campaign share it); hiding it only in the campaign would make the two differ.

### The boss's mark (owner, 9 Dec 2026: "For the boss use a bigger skull and crossbones icon")

The boss is marked with `skull-crossbones` (red) everywhere: its room badge (48 px against the others' 34, the icon
68 % of it), the legend (the glyph larger inside the usual circle), the hovered preview (20 px against 14) and the
floor track's end (20 px, centred on the track, the pill a little longer). The crown stays for floor progress
("n / 12"). The hovered preview is now a fixed 300 px wide, a long deck name wrapping, its right edge on the HUD's
(the boss's long name pushed it past the screen's edge).

## Owner feedback, 10 Dec 2026

- **Map before the draft.** A new run (and Try again, and a run resumed before its draft) opens on the map. The
  player's marker stands on the **Draft node** at the start spot (the player's own card back, a layers badge); while
  the run is in its draft (`CampaignRun.state` "draft") it is the only node that can be entered and `reachable()` is
  empty, so the first floor is locked. Clicking it opens the opening draft; once confirmed, the node is ticked and grey
  and the first floor opens.
- **Opening draft:** 3 units, 2 spells, 2 traps, 1 power, then 4 copies of the basic unit
  (`mode_config.json` campaign > draft > quota). The campaign decks are unchanged.
- **Map button:** on the draft and the rewards pages the map is an icon in the page top bar, left of the appendix
  book (no footer View map button). The map viewed from them shows the way back (Draft / Rewards) left of the HP and
  gold, and the settings cog stays top right (it opens Settings).
- **Map art:** the parchment's torn and curled edges are transparent (`map_parchment.webp`, un-mixed from the grey band
  of `tools/art_sources/map_background.webp`) over a dark wooden table (`wood_table.webp`); both from `tools/gen_campaign_map_art.py`.
- **Settings** is a row of the map's cog menu.
- **Draft a card** in a campaign room offers the series' category pennants (Unit, Spell, Trap, Power, Extra Deck), not
  one "All cards" pennant.
- **End of a run:** Main menu and Save deck side by side, Try again centred under them.

### Second round, 10 Dec 2026

- **Map top bar:** the series pages' band (GiltTopBar): the road's title in the middle, the floor track at the left,
  then HP, gold, the deck icon and the cog at the right; viewed from a room, the way back is an icon (gift: Rewards;
  hand: Draft) left of HP. The map art sits under the band.
- **Top bar icons** (map, deck, appendix, cog) are `SeriesPage.TOOL_GAP` apart on every page bar and on the map.
- **Deck:** an icon in the top bar (layers) on the map (dimmed before the opening draft) and on a campaign room's
  rewards; no footer View deck or map Deck button in the campaign.
- **Rewards first:** clicking a next room on the map viewed from the rewards shows the toast "Finish picking your
  rewards first!" and enters nothing.
- **Nothing affordable:** when a campaign room's rewards have nothing left to take (the free Claim reward taken or
  absent, and every paid reward costing more than the gold left, or with nothing to apply to), they finish by
  themselves and the map shows; there is no "Rewards chosen" page.
- **Your draft** (opening draft): three cards to a row, larger.

## Rest site and boss / elite intro (owner feedback, 10 Dec 2026, batch b, #7 and #10)

### Rest site (#10; design `rest.png`)

"Instead of just healing you and moving on they should let you do what's on the designs."

- A rest room is still a Series (`CampaignRun.series_config("rest")`), but its rewards page is the rest site
  (`RestSiteView`, drawn by `GameRewardPanels` in place of the rewards' three columns): the campfire forest (the design's
  own backdrop, `assets/art/campaign/rest_bg.webp`) under the campaign top bar (the road's title, the floor track, HP
  and gold, map, deck, appendix, menu), "REST SITE" between the gold rules, three medallions and Finish.
- **Heal** restores `campaign.rest_heal` (20) HP, never past the max; **Duplicate** copies a card of the deck (with its
  upgrades); **Upgrade** upgrades one. Prices: `campaign.rest_costs` (Heal 30, Duplicate 60, Upgrade 150).
- **Once each per visit** (Series campaign `once_each`; refused with `Series.ALREADY_TAKEN`). Upgrade counts as taken
  as soon as its gold is spent (the seals rolled).
- Medallion states: ready (breathing glow; hover lights the glow and lifts the ring; a press dips it); locked (the gold
  is short: dimmed, lock badge, price in red); spent (tick badge); none (nothing to apply it to: "Full health", "No card
  to upgrade"). Heal's line says what it would restore now ("Restore 18 HP" at 42 / 60).
- Duplicate and Upgrade open the rewards page's own pickers (the deck grid; the upgrade's seals) over the dimmed camp,
  with Back (nothing spent) and the action; the upgrade roll has no Back (a seal must be taken).
- Taking one: its sound (heal, deck_add, buff), a gold burst and the tick on the medallion; the top bar's gold counts
  down with the gold spent drifting from it, HP counts up.
- A rest never goes straight back to the map any more (it did with too little gold); Finish ends it. Leaving from the
  in-game menu (Save and leave) is unchanged.
- Opening: the band and title settle, the medallions rise one by one, Finish fades in (the reward chime); the fire's
  glow flickers and sparks rise. Reduce motion: fades only, no sparks.

### Boss / elite intro (#7)

"If you click a boss or an elite on the campaign, before taking you straight to the fight we should transition to a
intermediary screen where a cutout of the opponent animates in, says something in a text bubble at the bottom of the
screen then waits a second after the text has animated in and then sends you to the battle screen (there should also be
a small ish skip button)."

- `CampaignIntroScreen` (Main `_show_campaign_intro`, from `_enter_room` for the kinds in `data/campaign_intros.json`
  "kinds": elite, boss): the dark with a glow in the kind's colour (elite red, boss fire), embers, a vignette; the
  cutout rises and settles with a halo hugging its outline (card_slam; the boss adds boom); the speech bubble rises
  at the bottom with the enemy deck's name on its plate; the line types in (a soft slider_tick every two letters);
  `HOLD` (1 s) after the line is complete, the fight. Skip (small, bottom right; Esc) goes to the fight at once; a
  click / Enter / Space shows the line whole (the hold starts then). Reduce motion: fades only, the line whole, the
  hold plus the typing time.
- The cutouts (`~/Pictures/legion/card-cutouts`, 7) are in `assets/art/campaign/cutouts/` (trimmed, 1000 px high;
  `tools/gen_campaign_rest_intro_art.py`). For now each room draws a cutout and a line of its kind from the run's seed
  (`CampaignIntro.for_room`, `derive("intro:<room>")`), so a room always shows the same. The hook for aligning them
  with the decks later: `campaign_intros.json` "decks" (deck id -> cutout) and "deck_lines" (deck id -> lines).
- The timeline runs on the screen's own clock (`advance(dt)`), so tests and screenshots drive it exactly.
