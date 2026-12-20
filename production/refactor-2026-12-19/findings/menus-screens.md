# MENUS-SCREENS review (frozen copy v0.8.26)

Scope: every file of `src/ui/collection/` (26), `src/ui/campaign/` (5 `.gd`), `src/ui/series/` (11) and `src/ui/inspect/` (4), 46 files, each read end to end in the frozen copy. `deck_builder.gd` was already read in full in `menus.md` and was not re-read. The two campaign shaders (`burn.gdshader`, `canvas_campaign_fire_ring.gdshader`) were not read. Ids are MSCR-nn; `menus.md` items are cited as MENUS-nn and not repeated. Probing was done headless in a copy of the frozen project (`cp -cR`, with its own user directory, so no settings, saves or decks of the owner were touched); nothing in the frozen copy or the live tree was written. Scripts are in the scratch folder (`probe_mscr/p1.gd` to `p6.gd`) and quoted as "probe" below.

## Health

This area is well written at the line level and weak at the lifetime level. Every function is typed, public APIs are documented, and the best parts are small, pure and testable: `TransformGraph` (layout and arrow geometry with no nodes), the spin maths in `CardSpinScreen` (`run_curve`, `offset_at`, `build_strip` are static and driven by a clock, so tests step them by hand), `CampaignIntroScreen` (clock driven, with an input guard) and the `series/` page family (`SeriesPage`, `SeriesPlayerRow`, `SeriesDial` are short and clear). The worst parts are the three things the earlier pass suspected. First, tween lifetime: the screens that can be skipped or re-laid out while an intro or a burn is still running (`PostGameScreen`, `CampaignMapScreen.MapRoom`, `RestSiteView`) start tweens they never keep, so a skip or a refresh is overwritten a moment later. I proved three user-visible cases (MSCR-01, 02, 03). Second, leftovers of removed features are still wired: a round "token" room, an offer count, a selection state, a hint caption, a curve chart and a "spin screen is optional" fallback, about 190 lines in all (MSCR-04, MSCR-11). Third, the Customise/Spin/Ownership family each carries its own copy of the finish look (names, rainbow, sparkle, swatch, gem price) and depends on the post-game screen for a gradient texture (MSCR-05, 06). Of the 5 bugs, 4 are PROVEN by a headless run and 1 is SUSPECTED; MENUS-32 is now PROVEN as well.

---

### MSCR-01 Post-game: the "+N" amount row comes back while the screen is leaving
type: bug   status: PROVEN
where: `series/post_game_screen.gd` `_intro()` (line 585), `_hide_amount()` (line 455), `claim()` (line 643), `skip()` (line 772), `_landed_all()` (line 786)
problem: `_intro` starts one untracked tween per part; the amount row's fade-in is `modulate:a 0 -> 1` with a 0.55 s delay and 0.5 s length, and the Claim button's is delayed 0.7 s. `claim()` is allowed from the first frame (Enter or a click on the still invisible button), and `skip()` or a zero-gem claim calls `_hide_amount()` at once, which fades the row to 0. The intro tween then starts at 0.55 s and fades the row back up. Probe (50 gems, Claim at 0.05 s, skip at 0.1 s): the row alpha is 0.0 at +0.3 s, then `0.52` at +0.6 s while `state == LEAVING` and the whole screen is fading out. With 0 gems (claim at 0.1 s) the row is `0.13` at +0.5 s in state LANDED. The player sees a "+50" row (or "+0") blink up on a screen that is already closing. This is the common case for someone who presses Enter through the end of a series. The invisible Claim button is also clickable during its 0.7 s delay (`mouse_filter` stays STOP at alpha 0).
change: keep the intro tweens in a list (`_intro_tws`) and `kill()` them in `claim()` before the first state change (set the parts to their rest alpha and position there), or give `_hide_amount` a flag the intro checks. The same registry is what MENUS-30 asks for; `CardSpinScreen._tw()` and `_kill_tweens()` is the pattern.
gain: removes a blink on every series end; the same registry fixes MENUS-25 (the Reduce Motion count tween) at the same time.
risk: low. `tests/unit/ui/post_game_screen_test.gd` steps `_process` by hand with `set_process(false)` and never claims inside the 1 s intro; add one test that claims at 0.05 s, skips, waits 1 s and asserts the row alpha is 0.
behaviour: none (plain bug fix).

### MSCR-02 The "rest x taken at call time" shake is in four more places; a double click leaves the node displaced
type: bug   status: PROVEN
where: `campaign/rest_site_view.gd` `RestOption._shake()` (line 576); `collection/ownership_ui.gd` `shake()` (line 203); `deck_builder.gd` `_shake()` (line 1167); `collection/customise_parts.gd` `BorderChip.wiggle()` (line 681, MENUS-27).
problem: each copy does `var x0 := c.position.x` and tweens `x0 + dx` without stopping a previous shake. A second call while the first is mid-swing takes the displaced x as its rest and ends there. Probe on plain children (rest 100 / 244): `OwnershipUi.shake` called twice with a gap of 0.03 / 0.05 / 0.09 s ends at x = 96.07 / 100.87 / 98.91; `RestOption._shake` (a locked rest option clicked twice, gap 0.04 / 0.07 / 0.12 s, rest 244) ends at 239.07 / 243.68 / 245.16; `DeckBuilder._shake` ends at 103.79. The offset lasts until the parent next re-sorts. `DeckBuilder._shake` already calls `queue_sort()` when it ends if the parent is a Container, so it heals there (the probe used a plain parent); `RestOption` sits in a container but nothing re-sorts it, and `OwnershipUi.shake` has no such call. A rest option is exactly what a player double-clicks when it is greyed out ("locked" state).
change: one `UIStyle.shake(c, amp)` that stores the rest x in a node meta the first time (`c.get_meta(&"shake_rest", c.position.x)`), kills the previous shake tween kept in another meta, and restores the rest at the end. `FxPlayer.shake` (`fx/fx_player.gd` line 999) already does this correctly (rest captured once, restored by cleanup) and is the model. Replace the four copies; `VariantTile.wiggle` is fine (absolute values).
gain: no sideways drift of options, chips and price tags; four copies become one.
risk: low. Covering tests: `tests/integration/campaign/campaign_rest_site_test.gd`, `tests/unit/ui/customise_card_screen_test.gd`, `deck_builder_grid_test.gd`; none double-triggers a shake.
behaviour: none (the swing is the same; amplitudes differ per copy, keep each caller's numbers as arguments).

### MSCR-03 Campaign map: clicking the next room while the last room is still burning breaks its burn
type: bug   status: PROVEN
where: `campaign/campaign_map_screen.gd` `_after_room()` (line 1058), `refresh()` (line 933), `_on_room_pressed()` (line 1109), `MapRoom.apply()` (line 1291), `MapRoom.burn()` (line 1314) and `flip()` (line 1365)
problem: `_after_room` sets `run.just_done = -1` and starts the burn, which waits `BURN_DELAY` (0.5 s) and then runs 1.6 s (`BURN_S`). A click on the next room runs `refresh()`, which now sees the room as `visited` and calls `apply()`: `char_amt` jumps to 1.0 and the mark turns to the tick at once. The burn tween then goes on: probe (combat room just done, click on the next room at 0.31 s): `char_amt = 1.0` and `mark = check` from t = 0.31, `burn` runs 0 -> 1 over a card that is already fully charred, then at t = 1.14 the tween's delayed char step restarts `char_amt` from 0.0 (0.02, 0.13, 0.24 ... 1.0 at t = 2.17): the card is un-charred and charred a second time. The walk to the room takes `WALK_S` 0.7 s + 0.15 s, so the map is usually still visible at the restart; the visible part is the burn effect over an already ticked room, the un-char is partly hidden by the screen change. `flip()` has the same shape (`apply()` shows the done texture before the flip turns).
change: give `MapRoom` an `animating` flag set when `burn`/`flip` is requested (in `_after_room`, before the delay) and cleared by their last callback; `apply()` leaves `char_amt`, the mark and the texture alone while it is set. `refresh()` stays as it is.
gain: the burn plays once, and fully, whatever the player clicks; removes one source of "patches on the burn".
risk: low to medium (visual). Covering tests: `tests/unit/campaign/campaign_map_screen_test.gd`, `campaign_map_batch_b_test.gd`, `campaign_feedback_2026_12_14_test.gd`. Check with a screenshot sequence of a burn and a click.
behaviour: none intended (the animation plays as designed; today's glitch disappears).

### MSCR-04 About 190 lines of leftovers of removed features
type: dead   status: PROVEN
where and proof (grep over `src`, `tests`, `data`, `main.tscn`, string `call`/`get` use; comments excluded; "test-only" counts as dead):
- `campaign/campaign_map_screen.gd`: `MapRoom.token` (never set to true: the only assignment is `var token := false`; the test `campaign_map_screen_test.gd:276` asserts it is false), its 27-line `_draw` branch (line 1415), `const TOKEN` (line 67), the "round ember token" wording in the header comment (line 11). Rests are drawn as cards now.
- `series/spoils_offer.gd`: signals `selection_changed` and `activated` (declared, never emitted, no listener: the `b.activated` found in `game_reward_panels.gd:1044` belongs to `CategoryBanner`), `var selected := -1` ("always -1"), the `_sel` constructor parameter (every `SpoilsOffer.new` passes only views).
- `series/category_banner.gd`: `var offers` and the `p_offers` parameter are written and never read (the banner no longer shows a count); `game_reward_panels.gd:1036` still computes it from the config only to pass it in (the key `reward_add_offer_count` is still read by `core/series.gd` and `ai/bot_drafter.gd`, so keep the config).
- `collection/deck_facts.gd`: `main_race` (0 callers), `types` (0 callers; it is also the one reach into `DeckBuilder.dominant_types`, which then has only this caller and one test), `curve` plus `CURVE_N`, whose only users are `DeckCompositionCharts.curve` ("kept for callers, not drawn"), `DeckBuilder.curve_values` and three tests.
- `inspect/card_inspector.gd`: `usage_suffix` (0 callers; its own comment says it is not shown).
- `inspect/pile_browser.gd`: `best_layout` (test-only, superseded by `readable_layout`), `set_title` (0 callers), the `hint` argument of `open` with `_hint`, `_hint_label` (created, always `visible = false`, "owner rule: no explanation caption"; referenced only by one test and one dev shot) and the unused first parameter of `sorted` (the other caller, `game_details.gd:414`, keeps working).
- `collection/card_spin_fx.gd` `TitleLetters`: `settled()`, `line_width()`, `line_height()` have no callers anywhere.
- `collection/ownership_ui.gd`: `can_afford` (test-only, 2 uses), `PriceLabel.drawn_afford` is read only by its own `sync_afford`.
- `campaign/campaign_map_screen.gd` `boss_at`, `BOSS_LINE`; `series/chosen_reward.gd` `ADDS`; `collection/mastery_track.gd` `current_index`: already in MENUS-06, confirmed here (0 references).
change: delete each, one commit per file, and rewrite the few tests that name them (`campaign_map_screen_test.gd:276`, `ui_f03_inspect_test.gd:266,273`, `deck_composition_charts_test.gd:76`, `deck_list_screen_test.gd:182`, `deck_builder_grid_test.gd:161,475`, `n_batch_series_screens_test.gd:196`).
gain: about 190 lines and API surface that suggests a token room, an offer count and a spin-screen fallback that no longer exist.
risk: low. The test edits are the work; run `tests/unit/ui`, `tests/unit/campaign` and `tests/integration/ui/ui_f03_inspect_test.gd`.
behaviour: none.

### MSCR-05 The finish look (names, rainbow, sparkle, swatch, gem price) is defined four or five times
type: duplication   status: n/a
where: finish and variant names in `OwnershipUi.VARIANT_NAMES`, `CardSpinScreen.VARIANT_WORDS`, `CardSpinFx.LABELS`, `CustomiseParts.FINISH_NAMES` and `TILE_NAMES`; the holographic rainbow in `CardSpinFx.RAINBOW` and `CustomiseParts.SWATCH["holo"]` (the same 7 colours) and a third, different one in `OwnershipUi.FinishChip` (6 colours); a four-point sparkle in `CardSpinFx.sparkle`, `CustomiseParts.draw_sparkle`, `GemPurchaseOverlay.sparkle` and `CardJewel.sparkle`; finish swatches in `CardSpinFx.swatch`, `CustomiseParts.draw_swatch` with `swatch_texture`, and `FinishChip` (with `OwnershipUi.VARIANT_COLORS`); a "gem and price in Cinzel" widget in `OwnershipUi.PriceLabel`, `OwnershipUi.PriceTag`, `CardSpinFx.price_tag` and `CustomiseParts.PriceButton._draw`.
problem: a new finish or a renamed one (the owner has renamed these before: "Holographic", "Alt art · Rare") has to be edited in four places, and the copies already differ (names "Holo" against "Holographic", two rainbows, a different swatch shape in the spin legend and in the customise rows).
change: a data table `FinishLook` (key -> name, tier, short name, edge, glow, swatch colours) next to `CardCollection`'s finish list, and one `rainbow()` colour list. Step 1 (no visible change): use it for the names and the identical 7-colour rainbow. Step 2 (CHANGES): merge the swatches and sparkles; each draws slightly differently today (flat colour with a diagonal line against a gradient; glow radii), so pick one per use. Merge `PriceLabel` and `PriceTag` into one gem-and-price control with a size argument (14 px / 22 px fonts).
gain: about 120 lines; one place for the look of a finish.
risk: step 1 low; step 2 medium (screenshots of the spin legend, the customise tiles, the grids' price tags). Covering tests: `tests/unit/collection/card_spin_screen_test.gd`, `tests/unit/ui/customise_card_screen_test.gd`; no test pins a colour.
behaviour: step 1 none. Step 2 CHANGES (small shifts of swatch and sparkle drawing).

### MSCR-06 Dependencies point the wrong way, and the radial gradient is built 21 times
type: structure   status: n/a
where: `CardSpinFx.radial()` (line 74) calls `PostGameScreen.Grade.radial_texture`; `GemPurchaseOverlay` (lines 368-369) does the same; `GemShopScreen` (line 141) calls `PostGameScreen._radial`; `OwnershipUi.LockBadge._draw` (line 351) calls `CardSpinFx.radial` and `CardSpinFx.sparkle`, and `LockBadge` is used by `CardBrowser` and the deck builder, so the card grids depend on the spin screen's effects; `DeckFacts.types` calls `DeckBuilder.dominant_types` (dead, MSCR-04). `GradientTexture2D.new` appears 21 times in 16 files (`campaign_intro_screen` 3, `rest_site_view` 3, `fx_player` 2, and one each in `campaign_map_screen`, `customise_parts`, `post_game_screen`, `transform_graph_view`, `card_art`, `coin_flip`, `menu_card_fan`, `gilt.gd`, five more under `fx/`).
problem: a collection widget cannot be used or tested without loading a post-game inner class; five ready-made radial builders exist, each with a slightly different signature (`Grade.radial_texture(cols, offs)`, `TransformGraphView._radial(color)`, `coin_flip._radial(inner, outer, mid, mid_col)`). MENUS-05 counted 7 helpers; the number of construction sites is 21.
change: add `GiltDraw.radial_texture(cols, offs)` (cached by arguments) and `GiltDraw.sparkle`, point `Grade.radial_texture`, `CardSpinFx.radial`, `TransformGraphView._radial`, `coin_flip._radial`, `CustomiseCardScreen._radial` at them, then repoint the `LockBadge`, `GemPurchaseOverlay` and `GemShopScreen` calls. Moves and call changes only.
gain: `collection/` and `menu/` stop depending on `PostGameScreen`; about 80 lines.
risk: low to medium (visual spot check of the post-game halo, the spin glow and the lock badge). Tests: `tests/unit/ui/post_game_screen_test.gd`, `gem_shop_screen_test.gd`, `tests/unit/collection/card_spin_screen_test.gd`.
behaviour: none (same gradients).

### MSCR-07 Spoils offer: a card folded away can reappear
type: bug   status: PROVEN
where: `series/spoils_offer.gd` `reveal()` (line 150) and `fold_others()` (line 172)
problem: `reveal()` creates a tween on each card; card k sets `modulate.a = 1.0` in a callback at `FLIP * k` (0.12 s steps). `fold_others(idx, sec)` fades the other cards to alpha 0 on a different tween. When a card is claimed before the last cards have flipped, a late callback sets the folded card back to alpha 1 after the fold has finished. Probe (5 offered cards, claim and fold at 0.05 s, fold time 0.3 s): alphas at +0.4 s are `[1, 0, 0, 1, 1]`, the same at +1.2 s, so cards 3 and 4 are back on screen next to the claimed card (mouse-ignored, but visible). With the shipped offer size (3 cards, `reward_add_offer_count`) and `COLLAPSE_TIME` 0.24 s the last callback (0.24 s) still lands inside the fold, so the shipped game does not show it; it appears with 4 or more cards or a shorter fold.
change: `reveal()` keeps its tweens in an array and `fold_others()` kills them first (or the callback checks `claimed < 0`).
gain: removes a latent glitch for any larger offer (the draft and spoils panes use the same class).
risk: low. Tests: `tests/unit/ui/offers_feedback_1206_test.gd`, `small_fixes_2026_12_18_test.gd`.
behaviour: none.

### MSCR-08 Post-game: the second click of a double click on Claim skips the gem flight
type: bug   status: SUSPECTED
where: `series/post_game_screen.gd` `claim()` (line 643), `_gui_input()` (line 837)
problem: `claim()` sets `claim_button.mouse_filter = IGNORE`; the next click goes through to the screen, whose `_gui_input` calls `skip()` while `state == CLAIMING`. A double click on Claim therefore lands every gem at once and plays "reward_pick": the flight the owner designed (50 gems in about 3 s) is skipped by the habit of double clicking. Probe at function level: after `pressed.emit()` on the button, `_gui_input` with a left press gives `state = LANDED`, `landed = 50/50`. I did not synthesise real mouse input, so how the second press is routed in a running window is not proven. `GemPurchaseOverlay` has a 0.35 s `GUARD_S` for the same reason; `CardSpinScreen` and `SplashScreens` have guards too.
change: ignore clicks (not Enter) for a short guard time after `claim()` (a `_claimed_at` timestamp), the same pattern as `GemPurchaseOverlay.GUARD_S` and `SpoilsOffer.CLAIM_LOCK_MS`.
gain: the flight plays for double clickers.
risk: low. Test: `tests/unit/ui/post_game_screen_test.gd` (add a click 0.1 s after Claim). `tests/integration/ui/enter_double_click_2026_12_14_test.gd` shows the owner already treats double input as a bug class.
behaviour: CHANGES (small): a click within the guard no longer skips the flight; a click after it still does.

### MSCR-09 DeckFacts: six tally loops that differ only by the key
type: duplication   status: n/a
where: `collection/deck_facts.gd` `type_counts` (line 94), `race_counts` (110), `category_counts` (136), `curve` (158), `cost_counts` (173), `avg_cost` (188); `DeckCompositionCharts.set_cards` (line 80) calls all of them on the same list
problem: `type_counts` and `race_counts` are the same 14 lines with `"type"` and `"race"` swapped; the four others repeat the "for id in cards, skip unknown, read def, tally" loop. Every call re-reads `CardDB.get_def` per card per chart (six passes over a deck of up to 99 cards on each refresh).
change: one private `_tally(cards, field) -> Dictionary`, one `_sorted_pairs(tally, order)`, and a single pass in `DeckCompositionCharts` that fills cost, type, race and category together. Delete `curve`, `main_race` and `types` (MSCR-04).
gain: about 60 lines and one pass instead of six.
risk: low; the tests compare exact arrays (`deck_composition_charts_test.gd`, `deck_list_screen_test.gd`, `collection_feedback_1210b_test.gd`), which is what is needed.
behaviour: none.

### MSCR-10 The deck list re-reads and re-parses the deck file two to three times per refresh
type: practice   status: n/a
where: `collection/deck_list_screen.gd` `refresh()` (line 296: `DeckStore.list().size()`), `my_decks()` (line 188), `_update_panel` (line 334: `DeckStore.list().is_empty()`), plus lines 348, 430 and 448 on selection, rename and delete; `core/deck_store.gd` `list()` (line 59)
problem: `DeckStore.list()` reads the file, parses the JSON and runs `CardDB.sanitize_deck` and `clean_variants` over every deck on every call. Measured headless on the frozen copy: 2.03 ms per call for 40 decks of 40 cards. `refresh()` runs on every search keystroke and every sort change (`search.text_changed.connect(func(_t): refresh())`, line 158), so a keystroke costs two to three calls. With a realistic 5 to 20 decks the cost is under a millisecond, so this is cheap today, but it is the same data read repeatedly inside one function.
change: `refresh()` reads the list once (`var mine := my_decks()`) and passes it on (`mine.size()`, `mine.is_empty()`); no cache in `DeckStore`.
gain: one parse per refresh; small.
risk: low. Tests: `tests/unit/ui/deck_list_screen_test.gd`, `decks_feedback_1207b_test.gd`.
behaviour: none.

### MSCR-11 Customise screen: a "spin screen is optional" indirection and fallback that cannot run
type: patch   status: PROVEN
where: `collection/customise_card_screen.gd` `spin()` (lines 843-875) and `SPIN_SCREEN_PATH` (line 30)
problem: the constant's comment says the spin screen is "loaded by path so this screen never depends on it to compile" (a leftover of the parallel build "group P4"). `CardSpinScreen` is a registered global class and `card_spin_screen.gd` exists, so `scr != null` is always true: the whole fallback (lines 868-875: `CardCollection.spin`, the "reward_reveal" cue, `_gained`) is unreachable, and the live path talks to the screen by strings (`scr.call("open", ...)`, `connect("finished", ...)`, `get("copies")`), which the compiler cannot check. A rename of `open`, `finished` or `copies` compiles and breaks the spin silently.
change: call `CardSpinScreen.open(self, card_id)` and connect `s.finished` directly; delete the load, the `ResourceLoader.exists` test, the fallback and `_spin_gems_before` can become a local captured by the lambda.
gain: about 20 lines; the call becomes checked.
risk: low. Tests: `tests/unit/ui/customise_card_screen_test.gd` (`test_spin_opens_the_spin_screen_and_its_copies_show_when_it_finishes`, the short-of-gems test).
behaviour: none.

### MSCR-12 CardFilterMenu: the Filters button and the Clear button draw the same box; four near-identical build blocks
type: duplication   status: n/a
where: `collection/card_filter_menu.gd` `CardFilterMenu._draw` and `_button_width` (lines 359-390) against `ClearButton._draw` and `width` (lines 746-783); `_build` (lines 101-183), whose Types, Races and Categories blocks differ only in the list, the toggle style and the tip text
problem: the two buttons repeat the 14 / 16 / 9 / 18 px paddings, the icon and the label baseline maths; a change to the filter row's look is made twice (they were meant to match: "the Filters button's 40 px box"). The three glyph rows repeat a 10-line block.
change: a small `FilterBox` base (box, icon, label, width) for the two buttons, and `_glyph_row(key, model, values, tip_fn)` for the three rows.
gain: about 70 lines.
risk: low; `toggle_for`, `active_count` and the tip accessors are exercised by `tests/unit/ui/card_browser_filters_test.gd` and other suites that press the toggles.
behaviour: none.

### MSCR-13 Small mismatches and stragglers
type: practice   status: n/a
where and change (each one line of work):
- `series/series_player_row.gd` line 91: the doc comment says the "loader" icon "turns slowly (still under reduce motion)"; line 102 stops it under Reduce Motion. One of them is wrong; which one is the intent is for the owner (CHANGES if the code is changed).
- `const MENU_ICON := "menu"` is declared in `series/series_page.gd:31`, `campaign/campaign_map_screen.gd:84` and `game/game_menu.gd:46` (one in `GiltIconButton` or `Gilt.ICON_MENU` would do).
- `series/series_panel.gd` declares `COMPACT_DIAL`, `COMPACT_GAP` in the middle of the file; `collection/deck_composition_charts.gd` has `INLINE_GAP` above the class doc comment.
- `campaign/campaign_event_screen.gd` line 68: two history comments on one line.
- `collection/card_spin_screen.gd` `_kill_tweens` (line 1099): `buttons if spin_again != null else null` can never be null after `_build`.
- `inspect/pile_browser.gd` `open()` and `open_piles()` (lines 68-99) repeat the same eight lines (null check, build, add, set, relayout, appear, deal).
- `inspect/transform_graph_view.gd` `_unhandled_input` uses `ev.is_action_pressed("ui_cancel")` while `CardInspector`, `PileBrowser` and `CardSpinScreen` use `KeyBinds.is_cancel`; both follow the player's rebinding (see "Looked at and fine"), but a second spelling of the same rule is a place to drift.
gain: a handful of lines and fewer misleading comments.
risk: low.
behaviour: none, except the first bullet, which is CHANGES either way.

---

## Looked at and fine

- `ui_cancel` and `ui_accept` follow rebinding (`KeyBinds.sync_actions`), so `CampaignIntroScreen` and `TransformGraphView` reading them directly is correct.
- `Sfx` coalesces UI sounds to one per frame, so the burst of `_tick_to` sounds in `CampaignIntroScreen` is safe.
- `CampaignIntroScreen` is clock driven (`advance(dt)`) with an input guard; its skip paths were read and are sound.
- `PostGameScreen._notification(PREDELETE)` calls `_commit`, which is idempotent through `committed`: no double payout whichever of Claim, skip or free comes first. `_settle` is a timer connected once to `_finish`, which checks `state` and `is_inside_tree()`.
- `MasteryNotice._active` (static) is cleaned in `_exit_tree`; `DeckDescription._snap_scroll` awaits are safe; `play_crackle` is one-shot and checks `is_instance_valid`; `RestSiteView.Floater` chain; `VariantPicker.Option.rise_in` uses `fx_offset`, so it cannot creep; `DeckUndoToast` fade and `_closing` logic.
- Probed and not a bug: a double border equip on `CustomiseCardScreen` (two overlapping `_frame_flash` tweens): the newer tween is processed last each frame, so `_flash_k` never rises and the preview scale ends at 1.0 (0 rises in the probe).
- `PileBrowser.show_zone` calls `deal_in` after `set_cards` may have started one: `CardReveal.play` cancels the previous reveal on the same host, so there is no double deal.
- `CategoryBanner`: `picked` and `activated` are both wired to `draft_category`, which is guarded by `_taking`, and a disabled banner is refused by `available()`; no double draft.
- `OwnershipUi.buy`: the unlock timer and the gem-fly layer both check `is_instance_valid`; the layer frees itself.
- `CardInspector`: `_stack` is erased in `_exit_tree`, `close()` is idempotent, the opening flight connects `process_frame` one-shot and checks `_closing`.
- `TransformGraph` is pure data and geometry with no nodes; its layout, hub ring and arrow curves have unit tests.
- `MapLayout.spaced`: with `max_rooms` 4 (`data/mode_config.json`) four rooms need 555 px of the 590 px band; a config with 5 or more rooms per floor would push rooms past `Y_MAX` (the `top` clamp would go below `lo`). Not reachable with today's data; worth one line in the map generator's doc.
- `RestSiteView._count` keeps its tween on the top-bar stat, which outlives the view. A rebuild within about a second with the same value sets the text and the old tween then writes its remaining steps, ending on the same number: a brief flicker, no wrong final value (same family as MENUS-30, not worth its own item).

---

## Confirm / correct notes on `menus.md`

- MENUS-25 (post-game count falls back under Reduce Motion): confirmed by reading `claim()` (line 659 area: the `tween_method(_count_to, ...)` is not stored) and `skip()` (line 772). I did not rerun it. The same screen has the intro problem of MSCR-01, with the same fix (a tween registry).
- MENUS-27 (BorderChip double click): confirmed by reading; `VariantTile.wiggle` is unaffected as stated (absolute values on `holder`). Correction: the same defect is in `RestOption._shake`, `OwnershipUi.shake` and `DeckBuilder._shake`, and I proved it for all three (MSCR-02).
- MENUS-28 (campaign map toast): confirmed by reading `show_toast` (the timer compares `t.text == text`). Add: the fade-in tween created on the label is not killed on a repeat either.
- MENUS-29 (`DeckListScreen._focus_next`): confirmed by reading the code path: `LobbyDeckBuilder._build` (line 54) creates a `DeckBuilder`, a save there runs `_return_after_save` (deck_builder.gd line 1378), which sets the static, and only `DeckListScreen._ready` (line 141) clears it. Not run end to end.
- MENUS-30 (untracked tweens): confirmed. Per screen, the ones with an observable effect are `PostGameScreen._intro` (MSCR-01) and `MapRoom.burn/flip` (MSCR-03); `RestSiteView` has 10 `create_tween` calls and one minor flicker (see above); `CustomiseCardScreen._intro` and `_frame_flash` are untracked but harmless in the probes.
- MENUS-31 (idle redraws): confirmed with a correction: `TitleLetters.settled()` is not "already available", it has no callers at all (MSCR-04), so the fix must also decide when the title counts as settled. `PostGameScreen._process` keeps redrawing `flights` every frame also in state LEAVING and `RestSiteView._process` redraws the warmth every frame; I did not measure frame time either.
- MENUS-32 (Spin Again then Done): now PROVEN. Probe (full motion, seed 5): Spin again, Done 0.05 s later: `finished` was not emitted, `phase` went back to WINDUP, 2 copies, 1,600 gems spent (two spins). With Reduce Motion the same sequence closes the screen. The two modes do disagree, as the item says.
- MENUS-33 (hover-ease blocks): confirmed (`VariantTile._hover`, `PriceButton._ease`, `set_price`, `ArtToggle.select`, `BorderChip._ease`, and `FilterToggle._ease` in `card_filter_menu.gd` is a sixth).
- MENUS-05: confirmed that `campaign_event_screen._fit` checks only `size.x > 0.0` (a zero-height first layout gives scale 0); also its pop-in pivot uses `PANEL / 2`, not the taller run-over panel (cosmetic). Correction to the radial count: 21 construction sites in 16 files (MSCR-06).
- MENUS-06: confirmed in my area with 0 references: `boss_at`, `BOSS_LINE`, `ChosenReward.ADDS`, `DeckFacts.main_race`, `MasteryTrack.current_index`, and `SpoilsOffer.selection_changed` (`activated` is never emitted either; MSCR-04 adds the rest).
- MENUS-11: confirmed in my area: `Gilt._label` is called from `card_spin_screen` (4), `post_game_screen` (4), `series_title` (2); `bb._set_hover` in `card_spin_screen.gd:1027-1028`; `PostGameScreen._radial` from `GemShopScreen`.
- MENUS-14: `CollectionUi.scroll_theme()` has 8 callers in the files I read or grepped and builds a new `Theme` with three `GradientTexture2D` thumbs per call (the three are the same texture with a different tint). A single cached `static var` theme would do.
- MENUS-15: add `RestOption._shake` and `BorderChip.wiggle` to the shake copies; `FxPlayer.shake` is the correct one to copy. Warning for the proposed `Toast` class: `DevCardReset` already has an inner `class Toast` (line 86), so a global `Toast` would clash; name it `UiToast`.

---

## Files: read in full / not read

All paths under `src/ui/`. "Read in full" means every line read in the frozen copy. Nothing in my area is partly read.

- `collection/art_viewer.gd`: read in full
- `collection/buy_card_dialog.gd`: read in full
- `collection/card_filter_menu.gd`: read in full
- `collection/card_info.gd`: read in full
- `collection/card_own_foot.gd`: read in full
- `collection/card_pips.gd`: read in full
- `collection/card_spin_fx.gd`: read in full
- `collection/card_spin_screen.gd`: read in full
- `collection/card_stat_box.gd`: read in full
- `collection/collection_ui.gd`: read in full
- `collection/customise_card_screen.gd`: read in full
- `collection/customise_parts.gd`: read in full
- `collection/deck_composition_charts.gd`: read in full
- `collection/deck_description.gd`: read in full
- `collection/deck_facts.gd`: read in full
- `collection/deck_inline_edit.gd`: read in full
- `collection/deck_list_screen.gd`: read in full
- `collection/deck_list_tile.gd`: read in full
- `collection/deck_undo_toast.gd`: read in full
- `collection/dev_card_reset.gd`: read in full
- `collection/gem_short_dialog.gd`: read in full
- `collection/mastery_notice.gd`: read in full
- `collection/mastery_track.gd`: read in full
- `collection/missing_strip.gd`: read in full
- `collection/ownership_ui.gd`: read in full
- `collection/variant_picker.gd`: read in full
- `campaign/campaign_event_screen.gd`: read in full
- `campaign/campaign_intro_screen.gd`: read in full
- `campaign/campaign_map_screen.gd`: read in full
- `campaign/map_layout.gd`: read in full
- `campaign/rest_site_view.gd`: read in full
- `campaign/burn.gdshader`, `campaign/canvas_campaign_fire_ring.gdshader`: not read (shaders, outside the brief's file list)
- `series/category_banner.gd`: read in full
- `series/chosen_reward.gd`: read in full
- `series/post_game_screen.gd`: read in full
- `series/post_game_text.gd`: read in full
- `series/series_dial.gd`: read in full
- `series/series_page.gd`: read in full
- `series/series_panel.gd`: read in full
- `series/series_player_row.gd`: read in full
- `series/series_score_line.gd`: read in full
- `series/series_title.gd`: read in full
- `series/spoils_offer.gd`: read in full
- `inspect/card_inspector.gd`: read in full
- `inspect/pile_browser.gd`: read in full
- `inspect/transform_graph.gd`: read in full
- `inspect/transform_graph_view.gd`: read in full
- `deck_builder.gd`: not re-read in this pass (read in full in `menus.md`; only `_shake`, `_return_after_save` and `curve_values` were looked at again)
