# Owner feedback, 7 Dec 2026 (third list, after the 0.8.10 release)

Owner's notes, given as one list. The "Done" column is filled in as each one lands.
Answered question: note 1 means Basic Units are hidden by default in the Collection and the deck builder
(the Basic toggle in the Filters popup brings them back).

| # | Note | Done |
|---|---|---|
| D1 | Hide Basic Units by default (Collection and deck builder filters) || `CardBrowser.hide_basics` (Collection, deck builder): the category filter starts with every category but Basic Units; the Basic toggle in Filters lights them; Clear filters returns to the default; the default reads as unfiltered (no badge). Jumping to a Basic card lights Basic. Pool browsers (Add a card reward) list their whole pool |
| D2 | Draft, waiting for the opponent: show how many cards they have drafted || The wait plate after locking in shows a row of gems, one lit per card the opponent has drafted (the DRAFTED wallet's gems; no count in words). The count was already in every player's draft view, online included |
| D3 | Left panel prompt card list: two cards wide; a button opens the options in a big modal with a close button || `GamePromptBanner.WELL_COLS` 2: the left pane lists cards two to a row (12 px gap; min width 56). An expand icon in the YOUR DECISION header opens `prompt_options_modal.gd`: the options big, a close button; a pick answers and closes (multi-picks mark, Confirm sends); Esc closes the modal first, a second Esc cancels the prompt |
| D4 | Clicking the field while a prompt is active must not cancel it || Owner: it was a right-click. A right-click on the field (an empty zone, the bare table) no longer cancels or declines my pending choice; it still closes popups and clears the selection (`GameSelection.cancel(skip, keep_choice)`, from `on_widget_right` and `GameScreen._unhandled_input`). Esc and the Cancel button still cancel. No left click cancelled either; re-clicking a card while a choice is up no longer plays the "cancel" sound |
| D5 | Card rewards: the selected card glows instead of the pulsing corners || Duplicate / Upgrade / Remove picks glow with the Add a card halo; the pulsing corner brackets are gone |
| D6 | Right-click inspect panel: Race / Type / Category tags bigger, ATK / DEF boxes smaller, a cost box beside them || `CardInfo` (the right-click inspector, also in Collection and deck builder): tags 13 -> 17 px (chips 24 -> 32), ATK / DEF the 56 px box with a 24 px number (was 72 / 32), a COST box with the cost gem and colour (live cost: Base N, green cheaper / red dearer). The cost tag is dropped where the box shows. Fusion: no box |
| D7 | Same on the right-hand card preview pane || `CardDetailsPanel`: tags 13 -> 15 px (chips 24 -> 28), stat numbers 22 -> 18 px with tighter padding, and the same COST box |
| D8 | Right-hand pane and the inspect modal: keywords highlighted as on the card back || `CardKeywords.bbcode()` in `GiltRulesBlock`: the pane's and the inspector's rules text marks the same keywords bold (700) in their colours; status words keep their hover tooltip |
| D9 | Highlight "+X ATK/DEF" gains and "+X HP" heal / damage too || `CardKeywords`: signed ATK / DEF changes ("+16 DEF", "-4 ATK", "+6 ATK/DEF") in the ATK red / DEF blue, "Heal +10 HP" in heal green and "-6 HP Damage" in damage red; thresholds ("20 ATK or less") are not marked; "+1 AP" stays AP. Everywhere CardKeywords is used (card back, pane, inspector) |
| D10 | Own player plate: no "You" tag || `GameBoardView.seat_tag`: "Bot" on a bot's plate only; an empty tag is hidden so the name has the row |
| D11 | "OPPONENT'S TURN" in the right-hand box is clipped by the timer: smaller so it fits || `GameSidebar.fit_eyebrow`: the turn text takes the first of `EYEBROW_STEPS` (12 px / 4 px tracking down to 9 / 1) that fits beside the clock. OPPONENT'S TURN: 12 px, 3 px tracking (139 of 146 px); YOUR TURN unchanged |
| D12 | Pile viewer (right-click a pile): clicking tabs shows several selected but one list; only one tab selected || `PileBrowser.show_zone` re-syncs the tabs, so only the shown pile's tab is pressed (tabs had stayed pressed and piled up) |
| D13 | Man's Best Friend's Exhaust effect: optional, not mandatory || Man's Best Friend asks its controller Yes / No (the existing Yes / No prompt, source the dog) before anything is destroyed (Mithral Dome pattern); Yes exhausts it and applies 1 Eternal, No lets the Warrior be destroyed. Effects, battle, Plan B and Taunt. The bot says Yes unless the Eternal can't land (Curse, The Lone Warrior) |
| D14 | Game log: hovering a card does not show the right-hand preview pane || A hovered card (nothing selected) no longer brings the Card details tab over the Game log (`SideTabs.HOVER`); clicks, piles and log links still do |
| D15 | In-game background: fills the space left of the right panels (right edge at the screen's right), not centred on the field; less darkening || `GameBoardView.art_rect` / `free_room`: the art covers everything left of the right-hand panels, its right edge on their edge (the visible right of the play area; spare width runs off the left), not centred on the field. Lighter darkening: `FieldShade` veil 0.4 -> 0.22, vignette rim 0.878 -> 0.55 (now actually set on the shader), each table's veil about a quarter lighter (ruins 0.36 -> 0.27, volcano 0.32 -> 0.24, lagoon 0.42 -> 0.31, storm 0.32 -> 0.24) |

Evidence: `production/qa/evidence/2026-12-07d/` (drivers `src/dev/fb1207d_*_shots.gd`). Found and fixed while
capturing: the D3 modal grew to 2523 px tall (its wrapping title measured in a sliver), its Confirm off screen; it
is now held to its 1040 x 860 panel (`_hold_panel`). A bot named "Bot" no longer also shows the "Bot" tag.
Full suite 3600/3600.

## Later notes (owner, 7 Dec 2026)

| # | Note | Done |
|---|---|---|
| E1 | Opening a transformation from the right-click card details replaces that window instead of opening another on top, so closing it closes it fully | `CardInspector`: a stage of the Transformation line shows that card in the same window (`show_card`); one close closes it. The card no longer flies back to where the first card came from (it is a different card) |
| E2 | Cards a bit taller everywhere | Every card face is now 2:3 (`GiltCardFace` 764 x 1146, was 764 x 1080): 6% taller at the same width, the shape of the gilt border art (985 x 1479) and of the new 1000 x 1500 card art, so neither is squashed or cropped. The name banner, category line and foot shading move down with the foot; the rules back gets the extra height for text. Hand, collection, deck builder, draft, rewards, prompts, menus and the card details window (card 320.9 x 481.35, window 1140 x 768) all follow. On the duel board the height is the limit (four unit rows, two trap rows and both hands), so field cards keep their on-screen height and are about 5% narrower |
| E3 | Many cards have new art: make sure all use the newest version | All 234 cards changed in the card art studio match the image accepted last (pixel check against `tools/card-art-studio/data`). 136 of the game's imported textures were out of date (Godot had not re-imported them since the art changed), so the game still drew the old art; re-imported (`godot --headless --import`), none stale now. The export imports first, so builds pick it up too |

Evidence: `production/qa/evidence/2026-12-07e/` (E1: `e01`-`e03`, driver `src/dev/fb1207e_transform_shots.gd`; E2: `e2_*`). Tests: `ui_feedback_2026_12_07c_prompt_test` (D4 right-click), `ui_feedback_2026_12_07e_inspect_test` (E1), `ui_feedback_2026_12_07e_cards_test` (E2), each seen failing before its change.

## Category icons (owner, 8 Dec 2026)

The owner's own category icons (`~/Pictures/legion/card-elements/category-icons`: unit, basic, spell, trap, power,
fusion, arcane, spirit) replace the Gilt library glyphs. `tools/bake_category_icons.py` trims each to what it draws,
scales its longer side to 208 px and centres it on a 256 px transparent square in
`legion/assets/art/card_parts/category/` (basic -> `basic_unit.png`), so every icon is the same size; run it again
after changing a source icon. They show, in their own colours, everywhere a category is shown by picture: the
Collection and deck builder filters, the deck composition charts, the draft's category rows and the Draft a card
banners (both drew the library glyphs before). The old baker `src/dev/fb1207_card_category_icons.gd` now refuses to
run (it would put the old glyphs back). Not category icons, left as they were: the empty field zones' marks, the game
log's event icons and the action buttons. Test: `tests/unit/ui/category_icons_2026_12_08_test.gd` (seen failing on
the old icons and the old draft row). Evidence: `production/qa/evidence/2026-12-08-category-icons/`.

Draft a card pennants (owner, 8 Dec 2026): no fan of card backs and no "3 offers" count; each pennant shows its
category icon and name only (`CategoryBanner`). Evidence: `2026-12-08-category-icons/series/i02_*`.

In-game menu series summary (owner, 8 Dec 2026): no hover card (the full results tooltip was unnecessary); a bit
bigger, on three lines: "BEST OF n", then the names larger (22 px, was 15) with a small "vs" between them, then the
game diamonds on their own line, larger (r 5.8, was 4.6) and further apart (24 px, was 14) (`SeriesScoreboard`
compact mode). Tests: `series_menu_summary_2026_12_08_test`, `series_l26_results_test`. Evidence:
`production/qa/evidence/2026-12-08-series-menu/`.

Rewards screen series panel (owner, 8 Dec 2026): no Games list; the chosen rewards are cards two across filling the
panel's width (130 x 195, `GameRewardPanels.CHOSEN_CARD`), scrolling when there are more. Tests:
`rewards_side_panel_2026_12_08_test`, `ui_feedback_2026_12_07_draft_test` (O28). Evidence:
`2026-12-08-category-icons/series/i03_*`.

Menu freeze in 0.8.11 (owner, 8 Dec 2026): after hours in the menu the game stopped responding. Steam answered
`getFriendCount` with a count far past the real friends list, and `SteamBridge.friends()` asked for every index up
to it in one frame: each index past the end came back as the invalid id 0 (Steam's log: "Overflowed friends list in
GetFriendByIndex() call"; the game's log grew by 1.7 MB/s of "Invalid Steam ID sent to getFriendPersonaName").
`SteamBridge.read_friends` now reads nothing while Steam is not logged on, reads at most `MAX_FRIENDS` (3000), and
stops at the first invalid id. Test: `tests/unit/net/steam_bridge_friends_list_test.gd` (seen failing on the old
loop; the huge-count case was left out of that run because the old loop would not finish).

## Later list of 8 Dec 2026

| Owner note | Done | Tests |
|---|---|---|
| Category icons other than the units too small; the same height | `tools/bake_category_icons.py` bakes every icon 200 px tall on its 256 px square (the trap, too wide at that height, spans the full width, 176 px tall) | `category_icons_2026_12_08_test` |
| Power cards dark blue, Arcane light blue (swapped); new icons | Owner's replaced icons rebaked; `UIStyle` / `Gilt` category colours, the Arcane cost colour, the Power zone line, the Draft a card pennant and the Arcane summon effect swapped; card frame parts re-tinted (`build_card_parts.py --retint --only tints`) | `gilt_card_test`, `card_feedback_1207_test` |
| Cost on the details modal and pane: the number in the gem, as on the card (AP, Arcane, Spirit) | `CardDetailsPanel._gilt_cost` and `CardStatBox.value_in_glyph`: the number inside the gem in the card's ink (`GiltCardFace.cost_ink`) | `ui_feedback_2026_12_07c_inspect_test` |
| A long choice (Heretic of Divine Pantheon) made its button overflow the prompt | A choice with an option over 18 characters lists one option per row, wrapping (`GamePromptBanner.has_long_option`) | `ui_feedback_2026_12_08_prompt_test` |
| An Auspicious Premonition declared the Water basic | The engine names the chooser's own card on each option (`card_db` agent, `design/card-database-update-2026-12-08.md`); the prompt shows it (`declare_cards`) | `ui_feedback_2026_12_08_prompt_test`, `cards_db_update_2026_12_08_test` |
| The field background fills the whole screen, behind the right-hand panels too | `GameBoardView.free_room` is the whole window (D15 had stopped at the panels) | `ui_feedback_2026_12_07c_board_test`, `board_layout_1207_test` |
| Chosen rewards not two to a row | The cards take their size from the row (`GameRewardPanels.chosen_card_size`), so the scroll bar's room or a smaller window keeps two across | `rewards_side_panel_2026_12_08_test` |
| Picks left: the empty gem picture, not a darkened gem | `PickPips.slot_look` | `rewards_side_panel_2026_12_08_test` |
| The opponent's Nimble animated, with a sound | The engine adds a public `move` event; the card slides from its old zone over 0.45 s glowing in Nimble's colour (`FxCardEffects.move`); the watching player hears `zone_pick` (the mover hears their own zone pick) | `fx_move_2026_12_08_test` |
| Card list details: no deck names | The owned line no longer adds "in N decks" | `card_browser_dec02_test` |
| Finished draft: deck back at the right, Change basic / bonus card large in the centre, the spread behind the chart button; a smaller series header (drafting too) | `confirm_pane`: basic unit and bonus card at 260 x 390; Your draft stays in the series panel with its chart button; `SeriesPanel.make_compact` (92 px dial, tighter rows) | `ui_feedback_2026_12_08_draft_test`, older draft tests updated |
| The deck list's and draft list's pop-up card bigger | `DeckCardGrid.PREVIEW` 300 x 450 (240 x 360) | `ui_feedback_2026_12_08_test` |
| Decks tab on the left, Cards on the right | `CollectionUi.TABS` | `ui_feedback_2026_12_08_test` |

| The spell icon still smaller than the swords | Most of the star's height is its thin points: it is drawn 1.28 times taller (the most its square allows) with its strokes 4 px thicker (`bake_category_icons.py` OPTICAL / THICKEN) | `category_icons_2026_12_08_test` |
| The deck builder's card list scrolling, not pages; then (replacing "five cards wide"): the list keeps its width at the left, the deck panel much wider, its cards a bit bigger | One scrolling list of four 217 px cards across (`CATALOGUE_W` 966) at the page's left; the deck panel takes the rest (546 px at 1600 x 1000, 316 before), its cards six to a row at 78 px (about 60 before) | `ui_feedback_2026_12_08_test`, `card_browser_feedback_1206_test`, `deck_builder_grid_test` |

| Debilitate should not stop tributing, only sacrifice and effects | A Debilitated unit is a Fusion or Arcane material again (`FusionOps._fusion_pool`, `SummonOps._arcane_materials`); it still cannot be sacrificed and its effects, its own "if this Unit is Tributed" included, stay suppressed; the status help reads "cannot be sacrificed; all its effects are suppressed". The owner's status sheet (`rules/sources/RLDB Master - status.csv`) still says "Sacrificed, Tributed": the game no longer follows that word | `rules_status_test`, `rules_f03_test` |
| Leave dialog on the rewards screen: just the title and buttons | Between duels (rewards, who goes first) the leave dialog is "Leave the series?" with Save / Forfeit / Keep playing and no explanation (`GameMenu.confirm_forfeit`; `save_text` removed). Leaving midway through rewards with Save keeps every pick already made (deck changes, points spent, an open offer) and resumes on the rewards screen; Forfeit ends the series | `ui_fb08_leave_series_test` (new `test_save_and_leave_midway_through_rewards_keeps_the_picks_made`); evidence `2026-12-08-later/series/k07_rewards_leave_dialog_title_and_buttons.png` |

Also: SteamBridge.read_friends stops at the end of the real friends list (the 0.8.11 menu freeze, above).

Interpretations: two notes were cut off in the message ("same for arcane and spirit should", "it should"); read as
"Arcane and Spirit costs show their number in their gems too" and "stay inside the prompt". Evidence:
`production/qa/evidence/2026-12-08-later/` (match, series, collection; drivers `src/dev/fb1208_*`).
