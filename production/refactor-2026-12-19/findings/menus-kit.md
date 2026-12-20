# MENUS-KIT review (frozen copy v0.8.26)

Scope: `src/ui/menu/`, `src/ui/gilt/`, `src/ui/widgets/` and the scripts at the root of `src/ui`, for the files the MENUS ledger marks "not read" or "partly read". Each was read end to end; the ledger is at the end. Probes ran headless in a copy of the frozen project with its own `HOME`, so no save or setting of the owner's was touched. Usage counts come from a script (comments removed) over all of `src`; "product" excludes `src/dev` and `tests`.

## Health

The kit itself is good. The `Gilt*` controls are small, typed, documented and share one set of tokens and drawing primitives, and the newest pieces (`EnterKey`, `KeyBinds`, `KeyCap`, `CardReveal`, `TooltipGuard`) are well thought out. The weak part is everything the kit does not own. Input is the worst: each popup and page decides by itself what a mouse button, Esc, an arrow key or a gamepad does, and six of the PROVEN bugs below come from that. Second, the kit has no shared base for a button, so hover, focus, held and enlarged-hit-area code is written again in each class. Third, the older generation is bigger than MENUS-02 says: about 1,400 lines in its list, and roughly 1,300 more found here, much of it kept alive only by tests and dev shots. The History page has the one bug a player is sure to meet: a series of five or more games pushes the page's content and its buttons off the window.

---

### MKIT-01 History: a series of 4 or more games overflows the page, and from 5 games the buttons leave the window
type: bug      status: PROVEN
where: menu/history_detail.gd:151-172 (`_games`), widgets/smooth_scroll.gd:17
problem: for a series whose game cards do not fit, `_games` puts them in a `SmoothScroll` meant to scroll sideways and disables vertical scrolling. But `SmoothScroll._init` has already set `horizontal_scroll_mode = SCROLL_MODE_DISABLED`, and nothing turns it on. With both directions disabled the container takes the full width of its content, which widens the whole page. Measured in a 1600 px window (panel's right edge 1552):

| games played | right edge of last game card | right edge of "View full deck" | scrollable |
|---|---|---|---|
| 3 | 1518 | 1518 | not needed |
| 4 | 1538 | 1538 | no |
| 5 | 1780 | 1780 | no |
| 7 | 2264 | 2264 | no |

  Best of 5, 7, 9 and 11 are all offered (`SessionOptions.BEST_OF_CHOICES`). `_games` also tests the fit against a constant width (`1004.0`), not the panel's real width, so a wide window is treated as narrow.
change: set `sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO` in `_games`, and decide `fits` from the width in a `resized` handler. Check that the wheel moves it: `SmoothScroll._gui_input` only handles the vertical bar.
gain: every long series is readable and its buttons can be reached.
risk: low. Tests: integration/ui/ui_history_screen_test.gd (only 3-game series today; add 5 and 7).
behaviour: none (plain bug fix; the code's own comment describes sideways scrolling).

### MKIT-02 History keeps taking keys while Settings is open over it
type: bug      status: PROVEN
where: menu/history_screen.gd:276 (`_modal_open`), 371-390 (`_unhandled_input`); menu/menu_cog.gd:260 (`SectionHost`)
problem: `_modal_open()` knows the page's own deck modal and the card inspector, not the cog's Settings section. Probe: open Settings from the page's menu button, press Down: the selected record changes from 0 to 1 behind the dim. Press Enter: the Final deck modal opens while Settings is showing.
change: treat `header.cog.section_open()` and `header.cog.menu_open()` as modal. Better, put one `popup_open()` in the `ScreenPage` base of MENUS-04 that covers cog, section, gem shop, modal and inspector, so no screen lists them by hand. I did not check the other cog screens for the same gap.
gain: keys act only on what the player sees.
risk: low. Tests: ui_history_screen_test.gd, menu_cog_main_menu_1211b_test.gd (neither presses keys with a section open).
behaviour: none (plain bug fix).

### MKIT-03 Smooth scrolling stops short of its target, more so on fast displays
type: bug      status: PROVEN
where: widgets/smooth_scroll.gd:39-46 (`_process`), widgets/scroll_area.gd:66-69
problem: each frame the eased position is rounded to a whole pixel and read back as the next start. When a step is under half a pixel it rounds to nothing and the glide stalls. Driving `_process` with fixed frame times over a 2600 px range, the view rests short of the end by 1 px at 30 fps, 2 at 60, 4 at 120 and 144, 7 at 240. At 120 fps and above that is past `ScrollArea`'s 2 px tolerance, so the "more below" fade stays on at the very end of the list. `_process` also never goes idle.
change: keep a float `_pos`, ease that, and write `roundi(_pos)` to `scroll_vertical`; snap when within 0.5 px, then `set_process(false)` until the target moves (the idle half of MENUS-14).
gain: lists reach their end at every frame rate; no idle per-frame work.
risk: low. Tests: none mention `SmoothScroll` or `ScrollArea`; add one that steps `_process` at 60 and 240 fps.
behaviour: none (plain bug fix).

### MKIT-04 Turning the mouse wheel outside a popup closes it
type: bug      status: PROVEN
where: gilt/gilt_modal.gd:225, widgets/confirm_dialog.gd:188, gilt/gilt_dropdown.gd:145, menu/table_preview.gd:84 (probed); menu/lobby_list_panel.gd:120, menu/gem_purchase_overlay.gd:324 (same test, by reading); outside this area, unprobed: game/game_menu.gd:277, collection/art_viewer.gd:73, collection/dev_card_reset.gd:156
problem: these handlers ask "was a mouse button pressed?" without asking which, and Godot reports the wheel as a button. One wheel notch over the dim area closed all four probed popups. A player scrolling a deck modal whose pointer drifts off the panel loses it, and in the profile dialog loses the unsaved pick. `GiltModal` is affected only where `scrim_closes` is set.
change: one helper, `KeyBinds.is_click(e: InputEvent) -> bool` (a fresh press of the left or right button), used by every scrim handler.
gain: one rule for "click outside to close".
risk: low. Tests: ui_l13_menu_outside_click_test.gd, enter_key_test.gd, gilt_kit_test.gd; none sends a wheel event.
behaviour: none for clicks. Decide whether a middle click should still close (it does today).

### MKIT-05 The gamepad's accept and cancel buttons do nothing anywhere
type: bug      status: PROVEN
where: widgets/key_binds.gd:11-13, 58-72; project.godot (no `[input]` section); key-only filters at menu/history_screen.gd:363, menu/card_list_screen.gd:253, menu/menu_cog.gd:367, widgets/stats_dialog.gd:112, menu/lobby_list_panel.gd:127, main.gd:279, widgets/enter_key.gd:60
problem: the `KeyBinds` comment says the bindings leave the gamepad buttons alone and that `is_cancel` / `is_accept` answer for the gamepad. In this project on Godot 4.7.2, `ui_cancel` and `ui_accept` hold keyboard events only, before and after `KeyBinds` loads (`ui_up` does have pad events). Pad A and B return false from both functions, and B closes neither History nor the gem shop. `src` contains no joypad code at all. Second layer: when I added a pad event to `ui_cancel`, the gem shop closed on B but History still did not, because it accepts only `InputEventKey`.
change: add pad A to `ui_accept` and pad B to `ui_cancel` in project.godot, and drop the `is InputEventKey` filters (`KeyBinds.is_cancel` already checks for a fresh press).
gain: the comments become true, and the house rule (keyboard and gamepad for everything) has a base to build on.
risk: medium: every screen starts answering the pad at once, so each needs a check. Tests: key_binds_2026_12_18_test.gd.
behaviour: CHANGES: a pad player can confirm and go back. If the game is not meant to support pads yet, correct the comments instead.

### MKIT-06 A lobby seat stays lit in gold after a friend takes it
type: bug      status: PROVEN
where: gilt/gilt_seat.gd:105-111 (`_light`), 40-45 (`clickable`); menu/main_menu.gd:941-942; the same shape in gilt/gilt_top_bar.gd:169-176 (`GemCount`)
problem: `_light` returns at once when the seat is not clickable, including for the fade out. Trigger: the host's pointer is on (or focus is in) the Open Seat, as it is after clicking it to invite; the guest joins; the menu sets `clickable = false`. Probe: one second after the pointer left, `hover_k` is still 1.0. The guest's name stays gold with the hover glow until the lobby screen is rebuilt.
change: in the `clickable` setter, when it turns false, kill `_tw`, set `hover_k = 0.0` and redraw. Same in `GemCount`, where nothing triggers it today.
gain: the seat shows its true state.
risk: low. Tests: main_menu_gilt_test.gd, player_profile_custom_test.gd (neither changes `clickable` while lit).
behaviour: none (plain bug fix).

### MKIT-07 Up in the small menu starts on the second-last row
type: bug      status: PROVEN
where: gilt/gilt_dropdown.gd:160-165
problem: with no row focused, `at` is -1 and Up computes `posmod(-1 - 1, n)`, the second-last row. Probe with four rows: the first Up focuses row 2, not row 3. `ProfileMenu` (menu/profile_menu.gd:97) has the same loop written correctly.
change: move the loop into `GiltDropdown.step_focus(rows, step)`, with `ProfileMenu`'s start rule and the dropdown's skip over plain lines, and call it from both.
gain: one keyboard rule for both menus.
risk: low. Tests: main_menu_gilt_test.gd, menu_feedback_batch4_test.gd.
behaviour: none (plain bug fix).

### MKIT-08 Dead code beyond MENUS-02 and MENUS-06
type: dead      status: PROVEN (no product reference; callers are tests or dev shots unless stated)
where and size:
- widgets/choice_tile.gd (270 lines) and widgets/page_header.gd (53). MENUS-02 counts `PageHeader` as a live user of `JuicyButton`; it has no caller. The "PageHeader" in game_series_overlay.gd:1012 is only a node name.
- widgets/frame_box.gd (157): its one user is `GameUi.side_panel`, which no product code calls. `GameUi.header` and `GameUi.pill` are also dead (`pill` is used only by `FolderTabs`).
- gilt/gilt_toggle_chip.gd (38) with `GiltChips.type_chip` and `cost_chip`.
- menu/lobby_list_panel.gd (199): opened only by two dev shots. `NetSession.lobbies_found` is emitted, but nothing calls `show_lobbies`. Confirm with whoever owns the network part.
- tutorial/tutorial_menu.gd: `add_lessons`, `LessonRow`, `FOOTER` and the size constants, about 130 of 172 lines. `lesson_name` and `subtitle` are live. `LessonRow` is also the last user of `UIStyle.chip`.
- widgets/series_results.gd: the results card as a Control (lines 99-315), plus `summary` and `CoinArt`, about 250 lines. `model`, `shows_for`, `game_row`, `GemDot`, `_fit`, `SEAT_COLORS` and the pips are live.
- widgets/series_scoreboard.gd: the full plaque (`_draw_side`, `_draw_cartouche`, `_draw_pop`, `gem_pos`, the cartouche and caption helpers), about 150 lines. The only product instance sets `compact = true` (game_menu.gd:349). `SeriesResults.Laurel` goes with it.
- widgets/status_help.gd:175-270: the card tooltip (`card_tooltip`, `tooltip_for_card`, `tip_kind_line`, `_tip_block`). It needs a `tip_card` meta that nothing sets.
- widgets/settings_form.gd:269-316: `style_dropdown` as well as `style_dropdown_button` (MENUS-06 has only the second); near copies of each other.
- Single symbols: `MenuCardFan.strongest`, `CardWidget.BIG_KINDS`, `CardWidget.draw_back_art`, `PlayerProfile.COLLECTED`, `CardBrowser.SELECTION_OFF`, `CardBrowser.set_marked`, `CardBrowser.set_filter_tail`, `GiltSelect.get_selected_id`, `UIStyle.SAFE_PAGE`, `TitleText.style_label`.
change: delete, one class per commit, with the tests that only cover them.
gain: roughly 1,300 lines on top of MENUS-02's list.
risk: low; full suite once at the end. Tests to edit or drop: ui_motion_sound_wp9, ui_menus_polish, ui_menus2_polish, ui_draft_feedback_2026_12_06, ui_feedback_2026_12_07_draft, collection_feedback_1207, card_browser_filters, lobby_list_label, series_l26_results, ui_final_scoreboard_cartouche, series_widgets_long_series, series_long_best_of, status_help.
behaviour: none.

### MKIT-09 No shared button base: hover, focus and hit area are written again in each class
type: duplication      status: n/a
where: gilt/ button, icon_button, round_button, tab, toggle_chip, check, select, slider, nav_item, banner, seat, dropdown `Row`, top_bar `GemCount`; menu/ deck_mode_picker `Tile`, gilt_lesson_list `Row`, menu_series_panel, history_parts `Row` and `MoreTile`, gem_shop `PackCard`, profile_dialog `IconChoice`, customisation_panel `_Tile`; widgets/ key_cap, basic_unit_picker `OptionTile`
problem: two hover models exist. One is a bool with an inline `_hover = true; queue_redraw()` pair (16 files in `src/ui`); the other is a 0..1 value eased by a hand-written kill-and-tween block (the guard appears in 37 files). The details differ with no reason visible in the code: some keep the light while focused and some do not (`GiltLessonList.Row` goes dark when the pointer leaves a focused row; `DeckModePicker.Tile` stays lit), the ease is 0.12, 0.14, 0.16 or 0.18 s, and `hit_margin` with `_has_point` is copied into three classes. `GiltSeat`, `GemCount` and `OptionTile` are not buttons at all and re-implement click and Enter by hand.
change: `gilt/gilt_press.gd`, `class_name GiltPress extends BaseButton`, owning `hover_k`, `lit()` (hovered, focused or held), `held`, `hit_margin`, the tween and the Reduce Motion rule, with a virtual `_lit_changed()`. Move classes over one at a time, keeping each one's current timings as parameters.
gain: about 250 lines; bugs like MKIT-06 cannot recur; one place to add focus rings (MKIT-15).
risk: medium. Tests: gilt_kit_test.gd, main_menu_gilt_test.gd; screenshots of each converted control.
behaviour: none if each class keeps its timings and focus rule. Making them agree is CHANGES.

### MKIT-10 Nodes that switch their per-frame work off in `_init` keep running
type: practice      status: PROVEN
where: menu/deck_mode_picker.gd:83-97 (`Tile`), widgets/wait_plate.gd:98-103 (`StatusDot`); by reading, same shape and not probed: board/player_plate.gd:197, board/ap_gems.gd:70, board/hp_vial.gd:245 and 296, game/wait_notice.gd:93, series/series_player_row.gd:88, game/card_thumb.gd:25 (some switch themselves off on their first frame)
problem: Godot turns `_process` on when a node becomes ready, undoing `set_process(false)` from `_init`. `JuicyButton`, `PileStack`, `ZoneRing`, `CtaCue` and `FieldButton` know this and repeat the call at ready. The two probed classes do not: with a deck mode chosen and nothing pending, both picture tiles still process, and redraw their art, every frame; a finished (green) status dot does too.
change: set it in `_ready` in both classes. Add the rule to `.claude/rules/ui-code.md`: never call `set_process(false)` in `_init` alone.
gain: the lobby and Versus Bot panels go idle once a choice is made.
risk: low. Tests: main_menu_gilt_test.gd, ui_feedback_2026_12_07c_menus_test.gd; add an `is_processing()` check.
behaviour: none.

### MKIT-11 A closing modal still takes clicks: Save runs twice
type: bug      status: PROVEN
where: gilt/gilt_modal.gd:204-212 (`close`), menu/profile_dialog.gd:123-126 (`save`)
problem: `close()` fades for 0.12 s with every button still live. Two real clicks on the profile dialog's Save emitted `saved` twice and wrote the file twice. Harmless there, since the same values are written, but any modal whose footer button does something once is exposed. `GiltDropdown.close` and `MenuCog.SectionHost.close` both release the mouse first.
change: in `GiltModal.close`, set `panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED` (4.5 API, not in `docs/engine-reference`: verify it, or loop over the buttons), and keep the scrim stopping clicks.
gain: "closing" means the same in all three popups.
risk: low. Tests: gilt_kit_test.gd, player_profile_custom_test.gd.
behaviour: none (plain bug fix).

### MKIT-12 Modals still grow in under Reduce Motion
type: bug      status: PROVEN
where: gilt/gilt_modal.gd:187-196 (`open`)
problem: with Reduce Motion on, the panel starts at scale 0.97 and eases to 1. `StatsDialog.show_in`, `UIStyle.tween_in` and `HousePanel.appear` all skip the scaling. Every `GiltModal`, `MenuLeaf` opened through `open`, and `ConfirmDialog` is affected.
change: skip the scale when `UIStyle.reduce_motion` is set and keep the fade.
gain: the setting means the same everywhere.
risk: low. Tests: gilt_kit_test.gd; add one with `reduce_motion = true`.
behaviour: none by default; with Reduce Motion the 3 % growth disappears.

### MKIT-13 Statistics refreshed during its opening count fills the log with errors
type: bug      status: PROVEN (log only; nothing visible)
where: widgets/stats_dialog.gd:160-178 (`count_up`), 101-108 (`_process`), 191 (`_fill`)
problem: `show_in` starts the count and asks for the cloud copy in the same call. If the copy lands during the count, `_fill` frees the labels the count is writing to. The `is_instance_valid` guard prevents a crash, but Godot logs "Lambda capture at index 0 was freed" for every value on every frame: 114 lines in a 0.6 s headless probe. `HistoryScreen._process` kills its count first (line 121) and is right.
change: keep the tween in `_count_tw` and kill it at the top of `_fill`.
gain: a clean log.
risk: low. Tests: player_stats_test.gd, ui_motion_sound_wp9_test.gd.
behaviour: none.

### MKIT-14 Small drawing recipes copied instead of shared
type: duplication      status: n/a
where and what:
- The gold wash (a four-corner left-to-right fade): 14 files draw the same polygon; `GiltDraw.hline` already does it for lines.
- The gold check badge: deck_mode_picker.gd:174-188 repeats customisation_panel.gd:109-126 (`draw_check_badge`, which `GiltLessonList` reuses). Their sizes and check ink differ slightly (22 against 24 px, `2b1a04` against `2a1c0c`).
- The gold gradient lookup (`GOLD_GRAD[0].lerp(...) if t < 0.55 ...`): three copies, two of them in the badges above, one in stats_dialog.gd:504.
- The empty pip (`[dark, dark, dark]` with `2a221a`): 12 files.
- Cutting a long name with an ellipsis: gilt_seat.gd:182, friends_panel.gd:224, menu_series_panel.gd:86, series_results.gd:318, and game/wait_notice.gd:156.
- A dashed outline: gilt_seat.gd:224 and history_parts.gd:604.
change: `GiltDraw.wash(ci, rect, col, a0, a1)`, `GiltDraw.check_badge(ci, c, px)`, `GiltDraw.empty_pip(ci, c, px, alpha)`, `GiltDraw.dashed_box(ci, rect, col)`, `Gilt.gold_at(t)` and `Gilt.fit_text(font, text, px, width, min_px)`.
gain: about 120 lines; drawing code outside `gilt/` gets shorter.
risk: low; screenshots. The ellipsis copies trim differently (one or two letters at a time), so compare results on long names.
behaviour: none if the badge keeps a size parameter; using one check ink is an invisible CHANGES.

### MKIT-15 Gilt buttons cannot be reached from the keyboard
type: practice      status: PROVEN (by reading)
where: `focus_mode = FOCUS_NONE` in gilt/ button:106, icon_button:82, round_button:19, tab:24, check:19, select:36, slider:17, nav_item:42, toggle_chip:14; widgets/key_cap.gd:47
problem: the whole Settings form (selects, sliders, checks, key caps), the main menu's items, every back crumb and every modal's close button can only be used with the mouse. `ConfirmDialog` had to subclass `GiltButton` as `DialogButton` to get focus and a ring. The house UI rule asks for keyboard and gamepad on every control.
change: after MKIT-09, give `GiltPress` one focus ring (`DialogButton`'s) and turn focus on screen by screen, starting with Settings. `GiltSlider` needs left and right handling.
gain: keyboard play of the menus; the `DialogButton` subclass goes away.
risk: high if done at once: a focused button changes what Space, Enter and the arrows do (see `EnterKey.button_has_key`). Tests: enter_key_test.gd, key_binds_2026_12_18_test.gd.
behaviour: CHANGES: focus rings appear and Tab walks the menus. Owner's decision.

### MKIT-16 Dragging a volume slider writes the settings file at every step
type: practice      status: PROVEN (by reading)
where: widgets/settings_form.gd:182-188; audio/music.gd:85-88; audio/sfx.gd:569-572; gilt/gilt_slider.gd:36
problem: `value_changed` calls `set_volume`, which saves a `ConfigFile` to disk each time. The step is 0.01, so a full drag is up to 100 synchronous writes on the main thread. `GiltSlider` has `drag_ended`, but the form uses it only for a sound, and the wheel path never emits it.
change: split `set_volume` (apply) from `save_volume()` in `Music` and `Sfx`; save on `drag_ended`, emitted by `GiltSlider` after a wheel step too.
gain: one write per change.
risk: low, but touches saved settings: closing the panel mid-drag must still save. Tests: music_volume_scale_test.gd, ui_customisation_test.gd.
behaviour: none.

### MKIT-17 The modal opening is written again in four places, and one dialog closes without it
type: duplication      status: n/a
where: the 0.97 scale and fade in gilt/gilt_modal.gd:192, widgets/stats_dialog.gd:75, inspect/pile_browser.gd:308, inspect/card_inspector.gd:525, inspect/transform_graph_view.gd:458, game/prompt_options_modal.gd:137; own scrims in pile_browser.gd:321, prompt_options_modal.gd:152, menu_cog.gd:277, main_menu.gd:349. `ConfirmDialog.close` (confirm_dialog.gd:63-69) frees at once although the `GiltModal` inside it can fade.
change: make `GiltModal.play_open()` and `play_close(done)` the only copies. `StatsDialog` already holds a `GiltModal`; `PileBrowser` and `PromptOptionsModal` could become `GiltModal`s, as `VariantPicker` is.
gain: about 80 lines; MKIT-11 and MKIT-12 are then fixed once for all of them.
risk: medium: check who owns Esc in each. Tests: gilt_kit_test.gd, ui_ingame_modals_2026_12_09_test.gd.
behaviour: none for the openings; fading out `ConfirmDialog` is CHANGES (0.12 s).

### MKIT-18 No text goes through localisation
type: practice      status: PROVEN
where: `tr(` has no use in `src/ui`
problem: the house rule asks for it; every label is a literal, and many are drawn by hand (`draw_string`), so Godot's automatic translation of `Label` text would not reach them. Several sentences are built from parts ("%s  ·  Game %d").
change: nothing in this refactor. If translation is ever wanted, do it after MKIT-09 and MENUS-04, when the text sits in fewer places. Until then mark the rule as not applied in `.claude/rules/ui-code.md`.
gain: the rule and the code stop disagreeing.
risk: none.
behaviour: none.

### MKIT-19 Parameters and members kept "for callers" that do nothing
type: patch      status: PROVEN (by reading)
where: widgets/house_panel.gd: `ACCENT_W` (0), `BODY_BOTTOM`, `arm` with `_fit_head_end` (always 0) and `Pip`; widgets/basic_unit_picker.gd:52 `marked` (unused) and `narrow` (no product caller passes it); gilt/gilt_logo.gd:65 `_eyebrow_track`, and `p_mid` described in the comment but absent; menu/menu_card_fan.gd:242 `_save_id`; menu/gem_purchase_overlay.gd:99 `_pack`; widgets/status_help.gd:65 `mine`; card_widget.gd:75 `show_tooltip`. Comments that no longer match: gilt.gd:8 names `GiltIconChip`, which does not exist; history_screen.gd:17 says "Keys and pad" (MKIT-05).
change: remove each with its call sites; correct the comments.
gain: signatures say what matters.
risk: low; full suite.
behaviour: none.

### MKIT-20 The deck view widget is built on the match screen
type: structure      status: n/a
where: widgets/deck_view.gd (`GameSeriesOverlay`, 8 uses; `GameRewardPanels`, `DeckSelectView`, `DeckBuilder.ChartButton`); menu/history_detail.gd:182 and menu/history_parts.gd:453 (`GameRewardPanels.card_view`); menu/history_parts.gd (`CampaignMapScreen.Badge`, `KIND_ICON`, `KIND_COL`, `BACK_ART`)
problem: extends MENUS-10. The shared deck modal, used by History, the campaign map and the series pages, takes its spacing constants and card sizing from the in-match overlay, which itself calls back into `DeckView`. The History page needs the campaign map's screen class to draw a room badge.
change: move `copy_entries`, `deck_modal_card` and the `FLOW_*` / `COPIES_*` / `DECK_MODAL_CHROME` constants into `DeckView`; `card_view` beside `MatchView.summary_view`; `ChartButton` into `collection/`; the room badge and its tables into `campaign/room_badge.gd`.
gain: `widgets/` and `menu/` stop depending on the two largest screens.
risk: low to medium (moves only). Tests: deck_view_head_2026_12_11_test.gd, ui_history_screen_test.gd, run_history_room_cards_test.gd.
behaviour: none.

---

## The map: what exists, who uses it, what to keep

Counts are product references: constructions for classes, calls for factories. Folders are under `src/ui/` unless written in full. "Dead" means no product user.

### Buttons

| Class or factory | Uses | Where | Verdict | If merged, what looks different |
|---|---|---|---|---|
| `GiltButton` (primary, secondary, danger, segment, ghost) | 71 + 2 subclasses | game 20, menu 20, collection 11, campaign 7, tutorial 5, gilt 3, inspect 3, root 1, series 1 | **Keep: the button** | |
| `ConfirmDialog.DialogButton` | 1 file | widgets | Fold into `GiltButton` once it has a focus ring (MKIT-15) | Nothing |
| `SaveDeckButton` | 3 | campaign, game, menu | Keep (behaviour, not a look) | |
| `FieldButton` (styles a plain `Button`) | 18 | game 17, field 1 | Retire into `GiltButton` last | Meant to look the same; padding, the pulse and the press state need a side-by-side check. Many tests read `Button.text` (41 test references) |
| `UIStyle.button` (a `JuicyButton`) | 4 live | game: spectate 2, details 2 | Retire into `GiltButton` secondary | Visible: loses the gloss, the 3 % hover growth and the bold sans label; gains Cinzel capitals |
| `JuicyButton` subclasses | 2 live | `ActionButton` (action row), `CancelButton` (prompt plate) | Keep until the match screen is redone | Same change as above |
| `UIStyle.primary_button`, `danger_button`, `wine_button`, `secondary_button`, `size_button`, `style_button` | 0 live | only dead widgets, dev, tests | Delete after MKIT-08 | Nothing |
| `GiltRoundButton` through `GiltChips.round_button` / `square_button` | 14 factory calls, 32 references | collection 9, game 9, gilt 6, widgets 4, others 1 each | **Keep: the boxed icon button** | |
| `GiltIconButton` (`ringed` or bare) | 9 references + `MenuCog`, 2 `PageTool` | game 4, campaign 2, series 2, menu 1 | Merge with `GiltRoundButton` as one `GiltIconButton` with `frame` = none, round, square | Ringed and round share fill, line and size; the ringed icon is drawn at 20 px against 16, so keep the size per use |
| `SettingsForm.SpeakerToggle` | 2 | widgets | Retire into `GiltIconButton`'s toggle (its comment already says it is this) | Rest colour gold, not muted: pass it in |
| `GiltTab`, `SideTabs.SideTab` | 2, 1 | gilt, menu, game | **Keep** | |
| `GiltNavItem`, `MenuItem` | 4, 10 references | menu, tutorial, audio | Keep; `GiltNavItem` has only `MenuItem` and dead code on it, so make them one | Nothing |
| `GiltBanner` | 1 | menu | Keep (one-off art) | |
| `KeyCap` | 1 | widgets | Keep | |
| `FolderTabs`, `TextLink`, `RoundCloseButton`, `GiltSideNav`, `TutorialMenu.LessonRow` | 0 | | Delete (MENUS-02, MKIT-08) | Nothing |

Picture tiles (`DeckModePicker.Tile`, `PackCard`, `CustomisationPanel._Tile`, `GiltLessonList.Row`, `HistoryParts.Row`, `MoreTile`, `IconChoice`, `OptionTile`, and the collection screens' own) are different designs and should stay separate drawings on the one `GiltPress` base (MKIT-09).

### Choices, dropdowns, sliders, toggles, fields

| Class | Uses | Where | Verdict | If merged |
|---|---|---|---|---|
| `GiltSegments` | 2 | game, menu | **Keep** | |
| `DeckSelectView.SegTabs` | own file | game | Compare with `GiltSegments` (not read here) | Unknown |
| `SegmentedChoice` | 0 | | Delete | Nothing |
| `GiltSelect` | 1 (Settings) | widgets | **Keep**; drop its unused `multi` mode | Nothing |
| `GiltDropdown` and its `Row` | 3, and 3 rows alone | campaign, menu; game 2, menu 1 | **Keep: the action menu** | |
| `GiltPopup.style` on `PopupMenu` | 4 | collection 2, gilt 2 | Keep as the list look | |
| `CardFilterMenu` with `CardBrowser.MultiFilter` | 1 with 5 | widgets | `MultiFilter` becomes a data class (MENUS-13) | Nothing |
| `OptionButton` (raw) | 1 live (card browser sort) | widgets | Retire into `GiltSelect` | Arrow and padding shift slightly |
| `GiltSlider` / `HSlider` | 1 / 1 | widgets / game_menu.gd:989 | **Keep `GiltSlider`**; retire the raw one | Visible: the engine's default slider becomes the gold diamond one |
| `GiltCheck` / `CheckBox` | 2 / 2 | menu, widgets / game_menu.gd:1000, telemetry.gd:129 | **Keep `GiltCheck`**; retire the raw ones | Almost nothing (the theme already copies the look) |
| `GiltField` and `GiltSearch` | 6 and 3 | menu 5, game 1; collection, game, widgets | One class: `GiltSearch` is `GiltField` with a fixed icon and a clear button | Text 15 against 16 px and fill 0.7 against 0.8: keep as parameters |
| `GiltToggleChip` | 0 | | Delete | Nothing |

### Panels and surfaces

| Class or factory | Uses | Where | Verdict | If merged |
|---|---|---|---|---|
| `GiltPanel` (+ `GameUi.gilt_panel`) | 19 + 6 subclasses | game 8, collection 3, campaign 2, gilt 2, others 1 each | **Keep: the panel** | |
| `GiltDraw.panel` | 11 | menu 3, collection 2, game 2, others | Keep: the same surface for hand-drawn controls | |
| `HousePanel` (+ `PromptPlate`) | 6 + 1 | game 5, tutorial 1 | Keep for match prompts; it already draws with `GiltDraw.panel`. Later: a `GiltPanel` with the pop and breathe motion | Shadow 22 px against 48 |
| `WaitPlate` | 4 | game | Keep | |
| `UIStyle.flat` | 30 | widgets 13, game 10, tutorial 3, others | Retire case by case into `GiltDraw.box` / `GiltTheme._box` | Corner radius 6 becomes 3 and bronze lines become gold |
| `UIStyle.inset` (`DepthBox`) | 3 | game 2, board 1 | Retire into a `Gilt.INK` well | Visible: loses the engraved double line |
| `UiSurface` (`SurfaceBox`) | 45 references | widgets 22, root 11, board 6, card 4, tutorial 2 | Keep while the board uses it; most widget uses are dead | |
| `OrnatePanel`, `FrameBox`, `ChoiceTile`, `UIStyle.panel`, `UIStyle.chip`, `GameUi.side_panel`, `GameUi.pill` | 0 live | | Delete | Nothing |

### Modals and overlays

| Class | Uses | Where | Verdict | If merged |
|---|---|---|---|---|
| `GiltModal` | 6 + 4 subclasses | inspect 2, widgets 2, campaign, menu; `VariantPicker`, `ProfileDialog`, `ProfileMenu`, `MenuLeaf` | **Keep: the modal** | |
| `MenuLeaf` | 12 references | menu 11, widgets 1 | Keep (a modal without a scrim whose owner closes it) | |
| `ConfirmDialog` | 9 | menu 3, root 3, game 2, collection 1 | **Keep: the question** | |
| `MenuCog.SectionHost` | 1 | menu | Could be a `GiltModal` with a scrim, if `MenuLeaf` gained one | Nothing |
| `PileBrowser`, `PromptOptionsModal` | own scrim and panel | inspect, game | Retire into `GiltModal` (MKIT-17) | Small padding changes; check |
| `GemPurchaseOverlay`, `PostGameScreen` | 1 each | menu, series | Keep (full-screen moments) | |

### Scroll areas

This corrects MENUS-14, which counts 7 `SmoothScroll` and 3 raw containers.

| Class | Uses | Where | Verdict | If merged |
|---|---|---|---|---|
| `SmoothScroll` | 13 | game 6, menu 3, widgets 2, inspect 1, root 1 | **Keep the motion**, fixed by MKIT-03 | |
| `ScrollArea` | 5 | menu 2, collection, game, widgets | **Keep: the one to use**; make the fades optional | Lists that use `SmoothScroll` directly would gain edge fades if switched on |
| Raw `ScrollContainer` | 8 | game 5, menu 2 (one in dead `LobbyListPanel`), inspect 1 | Retire into `ScrollArea` | The wheel glides where it jumped |
| Bar looks: `Ornate.scroll_theme` 2, `CollectionUi.scroll_theme` 8, `DeckSelectView.gilt_scrollbar` 7, and `GiltTheme` | 4 ways | | Keep `GiltTheme`'s; delete the rest | Default `SmoothScroll` bars go from an 8 px engraved track to the hairline. About 15 call sites already override it to get that look |

### Tooltips, toasts and notices

| Class | Uses | Verdict | If merged |
|---|---|---|---|
| Theme `TooltipPanel` with `TooltipGuard` | every `tooltip_text` | **Keep** | |
| `StatusTip` | 7 (board 3, root 2, widgets 2) | **Keep** (instant tip for status words). Still on the old palette | Moving it to Gilt changes its body from brown leather to the dark panel |
| `StatusHelp.tooltip`, `TipPanel`; card tooltip | 2; 0 | Keep the first, delete the second (MKIT-08) | Nothing |
| `SettingsForm.InfoDot`, `HistoryParts.RoomTip` | 1 each | Keep | |
| Toasts: `DeckBuilder._say`, `DeckUndoToast`, `DevCardReset.Toast`, `GamePromptBanner.show_toast`, `CampaignMapScreen.show_toast` | 5 builds | One `Toast` (MENUS-15 names three; there are five) | Place and size differ by design: keep those as parameters |
| `MasteryNotice`, `WaitNotice` | 5 references, 1 | Keep: richer than a toast | |

### Titles and labels

| Class or factory | Uses | Where | Verdict | If merged |
|---|---|---|---|---|
| `Gilt.heading` / `eyebrow` / `body` | 89 / 105 / 40 | everywhere | **Keep** | |
| `Gilt._label` | 18 | menu 6, series 6, collection 4, gilt 2 | Make public (MENUS-11) | Nothing |
| `GiltSection` / `GameUi.gilt_header` | 27 / 3 | game 11, widgets 7, menu 4, collection 3, others / game | Keep `GiltSection`; `gilt_header` is the same text without the line | Nothing with `line = false` |
| `GiltLogo` (page titles), `PostGameText` (big gilded words) | 5, 9 | menu, gilt; menu 4, series 2, others | Two ways to fill text with gold. Keep both for now; `PostGameText` is the more capable | Shadow blur differs |
| `SeriesTitle` | 6 | campaign, fx, game | Keep | |
| `TitleText` | 13 | tutorial 4, widgets 4, fx 3, board, game | Retire the SCREEN, MENU and SECTION tiers into `Gilt.heading`; keep HERO for the result banners | Visible in the tutorial: gradient titles become flat ivory |
| `UIStyle.label` | 55 | game 25, widgets 19, tutorial 7, others | Retire into `Gilt.body` / `heading`, file by file | Visible: Alegreya Sans becomes EB Garamond, which is narrower. Check wrapping |
| `UIStyle.title_label`, `GameUi.header`, `PageHeader`, `EngravedIcon.empty_state` | 0 | | Delete | Nothing |

### The "Best of n" dial: five drawings

`SeriesMedallion` (sidebar), `SeriesDial` (series pages, extends `GiltMedallion`), `GiltMedallion` (only as that base), the dead `SeriesResults.CoinArt`, and `SeriesScoreboard`'s caption. `SeriesMedallion._draw_coin` and `SeriesDial` share the same ring loop and colours. Move `SeriesDial`'s drawing to a static `draw_dial(ci, c, r, best_of)` and call it from `SeriesMedallion`; fold `GiltMedallion` into `SeriesDial`. Nothing should look different if the radius and text sizes are passed in.

### Suggested order

1. The plain bugs: MKIT-01, 02, 03, 04, 06, 07, 11, 12, 13.
2. Deletions: MENUS-02 with MKIT-08. Everything after this has fewer users to move.
3. `GiltPress` and the `GiltDraw` helpers (MKIT-09, 14), then the icon button and field merges.
4. One scroll area and one bar (MKIT-03 with MENUS-14).
5. `UIStyle.label`, `TitleText` and `FieldButton` last: these are the visible ones and need the owner's eye.

---

## Corrections to menus.md

- **MENUS-02**: its nine files add up to 1,402 lines, not about 1,100. `PageHeader` is not a live user of `JuicyButton`; it is dead too. The live ones are `ActionButton`, `CancelButton` and four `UIStyle.button` calls, so `JuicyButton` cannot be deleted yet. `FrameBox` can.
- **MENUS-06**: both `SettingsForm.style_dropdown*` functions are dead, not one.
- **MENUS-14**: counts corrected in the scroll table above.
- **MENUS-15**: five toasts, not three.
- **MENUS-26**: confirmed by reading; `_intro`'s count tween is still untracked.
- Items not named here were not re-checked.

## Looked at and fine

- **`StatusTip` left on screen when its label is freed.** It does stay if `show_for` is called directly and the owner is then freed. With real pointer events Godot sends the mouse exit first, and the tip went away whether the label was freed or its parent hidden. Not a bug.
- **`DeckCardGrid.Tile.set_variant` after a disabled card was marked.** `setup` does not clear the marks; the card stays dimmed (probed).
- **`MenuLeaf._unhandled_input` is an empty override.** Deliberate: Esc belongs to the menu or the `SectionHost`.
- **`EnterKey` sits first in the root and takes the key even when there is no main button.** Deliberate: Enter must not fall through a modal.
- **`KeyBinds.live_keys` while typing**, with Escape kept as a way out of the field. Subtle and right.
- **`CardWidget`'s inner `Face` and `Overlay` nodes, `face_key` and the delayed text redraw.** They look heavy, but the comments give measured reasons. Leave them.
- **`CardWidget.fx_offset` / lift bookkeeping.** Intricate, and the reason (an effect must never become the resting place) is written down.
- **`CardReveal` waiting two frames before it starts.** Needed for the container's deferred sort, as its comment says.
- **`TooltipGuard`.** An odd fix for a real engine behaviour; keep it.
- **`GiltDraw.box` making a `StyleBoxFlat` per call.** Wasteful on paper; I did not measure it, so I do not propose a change.
- **`TypeIcons` beside `Gilt.type_icon`.** Two icon sets, but the vector ones are drawn on the board and cards at small sizes. Replacing them is an art decision.

## Counts

bug 10 (01-07, 11-13), dead 1 (08), duplication 3 (09, 14, 17), patch 1 (19), practice 4 (10, 15, 16, 18), structure 1 (20). Total 20. All ten bugs are PROVEN by a headless probe; parts marked "by reading" inside an item were not run.

## Files: read in full / not read

117 files: 107 read in full in this pass, 10 not read. Files marked "not read" were seen only through scripts, greps and any range named.

- `gilt/gilt.gd` (280 lines): read in full
- `gilt/gilt_avatar.gd` (49 lines): read in full
- `gilt/gilt_backdrop.gd` (114 lines): read in full
- `gilt/gilt_banner.gd` (329 lines): read in full
- `gilt/gilt_button.gd` (339 lines): read in full
- `gilt/gilt_check.gd` (51 lines): read in full
- `gilt/gilt_chips.gd` (34 lines): read in full
- `gilt/gilt_diamond.gd` (25 lines): read in full
- `gilt/gilt_draw.gd` (162 lines): read in full
- `gilt/gilt_dropdown.gd` (282 lines): read in full
- `gilt/gilt_field.gd` (49 lines): read in full
- `gilt/gilt_icon_button.gd` (109 lines): read in full
- `gilt/gilt_logo.gd` (93 lines): read in full
- `gilt/gilt_medallion.gd` (38 lines): read in full
- `gilt/gilt_modal.gd` (239 lines): read in full
- `gilt/gilt_nav_item.gd` (123 lines): read in full
- `gilt/gilt_panel.gd` (104 lines): read in full
- `gilt/gilt_pips.gd` (45 lines): read in full
- `gilt/gilt_popup.gd` (58 lines): read in full
- `gilt/gilt_ribbon_header.gd` (69 lines): read in full
- `gilt/gilt_round_button.gd` (37 lines): read in full
- `gilt/gilt_rule.gd` (30 lines): read in full
- `gilt/gilt_rules_block.gd` (85 lines): read in full
- `gilt/gilt_search.gd` (45 lines): read in full
- `gilt/gilt_seat.gd` (227 lines): read in full
- `gilt/gilt_section.gd` (21 lines): read in full
- `gilt/gilt_segments.gd` (50 lines): read in full
- `gilt/gilt_select.gd` (152 lines): read in full
- `gilt/gilt_side_nav.gd` (63 lines): read in full
- `gilt/gilt_slider.gd` (66 lines): read in full
- `gilt/gilt_stat_box.gd` (61 lines): read in full
- `gilt/gilt_tab.gd` (39 lines): read in full
- `gilt/gilt_tag.gd` (77 lines): read in full
- `gilt/gilt_tagline.gd` (72 lines): read in full
- `gilt/gilt_theme.gd` (128 lines): read in full
- `gilt/gilt_toggle_chip.gd` (38 lines): read in full
- `gilt/gilt_top_bar.gd` (309 lines): read in full
- `gilt/player_profile.gd` (228 lines): read in full
- `menu/card_list_screen.gd` (281 lines): not read in this pass; menus.md lists it as read in full
- `menu/customisation.gd` (231 lines): read in full
- `menu/customisation_panel.gd` (254 lines): read in full
- `menu/deck_mode_picker.gd` (246 lines): read in full
- `menu/friends_panel.gd` (228 lines): read in full
- `menu/gem_purchase_overlay.gd` (480 lines): read in full
- `menu/gem_shop_screen.gd` (532 lines): read in full
- `menu/gilt_lesson_list.gd` (106 lines): read in full
- `menu/history_detail.gd` (339 lines): read in full
- `menu/history_parts.gd` (608 lines): read in full
- `menu/history_screen.gd` (420 lines): read in full
- `menu/lobby_list_panel.gd` (199 lines): read in full
- `menu/main_menu.gd` (1856 lines): not read in this pass; menus.md lists it as read in full (here: lines 915-960 and 1355-1380 only)
- `menu/menu_card_fan.gd` (382 lines): read in full
- `menu/menu_cog.gd` (372 lines): read in full
- `menu/menu_item.gd` (38 lines): read in full
- `menu/menu_leaf.gd` (93 lines): read in full
- `menu/menu_page.gd` (149 lines): read in full
- `menu/menu_series_panel.gd` (188 lines): read in full
- `menu/profile_dialog.gd` (195 lines): read in full
- `menu/profile_menu.gd` (99 lines): read in full
- `menu/saved_series_list.gd` (193 lines): read in full
- `menu/screen_fader.gd` (85 lines): not read in this pass; menus.md lists it as read in full
- `menu/session_launcher.gd` (276 lines): not read in this pass; menus.md lists it as read in full
- `menu/session_options.gd` (54 lines): not read in this pass; menus.md lists it as read in full
- `menu/splash_screens.gd` (525 lines): not read in this pass; menus.md lists it as read in full
- `menu/table_preview.gd` (150 lines): read in full
- `widgets/ambient_motes.gd` (283 lines): read in full
- `widgets/basic_unit_picker.gd` (290 lines): read in full
- `widgets/card_browser.gd` (1844 lines): not read in this pass; menus.md lists it as read in full
- `widgets/card_order.gd` (47 lines): read in full
- `widgets/card_reveal.gd` (206 lines): read in full
- `widgets/choice_tile.gd` (270 lines): read in full
- `widgets/confirm_dialog.gd` (240 lines): read in full
- `widgets/deck_card_grid.gd` (360 lines): read in full
- `widgets/deck_view.gd` (170 lines): read in full
- `widgets/depth_box.gd` (93 lines): read in full
- `widgets/draft_slots.gd` (176 lines): read in full
- `widgets/engraved_icon.gd` (155 lines): read in full
- `widgets/enter_key.gd` (226 lines): read in full
- `widgets/eye_glyph.gd` (79 lines): read in full
- `widgets/folder_tabs.gd` (505 lines): read in full
- `widgets/frame_box.gd` (157 lines): read in full
- `widgets/house_panel.gd` (336 lines): read in full
- `widgets/key_binds.gd` (276 lines): read in full
- `widgets/key_cap.gd` (229 lines): read in full
- `widgets/ornate.gd` (166 lines): read in full
- `widgets/ornate_panel.gd` (176 lines): read in full
- `widgets/page_header.gd` (53 lines): read in full
- `widgets/preview_facts.gd` (214 lines): read in full
- `widgets/round_close_button.gd` (90 lines): read in full
- `widgets/save_deck_button.gd` (37 lines): read in full
- `widgets/scroll_area.gd` (69 lines): read in full
- `widgets/segmented_choice.gd` (75 lines): read in full
- `widgets/series_medallion.gd` (180 lines): read in full
- `widgets/series_results.gd` (452 lines): read in full
- `widgets/series_scoreboard.gd` (498 lines): read in full
- `widgets/settings_form.gd` (378 lines): read in full
- `widgets/smooth_scroll.gd` (52 lines): read in full
- `widgets/stats_dialog.gd` (525 lines): read in full
- `widgets/status_help.gd` (433 lines): read in full
- `widgets/status_tip.gd` (256 lines): read in full
- `widgets/text_link.gd` (63 lines): read in full
- `widgets/tick_medallion.gd` (128 lines): read in full
- `widgets/title_text.gd` (692 lines): read in full
- `widgets/tooltip_guard.gd` (81 lines): read in full
- `widgets/ui_surface.gd` (199 lines): read in full
- `widgets/wait_plate.gd` (119 lines): read in full
- `widgets/waiting_dots.gd` (48 lines): read in full
- `card_widget.gd` (889 lines): read in full
- `deck_builder.gd` (1502 lines): not read in this pass; menus.md lists it as read in full
- `game_screen.gd` (872 lines): not read; match.md lists it as read in full or nearly
- `juicy_button.gd` (132 lines): read in full
- `main.gd` (971 lines): not read in this pass; menus.md lists it as read in full (here: lines 255-330 only)
- `type_icons.gd` (235 lines): read in full
- `ui_layers.gd` (59 lines): read in full
- `ui_style.gd` (1177 lines): read in full
- `zones.gd` (8 lines): read in full
- `game/game_ui.gd` (86 lines): read in full
