# MENUS review (frozen copy v0.8.26)

Scope: `src/ui/main.gd`, `ui_style.gd`, `ui_layers.gd`, `deck_builder.gd`, the other root menu scripts, and `menu/ collection/ campaign/ series/ gilt/ widgets/ inspect/`. About 46k lines, 2270 functions. Read in full: `main.gd`, `ui_style.gd`, `ui_layers.gd`, `zones.gd`, `juicy_button.gd`, `main_menu.gd`, `card_browser.gd`, `deck_builder.gd`, `session_launcher.gd`, `menu_cog.gd`, most of `gilt/` and the `widgets/` scaffolding. The remaining large screens (`campaign_map_screen`, `post_game_screen`, `card_spin_screen`, `customise_card_screen`, `settings_form`, `series/*`, `inspect/*`, `friends_panel`) were skimmed with scripts (duplicate windows, dead-symbol scans, length scan) and read at the points cited, not end to end. Where an item rests on a script rather than a read, it says so.

## Health

This area is in better shape than its size suggests at the type level and worse than it looks at the structure level. Typing is excellent: all 2109 measured functions have a return type, no member variable is untyped, and only 45 of 1126 public functions lack a doc comment. The token systems (`Gilt` constants, `UIStyle.dur`, `reduce_motion`) are used consistently, and the tests are data-driven. The best parts are the newer `gilt/` kit (`GiltModal`, `GiltPanel`, `GiltTopBar`, `GiltDropdown`) and `SessionLauncher`, which is small, clear and well bounded.

The worst parts are three things. First, there are two parallel design systems (`UIStyle` + `JuicyButton`/`FrameBox`/`OrnatePanel` against `Gilt`), with two palettes that disagree on values, and about 1,100 lines of the older generation that nothing in the product uses any more. Second, every full screen rebuilds the same scaffolding by hand: a 1600x1000 stage and fit maths in 8 screens, the `_leaving`/`closed`/back/Esc block in 7, the top bar and backdrop in 7 to 8, a fade-close in at least 4 widgets. Third, three mega-files (`main_menu.gd` 1856, `card_browser.gd` 1844, `deck_builder.gd` 1502) carry many jobs and a heavy load of dated owner-feedback comments (732 comments contain "owner"). `main.gd` itself is a sound screen router, with one ugly function (`_parse_cmdline`). There are five PROVEN user-visible bugs (Reduce Motion toast, three count or position glitches left by tweens that outlive a skip or close, a toast timer that hides a newer toast) and few others; freeing a screen mid-animation is safe in the nine screens fuzzed, and the awaits are guarded, but only one screen (`CardSpinScreen`) can stop the tweens it started.

Every item has a `tests:` line naming the suites that touch the code (found by grep of `tests/`); items with no covering test say so (scroll areas, colours, command-line drivers, the Reduce Motion toast). Items 25 to 33 come from the second pass described under its heading; the file ends with a per-file ledger of what was and was not read.

---

### MENUS-01 Deck builder toast never hides under Reduce Motion
type: bug   status: PROVEN
where: `src/ui/deck_builder.gd` `_say` (about lines 1325-1337)
problem: `_say` makes the status panel visible at alpha 1.0 and only creates the fade-out tween when `not UIStyle.reduce_motion and is_inside_tree()`. Nothing else hides it except `_return_after_save`. Trigger: turn on Reduce Motion, open the deck builder, do anything that says something (add past the limit, save, name error). The message stays on screen until the screen is left. Proof: headless script run on the frozen copy, after 5.2 s: `reduce_motion=false toast visible=true alpha=0.0`, `reduce_motion=true toast visible=true alpha=1.0` (so the normal path hides by alpha, the reduced path never fades or hides).
change: in `_say`, when reduced, skip the fade but still hide after the hold time (a `get_tree().create_timer(hold).timeout` guarded by a generation counter so a newer message is not hidden by an older timer), or reuse the `DeckUndoToast` zero-duration tween approach. Better: fold into MENUS-15 (one `Toast` helper).
gain: Reduce Motion users get a working toast; removes one of three hand-built toasts.
risk: low. Deck builder suites; add one test with `reduce_motion = true` asserting hidden after the hold.
tests: tests/unit/ui/deck_builder_grid_test.gd touches the status panel; no test sets reduce_motion for the toast, so the bug is uncovered (add one).
behaviour: none for default users; for Reduce Motion the message now disappears (that is the intended behaviour, so a plain bug fix).

### MENUS-02 About 1,100 lines of unused older widget generation
type: dead   status: PROVEN
where: classes with no reference in `src`, data or scenes (grep with comments and own file excluded): `widgets/folder_tabs.gd` (`FolderTabs`, 505 lines, tests only), `gilt/gilt_side_nav.gd` (`GiltSideNav`, 63, no references), `widgets/engraved_icon.gd` (155), `widgets/segmented_choice.gd` (75), `widgets/text_link.gd` (63), `widgets/preview_facts.gd` (`PreviewFacts`, 214, tests only), `widgets/round_close_button.gd` (90, tests only), `widgets/ornate_panel.gd` (`OrnatePanel`, 176, dev shots and tests only), `GiltStatBox` (dev gallery only).
problem: these are earlier generations of buttons, panels, tabs and nav that `Gilt*` replaced. They keep two of every control alive in the reader's head and in `UIStyle` helpers that only they use (`UIStyle.button` factories, `JuicyButton` in the menus area is reached only by dead widgets and `PageHeader`).
change: delete the files and their tests; keep dev-gallery references by removing those gallery entries. After deletion re-run the dead scan: `JuicyButton` and the `UIStyle.button`/`FrameBox`/`DepthBox` factories may then be dead too (check `game/` first, outside this area).
gain: about 1,100 lines plus their tests; one fewer "which button do I use" question.
risk: low. Test-only callers are deleted with the code; run the full suite (about 5 minutes) once.
tests: unit/ui/folder_tabs_test.gd, folder_tabs_tint_test.gd, ui_button_hierarchy_test.gd, ui_corner_brackets_test.gd, ui_menus_polish_test.gd, ui_menus2_polish_test.gd, ui_p_batch_b_test.gd, ui_style_foundation_test.gd; integration/ui/ui_chat_lobby_test.gd, ui_l_prompt_interaction_test.gd (several of these test more than the dead widgets: edit, do not delete whole files).
behaviour: none (not reachable by a player). Dev shots that use `OrnatePanel` and the gallery lose those entries.

### MENUS-03 Two palettes and two theme builders, the second overriding the first
type: duplication   status: n/a
where: `ui_style.gd` (`GOLD` d4a64a, `GOLD_HI` f0cf7a, `BAD` e8605a, `TYPE_COLORS`, `CATEGORY_COLORS`, `make_theme`, `apply_scrollbar_theme`) against `gilt/gilt.gd` (`GOLD` d4af6a, `GOLD_HI` e6c886, `BAD` e8564a, its own `TYPE_COLORS` and `category_color`) and `gilt/gilt_theme.gd` `apply`.
problem: the same names hold different colours. `UIStyle.type_color` has 14 uses and `Gilt.type_color` 9; `UIStyle.CATEGORY_COLORS` 11 and `Gilt.category_color` 11; `card_details_panel` uses both. About 30 entries set in `UIStyle.make_theme` (Button fonts and colours, VScrollBar track and grabbers, `ScrollContainer` separation, tooltip panel and label, CheckBox icons and colours, Label colour, RichTextLabel default colour, PopupMenu entries) are overwritten by `GiltTheme.apply`, so the first set is dead weight that still has to be read and tested. `Ornate.scroll_theme()` still calls `apply_scrollbar_theme`, so `SmoothScroll` areas show an 8 px engraved track while the rest show the Gilt hairline.
change: step 1 (no visible change): delete the `make_theme` entries that `GiltTheme.apply` overwrites (prove with a headless diff of the final theme before and after). Step 2 (CHANGES): make `UIStyle.GOLD`, `GOLD_HI`, `BAD`, `TYPE_COLORS`, `CATEGORY_COLORS` forward to `Gilt` and migrate the 14 plus 11 call sites, then drop the duplicates. Step 3: point `Ornate.scroll_theme` at the Gilt scrollbar.
gain: one source of truth for colour; about 30 fewer theme entries; the card types look the same everywhere.
risk: medium for step 2 (visual); step 1 low. Needs screenshots of card types in the deck builder, details panel and game screen; run full suite.
tests: unit/ui/gilt_card_test.gd, card_keywords_test.gd, field_zone_tint_test.gd, card_feedback_1207_test.gd, menus_feedback_2026_12_11_test.gd, ui_click_audio_test.gd, ui_feedback_2026_12_07c_inspect_test.gd; integration/ui/ui_f03_prompt_test.gd, ui_fb08_prompt_test.gd. No test pins a colour value; tests/visual/screen_baseline.gd is the only look check.
behaviour: step 1 none. Steps 2 and 3 CHANGES: gold, red and some type colours shift by a few percent where `UIStyle` values were in use; `SmoothScroll` scrollbars become the thin Gilt look.

### MENUS-04 Full-screen scaffolding written by hand in every screen
type: duplication   status: n/a
where: `deck_builder.gd`, `menu/card_list_screen.gd`, `menu/history_screen.gd`, `menu/gem_shop_screen.gd`, `collection/deck_list_screen.gd`, `collection/customise_card_screen.gd`, `menu/splash_screens.gd` (each has `_leaving`, `closed`, `_on_back` with `Sfx.play("back")`, an Esc `_input` handler and `_modal_open()`); `GiltTopBar.new` in 7 places, `GiltBackdrop.new` in about 8; `signal closed` is declared in 15 files; 28 files handle cancel.
problem: one change to back or Esc behaviour (for example "Esc closes an open dropdown first") must be made 7 times and has already drifted (`MenuCog.SectionHost._input` special-cases `TablePreview` by name; others do not).
change: add `src/ui/menu/screen_page.gd` (`class_name ScreenPage extends Control`) holding `signal closed`, `_leaving`, `back()` (sound, guard, emit), the Esc handling through `KeyBinds.is_cancel`, an overridable `_modal_open() -> bool`, and `add_top_bar(title)`/`add_backdrop()`. Convert the 7 screens one by one. No scene files; stays code-built.
gain: roughly 40 to 60 lines removed per screen, one Esc rule.
risk: medium: Esc ordering is subtle (screens read Esc in `_input`, dropdowns in `_unhandled_input`). Convert one screen first, run the deck, card list and gem shop suites, then the rest.
tests: unit/ui/deck_builder_unsaved_test.gd, gem_shop_screen_test.gd, collection_feedback_1210b_test.gd, menu_feedback_batch4_test.gd, menus_feedback_2026_12_07_test.gd, menus_feedback_2026_12_07b_test.gd, menus_feedback_2026_12_11_test.gd, window_width_2026_12_18_test.gd; unit/campaign/campaign_map_screen_test.gd, campaign_map_batch_b_test.gd; integration/ui/menu_cog_main_menu_1211b_test.gd.
behaviour: none intended; any drift between the 7 copies that gets normalised is a CHANGES to flag after a diff of the 7 handlers.

### MENUS-05 Stage-fit maths and stage/dim construction repeated in 8 screens
type: duplication   status: n/a
where: `const STAGE := Vector2(1600, 1000)` and the line `var k := minf(size.x / STAGE.x, size.y / STAGE.y) if ... else 1.0` in `gem_purchase_overlay`, `gem_shop_screen`, `card_spin_screen`, `campaign_event_screen`, `campaign_map_screen`, `post_game_screen`, `customise_card_screen`, `campaign_intro_screen`; the "blur or table, Dim ColorRect, Stage Control" build in `gem_purchase_overlay`, `card_spin_screen`, `campaign_event_screen` (duplicate-window scan found 8-line identical runs). Radial/ellipse drawing helpers are written 7 times: `gem_shop_screen._radial/_ellipse`, `deck_mode_picker._radial/_ellipse`, `customise_card_screen._radial`, `post_game_screen._radial`, `post_game_screen.Wash.radial_texture`, `transform_graph_view._radial`, `coin_flip._radial`.
problem: `campaign_event_screen` already differs (it omits the `size.y > 0.0` guard, which can divide by zero on a zero-height first layout; the others guard).
change: one `StageLayout` helper in `src/ui/widgets/stage_layout.gd` with `STAGE`, `fit(size) -> float` and `make_stage(parent)`; one `Gilt.radial_texture(inner, outer, mid)` (the `coin_flip` one is the most general) and `Gilt.draw_radial(ci, rect, col)`.
gain: about 150 lines; fixes the guard difference in one place.
risk: low to medium; screenshot check of the gem shop, post-game and card spin.
tests: unit/ui/window_width_2026_12_18_test.gd, post_game_screen_test.gd, gem_shop_screen_test.gd, customise_card_screen_test.gd; unit/collection/card_spin_screen_test.gd; unit/campaign/campaign_map_screen_test.gd. Nothing tests the zero-height guard.
behaviour: none (the guard fix removes a possible zero scale on the first frame, which is invisible).

### MENUS-06 Dead functions, constants, signals and test-only code
type: dead   status: PROVEN
where: scripts `dead.py`, `dead2.py` (grep-proven, comments excluded; "test-only" counts as dead in the product).
problem and change (delete all; each is zero callers in `src` and `tests` unless marked test-only):
- Functions: `CampaignMapScreen.boss_at`, `CollectionUi.draw_cost_gem`, `CollectionUi.stat_line`, `DeckFacts.main_race`, `DeckInlineEdit.current_text`, `DeckListScreen.last_played`, `MasteryTrack.current_index`, `VariantPicker.focused_index`, `GiltBackdrop.set_image`, `GiltSelect.set_checked_id`, `GiltSideNav.set_active`, `CardListScreen.support_counts`, `UIStyle.display_controls`, `UIStyle.full_rect_margin`, `CardBrowser.box_icon`, `CardBrowser.set_search_width`, `ChoiceTile.set_title_size`, `PreviewFacts.set_usage_visible`, `SettingsForm.style_dropdown_button`, `StatsDialog.source_label`, `StatsDialog.sync_text`, `TextLink.set_lead`.
- Test-only (about 30): `DeckBuilder` accessors `can_add_shown`, `cards_to_counts`, `catalogue_sorted`, `curve_values`, `deck_widget`, `hover_preview`, `name_error`, `stats_button`, `type_values`, `visible_cell_count`; `MainMenu.best_of_text`; `SessionLauncher.open_host_lobby_enet` and `join_lobby_enet` (keep if the network specialist's tests need them); `CardBrowser.reset_filters`, `grid_inset`, `is_selected_cell`, `keyboard_focus`, `search_pending`. Tests should assert through the public screen state or a real accessor instead.
- Constants: `CampaignMapScreen.BOSS_LINE`, `ChosenReward.ADDS`, `Gilt.CRIMSON`, `MainMenu.CREDITS_LINE_GAP`, `CardBrowser.SEARCH_H`, `CardBrowser.SELECT_GLOW`, `HousePanel.BODY_BOTTOM`, `StatusTip.DETAIL_FONT_SIZE`, `StatusTip.DETAIL_W`, `UIStyle.BACKDROP_TILE`, `DEPTH_MODAL_GLOW`, `DEPTH_MODAL_GLOW_PX`, `STATUS_LINK_ON_LIGHT`, `ZONE_TINT`; test-only: `UIStyle.STATUS_SHORT`, `BASE_THEME`, `UiLayers.TRAY`.
- Signals never emitted or never connected: `SpoilsOffer.selection_changed` (never used), and emitted but with no listener: `CardFilterMenu.popup_toggled`, `GiltButton.hover_changed`, `GiltSideNav.item_pressed`, `LobbyListPanel.back_chosen` and `join_chosen` (network specialist's area: confirm with them), `MainMenu.delete_save_requested` (Main never connects it), `SplashScreens.page_started`, `CardBrowser.filters_changed` and `page_changed`, `DeckCardGrid.tile_exited`, `DeckInlineEdit.cancelled`.
- Small: `MainMenu._set_center(panel, _centred)` never reads `_centred`; `DeckBuilder.DeckCardTile extends DeckCardGrid.Tile: pass` (empty subclass), the static `matches` wrapper, a hard-coded `1000.0` frame height.
gain: about 400 lines and the removal of API surface that suggests behaviour that does not exist.
risk: low; do it in one commit per class; run full suite. Re-run the scripts after MENUS-02 since deleting classes frees more.
tests: unit/ui/card_browser_filters_test.gd, deck_builder_grid_test.gd, deck_list_screen_test.gd, decks_feedback_1207b_test.gd, m_batch_card_order_rules_test.gd (these are the test-only callers: rewrite them to assert through public state).
behaviour: none.

### MENUS-07 Main menu routes and Main entry points nothing produces
type: dead   status: PROVEN
where: `menu/main_menu.gd` `pick()` targets `"builder"`, `"cards"`, `"join_online"`, `"host_online"` (never produced in product; only dev shots call them), the signals `deck_builder_requested` and `card_list_requested`, and `Main._show_deck_builder` (which only calls `_show_decks`).
problem: a signal chain Main -> MainMenu that no click can reach. The host/join parts belong to the network specialist, so for those only note the pattern: dead routes in `pick`.
change: remove `"builder"` and `"cards"` routes, their two signals, the two connects in `Main`, and `_show_deck_builder`; point dev shots at `pick("decks")` or the real page. Leave `host_online`/`join_online` to the network specialist.
gain: about 60 lines and an easier `pick` to read.
risk: low; dev-shot scripts need the new route names; run the menu suites.
tests: unit/ui/main_menu_gilt_test.gd (the only test that names these routes).
behaviour: none.

### MENUS-08 Settings file read-modify-written by seven classes, each with its own test-path switch
type: duplication   status: n/a
where: `UIStyle.save_settings` / `SETTINGS_PATH`, `menu/customisation.gd` (`SETTINGS_PATH`, `TEST_PATH`, `settings_path()`, `_save_value`), `menu/session_options.gd` (`PREFS_PATH`, `TEST_PREFS_PATH`), `widgets/key_binds.gd` (`TEST_SETTINGS_PATH`), `ui/board/duel_controls.gd`, `ui/cursor/cursor_skin.gd`, `ui/game/game_log.gd` (own `TEST_SETTINGS_PATH`), `side_tabs.gd`; `player_profile.gd` and `music.gd` use their own files.
problem: each writes `ConfigFile.new(); cf.load(p); cf.set_value(...); cf.save(p)`, and each decides on its own whether a test run uses `user://ui_settings.cfg` (the owner's real file) or a test file, by comparing `DeckStore.PATH == DeckStore.TEST_PATH`. `SessionOptions.PREFS_PATH` is a `static var` initialised from the private `DeckStore._default_path()`. A new settings writer that forgets the check would write the owner's file from a test run. The classes also use different test files (`test_ui_customise.cfg`, `test_ui_settings.cfg`, `test_ui_keys.cfg`), so a test run leaves several files.
change: add `src/core/user_settings.gd` (`UserSettings.path()`, `get_value(section, key, default)`, `set_value(section, key, value)`) with the single test switch; replace the seven read-modify-write blocks. Keep each class's section and keys exactly, so no saved value moves.
gain: one place that guarantees tests never touch the owner's settings; about 100 lines.
risk: medium: touches saved settings. Do it with tests that load a copy of an old-format file and compare every value before and after; never run against the owner's file.
tests: unit/ui/key_binds_2026_12_18_test.gd, main_menu_settings_item_2026_12_14_test.gd, cursor_skin_l22_test.gd, menus_feedback_2026_12_11_test.gd; unit/audio/music_volume_scale_test.gd; unit/campaign/campaign_feedback_2026_12_14_test.gd; integration/ui/ui_j24_bot_deck_choice_test.gd. Add the old-format-file round-trip test named above.
behaviour: none (same file, same sections).

### MENUS-09 Tween restart idiom written about 58 times
type: practice   status: n/a
where: `if _tw != null and _tw.is_valid(): _tw.kill()` then `_tw = create_tween()` across the area; `UIStyle.restart_tween` exists and has only 3 uses here (26 in all of `src`); 156 `create_tween` calls and 208 `reduce_motion` checks.
problem: copies differ slightly (some forget `is_valid`, some skip kill when freed), which is how tween-lifetime bugs start. The `reduce_motion or not is_inside_tree()` guard before a fade is repeated beside them.
change: use `UIStyle.restart_tween(self, _tw)` at the 58 sites; add `UIStyle.fade(node, to, seconds) -> Tween` that applies Reduce Motion and the out-of-tree guard once. Mechanical.
gain: about 250 lines and one rule for lifetime.
risk: low; screenshot check of two screens; full suite.
tests: unit/ui/ui_restart_tween_test.gd covers the helper only, not the 58 call sites.
behaviour: none.

### MENUS-10 Dependencies point the wrong way (gilt and widgets reach up into screens)
type: structure   status: n/a
where: `gilt/gilt_top_bar.gd` uses `MenuCog` and `GemShopScreen`; `gilt/gilt_seat.gd` uses `DeckModePicker`; `gilt/player_profile.gd` uses `Customisation`; `widgets/card_browser.gd` uses `CardFilterMenu`, `CardOwnFoot`, `CardPips`, `CollectionUi`, `DevCardReset`, `OwnershipUi`, `DeckView`, `DeckCardGrid`; `widgets/stats_dialog.gd` uses `MenuLeaf`.
problem: a kit (`gilt/`, `widgets/`) that depends on the screens built from it cannot be changed or tested without them and hides cycles.
change: for the top bar, expose signals (`cog_pressed`, `gems_pressed`) that the screen connects, or take a `Callable` for the gem-shop opener. Move `CardBrowser` to `collection/` (it is a collection widget by what it uses) and `StatsDialog` to `menu/`. Moves only, no logic changes.
gain: `gilt/` becomes a leaf layer.
risk: medium: class_name moves are safe in Godot but `preload` paths and shots need a grep; full suite.
tests: integration/ui/menu_cog_main_menu_1211b_test.gd; unit/ui/gem_shop_screen_test.gd, collection_feedback_1210b_test.gd, economy_feedback_2026_12_14_test.gd; unit/campaign/campaign_map_screen_test.gd.
behaviour: none.

### MENUS-11 Private members reached across files
type: structure   status: n/a
where: `Gilt._label` called from 8+ files; `browser._cells` (`deck_builder` 2 places, `card_list_screen`); `_dialog._closing` read in `MainMenu.dialog_open` although `GiltModal.is_closing()` exists; `MainMenu._leaf`, `_fit_customisation`, `_nudge_pair`, `_run_stat` used by `MenuCog` and `CampaignEventScreen`; `PostGameScreen._radial` used by `GemShopScreen`; `SeriesResults._fit` by `SeriesScoreboard`; `ConfirmDialog._build` by the gem-short dialog; `bb._set_hover` in `card_spin_screen`; `_edit_btn._hover` in `deck_inline_edit`; `GiltSearch._refont` from `card_browser` and `deck_list_screen`; `FilterToggle._ease`; `MatchView._rules_text`; `StatusTip._tip._panel` through the static singleton; `DeckStore._default_path()` from `SessionOptions`.
change: rename each to a public name (`Gilt.label`, `CardBrowser.cell_nodes()`, `MenuLeaf` factory `MainMenu.leaf` -> `MenuLeaf.make`), replace `_dialog._closing` with `is_closing()`. Mechanical, with a rename-all in each file.
gain: tests and refactors can rely on a real API; `_`-prefixed means private again.
risk: low; full suite.
tests: unit/ui/card_browser_dec02_test.gd, card_browser_feedback_1206_test.gd, card_list_screen_test.gd, menu_feedback_batch4_test.gd, collection_feedback_1210b_test.gd, economy_feedback_2026_12_14_test.gd.
behaviour: none.

### MENUS-12 `Main._parse_cmdline` is 17 copy-pasted driver branches
type: structure   status: n/a
where: `main.gd` `_parse_cmdline` (77 lines), `_ready`, class layout.
problem: each `--xxx-shots=` branch repeats the same parse and spawn. `split("=")[1]` is mixed with `split("=", true, 1)[1]` (the first breaks on values containing `=`). "Scripted run" is decided three ways (`" ".join(args).contains("shots")`, `ends_with("shots")`, `contains("shots=")`), which can disagree for a new flag. `--dec02-perf=` does not set `PlayerProgress.persist = false`, so that driver could write the owner's progress (SUSPECTED: I did not run it, to avoid touching saves). Dev drivers are named by path inside product `main.gd`. Consts and vars are declared mid-file (`QUIT_TITLE`, `_quit_dialog`, `_splash`, `campaign`, the `CAMPAIGN_*` consts), and `_enter_guest_lobby` has a misplaced comment and indentation.
change: a table `DEV_DRIVERS: Dictionary` of flag -> script path, one `_flag_value(args, name)` helper (using the `split("=", true, 1)` form), one `is_scripted_run()`; move the table to `src/dev/dev_drivers.gd` so product `main.gd` names none. Move declarations to the top of the file and fix the comment.
gain: about 120 lines; one scripted-run rule; the persist question answered in one place.
risk: medium: command-line behaviour is not covered by unit tests. Run each driver once headless after the change.
tests: unit/ui/splash_screens_test.gd (SplashScreens.wanted only) and integration/ui/splash_boot_test.gd. Nothing covers _parse_cmdline or the drivers.
behaviour: none for players.

### MENUS-13 CardBrowser: multi-job file with a MenuButton used as a data model
type: structure   status: n/a
where: `widgets/card_browser.gd` (1844 lines), `CardBrowser.MultiFilter extends MenuButton`.
problem: one file holds matching and sorting (static `matches`, `_defs`), UI construction, keyboard handling, scrolling, pagination and ownership sync. `MultiFilter` creates 4 to 5 hidden `MenuButton` nodes with `PopupMenu`s per browser only as filter models; its popup, `_on_index`, `button_index`, `style_menu_button` and `box_icon` are used only by tests. `clear_filters` and `reset_filters` are near duplicates. SUSPECTED, low: `_ready` connects `CardCollection.events().changed` and `_exit_tree` disconnects; a browser that is re-parented fires `_exit_tree` and is not reconnected (nothing re-parents it today, so no trigger yet).
change: (a) turn `MultiFilter` into a `RefCounted` filter model (`src/ui/widgets/multi_filter.gd`); (b) move the data logic to `src/ui/collection/card_query.gd` (static `matches`, sort, `_defs`) with the unit tests following it; (c) merge `clear_filters` and `reset_filters`; (d) reconnect in `_enter_tree` or connect in `_enter_tree` and disconnect in `_exit_tree`. Do not split the file by line count beyond (a) and (b).
gain: about 5 fewer nodes per browser, and the query rules can be tested without building UI.
risk: medium: the browser is used by the deck builder and card list; run those suites and shots.
tests: unit/ui/card_browser_dec02_test.gd, card_browser_feedback_1206_test.gd, card_browser_filters_test.gd, card_list_screen_test.gd, deck_builder_grid_test.gd, collection_feedback_1210b_test.gd (14 suites touch CardBrowser).
behaviour: none.

### MENUS-14 Five scroll containers, two scrollbar themes, per-frame work when idle
type: duplication   status: n/a
where: `widgets/smooth_scroll.gd` (7 uses), `widgets/scroll_area.gd` (4), raw `ScrollContainer.new` in `lobby_list_panel` (network specialist), the main-menu tutorial list and `pile_browser`; scrollbar themes in `CollectionUi.scroll_theme`, `DeckSelectView.gilt_scrollbar`, `Ornate.scroll_theme` and `GiltTheme`.
problem: `SmoothScroll._process` and `ScrollArea._process` run every frame even when idle (10 and 12 lines each); `Ornate.scroll_theme()` builds a new `Theme` per `SmoothScroll` instance. Each scroller has its own wheel feel.
change: one `ScrollArea` (the smoother of the two) with `set_process(false)` while the target equals the position; route all theme building through the `GiltTheme` scrollbar; replace the 3 raw containers and the two theme helpers.
gain: one scroll feel and no idle per-frame cost; about 150 lines.
risk: medium: scroll feel is not testable; check the card list, history and deck list by hand with a screenshot.
tests: none: no test mentions SmoothScroll or ScrollArea (grep of tests/).
behaviour: CHANGES: scroll speed and scrollbar look become the same everywhere (small difference where `SmoothScroll` areas were used).

### MENUS-15 Toasts, pops, shakes and fade-closes written many times
type: duplication   status: n/a
where: toasts built three ways (`DeckBuilder._say` panel, `DeckUndoToast`, `MasteryNotice`); `DeckBuilder._pop` and `_shake` against `OwnershipUi.shake` and `CardBrowser._pulse`; ghost eviction loop (`MAX_GHOSTS`) in `DeckBuilder._fly` and `_leave`; the close-with-fade (`reduce_motion or not is_inside_tree()` then free, else tween alpha then free) in `GiltDropdown.close`, `MenuCog.SectionHost.close` and `swap`, `GiltModal.close`, `ConfirmDialog`.
problem: copies differ, and one of them has the MENUS-01 bug. `DeckUndoToast` is the only one that is correct under Reduce Motion.
change: add `src/ui/widgets/toast.gd` (a `Toast` that shows text for a hold time and hides itself under any motion setting), `UIStyle.pop/shake/pulse(node)`, and `UIStyle.fade_free(node, seconds)`; use them in the four places. `_fly`/`_leave` share one `_evict_ghosts()`.
gain: about 200 lines; fixes MENUS-01 in the shared path.
risk: medium; visual check of the deck builder moves and the toast.
tests: unit/ui/mastery_notice_test.gd, unit/ui/deck_builder_grid_test.gd, unit/ui/collection_feedback_1210b_test.gd.
behaviour: none intended; if the `_pop`/`_shake` constants differ between copies, taking one is a small CHANGES (check first).

### MENUS-16 Colour and size literals repeated instead of tokens
type: duplication   status: n/a
where: 538 `Color("hex")` literals in 65 files and 426 numeric `Color(...)` literals. About 65 hex literals equal an existing token (`f3dda4` is `Gilt.GOLD_L` 10 times, `0d0b0a` is `Gilt.BG` 8 times, `e8564a` is `Gilt.BAD` 7 times); `Color(0,0,0,0.6)` 22 times, `Color(0.043,0.035,0.031,0.7)` 10 times (equals `Gilt.INK_SOFT`). Panel and row sizes such as the `ConfirmDialog` height (a hard-coded sum of magic numbers) and the `1000.0` frame height in `DeckBuilder`.
change: replace the literals equal to a token with that token (script it: exact match only). Add tokens `Gilt.SHADE_60` and `Gilt.SHADE_70` for the two repeats. Leave one-off art colours alone. Replace the `ConfirmDialog` height sum by a computed `get_combined_minimum_size()`.
gain: about 100 literals removed; palette changes in one place.
risk: low (exact-match only); screenshot spot check.
tests: none (no test pins a colour); tests/visual/screen_baseline.gd screenshots are the check.
behaviour: none (identical values).

### MENUS-17 Dated owner-feedback history in comments
type: patch   status: n/a
where: 732 comments in the area contain "owner" and 722 carry dates (for example "(owner, 9 Dec 2026 ...)"), worst in `main_menu.gd`, `card_browser.gd`, `deck_builder.gd`, `session_launcher.gd`, `menu_cog.gd`.
problem: the brief says history belongs in `design/`; here it sits between code lines, and many of the comments narrate a past state ("it was Decks > Statistics"). Some are useful rationale (for example the `clear()` comment in `SessionLauncher` about closing the net session at once), and those should stay.
change: for each file, keep the one-line reason ("why it is this way") and move the owner quote and date to `design/` or the change log; do it only when touching a file for another item, not as a sweep. `MenuCog.build_section` and `SessionLauncher` are the densest.
gain: shorter functions to read; no loss of the reasons.
risk: low.
tests: n/a (comments only).
behaviour: none.

### MENUS-18 Lobby state is an untyped dictionary shared by three files
type: practice   status: n/a
where: `NetSession.lobby_state()` builds a dictionary of about 25 string keys (for example `role`, `in_lobby`, `best_of`, `deck_mode`, `host_name`, `guest_ready`, `can_start`, `closed`, `spectator`, `resume`, `scores`); `MainMenu.lobby_state` and `set_lobby` read it (for example 6 reads of `state.get("spectator"`, 5 of `guest_joined`); `SessionLauncher.lobby_changed` forwards it. `set_lobby` is about 50 lines and repeats `PlayerProfile.seat_avatar(...)` three times. General pattern only, as the network specialist owns this area.
problem: a misspelt key returns the default silently (the `.get(key, default)` form), and the two sides can drift.
change: a `LobbyState extends RefCounted` class with typed fields and a `static func from_dict`, produced by `NetSession` and read by the menu. Tell the network specialist.
gain: compile-time checks for about 25 keys.
risk: medium (the network specialist is changing these screens); sequence after their work.
tests: integration/net/net_lobby_test.gd, net_lobby_launcher_test.gd, net_resume_lobby_test.gd, net_try_again_lobby_2026_12_14_test.gd; unit/ui/main_menu_gilt_test.gd.
behaviour: none.

### MENUS-19 Gem and history counters polled every frame
type: practice   status: n/a
where: `GemBank.revision` compared in `_process` by `gilt_top_bar.gd` (`GemCount`), `widgets/card_browser.gd`, `collection/customise_card_screen.gd`; `RunHistory.revision` in `menu/history_screen.gd` (`_process`, 16 lines).
problem: four per-frame polls of a static int. Cheap, but it forces `_process` on screens that otherwise would be idle (see also MENUS-14) and the revision int is written in `core/tutorial_reward.gd` by hand (`GemBank.revision += 1`), which is how a missed bump goes unnoticed.
change: add `signal changed` to `GemBank` and `RunHistory` (emitted where `revision += 1` is today, including `TutorialReward`); the four users connect on `_ready` and disconnect on `_exit_tree`. Keep `revision` for `CloudProfile`.
gain: no per-frame polling for these four; clearer ownership.
risk: low to medium; `GemBank` is core (outside this area), so coordinate; unit test the signal.
tests: unit/progress/gem_bank_test.gd, gem_shop_test.gd; unit/tutorial/tutorial_reward_test.gd. No UI test covers the poll itself.
behaviour: none.

### MENUS-20 Child-to-parent calls by `has_method` on the current scene
type: structure   status: n/a
where: `menu/menu_cog.gd` `quit_to_desktop` and `return_to_menu` (`get_tree().current_scene.has_method("quit_to_desktop")`, `has_method("return_to_menu")`), `_guarded` (walks ancestors for `guard_quit`), `MainMenu.pick("quit")`.
problem: the contract between the cog and Main is a method name in a string; a rename compiles and silently falls back to `get_tree().quit()`, which would skip the live-series forfeit and the campaign gem bank described in the comment.
change: give `MenuCog` signals `quit_requested` and `menu_requested`, connected by `GiltTopBar`/screens up to `Main`; keep `quit_action` and `menu_action` test hooks or drop them in favour of the signals. `guard_quit` becomes a `Callable` the screen registers (`MenuCog.guard = ...`).
gain: renames are caught by the compiler; the test hooks become the normal path.
risk: medium; quit and return-to-menu from the deck builder and a live series need checking.
tests: integration/ui/menu_cog_main_menu_1211b_test.gd, series_end_2026_12_14_test.gd, ui_ingame_modals_2026_12_09_test.gd; unit/ui/main_menu_settings_item_2026_12_14_test.gd, key_binds_2026_12_18_test.gd.
behaviour: none.

### MENUS-21 Near-identical row builders and settings blocks
type: duplication   status: n/a
where: `menu/saved_series_list.gd` `_row` and `_campaign_row` (11 identical 5-line windows: margin, HBox, info VBox, delete button), `widgets/settings_form.gd` lines 270-300 (8 identical windows), `collection/deck_undo_toast.gd` against `collection/dev_card_reset.gd` (identical 5-line blocks), `gilt_seat.gd` against `gilt_top_bar.gd`, `gilt_icon_button.gd` against `gilt_round_button.gd`, `series_scoreboard.gd` against `series_results.gd`.
change: extract `_row_shell(name) -> {tile, info, row}` in `saved_series_list.gd`, a `_toggle_row(...)` in `settings_form.gd`, and share the toast panel build with MENUS-15; for the Gilt button pairs, make the round button a mode of the icon button only if the two diverge by less than 20 lines (check first).
gain: about 120 lines.
risk: low; unit tests of the lists and settings form.
tests: unit/ui/main_menu_gilt_test.gd, menu_saved_games_1210b_test.gd, menu_feedback_batch4_test.gd, key_binds_2026_12_18_test.gd, collection_feedback_1210b_test.gd, deck_builder_grid_test.gd.
behaviour: none.

### MENUS-22 Small SUSPECTED lifetime edge: settings saved before loaded
type: bug   status: SUSPECTED
where: `ui_style.gd` `save_settings()` and `load_settings()`.
problem: calling `save_settings()` before `load_settings()` would write the defaults over the player's file. I found no trigger in the product, because `make_theme` loads first and every product path goes through it; a dev driver or a test that sets a UIStyle value first could do it. Related and PROVEN safe: `GiltModal.close()` called out of the tree (tested headless: no error, flag set) and awaits after the node is freed (see "Looked at and fine").
change: `save_settings` calls `load_settings()` first when a `_loaded` flag is false.
gain: removes a way to lose the owner's settings.
risk: low; one unit test.
tests: unit/audio/music_volume_scale_test.gd, unit/ui/key_binds_2026_12_18_test.gd, sfx_test.gd, card_unlock_anim_test.gd (they exercise save_settings; none calls it before load).
behaviour: none.

### MENUS-23 `MainMenu` and `Main` carry patches layered on patches
type: patch   status: n/a
where: `main_menu.gd` (1856 lines; page building in `_leaf_panel` 103 lines, `_set_center`, `credits_view`, `_leaf`/`_fit_customisation`/`_nudge_pair`/`_run_stat` used from other files), `main.gd` `invite_when_hosted` (a static polling loop), `_go` and `_go_when_free` (guard against the fader being busy).
problem: the pages are built by long functions that were each extended by owner rounds; `_fit_customisation` and `_nudge_pair` exist to fix layout after the fact (measured after layout). `invite_when_hosted` polls a static state with a timer.
change: split `main_menu.gd` by page: `menu/pages/` with one class per page (front, play, credits, profile chooser) that builds itself, leaving `MainMenu` as the page switch and the lobby host. Replace `invite_when_hosted` polling by connecting to the `lobby_changed` signal.
gain: `main_menu.gd` drops below 900 lines; page changes stop touching the router.
risk: high for the host/join parts (network specialist is changing them: do last); medium otherwise; run every menu shot.
tests: integration/ui/menu_cog_main_menu_1211b_test.gd, ui_history_screen_test.gd; unit/ui/main_menu_gilt_test.gd, main_menu_background_steady_test.gd; integration/campaign/campaign_main_flow_test.gd; integration/net/net_g6_second_series_test.gd.
behaviour: none.

### MENUS-24 85 functions over 40 lines
type: practice   status: n/a
where: top ones: `DeckBuilder._build_deck` 117, `MainMenu._leaf_panel` 103, `CampaignEventScreen._ready` 100, `GiltTheme.apply` 98, `PileBrowser._build` 95, `CardSpinScreen._build_result` 94, `Main._parse_cmdline` 77.
problem: over the house limit; most are straight-line UI building, so the harm is moderate. `GiltTheme.apply` is a flat table and fine as data.
change: only split where it also removes a copy (the `_ready` of `CampaignEventScreen` and `CardSpinScreen._build_result` share the stage/panel code of MENUS-05; `Main._parse_cmdline` is MENUS-12). Do not split the rest only for length.
gain: tied to the items above.
risk: low.
tests: n/a (split together with items 05 and 12).
behaviour: none.

## Second pass (screens and lifetimes)

Method: the large animated screens were read at their lifecycle code (open, skip, close, free, input handlers, every `create_tween`, timer, await and static member), and a headless fuzz script on the frozen copy opened each of 9 screens (`CardSpinScreen`, `PostGameScreen`, `CustomiseCardScreen`, `DeckListScreen`, `DeckBuilder`, `HistoryScreen`, `GemShopScreen`, `CardListScreen`, `SplashScreens`), poked them twice with skip, close, claim or back after 0, 0.1, 0.4 and 1.2 s, and freed them mid-animation, with Reduce Motion off and on (360 runs). It produced no script error, so freeing a screen mid-animation is safe in all nine. The bugs below are not crashes: they are values and positions left wrong by a tween that keeps running after the screen "finished". Four are PROVEN with a headless script. The per-file ledger at the end says exactly what was read in full and what was not; most of the 160 files were not read line by line.

### MENUS-25 Post-game gem count falls back after a click under Reduce Motion
type: bug   status: PROVEN
where: `series/post_game_screen.gd` `claim()` (about line 643), `skip()` (line 772), `_count_to` (line 684).
problem: under Reduce Motion `claim()` runs a 0.6 s `tween_method(_count_to, ...)` and does not keep it. A click or Enter during that count calls `skip()`, which sets `shown_total = _to_total` and starts the finish, but the count tween keeps running and writes `shown_total = _from_total + n` (a smaller number) and `_set_left` again. Headless proof (Reduce Motion on, a banked 40-gem payout, skip 0.1 s after Claim): right after skip `shown_total=98399` (final); 0.15 s later `shown_total=98376`. The gem count shown in the top pill drops back and counts up again while the screen is already leaving. The bank itself is right (the gems are added in `_commit`).
change: keep the tween in `_count_tw` and `kill()` it in `skip()` before the final values are set.
gain: removes a visible jump in the screen that closes every series.
risk: low.
tests: unit/ui/post_game_screen_test.gd (`test_reduce_motion_counts_up_without_flying` covers the count, not a skip during it); add a skip-during-count case.
behaviour: none for the default; for Reduce Motion users the count no longer flickers (plain bug fix).

### MENUS-26 Gem purchase screen: the count jumps back when it is closed early
type: bug   status: PROVEN
where: `menu/gem_purchase_overlay.gd` `_intro()` (about line 266), `close()` (line 304), `_set_count` (line 290).
problem: `_intro` runs the count as an untracked tween (`ct`, 0.25 s delay, 0.95 s long). The screen may be closed after `GUARD_S` = 0.35 s, so a click or Enter during the count calls `close()`, which sets the count to 1.0 and starts a 0.3 s fade, while `ct` goes on writing partial values. Headless proof (closed 0.5 s after opening, 1000 gems bought): `shown=597` before close, `1000` right after, `751` and balance `5751` (final 6000) 0.1 s later, while the screen fades out. The player sees the amount and balance fall and climb again during the fade.
change: store the count tween (`_count_tw`) and `kill()` it in `close()`; same for the tweens of `_intro` (see MENUS-30).
gain: removes a flicker on every early close of the shop's success screen.
risk: low.
tests: unit/ui/gem_shop_screen_test.gd and unit/progress/gem_shop_test.gd open the overlay; neither closes it mid-count.
behaviour: none (plain bug fix).

### MENUS-27 A double click on a locked border chip moves it sideways
type: bug   status: PROVEN
where: `collection/customise_parts.gd` `BorderChip.wiggle()` (about line 681); chips are placed by hand in `customise_card_screen.gd` `_build_borders` (lines 295-304), not by a container.
problem: `wiggle()` takes `x0 := position.x` at call time and tweens `x0 + dx`. A second click while the first wiggle is mid-swing takes the displaced x as its rest position and ends there, and nothing re-lays the chip out. Headless proof: chip at x=100, `wiggle()` twice 0.07 s apart, after 0.6 s `x=99.316` (a single wiggle returns exactly to 300.0 in the same test). The shift is up to the swing (4 px) and lasts until the screen is rebuilt. `VariantTile.wiggle` is not affected (it tweens absolute values on its `holder`).
change: keep the rest x in `_rest_x` (set once in `_ready` or on the first call) and kill the previous wiggle tween (`_wig_tw`) before starting a new one, or tween absolute values as `VariantTile` does.
gain: chips stay aligned; one of the copies of the "restart or kill the tween" idiom (MENUS-09) fixed.
risk: low.
tests: unit/ui/customise_card_screen_test.gd (BorderChip is used there; no double wiggle case).
behaviour: none (plain bug fix).

### MENUS-28 Campaign map: a repeated warning hides early
type: bug   status: PROVEN
where: `campaign/campaign_map_screen.gd` `show_toast` (line 1136, timer at about line 1178), `PEEK_TOAST` / `_on_room_pressed`.
problem: the map has one toast label. Each call starts its own `TOAST_S` (2.4 s) timer that hides the label when `t.text == text`. Click a blocked room twice (the "Finish picking your rewards first!" warning, shown while the rewards page is being viewed from the map): the first timer sees the same text and hides the second warning early. Headless proof: first toast at 0 s, second at 1.5 s, at 2.5 s (1.0 s after the second) `toast.visible=false`; it should stay for 2.4 s.
change: keep a generation counter (`_toast_gen += 1` in `show_toast`; the timer hides only when its generation is still current), or store the `SceneTreeTimer` and ignore stale ones; fold into the shared `Toast` of MENUS-15.
gain: the warning behaves the same on every click.
risk: low.
tests: unit/campaign/campaign_map_screen_test.gd and campaign_map_batch_b_test.gd use the toast (none repeats it within `TOAST_S`).
behaviour: none (plain bug fix; a repeated warning stays its full time).

### MENUS-29 `DeckListScreen._focus_next` stays set when the builder was not opened from the deck list
type: bug   status: SUSPECTED
where: `deck_builder.gd` `_return_after_save` (line 1378) calls `DeckListScreen.focus_on_open(_loaded_name)`, which sets the static `DeckListScreen._focus_next` (line 45, consumed at line 141 in `_ready`). `game/lobby_deck_builder.gd` also builds a `DeckBuilder` (the lobby deck choice) and its `_on_closed` hands the name on; nothing opens a deck list afterwards.
problem: trigger: in a lobby choose "Custom", build a deck and press Save deck. The static keeps the saved name. The next time the player opens Decks, that deck is selected, scrolled to and pulsed once, whatever tab or deck they came for (`focus_deck` returns false only if the deck was deleted). Not run (it needs a lobby session); the code path is grep-proven.
change: `_return_after_save` passes the target through its `closed` signal (a `saved_name` argument or `DeckBuilder.focus_after_close`), and `Main._show_decks` hands it to the new `DeckListScreen` (a `focus_next` constructor argument); remove the static.
gain: no hidden static state between screens; the lobby flow no longer leaks into the deck list.
risk: low to medium (`closed` is connected in `main.gd` line 424 and in `lobby_deck_builder.gd`).
tests: unit/ui/deck_list_screen_test.gd, decks_feedback_1207b_test.gd (focus on open), deck_builder_unsaved_test.gd.
behaviour: none intended; the stale pulse after a lobby save disappears (a CHANGES only for that case).

### MENUS-30 Screen intros and counters use untracked tweens; only one screen has a registry
type: practice   status: n/a
where: `post_game_screen.gd` `_intro` (5 tween groups), `gem_purchase_overlay.gd` `_intro` (6), `gem_shop_screen.gd` `_intro`, `customise_card_screen.gd` `_intro` and `_frame_flash`, `rest_site_view.gd` (10 `create_tween` calls); `card_spin_screen.gd` is the only one with a `_tw()` / `_kill_tweens()` registry (lines 1082-1104). Hand-written count-ups: `PostGameScreen._count_to`, `GemPurchaseOverlay._set_count`, `RestSiteView._count` (line 238).
problem: this is the root cause of MENUS-25 and MENUS-26: a screen that can be skipped or closed early cannot stop what it started. `CardSpinScreen._kill_tweens` also resets alpha and scale of four named controls, which is a second place that must know every animated control.
change: put `_tw()` (create and register) and `_kill_tweens()` (kill only) in the `ScreenPage` base of MENUS-04 (or `UIStyle.owned_tween(owner, list)`), and add `UIStyle.count_to(label_or_callable, from, to, seconds) -> Tween` for the three count-ups. Convert the screens that can be skipped first: `PostGameScreen`, `GemPurchaseOverlay`, `CustomiseCardScreen`.
gain: one rule for "stop what I started"; the two PROVEN count bugs cannot come back.
risk: medium: `_kill_tweens` must not jump values that should stay. Convert one screen at a time and keep the skip tests.
tests: unit/collection/card_spin_screen_test.gd (the existing registry), unit/ui/post_game_screen_test.gd, gem_shop_screen_test.gd, customise_card_screen_test.gd.
behaviour: none.

### MENUS-31 Animations that redraw every frame after they have finished
type: practice   status: n/a
where: `collection/card_spin_fx.gd` `TitleLetters._ready` sets `set_process(true)` for good and `_process` (line 454) updates two shader parameters and redraws two controls every frame, also under Reduce Motion and after the letters settled; `ResultFx._process` (line 608) advances `t` and calls `queue_redraw()` each frame for as long as the result is shown (a full-stage canvas with 36 particles) once started unreduced; `CustomiseCardScreen._process` (line 960) calls `pedestal.queue_redraw()` every frame (the breathing glow, a 6-ring radial and two shadows); `MapRoom._process` for every reachable room (it runs while a room can be entered); `CardSpinFx.Ribbon` already stops when it is not rainbow and is the pattern to copy.
problem: a result screen can sit open indefinitely (the player reads the card), and each of these keeps the GPU and the draw-command cache busy for an unchanging picture. I did not measure frame time (no windowed run), so the cost is unquantified; the waste is certain, the size is not.
change: `set_process(false)` when settled (`TitleLetters.settled()` already exists; `ResultFx` once `t` passes its last phase) and under Reduce Motion for the breathing pedestal; the idle shimmer of `TitleLetters` is intended, so keep it only while visible (`visibility_changed`).
gain: removes idle redraws on the screens a player lingers on; likely small but free.
risk: low; screenshot check that nothing freezes before its last frame.
tests: unit/collection/card_spin_screen_test.gd (drives `advance` by hand, so it does not depend on `_process`), unit/ui/customise_card_screen_test.gd.
behaviour: none intended; a continuing shimmer that stops by mistake is the only risk and shows in a screenshot.

### MENUS-32 Spin Again: one phase value means "holding input" and "leaving"
type: bug   status: SUSPECTED
where: `collection/card_spin_screen.gd` `_on_spin_again` (line 665), `close()` (line 698), `_input` (line 792).
problem: after the spin is paid, `_on_spin_again` sets `phase = Phase.CLOSING` for the 0.2 s fade to the next spin ("holds input"), and `close()` returns early on that same value. Trigger: press Spin Again and Done (or Esc) within 0.2 s: the Done press is swallowed with no feedback, because `close()` believes it is already closing, and the player has spun again against their intent. The reduced-motion path skips the fade and goes straight back to `RESULT`, so there two quick clicks buy two spins and under full motion they buy one: the two modes disagree. Not run headless (needs the gem bank in a state that can pay).
change: add `Phase.HOLD` for the fade between spins; `close()` and `_input` treat only `CLOSING` as leaving.
gain: Done and Esc always work; the two motion modes agree.
risk: low.
tests: unit/collection/card_spin_screen_test.gd (phases are asserted there; check its CLOSING expectations).
behaviour: CHANGES (small): a Done press inside the 0.2 s window now closes instead of being ignored.

### MENUS-33 Hover-ease and "kill, then tween" blocks repeated in the customise widgets
type: duplication   status: n/a
where: `collection/customise_parts.gd` `VariantTile._hover` (line 285), `PriceButton._ease` (450), `PriceButton.set_price` (423), `ArtToggle.select` (541), `BorderChip._ease` (665): each is `if _tw != null and _tw.is_valid(): _tw.kill()`, `_tw = create_tween()`, `tween_method(func(k): x = k; queue_redraw(), x, target, UIStyle.motion(...))`.
change: `UIStyle.ease_to(owner, tween_ref_name, ...)` or a small `Eased` helper (`Eased.new(owner, getter, setter)`), then use it in the five widgets. This is the concrete form of MENUS-09 for these classes.
gain: about 60 lines and no per-widget lifetime variations (MENUS-27 is such a variation).
risk: low.
tests: unit/ui/customise_card_screen_test.gd.
behaviour: none.

---

## Looked at and fine

- `await get_tree().create_timer(...).timeout` followed by member access on a node that was freed meanwhile: tested headless on 4.7.2. The coroutine does not resume, and no error is raised. The awaits in `DeckBuilder._on_hover` and the fader code are safe.
- `GiltModal.close()` called when the node is not in the tree: tested headless, no error, the closing flag is set. The `reduce_motion or not is_inside_tree()` guard is present in `GiltDropdown.close`, `SectionHost.close` and `swap`.
- Host LAN and Join LAN panels, `SessionLauncher.start_lan_*`: unreachable on purpose (owner memory: LAN kept but unreachable); not dead.
- `Main` property aliases (`screen`, `local_host`, `net`, `opts`) are kept for dev drivers and tests; `_go_when_free` correctly handles the fader's busy swallow; `Main._go` plus `ScreenFader` is a sound pattern.
- `SessionLauncher`: small, clear, `clear(keep_net)` closes the net session before freeing, `_watch_lobby` guards against double connection with a meta key.
- Typing: every function has a return type, no untyped member variables; public API doc comments are almost complete (45 of 1126 missing).
- `Gilt` and `GiltTheme` are good token systems; the problem is the older `UIStyle` set beside them (MENUS-03), not the new one.
- `ScreenFader` duplicating its `*_REDUCED` and `QUICK_*` constants as a table is minor and left alone.
- Not reviewed in detail: host/join pages of `main_menu.gd`, `friends_panel.gd`, `lobby_list_panel.gd` (network specialist; only MENUS-18 and the dead-signal note apply). `campaign_map_screen.gd`, `post_game_screen.gd`, `card_spin_screen.gd` and `customise_card_screen.gd` were measured by script and skimmed, not read in full, so bugs inside their animation code may remain.
- Second pass: nine screens (`CardSpinScreen`, `PostGameScreen`, `CustomiseCardScreen`, `DeckListScreen`, `DeckBuilder`, `HistoryScreen`, `GemShopScreen`, `CardListScreen`, `SplashScreens`) opened, poked twice (skip, close, claim, back) at 0, 0.1, 0.4 and 1.2 s and freed mid-animation, with Reduce Motion off and on (360 runs, headless, frozen copy): no script error.
- Statics that hold nodes are cleaned up where I read them: `CardInspector._stack` (`_exit_tree`, lines 355-383), `MasteryNotice._active` (`_exit_tree`), `KeyCap.listening` (guarded with `is_instance_valid`, stops on hide). `EnterKey._node`, `TooltipGuard._guard` and `StatusTip._tip` were only grepped for their guards.
- `CardSpinScreen` tween registry (`_tw`, `_kill_tweens`) and its phase machine: skip during every phase, close and double Spin Again under full motion behave (see MENUS-32 for the one gap).
- `SplashScreens`: the clock-driven design (`advance(dt)`), the skip guard (`done or revealing or _out_t >= 0`) and the reveal are sound; a double click skips both splashes by design.
- `GemShopScreen.buy`: guarded by `overlay_open()` and `_leaving`; no double purchase on a double click.
- `CampaignMapScreen` `MapRoom.burn` and `flip`: the `await create_timer(BURN_DELAY)` is followed by `is_inside_tree()`; the tweens live on the room and die with it. `play_crackle` ends its voice with its own tween and guards `is_instance_valid(v)`.
- `DeckListScreen._reveal_and_pulse`: `await process_frame` followed by `is_instance_valid(t)`; fine.

---

## Files: read in full / partly read / not read

Legend: FULL = every line read. PART = only the ranges named. NOT READ = never opened line by line; it appears in this review only through the scripts (dead-symbol scan, function-length scan, 8-line duplicate windows, dependency matrix, colour-literal counts, typing counts) and greps. A bug in a NOT READ or PART file is not excluded by this review. 160 files, 24 FULL, 25 PART, 111 NOT READ.

- `campaign/campaign_event_screen.gd` (190 lines): not read
- `campaign/campaign_intro_screen.gd` (575 lines): partly read: lines 195-300
- `campaign/campaign_map_screen.gd` (1825 lines): partly read: lines 250-300, 800-1200, 1295-1400 (the art, HUD, drawing classes and encounter preview not read)
- `campaign/map_layout.gd` (137 lines): not read
- `campaign/rest_site_view.gd` (801 lines): partly read: lines 225-262
- `collection/art_viewer.gd` (99 lines): not read
- `collection/buy_card_dialog.gd` (122 lines): not read
- `collection/card_filter_menu.gd` (783 lines): not read
- `collection/card_info.gd` (304 lines): not read
- `collection/card_own_foot.gd` (77 lines): not read
- `collection/card_pips.gd` (171 lines): not read
- `collection/card_spin_fx.gd` (736 lines): partly read: lines 170-200, 440-466, 523-545, 583-620
- `collection/card_spin_screen.gd` (1104 lines): partly read: lines 340-530, 610-725, 775-808, 1078-1104 (`_build*` and drawing not read)
- `collection/card_stat_box.gd` (126 lines): not read
- `collection/collection_ui.gd` (360 lines): partly read: scroll theme and frame lines only (first pass)
- `collection/customise_card_screen.gd` (1053 lines): partly read: lines 120-160, 266-304, 722-740, 778-1053 (panels, tiles, mastery build not read)
- `collection/customise_parts.gd` (891 lines): partly read: lines 283-352, 420-456, 538-552, 640-700, 815-862
- `collection/deck_composition_charts.gd` (335 lines): not read
- `collection/deck_description.gd` (135 lines): not read
- `collection/deck_facts.gd` (243 lines): not read
- `collection/deck_inline_edit.gd` (372 lines): not read
- `collection/deck_list_screen.gd` (935 lines): partly read: lines 100-210, 330-560 (DeckPanel and the tile classes not read)
- `collection/deck_list_tile.gd` (320 lines): not read
- `collection/deck_undo_toast.gd` (200 lines): partly read: back/Esc and toast lines only (first pass)
- `collection/dev_card_reset.gd` (211 lines): not read
- `collection/gem_short_dialog.gd` (90 lines): not read
- `collection/mastery_notice.gd` (255 lines): partly read: lines 25-200
- `collection/mastery_track.gd` (265 lines): not read
- `collection/missing_strip.gd` (103 lines): not read
- `collection/ownership_ui.gd` (717 lines): not read
- `collection/variant_picker.gd` (240 lines): not read
- `deck_builder.gd` (1502 lines): read in full
- `gilt/gilt.gd` (280 lines): read in full
- `gilt/gilt_avatar.gd` (49 lines): not read
- `gilt/gilt_backdrop.gd` (114 lines): not read
- `gilt/gilt_banner.gd` (329 lines): not read
- `gilt/gilt_button.gd` (339 lines): read in full
- `gilt/gilt_check.gd` (51 lines): not read
- `gilt/gilt_chips.gd` (34 lines): not read
- `gilt/gilt_diamond.gd` (25 lines): not read
- `gilt/gilt_draw.gd` (162 lines): not read
- `gilt/gilt_dropdown.gd` (282 lines): partly read: lines 1-120
- `gilt/gilt_field.gd` (49 lines): not read
- `gilt/gilt_icon_button.gd` (109 lines): not read
- `gilt/gilt_logo.gd` (93 lines): not read
- `gilt/gilt_medallion.gd` (38 lines): not read
- `gilt/gilt_modal.gd` (239 lines): read in full
- `gilt/gilt_nav_item.gd` (123 lines): not read
- `gilt/gilt_panel.gd` (104 lines): read in full
- `gilt/gilt_pips.gd` (45 lines): not read
- `gilt/gilt_popup.gd` (58 lines): read in full
- `gilt/gilt_ribbon_header.gd` (69 lines): not read
- `gilt/gilt_round_button.gd` (37 lines): not read
- `gilt/gilt_rule.gd` (30 lines): not read
- `gilt/gilt_rules_block.gd` (85 lines): not read
- `gilt/gilt_search.gd` (45 lines): not read
- `gilt/gilt_seat.gd` (227 lines): not read
- `gilt/gilt_section.gd` (21 lines): not read
- `gilt/gilt_segments.gd` (50 lines): not read
- `gilt/gilt_select.gd` (152 lines): partly read: lines 1-70
- `gilt/gilt_side_nav.gd` (63 lines): not read
- `gilt/gilt_slider.gd` (66 lines): not read
- `gilt/gilt_stat_box.gd` (61 lines): not read
- `gilt/gilt_tab.gd` (39 lines): not read
- `gilt/gilt_tag.gd` (77 lines): not read
- `gilt/gilt_tagline.gd` (72 lines): not read
- `gilt/gilt_theme.gd` (128 lines): read in full
- `gilt/gilt_toggle_chip.gd` (38 lines): not read
- `gilt/gilt_top_bar.gd` (309 lines): read in full
- `gilt/player_profile.gd` (228 lines): partly read: grep hits
- `inspect/card_inspector.gd` (614 lines): partly read: grep hits (stack handling, lines 33-146 and 355-383)
- `inspect/pile_browser.gd` (461 lines): not read
- `inspect/transform_graph.gd` (402 lines): not read
- `inspect/transform_graph_view.gd` (613 lines): not read
- `juicy_button.gd` (132 lines): read in full
- `main.gd` (971 lines): read in full
- `menu/card_list_screen.gd` (281 lines): read in full
- `menu/customisation.gd` (231 lines): partly read: lines 55-135
- `menu/customisation_panel.gd` (254 lines): not read
- `menu/deck_mode_picker.gd` (246 lines): not read
- `menu/friends_panel.gd` (228 lines): not read
- `menu/gem_purchase_overlay.gd` (480 lines): partly read: lines 25-372
- `menu/gem_shop_screen.gd` (532 lines): partly read: lines 60-130, 190-306
- `menu/gilt_lesson_list.gd` (106 lines): not read
- `menu/history_detail.gd` (339 lines): not read
- `menu/history_parts.gd` (608 lines): not read
- `menu/history_screen.gd` (420 lines): partly read: lines 215-262
- `menu/lobby_list_panel.gd` (199 lines): not read
- `menu/main_menu.gd` (1856 lines): read in full
- `menu/menu_card_fan.gd` (382 lines): not read
- `menu/menu_cog.gd` (372 lines): partly read: lines 38-372 (constants above line 38 not read)
- `menu/menu_item.gd` (38 lines): not read
- `menu/menu_leaf.gd` (93 lines): not read
- `menu/menu_page.gd` (149 lines): not read
- `menu/menu_series_panel.gd` (188 lines): not read
- `menu/profile_dialog.gd` (195 lines): not read
- `menu/profile_menu.gd` (99 lines): partly read: lines 40-99
- `menu/saved_series_list.gd` (193 lines): not read
- `menu/screen_fader.gd` (85 lines): read in full
- `menu/session_launcher.gd` (276 lines): read in full
- `menu/session_options.gd` (54 lines): read in full
- `menu/splash_screens.gd` (525 lines): read in full
- `menu/table_preview.gd` (150 lines): not read
- `series/category_banner.gd` (199 lines): not read
- `series/chosen_reward.gd` (202 lines): not read
- `series/post_game_screen.gd` (1034 lines): partly read: lines 232-300, 425-465, 585-850 (stage build and the drawing classes not read)
- `series/post_game_text.gd` (145 lines): not read
- `series/series_dial.gd` (59 lines): not read
- `series/series_page.gd` (210 lines): not read
- `series/series_panel.gd` (161 lines): not read
- `series/series_player_row.gd` (125 lines): not read
- `series/series_score_line.gd` (38 lines): not read
- `series/series_title.gd` (64 lines): not read
- `series/spoils_offer.gd` (180 lines): not read
- `type_icons.gd` (235 lines): not read
- `ui_layers.gd` (59 lines): read in full
- `ui_style.gd` (1177 lines): read in full
- `widgets/ambient_motes.gd` (283 lines): not read
- `widgets/basic_unit_picker.gd` (290 lines): not read
- `widgets/card_browser.gd` (1844 lines): read in full
- `widgets/card_order.gd` (47 lines): not read
- `widgets/card_reveal.gd` (206 lines): not read
- `widgets/choice_tile.gd` (270 lines): not read
- `widgets/confirm_dialog.gd` (240 lines): read in full
- `widgets/deck_card_grid.gd` (360 lines): not read
- `widgets/deck_view.gd` (170 lines): not read
- `widgets/depth_box.gd` (93 lines): not read
- `widgets/draft_slots.gd` (176 lines): not read
- `widgets/engraved_icon.gd` (155 lines): not read
- `widgets/enter_key.gd` (226 lines): partly read: grep hits
- `widgets/eye_glyph.gd` (79 lines): not read
- `widgets/folder_tabs.gd` (505 lines): not read
- `widgets/frame_box.gd` (157 lines): not read
- `widgets/house_panel.gd` (336 lines): not read
- `widgets/key_binds.gd` (276 lines): partly read: lines 189-227 and the grep hits
- `widgets/key_cap.gd` (229 lines): partly read: grep hits (lines 27-171)
- `widgets/ornate.gd` (166 lines): read in full
- `widgets/ornate_panel.gd` (176 lines): not read
- `widgets/page_header.gd` (53 lines): not read
- `widgets/preview_facts.gd` (214 lines): not read
- `widgets/round_close_button.gd` (90 lines): not read
- `widgets/save_deck_button.gd` (37 lines): not read
- `widgets/scroll_area.gd` (69 lines): read in full
- `widgets/segmented_choice.gd` (75 lines): not read
- `widgets/series_medallion.gd` (180 lines): not read
- `widgets/series_results.gd` (452 lines): not read
- `widgets/series_scoreboard.gd` (498 lines): not read
- `widgets/settings_form.gd` (378 lines): not read
- `widgets/smooth_scroll.gd` (52 lines): read in full
- `widgets/stats_dialog.gd` (525 lines): not read
- `widgets/status_help.gd` (433 lines): not read
- `widgets/status_tip.gd` (256 lines): not read
- `widgets/text_link.gd` (63 lines): not read
- `widgets/tick_medallion.gd` (128 lines): not read
- `widgets/title_text.gd` (692 lines): not read
- `widgets/tooltip_guard.gd` (81 lines): not read
- `widgets/ui_surface.gd` (199 lines): not read
- `widgets/wait_plate.gd` (119 lines): not read
- `widgets/waiting_dots.gd` (48 lines): not read
- `zones.gd` (8 lines): read in full
