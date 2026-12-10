# Owner feedback, 10 Dec 2026 (batch b), the ledger

Every point of the owner's message of 10 Dec 2026 (evening), in the owner's words, with the specialist group
that owns it and its status. This file is the context: read it after any compaction. Designs and assets the
owner added live outside the repo in `~/Pictures/legion/` (`screens/png/*.png` + `screens/html/*.html`,
`card-backs/`, `card-cutouts/`, `card-elements/`). Designs are strong inspiration; consistency with the game's
existing UI wins over pixel matching (owner).

Owner's standing instruction for this batch: "Build/fix everything to the best of your ability no shortcuts, iterate
on the design, make sure all UI is sexy and sensible, no discrepancies/oddities, needs to be professional and
production ready with appropriate sound effects and animations where appropriate."

Groups: **A** cards and rules · **B1** details, inspect, graph, appendix · **B2** match interactions and dev window ·
**B3** board customisation and preview table · **C1** rest site and boss intro · **C2** campaign map and top bars ·
**D1** gems, lobby and bot modes, gem shop · **D2** main menu and saved games · **D3** collection and decks polish ·
**D4** game history · **Coord** the coordinator (sound options, review, release).

Status: TODO / WIP / DONE (+ evidence) / ASKED (waiting on the owner).

| # | Owner's words (abridged only where marked) | Group | Status |
|---|---|---|---|
| 1 | change the extra deck 'cost' to material in the details panes/modals | B1 | DONE (details_material_statuses_2026_12_10b.png, inspect_material_2026_12_10b.png) |
| 2 | in the appendix by default we should hide the buffs/debuffs, have the sections be collapsed, and add way to expand that section to see them | B1 | DONE (appendix_folds_closed_2026_12_10b.png, appendix_fold_opening / _buffs_open / _all_open) |
| 3 | allow further zoom on transformation graph, we are limiting the zoom too far away, you should be able to see a card fill the space, also sometimes if you zoom in the arrows disappear prematurely, also can we [message cut off] | B1 | DONE (graph_zoom_card_fills_2026_12_10b.png, graph_zoom_arrows_stay_2026_12_10b.png); last clause ASKED |
| 4 | on the right click inspect modal make the transformations button's border pink | B1 | DONE (inspect_transformations_pink_2026_12_10b.png, _zoom, _hover) |
| 5 | add dev window, only in the dev build; backtick opens a simple window: add/remove AP from either player, add any card to your hand, add/remove HP from either player. None of these actions should trigger responses/effects; only in the dev build, not playtest or live | B2 | DONE (dev_window_2026_12_10b.png, dev_window_zoom_2026_12_10b.png) |
| 6 | games you play against a friend from the join/host lobby screens should not award you gems | D1 | DONE (tests: series_gems_test, campaign_quit_gems_test, series_result_head_test) |
| 7 | clicking a boss or elite on the campaign: transition to an intermediary screen where a cutout of the opponent animates in, says something in a text bubble at the bottom, waits a second after the text has animated in, then the battle; a small-ish skip button; for now a random cutout from the card-cutout folder with random text | C1 | DONE (campaign_intro_entering / _typing / _full / _boss_2026_12_10b.png) |
| 8 | game start sound before the coin flip, a dramatic entrance sound, generate some and let me pick; plays when the board loads in, then the coin flips | Coord (sounds) + B2 (hook) | sound: owner's pick drums3 (Coord); B2 hook DONE: game_start, then the coin (coin_flip_game_start_wait_2026_12_10b.png) |
| 9 | remove reveal as a debuff, it can't be interacted with, remove it from the status system/appendix etc, cards that 'reveal' a card should just do what it currently does without it appearing as a status | A | DONE (Reveal is a card state, not a status; tests; `design/card-database-update-2026-12-10b.md`) |
| 10 | new rest site designs (screens 'rest'): instead of just healing you and moving on they should let you do what's on the designs; add to the map hover box the duplicate and upgrade rewards to the rest reward tags | C1 (screen) + C2 (hover tags) | C2 part DONE (hover tags: c2b_map_rest_chips_zoom_2026_12_10b.png); screen DONE (C1: rest_site / _hover / _after_buying / _duplicate_taking / rest_duplicate_picker / rest_upgrade_roll / rest_site_full_hp_rich_2026_12_10b.png) |
| 11 | when drafting/picking rewards for a campaign, the return to draft/rewards button should be between gold and deck button, third one in from the left, like the map icon is on the draft/reward screen | C2 | DONE (c2b_peek_rewards_bar_zoom_2026_12_10b.png, c2b_peek_draft_bar_zoom_2026_12_10b.png) |
| 12 | your health should never be able to go above your max health | A | DONE (`GameCore.change_hp` caps every Heal at the seat's `max_hp`; campaign max / enemy start HP; tests) |
| 13 | game history screen (designs run-history-campaign / run-history-duel), in the player modal (top left of the menu) a new History option above Statistics; designs are the general layout, icons/buttons/tabs/gem icon etc from what the game already has | D4 | DONE (history_campaign_selected_2026_12_10b.png, history_duel_selected_2026_12_10b.png, history_empty_2026_12_10b.png, history_profile_menu_2026_12_10b.png) |
| 14 | new card backs 'complete' (question mark room) and 'rest-complete' (rest site): when you leave one of these rooms flip the current card to its complete version instead of burning it | C2 | DONE (c2b_flip_rest_mid_zoom / c2b_flip_unknown_mid_zoom / c2b_flip_unknown_done / c2b_map_out_of_reach_and_done_backs _2026_12_10b.png) |
| 15 | the border around a rest site on the map when you hover it should be orange; the boss's hover border an animated ring of fire | C2 | DONE (c2b_map_rest_hover_zoom_2026_12_10b.png, c2b_map_boss_fire_ring_zoom_2026_12_10b.png) |
| 16 | enable the transform animation for all card categories, like the domain tesseract | B2 | DONE (spell_transform_charge_2026_12_10b.png, spell_transform_burst_2026_12_10b.png) |
| 17 | add tooltips for the top menu icons: menu/gold/hp/deck/appendix etc | C2 (campaign bars) + D2 (main menu) + B2 (match) | C2 part DONE (campaign map, draft, rewards bars: c2b_map_bar_tooltip_hp_zoom, c2b_rewards_menu_tooltip_zoom, c2b_peek_draft_tooltip_zoom _2026_12_10b.png); B2 match part DONE (Menu, Appendix, Chat tooltips; test in ui_feedback_2026_12_10b_match_test); D2 main menu part DONE (Menu, Gems, Profile tooltips on the main menu and its pages; test menu_saved_games_1210b_test) |
| 18 | lobby: each player picks their own deck method (one draft, one custom deck); do not preselect either option by default | D1 | DONE (lobby_no_preselect_host_2026_12_10b.png, lobby_no_preselect_guest_2026_12_10b.png, versus_bot_no_preselect_2026_12_10b.png) |
| 19 | versus the bot: 'pick the bot's deck' shows a warning "You will not earn gems from this duel"; otherwise the bot picks a matching deck and gems are awarded like after a multiplayer game currently | D1 | DONE (versus_bot_no_gems_warning_2026_12_10b.png) |
| 20 | left/right clicking a card in the transform graph takes you to that card's details page | B1 | DONE (graph_click_opens_details_2026_12_10b.png) |
| 21 | the settings modal is not always vertically centred on every screen (at least the campaign map is off), check it everywhere | D2 | DONE (cause: the section panels were measured before the game theme applied and placed by a fixed design offset; MenuLeaf.centre now centres on the real screen once laid out: settings_centred_main_menu, _menu_page, _campaign_map, _collection, _deck_builder, _match _2026_12_10b.png; regression test watched failing at y 581) |
| 22 | hovering a card on the map greys out all strings/fades all cards unreachable through that node (between you and it, and between it and the boss); keep visible only the paths from you to the boss that pass through that node | C2 | DONE (c2b_map_hover_routes_2026_12_10b.png) |
| 23 | the draft icon in the top menu should match the draft icon on the map: a three-card icon for both instead of the hand or the stack | C2 | DONE (c2b_draft_node_three_cards_zoom_2026_12_10b.png, c2b_peek_draft_bar_zoom_2026_12_10b.png) |
| 24 | the map progress indicator in the top left should stay in the top bar on the draft and rewards screens | C2 | DONE (c2b_draft_bar_floor_track_2026_12_10b.png, c2b_rewards_bar_floor_track_2026_12_10b.png) |
| 25 | double clicking a card picks the effect automatically if there's only one; with several options double click does nothing, but stop the select/deselect behaviour on a double click | B2 | DONE (tests: ui_feedback_2026_12_10b_match_test) |
| 26 | show the deck icon even when empty before drafting, bringing up an empty modal | C2 | DONE (c2b_empty_deck_modal_2026_12_10b.png) |
| 27 | invalid paths slightly greyed like paths behind you (a route that locks you out greys those future routes); the hover-path fade of #22 uses the same style | C2 | DONE (c2b_map_out_of_reach_and_done_backs_2026_12_10b.png) |
| 28 | the pre-game lobby for multiplayer/verse bot should say Start duel not battle | D1 | DONE (versus_bot_no_gems_warning_2026_12_10b.png, lobby_no_preselect_host_2026_12_10b.png) |
| 29 | when your opponent is choosing, your cursor should be an animated timer | B2 | DONE (timer_cursor_frames_2026_12_10b.png, timer_cursor_board_2026_12_10b.png, timer_cursor_sheet_2026_12_10b.png) |
| 30 | right details pane, statuses section: just the names/amounts, the description behind a tooltip | B1 | DONE (details_material_statuses_2026_12_10b.png, details_status_tooltip_2026_12_10b.png) |
| 31 | the coin flip spinning should start faster and slow down to match the fast-to-slow sound | B2 | DONE (coin_flip_fast_spin_2026_12_10b.png, coin_flip_slowing_2026_12_10b.png) |
| 32 | the campaign's quit option should say Quit to desktop | C2 | DONE (c2b_map_menu_burger_quit_zoom_2026_12_10b.png) |
| 33 | the board ("map") uses half the opponent's customisation: top half of the split field the opponent's chosen option, bottom half yours; their card backs as they chose; bot decks get an assigned combination of field and backs | B3 | DONE (board_halves_online_2026_12_10b.png, board_halves_seam_zoom_2026_12_10b.png, board_halves_bot_2026_12_10b.png) |
| 34 | the preview table feature shows an empty field layout with the cards in the draw zone, not randomly on the side | B3 | DONE (preview_table_field_2026_12_10b.png) |
| 35 | clicking the gems top right of the main menu opens buying gems (designs 'gems'); for now clicking a pack instantly awards the gems and shows the gems-successful screen with a sparkly clinky success sound (let me pick); well animated | D1 (screens) + Coord (sound options) | DONE (gem_shop_2026_12_10b.png, gem_shop_hover_2026_12_10b.png, gem_purchase_mid/count/settled_2026_12_10b.png) |
| 36 | the version number bottom right of the main menu, not bottom left | D2 | DONE (menu_main_burger_version, menu_main_version_zoom, menu_page_version_zoom _2026_12_10b.png) |
| 37 | quit to desktop in the settings pop-up on the main menu | D2 | DONE (menu_burger_dropdown_quit_zoom_2026_12_10b.png) |
| 38 | in all main menus and campaigns replace the settings cog with a menu burger icon | D2 (menus) + C2 (campaign) | C2 part DONE (campaign map + series pages: c2b_map_menu_burger_quit_zoom_2026_12_10b.png); D2 part DONE (MenuCog = the burger: main menu, its pages, collection, deck builder, post-game gems; menu_main_burger_zoom_2026_12_10b.png) |
| 39 | streamline the credits: fewer card art mentions, no duplicates; one tool/service/library mentioned once | D3 | DONE (credits.json + CREDITS.md, one entry per tool; tests collection_feedback_1210b_test #39) |
| 40 | the search box, filters and sort vertically centred in their top space (they touch the bottom edge), everywhere these filters are used | D3 | DONE (d3_cards_scrolled / d3_decks_structure_scrolled / d3_builder_scrolled / d3_*_page_2026_12_10b.png) |
| 41 | the dark (Type) and power (category) icons are updated to be more contrasty; replace them in game (`~/Pictures/legion/card-elements/type-icons/dark.png`, `category-icons/power.png`) | D3 | DONE (d3_icons_filter_menu_zoom, d3_icons_dark_cards, d3_icons_dark_details, d3_icons_power_details, d3_icons_power_in_deck_charts_2026_12_10b.png) |
| 42 | a power's ongoing effect once got a special case so applying it triggers traps (something like Reinforcements: summoning a discounted unit counted as activating a power effect); treat it as a regular ongoing effect that does not trigger Hot Stove; remove the logic | A | DONE (cost-reduction windows removed; test: Reinforcements discount offers no Hot Stove) |
| 43 | the default sort option should be called Default, not Sort | D3 | DONE (d3_cards_sort_open_2026_12_10b.png) |
| 44 | the sort on the decks should look like the sort on the card list | D3 | DONE (d3_decks_page / d3_decks_sort_open_2026_12_10b.png) |
| 45 | the deck preview pane on the right: a bit more spacing between card art / stats / spread charts so there is less dead space at the bottom | D3 | DONE (d3_decks_preview_pane / d3_icons_power_in_deck_charts_2026_12_10b.png) |
| 46 | the default three-card deck preview defaults to the three highest attackers/defenders | D3 | DONE (d3_icons_power_in_deck_charts_2026_12_10b.png: Trigonam 30, Rotmaw 26/26, Chaos Witch 16/26) |
| 47 | the undo button on the remove-card toast fits within the curved borders | D3 | DONE (d3_undo_toast_zoom_2026_12_10b.png) |
| 48 | hovering the undo toast keeps it from disappearing | D3 | DONE (d3_undo_toast_hovered_after_6_5s_zoom_2026_12_10b.png) |
| 49 | in-game settings pop-up: Main Menu, Quit to Desktop, then Concede Game or Abandon Campaign, always in that order | B2 | DONE (ingame_menu_order_2026_12_10b.png) |
| 50 | on the 'concede this game' modal remove 'the series goes on' | B2 | DONE (concede_modal_2026_12_10b.png) |
| 51 | rewards screen: delay the updated coin value disappearing so swapping options doesn't flicker | C2 | DONE (c2b_rewards_gold_preview_held_zoom_2026_12_10b.png) |
| 52 | a saved campaign that can be continued gets a box bottom right like the saved series box | D2 | DONE (menu_box_campaign_2026_12_10b.png) |
| 53 | the saved series modal becomes 'Saved games' with an entry for a saved campaign; one series and one campaign at once; with just one, Continue goes straight to it and says 'Continue campaign' / 'Continue series'; with several it says Continue and opens the modal; a multiplayer series can be saved too (a third entry); resuming it opens the lobby with the options disabled apart from invite | D2 | DONE (saved_games_three_entries, resume_lobby_host_waiting, resume_lobby_host_ready, resume_lobby_guest, resume_lobby_spectator _2026_12_10b.png; net_resume_lobby_test) |
| 54 | the box under the cards showing a saved series also shows saved campaigns (different information) and saved multiplayer series; with several, the most recently played | D2 | DONE (menu_box_series, menu_box_online, menu_box_newest_stacked _2026_12_10b.png) |
| 55 | new changes csv (`~/Downloads/Legion - Master - Changes (8).csv`): Domain Tesseract - Type / Race become single Powers with an ongoing per-Type / per-Race effect list; their 13 versions are deleted. `\n` in card text is a newline: respect it everywhere from now on (newlines in game, never a literal `\n`) | A | DONE (source 2026-12-10b adopted; `tesseract_236_details_pane_2026_12_10b.png`, `tesseract_244_inspect_2026_12_10b.png` +3) |

## Decisions and answers

(Filled in as the owner answers or as a group records a judgement call.)
#42 (A): the removed "a lowered cost activates the Power" window covered all four cost-reduction Powers (Reinforcements, Magical Council, Saboteurs' Guild, The Old Way): one mechanism, and Magical Council was the 16 Nov case. Owner to confirm Magical Council should not trigger Hot Stove either.
#55 (A): the 13 Tesseract versions are deleted from the data (ids retired, mapped to their base by `CardDB.RETIRED`; never reused); sheet indexes renumbered to stay contiguous (244 is 180). Dragon line keeps the old behaviour (playing Powers is refused, Power abilities are not): owner to confirm.
#9 (A): Reveal keeps its behaviour as a card state; its badge/icon files are deleted, the "status_reveal" sound now plays when a card is revealed.
- 2026-12-10 (Coord): #3's last clause ("also can we") was cut off in the owner's message: ASKED.
- 2026-12-10 (Coord): #8 game start sound options in production/audio-staging/game_start/v2/ (drums1-4, gate1-4 minus
  gate4) and #35 gem purchase options in production/audio-staging/gem_purchase/v2/ (shower1-4, pouch1-4): sent to the
  owner, ASKED. Cue names: game_start (exists in Sfx.NAMES), gem_purchase (group D1 adds it). Master the pick with
  tools/sfx_master.py like clock_tick (design/audio/sfx-cues.json + sfx-selection.json).
- 2026-12-10 (Coord): #8 owner picked game_start "drums3" (war drums into brass and choir); mastered into
  legion/assets/audio/sfx/game_start.wav (2.72 s). B2 told. #35 gem sound: the owner found the sparkly takes too high and
  scratchy ("more coins jingling in a pocket or gems clinking together in a bag more like a rattle"); new takes in
  production/audio-staging/gem_purchase/v3/ (bag1-3, pocket1-4) sent, ASKED.
- 2026-12-10 (Coord): #35 sounds decided by the owner: gem_purchase = jingle4 + fanfare1 layered (success screen appears);
  gem_pouch = bag1 (continue from the success screen). Both mastered into legion/assets/audio/sfx/. D1 told.
- 2026-12-10 (C2): #11 read as "the way back sits just before the deck, as the map icon does on the draft / rewards bar":
  the peek bar is HP, gold, Rewards/Draft, deck, menu (HP and gold are not added to the draft / rewards bars, which show
  the gold and HP in their own panels).
- 2026-12-10 (C2): #24 the rewards page's right panel no longer repeats the floor ("crown 3 / 12"); the bar's floor track
  shows it (no duplicated information). The HP stays there (it shows the max too).
- 2026-12-10 (C2): #38 the series pages' menu button (SeriesPage.cog, every series page, not only campaign ones) is the
  burger, since it opens the in-game menu; the match field's own Menu button is B2's. The peek map's burger still opens
  Settings directly (tooltip "Settings").
- 2026-12-10 (C2): #14 visited ? / rest rooms show their done back in full colour (no char) and keep the small corner tick
  every visited room has, for consistency with the fights.
- 2026-12-10 (C2): #26 the empty deck is a small modal (the three-card ring, "No cards yet") with a Draft button while the
  Draft node can be entered.
- 2026-12-10 (C2): #23 new icon legion/assets/icons/gilt/cards-fan.svg (three fanned cards, Lucide stroke style).
- 2026-12-10 (C2): #17 tooltips: Health, Gold, Deck, Menu (Settings in peek), Rewards / Draft, Map, Appendix, and the
  floor track "Floor N of M" ("12 floors" before the first).
- 2026-12-10 (C1): #10 the rest site is the rest room's rewards page redrawn (the room stays a Series, so Save and leave, the
  map / deck / appendix icons and the pickers are the rewards page's own). Heal, Duplicate and Upgrade can each be taken
  once per visit (Series campaign "once_each"); prices and the heal are data (mode_config.json campaign "rest_costs"
  30 / 60 / 150, "rest_heal" 20; "heal_share" is gone). Heal's line shows what it would restore now ("Restore 18 HP" at
  42 / 60), "Full health" when there is nothing to heal. A rest no longer goes straight back to the map with too little
  gold: the site always shows, Finish ends it. The rest page shows HP and gold in its top bar (the design's; it has no side
  panels to hold them) and the road's title; the gold counts down with the spent gold drifting from it.
- 2026-12-10 (C1): #10 background art: the campfire forest is the design's own embedded backdrop (rest.html, 1408 x 768,
  clean of UI), not a new generation; the title band and the medallion socket are the design's too
  (tools/gen_campaign_rest_intro_art.py). Icons heart-plus, copy-plus, hammer added to assets/icons/gilt.
- 2026-12-10 (C1): #7 the intro shows for elites and the boss (data/campaign_intros.json "kinds"); cutout and line are
  drawn from the run's seed per room (stable); a "decks" / "deck_lines" map in the same file aligns them with decks
  later. The bubble's plate names the enemy deck. Besides Skip (bottom right) Esc skips, and a click / Enter / Space
  completes the line early (the 1 s hold then starts).
2026-12-10 #5 (B2): the dev window and its commands are refused in network play (LAN / Steam): Series turns the engine's
  dev flag off there and NetSession refuses every "dev_" command from any seat; it works in hot-seat, bot, campaign and
  tutorial games. Dev = the editor or an executable named Legion-dev[-version] (as the telemetry channel). Adding HP
  heals as the rules do (never above the player's maximum HP); taking the last HP ends the game. An Extra Deck card
  picked in the dev window goes to the Extra Deck (it cannot be used from the Hand). AP moves by 1, HP by a 1/5/10 step.
2026-12-10 #8 (B2): the coin waits for game_start's length less 0.15 s (its reverb tail), capped at 4 s; game_start no
  longer plays as the coin lands (only the impact does). Games 2+ keep game_start at their start (no coin).
2026-12-10 #25 (B2): "one effect" = exactly one button in the card's action row; a hand unit has Summon Attack and
  Summon Defense, so a double click on it does nothing (by the owner's rule). The double click never toggles the
  selection; a double click that follows a click answering a choice does nothing.
2026-12-10 #29 (B2): the timer cursor is the gilded arrow with a small gold stopwatch whose hand sweeps once a second
  (12 frames), so the player can still point at and inspect cards; buttons keep the gauntlet. Shown on the opponent's
  turn and whenever a choice of theirs is pending; never for spectators or in hot-seat; still under reduce motion.
2026-12-10 #31 (B2): the spin is a quartic ease-out over the whole coin_flip cue (1.7 s, 13 half turns, motion blur
  while fast): 4x the average speed at the start, coming to rest as the cue's rings fade.
2026-12-10 #49 (B2): kept the current labels "Main menu" and "Quit" (design review M10 renamed them from "Return to
  menu" / "Quit to desktop"); only the order changed.
2026-12-10 #17 (B2): the rewards page's gold purse (GoldPurse) is C2's (rewards coin, #51): its "Gold" tooltip is left
  to C2.
2026-12-10 #1 (B1): an Arcane or Spirit unit's COST tile reads MATERIAL (pane and Card Details modal); its gem keeps the
  number (Arcane: the Runes its Tribute needs; Spirit: the cost total of the Units it Exhausts) and the Base line when an
  effect changed it. In the narrow side pane MATERIAL and the gem do not fit a third of the row (the three tiles came out
  uneven), so there the MATERIAL tile takes its own full-width row under ATK / DEF; the modal keeps three tiles in a row.
  A Fusion still has no tile: its gem carries no number and its materials are already its Tribute Materials section word
  for word (a tile would repeat it).
2026-12-10 #2 (B1): every appendix section folds (head = the section label, its gold line and a chevron at the line's end;
  click to open / close, 0.32 s reveal with the chevron turning, toggle_on / toggle_off sounds, instant under reduce
  motion). Buffs, Debuffs and Runes start closed; Type advantage starts open (it is not a buff / debuff, and the closed
  plate would otherwise be four bare headings). The plate grows downward with its top kept, rising only when it would pass
  the window's edge. Fold state lasts for the match screen and is never saved. Enter / gamepad A opens all, or closes all.
2026-12-10 #3 (B1): the zoom-in limit is now the zoom at which one card exactly fills the well (about 2.3x for a chain, more
  for a hub's smaller cards; the old cap was 1.75x). The vanishing arrows: Godot culls a Control's own drawing by its own
  rect, and the graph layer's rect was an empty point at the graph's origin, so zoomed in with that origin off the well
  every arrow vanished though it crossed the view. Arrows, shadows and the hover ring now draw on a Node2D layer, culled by
  what it draws.
2026-12-10 #4 (B1): the border is the transform pink #E58FD0 (the Transform rules caption and the graph's arrows); the
  refresh icon is pink too (as on the graph's pills), the label stays parchment; hover brightens the pink.
2026-12-10 #20 (B1): a left click (press and release without dragging) or a right click on a graph card closes the graph and
  the Card Details modal shows that card (same view kind: a catalogue summary in the card list / deck builder, else the
  card's definition); a drag that starts on a card still pans. Reopening Transformations pins THIS CARD on the new card.
2026-12-10 #30 (B1): each status row is its badge and "Poison ×2" in its accent colour; the Buff / Debuff caption and the
  effect moved into the instant status tooltip (the same StatusTip as the card badges: badge, name, Buff / Debuff,
  effect), shown while the row is hovered, with a faint wash in the status colour behind the row. The Card Details modal
  keeps its full status texts (it has the room, and the owner named only the pane).
- 2026-12-10 (D3): #40 the row was 26 px under the top bar but only 2 px over the lists' clip edge, so a scrolled list ran
  up against it. Now 20 px both ways on the Cards, Decks and deck builder pages (and the Add a card reward, the same
  CardBrowser): CollectionUi.TOP 98 -> 92, the side panels' top with it; the cards and deck tiles rest 12 px lower (180)
  inside the clip (the hover room). At rest the first cards sit ~48 px under the row: say if the owner wants the at-rest
  gap even too (it costs the hover room or more grid height).
- 2026-12-10 (D3): #46 there is no player-chosen featured card, so the rule is the default everywhere a deck shows its
  cards (the Decks page's fan and every deck tile's cover, DeckFacts.showcase): units by max(ATK, DEF), then ATK, then
  cost; spells/traps/powers after them; Basic units last (B32: a real card leads them).
- 2026-12-10 (D3): #45 the pane's spare height is shared out between the gaps over the fan, fan->boxes, boxes->charts and
  under the charts (1 : 1.5 : 1.5 : 2), so a three-line description still fits.
- 2026-12-10 (D3): #48 cause: on Godot 4.7 the toast got mouse_exited when the pointer moved onto its own Undo button, so
  it faded under a pointer resting on Undo. The clock now stands still while the pointer is over the toast or the button
  (and a fade under way turns back); leaving resumes it with at least 1.5 s left.
- 2026-12-10 (D3): #39 the in-game credits: Legion (team art, frames, icons, soundtrack); Generated for Legion (OpenAI GPT
  Image once: newer card art, three tables, upgrade stamps, card backs; ElevenLabs: sound effects); Icons (game-icons.net
  status and effect glyphs merged into one author list, CC BY 3.0; Lucide ISC); textures; fonts in one line; engine.
  Lorc's ankh is no longer credited (the Shield badge is Legion's own since 9 Dec); crossed chains (the Paralyse
  fallback, shipped) is now credited.
- 2026-12-10 (B3): #33 the seam is a soft crossfade (about 64 px either side of the centre line at board scale 1) with a
  gentle shadow along the join, no drawn line (the Gilt field has had no centre line since 5 Dec). Each half keeps its
  own table's veil, recede and desaturation. Online, each player's table and back are sent to the host after the hello
  and travel in the series view (spectators see both); hot-seat seats share the one profile, so the field shows one
  table there; the tutorial opponent plays Coral Lagoon with the Abyssal Tide back. Bot decks (bot practice Structure
  decks, campaign enemies, a drafted or custom bot deck) play a pair by their most common card Type in
  legion/data/deck_cosmetics.json (Fire: Scorched Wastes + Crimson Wyrm, Water: Coral Lagoon + Abyssal Tide, Lightning:
  Storm Summit + Arcane Starfield, Earth: Forest Ruins + Verdant Grove, Light: Forest Ruins + Gilded Sun, Dark: Scorched
  Wastes + Obsidian Runes, Physical: Storm Summit + Violet Sigil), with named overrides for a few signature decks and
  bosses. When both sides chose the same table the field is that one table, as before.
- 2026-12-10 (B3): #34 the Preview Table shows both sides' empty zones and piles in the match's own layout, centred, with
  a stack of cards in your chosen back in each Draw zone (both halves use your table: it previews your choice).
- 2026-12-10 #13 (D4): the history is a local file of its own (user://run_history.json, newest 100 records, RunHistory),
  not part of PlayerStats, so the statistics' cloud copy and schema are untouched; it does not follow the player to
  another computer yet (that needs a Firestore rules change). Recorded: campaign runs won/lost/abandoned (not a run left
  before its draft), duel series vs a person (LAN/Steam) or the gem-paying bot (never bot practice, hot-seat, tutorial);
  a series the player forfeits or throws away from saved games counts as abandoned. MVP = your most played card of the
  game (ties: the dearer card). Duration = time actually played (runs and saved series keep it across sessions).
- 2026-12-10 #13 (D4): left out as text that repeats what is shown: the card count after FINAL DECK (the Cards in deck
  tile shows it), "more" under "+22", and the design's "Series decided" chip on the last game. Floor reached reads like
  the run's end page (12 / 12, the boss counts as the last floor); the path still draws the boss node after floor 12.
  Save deck / View full deck reuse the game's Save deck button and deck modal (labels "Save deck", "Final deck").
- 2026-12-10 (D2): #38 the burger is drawn by the shared MenuCog (gilt menu.svg, already in the icon set), so every menu
  screen's button and the campaign map's changed together; its tooltip is "Menu". #37 Quit uses the other menus' Quit
  icon (x). #17 tooltips: Menu, Gems, Profile.
- 2026-12-10 (D2): #36 the identity foot keeps only the Steam line ("Logged in as X" / "Steam is off"); the version sits
  bottom right on the same line, right edge at the top bar's 48 px inset, on the main menu and its pages.
- 2026-12-10 (D2): #21 cause: Settings (and Credits, Customisation, Statistics, Saved games) sized themselves before they
  were in the tree (the default theme's smaller fonts), then grew downwards once themed (the campaign map's sat ~80 px
  low), and were placed by a fixed 1600-wide offset. They now centre on the screen they open over after layout, at any
  window size. The match's own settings plate was already centred (checked).
- 2026-12-10 (D2): #53 one save per kind: a series on this computer (bot / hot-seat), a multiplayer series this player
  hosts, and the campaign run. Saving a series removes any older save of its kind; starting a new Versus Bot series or a
  new lobby series while one of its kind is saved asks "Replace saved series?" (Replace / Keep series). Saves from
  before the rule stay readable (only the newest of a kind is shown). Clicking the box under the cards always opens
  Saved games (it holds Delete); Continue goes straight to a lone game. A campaign row's Delete asks "Abandon
  campaign?" (gems still paid).
- 2026-12-10 (D2): #53 multiplayer resume: the host's Continue opens Host Game holding the save: Best of and the decks
  locked on the save's, the opponent's seat names the saved opponent with "Invite", the score stands between the seats,
  the button reads "Resume series" and needs the saved opponent joined and ready (the lobby's usual handshake). Guest
  side: the saved opponent just joins the host's lobby (Join Game or an invite) and sees the same locked settings with
  their own saved deck; Ready up. Anyone else who joins is seated as a spectator (as resumed series always did) and the
  foot says "This lobby resumes a saved series with <name>. You can watch." A guest who leaves keeps the seat theirs. The
  online row's Resume is no longer greyed out with Steam off: the lobby shows the Steam-off state itself.
- 2026-12-10 (D2): #54 the box shows the most recently played game: a series (CURRENT SERIES / ONLINE SERIES, names, pips,
  decks, score) or the campaign (CURRENT CAMPAIGN, seed code, route name, floor / HP / gold icons); more than one
  game stacks faint edges behind it.
- 2026-12-10 (D1): #6 / #19 the paying series is now Versus Bot when the bot picks its own deck (SeriesGems.PAYING_MODES
  ["bot"], the player's seat only, same 100 / 40 per game, the same banking and post-game gem screen); LAN / Steam series
  pay nothing and show Victory / Defeat with no gem screen. A bot series saved before this version that is resumed pays
  for its games from then on.
- 2026-12-10 (D1): #19 "a matching deck": the player drafts -> the bot drafts; the player brings a deck -> the bot waits
  for it and picks a Structure deck whose BotDeckScore is within 6 % of the player's deck (random among those, else the
  closest), never the very same list. This is the bot's one look at the player's deck (one number, before the series).
- 2026-12-10 (D1): #18 nothing is preselected on the lobby (host and guest) and Versus Bot each time the panel opens; the
  tiles' edges breathe until one is picked, seats show a dashed "?" card slot for a player who has not chosen, Start duel /
  Ready up stay disabled until the choice (the host refuses a guest's Ready without one). The dev-only hot-seat / LAN
  panels keep showing Custom decks. Versus Bot's Decks field is labelled "Your deck" as the lobby's.
- 2026-12-10 (D1): #35 the shop keeps the game's top bar (gems + menu, no gold: the menus have no gold currency); the
  footer keeps the design's "Secure checkout · Example prices in USD" (data/gem_shop.json) though nothing is charged yet:
  owner may want "Secure checkout" dropped until real payments. The success screen says "Click anywhere to continue" (the
  design's "Tap"); kept because nothing else shows the way out. Packs, prices, bonus and ribbons are data.
- 2026-12-10 (owner answers after 0.8.19):
  - #42 confirmed: a summon made cheaper by a Power no longer triggers Hot Stove / those cards (all four cost Powers,
    Magical Council included).
  - Rule for card wording: "anything that says it stops 'activating powers' that includes setting them to the field
    AND their effect, if it says 'activating a power effect' that means they can be played to the field but not use
    its effect". Applied: Tesseract Race DRAGON now also stops Power abilities and Power triggered effects (ongoing
    passives still apply); LIGHTNING already counted playing a Power and its ability; Hot Stove ("a Power Effect")
    and The Old Way (no effect of its own to stop) unchanged.
  - Hot-seat will never come back: remove all its code. LAN may come back: keep the code, make it unreachable.
  - #3: "I don't want the arrows to ever disappear, regardless of zoom": the arrow layer is never culled
    (RenderingServer custom rect), on top of B1's Node2D layer.
  - #13: game history syncs to the cloud.
- 2026-12-10 #13 (history sync): game history now syncs (HistorySync, legion/src/stats/history_sync.gd) in a Firestore
  document of its own, player_history/{Steam hash}, with the statistics' link, protocol and rules shape, not inside
  player_stats (every released build rewrites player_stats whole and would erase a history field). Merge: union by
  record id, the later copy of a record kept, newest 100 by date; local records are never lost offline. The history
  file now belongs to one Steam account like the statistics (an older file is adopted by the first account). The
  cloud copy does not name opponents ("Opponent"; their name is another player's chosen name or Steam persona and the
  privacy note promises no Steam names); this computer keeps the real name (switch RunHistory.SHARE_OPPONENT_NAMES:
  owner may want names shared). The History page refreshes in place when records arrive. Settings privacy note now
  says "statistics and game history". RULES NOT DEPLOYED: owner runs `cd firebase && firebase deploy --only
  firestore:rules,firestore:indexes --project rldb-b5593` (docs/telemetry/README.md "Cloud game history"); until
  then the history stays on each computer (3 refused reads per launch, nothing else affected).
- 2026-12-10 (modes cleanup): owner "hot seat will never be put back just remove all the code, lan we may put back so
  keep it in but unaccesible". HOT-SEAT REMOVED: series mode "local", SessionLauncher.start_local / hand-over /
  privacy screen (PrivacyBackdrop), LocalHost.is_hotseat / acting_seat / one-press start, GameScreen.is_hotseat and the
  fx_hold_until hand-over hold (FxPlayer HANDOVER_*), the hot-seat panel and Privacy toggle (menu and Settings),
  `--local`, per-seat Trap-prompt keys, SettingsForm `extra`, StatsObserver hot-seat seats, telemetry "guest" seat. OLD
  SAVES: a saved series with cfg mode "local" is invalid (Series.RETIRED_MODES) and SeriesStore.list() deletes its
  file (never shown, never resumed). OLD STATS: stored rows with mode "local" stay in the record and in the cloud
  merge (PlayerStats.MODES still lists it; they are valid data) but count in no figure (PlayerStats.IGNORED_MODES, as
  bot rows; Decks > record and Statistics skip them); a row of an unknown mode is stored as "local" and so ignored.
  TELEMETRY: the wire label "local" stays (firestore.rules accepts it; the admin tool reads it): it is now the label
  of a series run here that is neither bot nor online, i.e. the campaign, whose seat 1 is reported as the bot (it was
  a "guest" human). LAN: all code kept; THE SWITCH is `NetSession.lan_enabled` (static var, false) in
  legion/src/net/net_session.gd. It guards MainMenu's Host LAN / Join LAN panels (built only while on), Main's
  _start_lan_host / _start_lan_join, `--host=` / `--join=`, resuming a saved LAN series, and SavedGames hides saves
  of mode "lan" (they stay on disk). NetSession and SessionLauncher are not gated: the net tests drive them directly;
  the menu LAN-panel tests switch the flag on in the test and off in after_test. Dev drivers that scripted two seats
  used `_start_local`: now `Main._start_scripted` / `SessionLauncher.start_scripted` (no mode, no seat switching).
  k4_trap_attack_shots.gd (hand-over checks only) deleted.
