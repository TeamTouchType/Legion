# Owner feedback of 7 Dec 2026: shared brief for the agents

Read first: `design/ui-feedback-2026-12-07.md` (the owner's list, item IDs MM/DL/DS/CO/CA/HG/F/DR/RW/G/O/K and
the owner's answers), then `design/ui-redesign-2026-12-05-agent-brief.md` (the Gilt kit, the card, the rules,
tests and screenshot procedure: all still applies except what this file changes), then the root `CLAUDE.md`
(show-don't-tell UI rule, coding standards). Project: Godot 4.7.2 in `legion/`.

The owner's words: "take no shortcuts, do not be lazy, use as much effort and iteration as you can, make
everything look as professional and consistent as possible, we want high end studio well made game design,
not cheap website knockoff, use images and effects and animations as appropriate". So: iterate on the look
with screenshots until it is right; animate state changes (ease, 150-300 ms, respect Reduce motion where the
code already does); reuse the Gilt kit (`src/ui/gilt/`) and the existing palettes, never hand-roll a
look-alike. Work to completion without questions; decide sensibly and list every decision in your report.

## Practicalities
- Godot: `/Applications/Godot.app/Contents/MacOS/Godot`. One suite:
  `cd legion && <godot> --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/<path> --ignoreHeadlessMode -c`.
  Run only the suites of your area (and the ones your change could break, found with grep); NOT the whole
  suite (the lead runs it at the end). Eight agents share this Mac: Godot runs are slow; be patient, never
  kill another agent's Godot process.
- A new script with a `class_name`: run `<godot> --headless --path legion --import` afterwards. If you then see
  a parse error about an unknown class that does exist, another agent is mid-edit or mid-import: run the
  import again a little later.
- Python: `python3 -I -X utf8`.
- Evidence: retained 1600x1000 PNG screenshots of every screen/state you touch in
  `production/qa/evidence/2026-12-07-feedback/<your area>/`. Use or copy an existing driver in `src/dev/`
  (e.g. `fb1203_match_shots.gd`, `feedback_1206_collection_shots.gd`, `decks_feedback_shots.gd`,
  `series_gilt_shots.gd`, `card_db_1207_shots.gd`); new drivers go in `src/dev/` named `fb1207_<area>_*.gd`.
  LOOK at your screenshots (Read the PNG) and fix what looks wrong before reporting.
- Never: commit, `git stash`, `git checkout`/`reset`, switch branch, launch the game windowed for play,
  run the Windows exe, write secrets. Card wording stays verbatim from the sheet.
- Edit only the files your area owns (below), new files you create, and the tests of your area. If you need
  a change in another area's file, do not make it: say so in your report (the lead does it after).
- Tests: update tests whose expectations the owner's change makes wrong (keep the behaviour checks), and add
  tests for new behaviour and every bug fix (a regression test that fails before the fix).

## Owner answers that matter to you
- G6: after a game together, the other player could NOT SEE the host's lobby for the second game.
- O12: rewards' view deck shows one tile per copy (as the deck builder), no dots, no count.
- F4: the empty gem is `~/Pictures/legion/card-elements/card-parts/empty-cost-gem.png`.
- G1: stop sending bot results and ignore bot games in every stat (client, Firebase admin tool, rules if any);
  keep stored data; deploy nothing.
- Defaults the lead took: Akiramari's two Once-per-turn sentences are two separate abilities, each once per
  turn; its +4 ATK/DEF has no duration, so it lasts while it stays on the Field (decision register: no
  "this turn" = permanent). Earthquake targets any one opponent unit (the text no longer says Unprotected;
  normal targeting rules still apply).

## Who owns what
1. **card** — `src/ui/card/*` (except `zone_mesh.gd`), `src/ui/card_widget.gd`, `src/ui/ui_style.gd`,
   `src/ui/type_icons.gd`, `legion/assets/art/card_parts/**` (incl. `race/`, `type/`), `tools/card_parts/`,
   card tests. Also the category colour lines only of `src/ui/gilt/gilt.gd` (line ~48) and
   `src/ui/fx/fx_summon.gd` (lines ~44-45) for G9, and any other hard-coded arcane/fusion colour you find by
   grep (list them; edit those in other areas' files only if it is that one colour constant).
   Items: CA1, CA2, CA3, F1, F9, G3, G9, O10, O13, O20, O21, O22, O23.
   Contract (do this FIRST, others depend on it): new `src/ui/card/card_icons.gd`, `class_name CardIcons`,
   static `race(race: String) -> Texture2D` (race glyph alone, no pennant), `type(type: String) -> Texture2D`
   (type glyph alone, no background circle/ring), `category(cat: String) -> Texture2D` (the category icon
   the card filters use, without its card border; categories: unit, spell, trap, power, fusion, arcane,
   spirit), all cached, transparent background, square. Uses the owner's new god icon (O23).
2. **board** — `src/ui/game_screen.gd` (layout: field rect, panel widths, hand band), `src/ui/game/game_board_view.gd`,
   `game_hand_view.gd`, `game_hover_controller.gd`, `board_deco.gd`, `zone_ring.gd`, `src/ui/zones.gd`,
   `src/ui/field/*` except `field_button.gd`, `src/ui/card/zone_mesh.gd`, `src/ui/board/pile_stack.gd`,
   `src/ui/fx/fx_pile_effects.gd`, the table background art code. Items: F2, F3 (the top-of-board opponent hand;
   hud removes it from the plate), F6, F12, O1, O14, O32, O33.
3. **hud** — `src/ui/board/*` except `pile_stack.gd`, `src/ui/game/game_sidebar.gd`, `game_log.gd`,
   `game_details.gd`, `log_fresh_fx.gd`, `phase_pips.gd`, `arrow_layer.gd`, `game_combat_preview.gd`,
   `game_menu.gd`, `game_chat.gd`, `src/ui/fx/*` except `fx_pile_effects.gd` (and only G9's colour lines of
   `fx_summon.gd` belong to card). Items: F3 (remove the hand from the opponent plate), F4, F7, F10, O2 (the
   per-game overlay; if the series victory/defeat overlay is in `game_series_overlay.gd`, tell the lead the
   exact change instead), O3, O8 (if a sound no longer matches the slower animation, do not change the sound:
   report the sound file and the new length), O18, O26, O30, O31.
4. **prompts** — `src/ui/game/game_prompt_banner.gd`, `prompt_plate.gd`, `game_action_row.gd`,
   `game_selection.gd`, `game_targeting.gd`, `game_sacrifice_mode.gd`, `sacrifice_vignette.gd`,
   `game_keyboard.gd`, `wait_notice.gd`, `cta_cue.gd`, `cost_pips.gd`, `src/ui/field/field_button.gd`,
   `src/ui/inspect/transform_preview.gd`. Items: F5, F8 (also the Extra deck pile view: if that is in
   `pile_browser.gd`, add the stance choice through a signal and tell the lead / collection), F11, O5, O6, O9,
   O16, O17, O19, G2 (the UI side: highlight and allow a 0-cost card at 0 AP; rules checks the engine side).
5. **rules** — `src/core/**`, `src/ai/**`, `src/series/**`, `tools/import_cards.py`, `rules/sources/`,
   `legion/data/cards.json`, `legion/data/*.json` card data, `tests/unit/rules*`, `tests/unit/cards/`,
   `tests/cards/`, `tools/card_test_manifest.py`. Items: K1-K6 (adopt the Changes (2) CSV the way
   `design/card-database-update-2026-12-07.md` adopted the first Changes CSV, as a new dated source copy
   `(2026-12-07c)`, then scripts, AI scoring if it knows these cards, tests, a change log section in that design
   doc), O4, O7, O11, O15, O29, G5, G2 (engine side: is a 0-cost card legal at 0 AP?).
6. **menus** — `src/ui/main.gd`, `src/ui/menu/*` except `card_list_screen.gd`, `src/ui/gilt/*` (except G9's
   colour line). Items: MM1-MM7 (MM7 changes the Gilt line button for the whole app: check every screen that
   uses it in your screenshots), HG1, HG2, the menus' half of O30 (top-bar buttons keep hover while a popup is
   open), G1's display side in menu files (no "record vs bot" footer or other bot record anywhere in menus).
7. **decks** — `src/ui/deck_builder.gd`, `src/ui/collection/deck_list_screen.gd`, `deck_facts.gd`,
   `deck_stats.gd`, `deck_description.gd`, `src/ui/widgets/deck_card_grid.gd`, the deck save data code.
   Items: DL1 (if the tabs live in `card_list_screen.gd`, tell collection the label change or do it via the
   lead), DL2 (bar charts with `CardIcons` as the x-axis legend), DL3, DL4, DL5, DL6, DS1, DS2.
   Contract: the composition charts are one reusable widget, new `src/ui/collection/deck_composition_charts.gd`,
   `class_name DeckCompositionCharts`, `set_cards(ids: Array)` (card ids, copies repeated), sized by its
   parent; the draft screen will use it (DR1).
8. **collection** — `src/ui/widgets/card_browser.gd`, `src/ui/collection/card_filter_menu.gd`,
   `src/ui/menu/card_list_screen.gd`, `src/ui/inspect/card_inspector.gd`, `src/ui/inspect/pile_browser.gd`,
   `src/ui/collection/{art_viewer,card_info,card_pips,card_stat_box,collection_ui}.gd`. Items: CO1, G4 (AND
   filters everywhere the filter menu is used, incl. the Add a card reward), G7, G8 (minimum card width in the
   big card lists: pile browser, deck views; the Add a card screen's size is the reference), the filter half of
   DL2 (race icons without pennant, type icons without circle: use `CardIcons`), DL1 if the tabs are yours.
9. **draft** — `src/ui/game/deck_select_view.gd`, `game_series_overlay.gd`, `game_reward_panels.gd`,
   `reward_row.gd`, `pick_pips.gd`, `src/ui/series/*`, `src/ui/widgets/{draft_slots,basic_unit_picker,series_*}.gd`.
   Items: RW1, RW2, O12, O24, O25, O27, O28, DR1 (LAST: once `src/ui/collection/deck_composition_charts.gd`
   exists, show it on the right of the final draft screen; if it does not exist yet when you are otherwise
   done, report it and the lead adds it), and O2 for the series overlay if it lives in your file.
10. **net** — `src/net/**`, `src/stats/**`, `src/telemetry/**`, `firebase/**`, `src/ui/widgets/stats_dialog.gd`,
   net/stats/telemetry tests. Items: G1 (client stops recording and sending bot games in player stats and
   statistics telemetry; stats screens show no bot record; Firebase admin tool and any aggregation ignore bot
   games; no deploy), G6 (find why a friend cannot see the host's lobby after a finished series, fix and test).

## Done means
Every item of your area works, looks right and consistent with the rest of the game in your retained
screenshots, the suites of your area pass, and your report (short) lists: files changed, item by item what
you did, decisions, test results, evidence paths, anything left or needing another area's change.
