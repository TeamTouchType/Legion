# MATCH review (src/ui game_screen, game/, board/, field/, card/, card_widget, fx/, cursor/, audio/, root scripts)

Frozen copy read: version 0.8.26. Denominator: 2,708 functions in about 45k lines.

**Coverage, stated honestly.** I read these in full or nearly: `game_screen.gd`, `game_selection.gd`, `game_keyboard.gd`, `fx_player.gd`, `fx_view_queue.gd`, `fx_banner.gd`, `game_prompt_banner.gd` (lines 296-2420, 2528-2646, 2805-3005), `game_hover_controller.gd` (1-300), `game_series_overlay.gd` (96-305) and large parts of `card_details_panel.gd`. For `game_reward_panels`, `deck_select_view`, `game_details`, `hp_vial`, `sfx`, `cursor_skin`, `card/*` and the other `fx/*` I used scripted measurement (function length, dead symbols, duplicate 7-line blocks, cross-file private access, `_process`/`await`/tween patterns) plus spot reads. Findings there are only the ones those measurements and reads support.

## Overall health

This is a disciplined code base for something grown by many small owner-feedback batches. Typing is excellent: of 2,708 functions, none lacks a return type and only 13 have an untyped parameter. Components are small `RefCounted` objects wired through one coordinator (GameScreen), view-to-effect separation is real (FxPlayer never owns state, the board always renders its final state first), and the FxPlayer bookkeeping (`new_tween`, `tail_tween`, `add_cleanup_on` with weakrefs, `finish_all`) is a sound design that most effects follow. Exact copy-paste is rare: only 18 duplicate 7-line blocks exist in the whole area. The worst parts are structural. `game_prompt_banner.gd` (3,005 lines) is four or five modules in one file, with about 25 dead members and a layout engine that settles by waiting a fixed number of frames. `FxPlayer.play` is one 312-line function with untyped positional arrays. `CardDetailsPanel` carries a complete second (non-Gilt) render path that the product never uses. Components reach into each other through `gs` and through each other's public-but-internal fields. I found one proven bug (toast timer), two suspected races and several smaller suspected ones. The dead-code tail (about 60 constants, about 30 functions, about 25 more that only tests call) is the cheapest clean-up.

Items are ordered by value (bug fixes and big deletions first).

---

### MATCH-01 A repeated toast is cleared early by the first toast's timer
type: bug      status: PROVEN
where: src/ui/game/game_prompt_banner.gd:2809-2829 (timer at 2822-2829)
problem: `show_toast` ends a toast with a `SceneTreeTimer` whose callback tests `toast.text == text`. The text is used as the identity of the toast. Showing the same text twice (the likely case: "Cannot overpay", "Not enough AP", any refused click repeated) means the first timer clears the second toast early. Proof on the frozen copy: a headless script built a `GameScreen`, called `show_toast("Same text", ..., 0.3)`, waited 0.2 s, called `show_toast("Same text", ..., 0.5)`, waited 0.2 s more (t=0.4, the second toast has 0.3 s left) and read `toast.visible`: it printed `false`. The fade tween (line 2819) is also never killed, so two fades fight on a rapid repeat.
change: add `var _toast_gen := 0` to GamePromptBanner. `show_toast` increments it, captures `var gen := _toast_gen` and the timer callback tests `gen == _toast_gen`. Use `UIStyle.restart_tween(toast, &"toast_fade")` for the fade. `hide_toast` (called by `GameScreen.send`) also bumps the counter so a stale timer can never fire into a later toast. Same pattern GameScreen already uses with `_held_gen`.
gain: one bug class (text-as-identity timers) gone; the toast lasts its full time.
risk: low. Covered by tests/integration/ui/ui_fb08_prompt_test.gd (toast tests at lines 340-367); add a repeat-text case.
behaviour: none (fixes the bug; a repeated toast now lasts its full time).

### MATCH-02 CardDetailsPanel keeps a whole second render path that the product never takes
type: dead      status: PROVEN (product), tests still use it
where: src/ui/board/card_details_panel.gd:65 (`gilt` flag), 177-204 (`show_card` branch), 745-1260 (`_build_identity`, `_build_stats`, `_build_modifiers`, `_stat_tile`, `_plain_stat_tile`, `_build_rules`, `_rule_block`, `_build_abilities`, `_build_statuses`, `_cost_chip`, `slim_digits`...), plus the flags `construction`, `slim_stats`, `block_pad`, `raised`, `compact`, `text_scale` paths that only that code reads
problem: the only product construction is `game_details.gd:121-124`, which sets `gilt = true` and `art_crop = true`. Its doc comment says "the other panels keep the older look until their screens move"; they have moved (Collection uses `CardInfo`, StatusHelp calls only the static helpers). Everything under `if gilt: _show_gilt(...)` is the live path. The rest is a parallel implementation of the same sections: `_gilt_abilities` and `_build_abilities` are line-for-line the same 15 lines (the duplicate-block scan flagged lines 602-617 against 1140-1155), `_gilt_stat`/`_stat_tile`, `_gilt_statuses`/`_build_statuses`, `_gilt_section`/`_rule_block`. About 25 of the 34 `CardDetailsPanel.new()` calls in tests build it with `gilt = false` and assert on the old layout, so those tests protect code nobody can reach.
change: delete the non-Gilt path and the flags only it reads; make Gilt unconditional (drop `gilt`; `show_card` calls `_show_gilt`). Keep the static helpers other files call (`split_timings`, `split_once_per_turn`, `timing_color`, `status_color`, `block_style`, `caption_icon`, `identity_chips`, `cost_box_info`, `stat_changed`, `modifier_parts`, `change_parts`, `is_unit_view`) and the shared `_rules_mention`, `_lbl`, `_heading`, `_chip` only if the Gilt path or those statics use them. Move or delete the old-layout tests with it.
gain: about 350-450 lines out of a 1,419-line file, one place to change the sections, and the 15-line abilities duplicate disappears.
risk: medium: roughly 25 test constructions assert the old layout (tests/unit/ui/card_details_test.gd, ui_details_dead_space_test.gd, ui_details_short_stats_test.gd, feedback_batch2_2026_12_03_test.gd, ui_feedback_2026_12_07c_inspect_test.gd and others) and must be ported to `gilt = true` or removed. The dev screenshot driver src/dev/rules_ribbons_panes_shots.gd already uses Gilt.
behaviour: none.

### MATCH-03 game_prompt_banner.gd is five modules in one 3,005-line file, and other components depend on its statics
type: structure      status: n/a
where: src/ui/game/game_prompt_banner.gd (whole); dependants: game_selection.gd:54-55, 336, 393-399; game_keyboard.gd; prompt_options_modal.gd; prompt_plate.gd; game_details.gd; campaign/campaign_map_screen.gd; widgets/draft_slots.gd
problem: the file holds (a) pure prompt rules (`mentions_for`, `is_decline`, `is_main_answer`, `exact_payment`, `payable_option`, `would_overpay`, `declare_cards`, `split_title`, `short_question`, `status_key_of`, `is_type_choice`, `well_groups`, `option_source`); (b) widget builders and inner classes (`type_button`, `status_button`, `tinted_button`, `stance_button`, `decline_button`, `AnswerTile` 200 lines, `TrapChevron`, `MentionArrow`, `DirectToken`, `StanceGlyph`, `ToastLabel`); (c) the layout/fitting engine (`place_banner`, `_size_banner`, `_fit_*`, `_refit_trap`, `_check_side_fit`, `_settle_well`, the `_compact_key`/`_tight_key`/`_side_overflow_key`/`_tile_key` state machine); (d) the pending-choice banner proper (`render`, `_render_banner`, `_render_tray`); (e) toast, wait notice and log toasts (`show_toast`, `place_toast`, `on_status`, `show_log_toasts`, 2762-3005). `GameSelection` (the click handler) calls `GamePromptBanner.payable_option`, `would_overpay`, `is_decline`, `DECLINE_LABELS`; there are 32 files referencing `GamePromptBanner.` statics. The rules in (a) have no UI in them, yet live in the UI class that also builds the Gilt buttons. `_render_banner` is 144 lines with about 12 branches and `build` is 104 lines.
change: extract (a) to `src/ui/game/prompt_rules.gd` (`class_name PromptRules`, all `static`, no Node use); (b) to `prompt_buttons.gd` (+ `answer_tile.gd`, `toast_label.gd` for the big inner classes); (e) to `game_toast.gd` (a component like GameChat, owned by GameScreen: `gs.toast.show(...)`). Keep `GamePromptBanner` as (c)+(d). Leave one-line forwarders (`static func is_decline(l): return PromptRules.is_decline(l)`) only if the 32 referencing files cannot be updated in the same change.
gain: the largest file drops to about 1,300 lines; `GameSelection`/`GameKeyboard` stop depending on a Node-building class; (a) becomes unit-testable without a GameScreen; the toast gets its own generation counter (MATCH-01) in one place.
risk: medium-high by size, low by logic (moves only). Tests: ui_fb08_prompt_test, ui_match_batch_a5_test and the 30 other files that name `GamePromptBanner.*`. Do it as a pure move first, rename second.
behaviour: none.

### MATCH-04 FxPlayer.play is one 312-line function over untyped positional arrays
type: structure      status: n/a
where: src/ui/fx/fx_player.gd:318-629; `_prehide` 861-867; consumers 612-629
problem: `play` has about 36 `match`/`if` arms, a dozen local accumulators (`t`, `attack_end`, `fizzle_cue_t`, `claimed`, `serpent_owned`, `mats`, `status_next`, `holds`, ...) and builds `sched` as untyped arrays `[time, Callable, tag, inner_seconds]` whose length varies: `_prehide` appends `[t, fn]` and callers then do `sched[-1].append("tag")`; the sound entries append a 4th field; the consumer reads `sched[i][3] if size() > 3` and `sched[i][2] if size() > 2`. A mistyped index or a forgotten tag silently produces a wrong time or an empty tag. `holds` is the same trick (`[index, seconds]`, indexed `[0]`/`[1]`). The comments on single arms are 3-6 lines of owner history ("Owner (7 Dec)", "item 4 (7 Dec audit)").
change: add `class FxStep: var at: float; var fn: Callable; var tag: String; var inner: float` and `class FxHold`. Split into `_plan_sound(ctx, e, i)`, `_plan_attack`, `_plan_summon`, `_plan_status`, ... each a small method on a `PlanCtx` (RefCounted holding `t`, `attack_end`, `claimed`, `serpent_owned`, `mats`, `sched`, `holds`). `play` then reads: prepare context, loop calling the planner for `e["k"]`, then compress and schedule. The scheduling maths (`kc`, `shift`) becomes a pure static `FxStep` list to times function that tests can call directly (today they read `last_plan`, which exists only for them).
gain: no function above 50 lines in this file; the step shape is checked by the parser; the per-kind rules sit beside their kind.
risk: medium: ordering is subtle (holds, the compression, `_note_attacks` before `_lethal`). Covered by the fx_* unit suites that assert `last_plan` (fx_k4_trap_window_attack_test, fx_serpent_timing_test and the L4 queue suites). Keep `last_plan` output byte-identical as the acceptance check.
behaviour: none.

### MATCH-05 Dead members inside GamePromptBanner
type: dead      status: PROVEN
where: game_prompt_banner.gd:187, 331-336, 1647-1648, 2081 (`banner_name`); 211-212, 448-453, 597-598, 2065 (`subject_name`, `subject_text`); 930, 974-978, 982-983, 989-990 (`peek` parameter); 1656-1661 (`what`, `_w`); 243, 1638, 2071-2072, 1929-1942 (`decline_pair`, `pair_fits`); 1912 (`_has_activate`); 2231 (`type_fill`); 1961 (`list_button` second parameter); 156 (`TRANSFORM_HOW`); consts at 7-21, 37 (`TRAY_GAP`, `TRAY_PAD`, `TRAY_MAX_COLS`, `TRAY_MIN_W`, `SUBJECT_LINES`, `SUBJECT_LINES_COMPACT`, `SUBJECT_LINES_NARROW`, `BANNER_BREATH`)
problem:
- `banner_name`, `subject_name`, `subject_text` are hidden labels "kept for callers; never shown" (owner removed names in the prompt on 5 Dec). A grep of src and tests finds one reader: tests/integration/ui/ui_match_batch_a5_test.gd:202 reads `subject_name.text`. They are built, parented, sized (`add_theme_font_size_override`) and measured on every render for nothing.
- `_mention_figure(e, peek := false)` has one caller (line 729) which never passes `peek`, so the `peek` branches (gap spacer, Gilt eyebrow caption, Gilt heading name, `CardShadow`, hover peek connections) are unreachable: about 20 lines.
- `decline_pair` is only ever assigned `null` (1638), so `is_instance_valid(decline_pair)` at 2071 is never true and `pair_fits` is called only by one test (ui_fb08_prompt_test.gd:178-189).
- `var what` / `var _w := what` (1656, 1661) compute a string and discard it. `_has_activate`, `type_fill`, and the eight constants have no reader. `TRANSFORM_HOW` is the hint text the owner removed (line 1665 says so) and it conflicts with the show-don't-tell rule.
change: delete them; change the one test to assert on the headline/card instead of `subject_name`; drop `list_button`'s `_full` argument and `_mention_figure`'s `peek`.
gain: about 120 lines and three nodes less per prompt; nobody has to ask "can this label show?" again.
risk: low. Tests: ui_match_batch_a5_test.gd:202, ui_fb08_prompt_test.gd:178-189.
behaviour: none.

### MATCH-06 Dead and test-only symbols across the rest of the area
type: dead      status: PROVEN (no caller in src, tests, tools, data, scenes or by-name strings; a script counted every token in all .gd/.tscn/.json files)
where:
- Functions with no caller anywhere: `Music.current_mode`, `Music.current_track` (audio/music.gd:68, 73); `PileStack.medal_radius`; `CardLayouts._lip`, `draw_power`, `draw_set_name`, `draw_square`, `draw_tall`, `engraved_mark`; `CardOverlays.ready_badge_draw`; `CardWidget.draw_back_art`; `CursorSkin.is_suspended`; `FieldGeo.unit_block`; `FxBanner.show_game_over` (fx_banner.gd:57; FxGameEnd plays the end); `DeckSelectView.restore_scroll` ("kept for callers of the old modal", deck_select_view.gd:591) and `set_foot`; `FitCard.show_view`; `GameActionRow.set_lit`; `GameLog.crown_texture`; `GameMenu.audio_controls`; `GameRewardPanels._ledger`; `GameSeriesOverlay._card_flow`, `_dominant_race`, `_dominant_types`, `deck_waiting`; `RewardRow.set_icon_size`; `UIStyle.display_controls`, `full_rect_margin`.
- Constants never read in code (tests included for most): `FieldGeo` DETAILS_H, DETAILS_Y, LOG_H, TURN_H, TURN_Y, ZONE_ICON, ZONE_ICON_PX, SET_CARD, RAIL_W; `CardLayouts` ZONE_FILL_A, ZONE_LIP, ZONE_RECESS_A, ZONE_RIM, ZONE_SHADOW_A, ZONE_SHADOW_PX, MARK_K; `CardOverlays` BOUNCE_PX, TARGET_PERIOD_MS; `UIStyle` BACKDROP_TILE, BASE_THEME, DEPTH_MODAL, DEPTH_MODAL_GLOW, DEPTH_MODAL_GLOW_PX, DEPTH_TABLE, SAFE_PAGE, STATUS_LINK_ON_LIGHT, STATUS_SHORT, ZONE_TINT; `UiLayers.TRAY`; `GameLog` CROWN_PX, LOG_GRAIN, LOG_PAD; `GameSeriesOverlay` DECK_SORT, DRAFT_HOVER_SCALE, LOSER_SCORE_ALPHA, WAIT_W; `DeckSelectView` BOT_PICK_TEXT, CONFIRM_FOOT_H, GRID_CARD; `GameBoardView.POWER_W`; `GameCursor.OWN_MODES`; `PromptOptionsModal.CHROME_H`; `PileStack.BACK_AT`; `DetailsEmptyArt.LINE_A`; `SacrificeVignette.HINT`; `CardWidget.BIG_KINDS`; `DeckBuilder.ROW_PREVIEW`; `GameRewardPanels.BASIC_GAP_COMPACT`.
- Called only by tests (dead in the product): `Sfx.has_asset`, `_reset_hover`, `_reset_limiter`, `set_agent_muted`; `ApGems.ap_text`; `DuelControls.prompts_on`, `sacrifice_engaged`; `HpVial.clamp_hp`, `tick_values`; `PileStack.dashed_rect`; `PlayerEffects.tip_text`; `PlayerPlate.hp_capacity`; `CardBack.is_painted`; `CardLayouts.jewel_outlines`; `GiltCardFace._back_layout`, `_layout_at`, `_layout_k`, `back_plan` (23 test uses); `CardWidget.last_draw_scale`; `CursorSkin.anim_frame`, `force_size`, `press_step`, `set_press_shape`, `uninstall`; `DeckBuilder` can_add_shown, cards_to_counts, catalogue_sorted, curve_values, deck_widget, hover_preview, name_error, stats_button, type_values, visible_cell_count; `FxSummon.charge_delay`, `settle_end`, `vignette_end`; `DeckSelectView.drafted_counts`; `GameAppendix.openness`; `GameCombatPreview.has_eternal`; `GameRewardPanels.equal_size`, `section_caption`, `toggle_remove`; `GameSeriesOverlay._key_cards`, `sidebar_live` (constant `false`).
problem: roughly 30 dead functions, 60 dead constants, 40 test-only functions. Several are leftovers of removed designs ("the old modal", Pointer zones in `CardLayouts`, the old top strip geometry in `FieldGeo`). The test-only ones are not wrong to keep, but a reader cannot tell a product API from a test seam.
change: delete the first two groups. For the third, delete when the test only asserts the helper itself; keep the few that are real test seams (`Sfx._reset_*`) and mark them `## Test seam.`. False positive to skip: `LogFreshFx._process_custom_fx` is a RichTextEffect virtual.
gain: about 600 lines out, and `UIStyle`/`FieldGeo` stop advertising constants that nothing uses (a future edit of `FieldGeo.LOG_H` currently changes nothing).
risk: low for the first two groups (compile check plus the full suite); medium for the third (many tests).
behaviour: none.

### MATCH-07 Prompt layout escalation can skip levels: several 6-frame coroutines per prompt resume together
type: patch      status: PROVEN (the three coroutines); the skipped level is NOT proven, so this is not claimed as a bug
where: game_prompt_banner.gd:1971-2049 (`place_banner`, `_check_side_fit`); callers 1763, 2038, 2049, 2428, 2434, 2500, 2551, 2643; game_screen.gd:301
problem: every `place_banner()` in the side-column case starts `_check_side_fit(key, bottom)`, which awaits 6 frames and then, if the panel still overruns the column, advances one step of the ladder compact, tight, top strip (`_compact_key`, `_tight_key`, `_side_overflow_key`) and calls `place_banner()` again. A single prompt render already calls `place_banner` three or four times in the same frame (`_render_banner`, `update_banner_sub` twice, `_render_tray`, plus `_relayout` on resize), all with the same key. They resume in the same frame; the panel has not settled (HousePanel.fit takes frames), so each sees the overrun, and the first sets `_compact_key`, the second `_tight_key`, the third `_side_overflow_key`: one overrun reading takes three steps and the prompt can land in the top strip over the board although the compact layout would have fitted. There is no generation guard (`_settle_well` has one: `_well_settle_gen`). Second pass: a headless probe on the frozen copy (`Engine` counters around `_check_side_fit`, one confirm prompt rendered) showed ONE prompt render starts 3 coroutines (`started=3`), which resume in frames 5 and 6 (1 + 3 resumes counted, the fourth is the relayout). So the redundancy is PROVEN. The escalation itself never ran: the headless window is 1351 px high, a 22-option prompt and a 3-line headline both left `_compact_key`, `_tight_key` and `_side_overflow_key` at 0, so whether a real overrun is read by two coroutines before the first placement has settled needs a windowed run, which the brief forbids. Not a bug until shown.
change: give `_check_side_fit` the same guard as `_settle_well`: `_fit_gen += 1` at the start of every `place_banner`, the coroutine returns if `gen != _fit_gen` after the wait. Only the last placement per frame then advances one step.
gain: one escalation step per settled overrun; fewer needless top-strip fallbacks on small windows; the state machine becomes predictable.
risk: medium: this changes when the fallback is taken. Verify with the existing tutorial/Trap prompt screenshots at 1280x720 and the ui_fb08 prompt layout tests.
behaviour: none for a window where the prompt fits. If the skipped step happens in small windows, the guard turns the top-strip jump into a bug fix (the prompt then stays in the left column); the coordinator should have that checked in a windowed run at 1000x520.

### MATCH-08 Layout is settled by waiting a fixed number of frames
type: patch      status: n/a
where: game_prompt_banner.gd:2033-2034 (6 frames), 2543 (5 frames); game_series_overlay.gd:168 (1 frame); game_menu.gd:929-930 (2 frames, fine: flushes a network command); deck_select_view.gd:591-592 (2 frames, dead, see MATCH-06); game_details.gd:492 (1 frame); HousePanel.fit "measures itself in passes after layout"
problem: "wait N frames until the container has settled" is a patch for not knowing when `minimum_size_changed` has stopped. 5 and 6 are tuned values; a slower frame or a deeper tree makes them wrong and they are the reason MATCH-07 can happen.
change: have `HousePanel.fit` emit a `settled` signal when its measuring passes end (it already knows), and let `_check_side_fit`/`_settle_well` await that. One mechanism instead of three magic numbers.
gain: removes two magic numbers; the fit steps run exactly when the panel is final.
risk: medium; needs MATCH-07 first. Tests: ui_fb08_prompt_test, the HousePanel fit tests.
behaviour: none.

### MATCH-09 Components reach through `gs` into each other's state
type: structure      status: n/a
where: `gs.` references per file: game_series_overlay 117, game_prompt_banner 104, game_selection 83, game_details 72, game_reward_panels 69, game_board_view 69, game_menu 57, game_targeting 48. Examples: game_prompt_banner.gd:493-512 (`peek_card`/`end_peek` save, overwrite and restore `gs.selected_uid` and `gs.details.log_card`), 857-859 (`gs.targeting.hover_opt = idx`), 1622 (`gs.overlays.overlay.visible`); game_selection.gd:408-460 (`cancel` knows ten components: inspect, prompt options, method picker, dialog, menu, pile popup, details pile, settings, spectate, sacrifice); game_keyboard.gd:34 (`overlays.decks.bot_stage() and overlays.overlay.visible and not gs.menu.settings_popup.visible ...`); game_screen.gd:716 (`hover_blocked()` ORs eight components' `visible` flags)
problem: the "what does the Card Details panel show" priority (selected card, then hovered pane card, then log card) lives in three places: `GameDetails.render`, `GamePromptBanner.peek_card/end_peek`, `GameSelection.select`. The banner has to remember and restore two fields it does not own, and the restore has special cases (`end_peek` only restores `selected_uid` if it is still -1 and the card still exists). Esc/cancel and "is something covering the board" are lists that must be updated by hand in each component when a new modal appears (the 18 Dec leave panel and wide-window work added entries in several places).
change: (1) give GameDetails `peek(card: Dictionary)` / `end_peek()` that own the override; the banner calls them with its widget's view and keeps only `_peek_w`. (2) Add a tiny dismiss stack on GameScreen: `register_dismissable(c: Callable)`; each modal registers a `close_if_open() -> bool` and `GameSelection.cancel` walks them in order (the order it has today). (3) `GameScreen.hover_blocked()` asks a `blocks_board() -> bool` interface of the same registered components instead of naming their node fields.
gain: adding a modal means one registration, not edits in `cancel`, `hover_blocked`, `handle_key`; the details priority has one owner.
risk: medium: ordering in `cancel` is behaviour. Cover it with a table test of the current order (existing: ui_fb08_prompt_test, feedback batch tests for F22 "back" sounds).
behaviour: none.

### MATCH-10 Private members of other classes are used across files
type: structure      status: PROVEN (grep)
where: `pt._xf` (CardPainter) at card_widget.gd:726, card/gilt_card_face.gd:259, 305, card/card_rules_back.gd:154; `GiltCardFace._vgrad_in` at card_rules_back.gd:94; `FxSummonArt._in` at fx_serpent.gd:194, fx_summon.gd:325; `PickPips._hex` at cost_pips.gd:124, 128; `CardArt._radial_tex`, `_glyph_kind` at card_thumb.gd:56-57; `GameSeriesOverlay._show_deck` at game_reward_panels.gd:966 and `_lift` at game_details.gd:1023; `GameHandView._syncing` at game_hover_controller.gd:282; `HpVial._draw_overlay` at hp_vial.gd:229; `GiltModal._place` at game_series_overlay.gd:440; `CardBrowser._cells` at deck_builder.gd:915, 1070; `Sfx._apply_focus_mute` at audio/music.gd:73; `ScrollArea._top`/`_bot` at game_prompt_banner.gd:360; `MainMenu._run_stat` at game_reward_panels.gd:1798, game_sidebar.gd:482 (and campaign_event_screen.gd:135)
problem: 14 classes expose a leading-underscore member that other files call or read. Renaming one inside its own file breaks another file at runtime (GDScript only finds it when that line runs).
change: drop the underscore and add a doc comment (`CardPainter.xf`, `FxSummonArt.ease_in`, `PickPips.hex`, `GameHandView.is_syncing()`, `GameSeriesOverlay.lift_card`, `ScrollArea.set_fade_tint(c)` ...). For `MainMenu._run_stat` see MATCH-13. Calls from a class to its own `static` helper in the same file are fine and not listed.
gain: renames are checked by search; 25 call sites stop depending on a convention they break.
risk: low (mechanical); the full suite catches typos.
behaviour: none.

### MATCH-11 Radial-gradient textures and "dim the window" vignettes are rebuilt by hand in at least seven places
type: duplication      status: n/a
where: fx/fx_player.gd:696-720 (`screen_flash`) and 769-800 (`vignette`); fx/fx_part.gd:44-65 (`_make_backdrop`); fx/fx_strike.gd:564-582 (`_vignette`); fx/coin_flip.gd:220-235; fx/fx_status_art.gd:60-70; card/card_art.gd:285-309 (`_radial`, `_radial_tex`); outside the area: series/post_game_screen.gd:861, collection/card_spin_fx.gd:71 (`radial`), campaign/*, menu/menu_card_fan.gd (16 `FILL_RADIAL` sites in src/ui)
problem: each repeats `Gradient.new()`, `set_color`, `add_point`, `GradientTexture2D` with `fill_from (0.5,0.5)` / `fill_to (1.0,0.5)`, width and height, and in four of them the same 7 lines to wrap it in a `TextureRect` (`EXPAND_IGNORE_SIZE`, `STRETCH_SCALE`, mouse ignore). The duplicate-block scan finds the 7-line gradient setup identical in fx_player, fx_strike and coin_flip. `CardSpinFx.radial(c)` already exists as a one-argument version and nobody else uses it.
change: add `GiltDraw.radial_texture(stops: Array[Color], offsets: Array[float], px: int = 256, centre := Vector2(0.5, 0.5)) -> GradientTexture2D` and `GiltDraw.radial_rect(tex, size) -> TextureRect` (or one `FxPlayer.dim_rect(...)` for the three window-sized ones); all sites call it. Cache by key like `CardArt._radial_cache` does so a vignette is not regenerated per play.
gain: about 120 lines removed; one place for the "no mouse, scale, ignore size" settings (the TextureRect missing `mouse_filter` was the usual way these went wrong); the 256x256 texture is made once per colour instead of per effect.
risk: low. Visual: the fx screenshot drivers (src/dev) and fx unit tests.
behaviour: none.

### MATCH-12 Four near-identical chip/pill builders with small numeric differences
type: duplication      status: n/a
where: ui_style.gd:958 (`UIStyle.chip`), game/game_ui.gd:55-65 (`GameUi.pill`), board/card_details_panel.gd:1399-1419 (`_chip`), game/game_details.gd:791-811 (`_row_chip`)
problem: each builds a `PanelContainer` with a `UIStyle.flat(dark(col), col, 1, radius)` box, small margins, optional `CardDetailsPanel.Mark` shape and a label. They differ only in radius (9 vs 10), margins (6/7/0/1 vs 7/8/1/2), separation (4 vs 5), font and fill darkening (0.62 vs 0.6, strong 0.5 vs 0.45). Those differences are the patches: each was copied and nudged until it looked right in its panel.
change: one `UIStyle.chip(text, col, opts)` (or `Gilt.tag`, GiltTag already exists in gilt/gilt_tag.gd) with a `size` token ("sm"/"md") instead of per-copy numbers; the details panel and the pile rows pass their size. Remove `_chip` and `_row_chip` (the former also disappears in MATCH-02).
gain: about 50 lines; the colour recipe is stated once.
risk: low-medium: pixel differences. Needs screenshots of the pile rows and the details pane before/after.
behaviour: CHANGES only if the numbers are unified (a 1 px margin shift in chips). If each size keeps today's numbers, none.

### MATCH-13 Shared helpers live inside screens, so widgets and campaign import match and menu code
type: structure      status: PROVEN
where: `MainMenu._run_stat` (menu/main_menu.gd:1706) used by game_reward_panels.gd:1798, game_sidebar.gd:482, campaign/campaign_event_screen.gd:135; `DeckSelectView.gilt_scrollbar` (game/deck_select_view.gd:599) used by game_series_overlay.gd:479, game_reward_panels.gd:1364, menu/history_screen.gd:90, widgets/deck_view.gd:127, deck_select_view.gd:261, 825
problem: a 1,856-line menu screen and a deck-draft view are the owners of a stat-icon row and of a scrollbar style. `widgets/` (a lower layer) depends on `game/` and `menu/` (higher). The scrollbar function also duplicates the house look that `UIStyle.apply_scrollbar_theme` (ui_style.gd:979) already provides through the theme, but with different literal colours (`Color(0.788, 0.631, 0.369, 0.08)` ...) and width (6 vs 8 px track), so two scrollbar looks exist.
change: move `_run_stat` to `widgets/run_stat.gd` (`RunStat.make(icon, value)`); move `gilt_scrollbar` to `UIStyle.apply_thin_scrollbar(sc)` (same body). Whether to fold it into the themed bar is an owner decision.
gain: no widget imports a screen; one scrollbar style per file; MainMenu loses a static used from three other screens.
risk: low. Tests: grep shows ui tests calling `DeckSelectView.gilt_scrollbar`: re-point them.
behaviour: none (moves). Unifying the two scrollbar looks would be CHANGES.

### MATCH-14 Dictionaries as records with two spellings of the same key, and a text protocol for prompt options
type: practice      status: n/a
where: hover/selection items `{key, w, holder, uid, kind, own}` built by `GameHoverController.make_item` (game_hover_controller.gd:50) while the same widget sits in hand items under `"widget"` (`hand.items[uid]["widget"]`, game_keyboard.gd:143, game_selection.gd:168, 282) and slot items under `"widget"` (game_selection.gd:286); 41 reads of `["widget"]`/`hv["w"]` in game/board/field/fx; pending-choice `pd` read with string keys in 69 `"kind"` and 25 `"mine"` sites; option meaning decided by label text: `is_decline` (`"Pass"`, `"No"`, `"Skip"`, prefixes `"Pass "`, `"Skip "`, game_prompt_banner.gd:685), `label == "Yes"`, `begins_with("Activate")` (1789, 1717), `label == "No type"` (2171), `stance_of("Attack...")` (2257)
problem: `hv["w"]` versus `slot["widget"]` is an invitation to a silent `null` (Dictionary `[]` on a missing key is an error only at runtime on that line, `.get` gives null and the next call crashes). The prompt protocol means a changed engine label ("Skip" to "Decline", or any localisation) silently changes which button is Enter's main answer, which is a decline, and what Esc skips (`GameSelection.skip_option`), with no compile or test failure unless a test happens to pin that string. `MatchEngine.SACRIFICE_YES`, `TRANSFORM_YES` and `EffectEngine.TRAP_PASS_TURN` show the right direction for three labels and stop there.
change: (1) `class HoverItem` (`key, widget, holder, uid, kind, own`) used by hover, selection, keyboard and sacrifice; one name for the widget. Keep the public `hand.items` as it is until after. (2) Ask the engine for an `"role"` field on each option (`"decline"`, `"accept"`, `"decline_turn"`) alongside the label, and have `PromptRules.is_decline` read it with the current label rules as the fallback. The engine side is outside this review's area.
gain: (1) a typo in a key becomes a parse error; (2) the label wording is no longer behaviour.
risk: (1) medium (about 40 sites, covered by hover/selection tests); (2) medium-high (cross-module, change engine and view).
behaviour: none.

### MATCH-15 Per-frame polling that could follow events
type: practice      status: n/a
where: game_screen.gd:812-824 (`_process`: `targeting.update_arrow`, `cursor.update`, `spectate.process`, `hover.update`, `preview.update`, `fx` pump); game_hover_controller.gd:135-166 (`update`), 98-109 (`over_modal`: `get_tree().get_nodes_in_group` allocates a fresh array every call, called from `update` and again from `items_under`), 264-282 (`settle_hand` loops all hand items with `get_meta` every frame); 17 files define `_process` (list: card_widget.gd:529, field_button.gd:341, pile_stack.gd:148, ap_gems.gd:227, player_plate.gd:430, hp_vial.gd:261/661, juicy_button.gd:67, cta_cue.gd:38, zone_ring.gd:29, details_empty_art.gd:45, wait_notice.gd:223, transform_compare.gd:131, game_sidebar.gd:599, game_details.gd:1146, TrapChevron 1216, ToastLabel 2991)
problem: hover is recomputed each frame with the pointer not moving, with a loop over every hand holder and every slot holder (`items_under`) and a `get_global_rect` per node; `settle_hand` is a #27 patch that polls "is any card still marked raised". Each breathing pulse (ready badge, selection corners, trap chevron, CTA, zone ring, focus ring) has its own `_process` calling `queue_redraw`; the focus ring and a few `_draw`s allocate StyleBoxFlat objects per redraw (juicy_button.gd:86, 111; 12 more `_draw*` with 1-2 allocations). I did not profile it; with about 25 hand cards plus 15 slots the hover loop is small, but it runs for the whole match and in a windowed build with Fx busy it is the first place to look.
change: run `hover.update` and `settle_hand` only when the pointer moved or the layout changed (GameScreen `_input` already sees `InputEventMouseMotion`; mark `_hover_dirty`), keep the 0.12 s close-delay timer as the only per-frame bit. Replace the group lookup with a cached `_modals: Array[Control]` filled on `add_to_group`. Add one shared `UiPulse` autoload-free helper (a static `Time` phase read inside `_draw`, with a single `RenderingServer.frame_pre_draw` request) if profiling shows redraw cost; otherwise skip.
gain: removes the steady per-frame loops while idle; fewer allocations.
risk: medium: hover is delicate (F06, FB-13, D2 are all about hover edge cases) and the hover tests are many; profile before and after, do not do this blind.
behaviour: none intended.

### MATCH-16 Keyboard input has two entry points; appendix Esc/Accept handled in three places
type: patch      status: PROVEN (the double dispatch); the suspected leak is NOT reproduced: not a bug
where: game_screen.gd:755-765 (`_unhandled_input` calls `keyboard.handle_key` for every key press), 767-795 (`_input` calls it for `GameKeyboard.takes(ke)` keys); game_appendix.gd:436-462 (`KeyScroll._unhandled_input` also handles `ui_cancel` and `ui_accept`); game_screen.gd:777 (appendix Esc in `_input`)
problem: `_input` already offers each taken key to `handle_key` (Tab, arrows, Accept, Cancel), after guards for `is_visible_in_tree`, the dev window typing and chat typing. `_unhandled_input` then calls `handle_key` again for the same event if nothing consumed it, without any of those guards. Keys that reach it are exactly the taken ones (any other key makes `handle_key` return false). While the chat box or dev window is the typing target, `_input` returns early on purpose ("no key is a game shortcut"), but a Tab or arrow a LineEdit does not consume reaches `_unhandled_input` and `handle_key`, which can cycle the selected card (Tab) or move the keyboard action focus. Second pass probe (frozen copy, headless, a local series with the chat panel open, `typing()` true, 4 keyboard cards): Tab, Down and Up each left `selected_uid` and `kb_uid` at -1. Tab is consumed by GUI focus navigation before `_unhandled_input`, and the arrow keys cannot act without `kb_uid`. So typing in chat does not move the selection and this is only redundancy. Separately, the appendix closes on Cancel in `_input` (777) and again through `KeyScroll`'s `ui_cancel` (452), and its Accept toggles all sections in `KeyScroll` while `GameKeyboard.handle_key` returns false for it only because of an `EnterKey.top`/`appendix.is_open()` check at game_keyboard.gd:49, an ordering dependency spread over three files.
change: delete the key branch of `_unhandled_input` (keep the right-click cancel) or give it the same guards and make `_input` the only owner of match keys; make the appendix key handling live in one place (either `GameAppendix.handle_key(e) -> bool` called from `_input`, or KeyScroll only).
gain: one path for match keys; typing in chat can never move the board selection; the appendix rule is findable.
risk: medium: input order changes. Tests: keyboard tests (ui_fb* #10/#21 Enter tests), appendix_shield_2026_12_09_test.gd, ui_b1_appendix_folds_2026_12_10b_test.gd.
behaviour: none.

### MATCH-17 One-shot `process_frame` lambdas capture nodes that may be freed; the same reveal block is written twice
type: duplication      status: PROVEN (error log with a trigger; no player-visible effect)
where: game/game_reward_panels.gd:1119-1123 and 1151-1155 (identical blocks in `_draft_pane` and `_claim_pane`); compare game/deck_select_view.gd:991 and card_widget.gd:560, 569 which bind a method (safe)
problem: `gs.get_tree().process_frame.connect(func(): if is_instance_valid(offer): offer.reveal(0.0), CONNECT_ONE_SHOT)`. If `offer` is freed before the next frame (the page re-renders twice in a frame), Godot still calls the lambda with a null capture and logs `ERROR: Lambda capture at index 0 was freed. Passed "null" instead.` I reproduced this on the frozen copy with a 10-line headless script (the `is_instance_valid` guard inside does not prevent the error, as FxPlayer.add_cleanup_on's own doc comment says). Second pass trigger, PROVEN headless: render the rewards stage with a draft offer, then call `gs.overlays.refresh()` twice in the same frame (`GameRewardPanels._after` does `refresh()` after the view that `_send_take` already rendered). Output: `ERROR: Lambda capture at index 0 was freed. Passed "null" instead.` once, then the screen is fine. It is an error-log line only, a player sees nothing, so this is not a bug; it is noise that hides real errors in a log. The blocks are copies: hide the cards, remember the signature, reveal after a frame.
A third copy exists in `deck_select_view.gd:985-992` (`_reveal_when_laid_out`) and it already uses the safe `bind` form: the three should be one method.
change: put it on `SpoilsOffer`: `func reveal_next_frame()` that does the hide (`modulate.a = 0` unless Reduce motion) and `get_tree().process_frame.connect(reveal.bind(0.0), CONNECT_ONE_SHOT)` (a bound method on a freed object is dropped by the engine, no log). Both panes call it.
gain: two blocks (14 lines) to one method; no error log on fast re-render.
risk: low. Tests: reward panel tests (ui_*reward*).
behaviour: none.

### MATCH-18 Opening sequence (coin, shuffle, deal) is spread over GameScreen with mixed static and instance state
type: structure      status: PROVEN (the inconsistency); not a player-visible bug
where: game_screen.gd:133-147 (`_coin_shown`, `_start_heard` static; `_deal_shown` instance), 500-601 (`_maybe_coin_flip`, `_maybe_game_start`, `_place_coin`, `coin_playing`, `_coin_gone`, `_maybe_opening_deal`, `_deal_after_coin`)
problem: about 100 lines of "what plays when a game opens" sit in the coordinator with three "has this been shown" sets: two are static (survive a rebuilt screen, never cleared, grow for the life of the process) and one is per-instance. A screen rebuilt for the same series therefore does not replay the coin or the game-start sound but does replay the game 2+ opening deal (hands hidden, then dealt). `_deal_after_coin` guards re-entry with `_shuffling` and `hand.layer.modulate.a >= 1.0`. Trigger: leave a series to the menu and resume it mid-series (Main rebuilds the screen); `_deal_shown` is empty so a game 2+ turn-1 view replays the deal. Second pass probe: a screen built for a series at game 2, turn 1, then a second screen built for the same `save_id`: `_deal_shown` was empty on the new one and the hand was hidden again (alpha 0.0, deal replays); `_coin_shown` still held the key and the coin node was not shown. So the two kinds of state disagree, as written. Resuming exactly at the first turn of game 2+ is rare and a replayed deal looks intended, so a player would not call it a bug.
change: extract `GameOpening` (RefCounted, `gs`, one `Dictionary` keyed by `"%s#%d"` of already-shown things, one place for the timers); decide once whether "shown" is per series (static, cleared when the series ends) or per screen, and apply it to all three.
gain: GameScreen loses 100 lines; the inconsistency can be decided and tested.
risk: low-medium. Tests: the L14 opening deal suites and coin flip tests.
behaviour: CHANGES if `_deal_shown` becomes series-wide (a resumed series would not replay the deal). Owner decides.

### MATCH-19 Comments that narrate history, "kept for callers" members and parameters that are never used
type: patch      status: PROVEN (examples)
where: game_prompt_banner.gd:447 ("Kept for callers; never shown"), 330 ("the label stays for callers and is never shown"), 2495-2500 (`place_tray`: "Kept for callers (the screen's relayout)": it just calls `place_banner`, which `_relayout` already calls on line 301), 1961 (`list_button(b, _full)`), 1661 (`var _w := what`); card_details_panel.gd:177 (`show_card(c, _notes)`: "accepted for callers, not displayed"); deck_select_view.gd:589 ("kept for callers of the old modal"); game_screen.gd:268-269 (a doc comment on `camera_nodes` that belongs to `passive_layer`, two comments stacked above the wrong function); dozens of "Owner, 7 Dec 2026", "P batch B2", "#16", "item 4 (7 Dec audit)" tags on code that is the present behaviour (`HEADLINE_*`, `TILE_*`, `_tight_key` doc at 303-308)
problem: the references to owner feedback batches explain why code exists but not what it does now, and they make the reader hunt through design history. Members "kept for callers" are exactly the dead items in MATCH-05/06. `GameScreen._relayout` calls `prompt.place_banner()` and `prompt.place_tray()` (which calls `place_banner()` again when visible): the banner is placed twice per relayout.
change: remove the "kept for callers" members and the `place_tray` call; fix the swapped doc comment on `camera_nodes`/`passive_layer`; when touching a function, keep the rule ("a Trap prompt keeps the left column") and drop the date. Do not mass-edit comments.
gain: fewer decoys; one `place_banner` per relayout (which also lowers the number of MATCH-07 coroutines).
risk: low.
behaviour: none.

### MATCH-20 Test hooks and counters are product state
type: practice      status: PROVEN
where: card/card_overlays.gd:203 (`static var halo_draws`), card/card_layouts.gd:313 (`clock_ms` Callable), card/card_cosmetics.gd:162 (`fixed_time`), fx/fx_player.gd:91-93 (`last_lethal_mode`, `last_plan`), game_screen.gd:57 (`debug_sent`), `FxPlayer.sequence_views` (static, defaults by display server), fx/fx_banner.gd:21 (`play_sfx` Callable "tests swap it")
problem: counters and seams written on every draw/play for tests and screenshot tools only. `halo_draws` increments in a draw call; `last_plan` builds a dictionary list per batch; both cost work in the shipped game and make statics mutable global state (tests must remember to reset).
change: keep the seam but make it cheap and explicit: a `static var capture: bool` that is false in the product (set by tests/dev drivers), checked before building `last_plan` / counting; or pass a recorder object. Mark each with `## Test seam.`.
gain: no per-frame work for tests in the product; clearer API.
risk: low.
behaviour: none.

### MATCH-21 Superfluous hint text left over from before the "show, don't tell" rule
type: patch      status: n/a
where: board/card_details_panel.gd:179 (`show_empty("Click a card to read it here.")`), board/details_empty_art.gd:18 (`var hint := "Click a card to read it"`), game_prompt_banner.gd:156 (`TRANSFORM_HOW` text, unused)
problem: CLAUDE.md (owner, 18 Nov 2026) forbids plain-text hints that explain a mechanic the UI already shows. The empty Card Details state tells the player to click a card. Whether the owner wants it is theirs to say; the unused `TRANSFORM_HOW` is an explicit example of the banned kind (it is deleted in MATCH-05).
change: if the owner agrees, drop the hint string from the empty state and keep the art; otherwise leave as is.
gain: rule compliance, one less string.
risk: low. Tests: details empty-state tests (ui_details_dead_space_test).
behaviour: CHANGES (empty details panel shows no sentence). Owner decides.

### MATCH-22 GameSeriesOverlay and GameRewardPanels are two-job files (skimmed, not fully read)
type: structure      status: n/a
where: game/game_series_overlay.gd (1,399 lines, `gs.` 117 times), game/game_reward_panels.gd (1,853 lines, `gs.` 69 times), game/deck_select_view.gd (1,605 lines)
problem: GameSeriesOverlay holds the pause veil (build_pause, render_pause 82 lines, PauseRunes, Elapsed), the modal host, the "View deck" modal and a card-grid library (`card_grid`, `deck_sections`, `fit_card_size`, `copy_entries`, `deck_modal_size`), the page renderers for first/over/spectator, the history rows and the results close tween. `render_pause` rebuilds the whole veil (node tree, runes, elapsed clock) on every view change while paused (`GameUi.clear(pause_box)` at the top), so the spinning runes restart on each view. Not run to confirm the visible restart. GameRewardPanels' `_set_hot` (line 1612) creates an un-killed tween per hover change.
change: extract `GamePauseVeil` (the pause part, builds once, `update(net)` changes text/button only), and `DeckCardGrid`-style statics (`card_grid`, `deck_sections`, `fit_card_size`) to widgets/ where `deck_view.gd` and `card_browser.gd` already live (the latter already calls into DeckSelectView for the scrollbar). Use `UIStyle.restart_tween` in `_set_hot`.
gain: the series overlay shrinks by about 400 lines; the pause veil stops resetting on each view.
risk: medium; I did not read these closely: confirm the render counts with a headless run before changing.
behaviour: none (the rune restart, if real, would be a fix).

### MATCH-23 Builder boilerplate that GameUi already offers, repeated about 270 times
type: practice      status: n/a
where: 274 `mouse_filter = Control.MOUSE_FILTER_IGNORE` lines versus 6 uses of `GameUi.ignore_mouse`; 155 `add_theme_constant_override("separation", n)` after 82 `HBoxContainer.new()` and 76 `VBoxContainer.new()` in game/board/field/card/fx
problem: the same four lines (create box, set separation, set mouse filter, add child) appear everywhere, and a forgotten `MOUSE_FILTER_IGNORE` is the standing cause of "the click does not reach the card under the panel" bugs (the prompt banner alone sets it on about 40 nodes by hand).
change: `GameUi.hbox(sep := 0, ignore := true) -> HBoxContainer` and `GameUi.vbox(...)`; adopt them when a function is touched anyway. Do not mass-rewrite.
gain: small, one forgotten-filter bug class prevented; judge by new code, not by a cleanup pass.
risk: low.
behaviour: none.

---

## Second pass

Read in full this pass: game_reward_panels.gd, game_targeting.gd. Read in large part: game_board_view.gd (lines 1-120, 540-900), the rest measured. Spot reads: deck_select_view.gd, game_details.gd, hp_vial.gd and the `tween_callback` sites of fx/*. See the file list at the end: the coordinator should treat everything not marked "read in full" as unchecked for bugs.

I looked for the five bug classes asked for. Result: no new PROVEN bug. The one engine fact that matters (a Tween bound to the screen keeps running its callbacks after the node it animates is freed) is PROVEN and sits behind MATCH-24; I found no trigger that frees a card or an offer mid-effect. The new items are per-frame cost and duplication.

### MATCH-24 Effect tweens belong to the screen, not to the card they animate: callbacks outlive the card
type: practice      status: SUSPECTED (engine behaviour PROVEN, no trigger found)
where: fx/fx_player.gd:874-887 (`new_tween`, `tail_tween` use `screen.create_tween()`); unguarded callbacks that touch a captured card or widget: fx/fx_card_effects.gd:113-115 (`w.fx_glow`), fx/fx_pile_effects.gd:398-399 (`c.fx_glow`), 462-464 (`g.fx_flash`), game/game_reward_panels.gd:557-559 (`t`); guarded: fx_pile_effects.gd:72, fx_control_move.gd:112, fx_player.gd:1008-1011 (weakref), fx_serpent.gd:255-258
problem: headless probe on the frozen copy: a tween created with `SceneTree.create_tween()`, `tween_property` on a node, node freed after 0.05 s. The property tween stops silently, but every later `tween_callback` still ran (both of mine printed) and the lambda captures are nulled with the log line `Lambda capture ... was freed`. For `w.fx_glow = ...` on a null capture that is a script error, not a log line. The repo guards this three different ways (`is_instance_valid` inside the lambda, which does not stop the engine error; weakref in `add_cleanup_on`; nothing). In practice the queue holds back new views while a batch plays (`FxViewQueue`), so a card is rarely freed mid-effect; `finish_all` and a screen rebuild (leave match while an effect runs) are the remaining routes. I could not make one free a captured card headless.
change: one rule, written once in FxPlayer: effect tweens are created with `node.create_tween()` on the node they animate (the tween dies with it), or use `tween_callback(method.bind(node))` on a method that starts with `if not is_instance_valid(node): return`. Add `FxPlayer.new_tween_for(node)`.
gain: no error lines in the log when a match is left during an effect; one rule instead of three.
risk: medium: `finish_all` tracks tweens in `_tweens`; a tween on a card still has to be registered there. Tests: fx suites (`fx_*_test.gd`).
behaviour: none.

### MATCH-25 `GameTargeting` rebuilds a RegEx and rescans the board several times per frame while a choice is pending
type: practice      status: PROVEN (by reading; not timed)
where: game/game_targeting.gd:176-192 (`source_uid` compiles `RegEx` on each call), 49-56 and 144-173 (`update_arrow`, called every frame, calls `_source_rect` and `_hovered_target_rect`), 195-225 (`option_under_pointer` loops all 26 slots, then the Hand), 39-46 (`aiming`, `aiming_at_target` call `option_under_pointer` again); also called from game_board_view.gd:555 (every render)
problem: with a board-targeting choice that has no `placing_uid`, `source_uid` or `acting_uid`, every frame runs `RegEx.new()` + `compile` on the prompt text, then loops the player's units for a name, and `option_under_pointer` runs two or three times per frame (`update_arrow`, the cursor hooks `aiming` / `aiming_at_target`, the combat preview), each looping 26 slots calling `option_for_ref`, which itself walks the option list. The cost is small in a handful of microseconds, but it is constant work in the longest-lived UI state of a match.
change: cache the compiled RegEx in a `static var`; compute `option_under_pointer` once per frame (store the result with `Engine.get_process_frames()`); resolve `source_uid` once per pending id.
gain: no per-frame allocation while targeting; one source of truth for the hovered option.
risk: low. Tests: targeting/cursor tests.
behaviour: none.

### MATCH-26 `update_arrow` repeats the same four-line arrow set-up four times and plays a sound from a "read-only" component
type: duplication      status: PROVEN
where: game/game_targeting.gd:49-135 (88 lines): `var inv := arrow.get_global_transform().affine_inverse()` appears as `inv`, `inv2`, `inv3`, `inv4`, each followed by `arrow.a = inv * ...; arrow.b = inv * ...; on = true`; lines 12-13 ("Read-only: it never sends anything") versus 67 (`Sfx.play("target_arm")` inside the per-frame update, guarded by `_armed_id`)
problem: four arrow modes (my target, the enemy attack, the enemy effect's targets, my "Attack Direct") each write the arrow endpoints by hand with their own transform variable. The sound on a pending id change is an event placed in a per-frame poll; if `update_arrow` is skipped while an overlay is open the sound is skipped too, and it plays on the first frame after.
change: `_aim(arrow, from_global, to_global, hostile)` returning the new `on`/`hostile`, one `inv` per call; move the arming sound to where a new pending choice is accepted (`GamePromptBanner.render` already knows the id changed).
gain: about 25 lines fewer; the arrow modes read as a list.
risk: low. Tests: arrow tests (`ui_*arrow*`).
behaviour: none.

### MATCH-27 A hover on an effect button re-renders the whole board
type: practice      status: PROVEN (by reading)
where: game/game_board_view.gd:827-832 (`set_preview` calls `render()`), 547-581 (`render`: 26 `_set_slot`, both plates, 8 piles, controls, `gs.hand.render`, hidden-hand rebuild check)
problem: `set_preview(refs, src)` only changes the dim and border marks of the slots (`_in_preview`, `preview_src`), yet it calls the full `render()`, which also resets plates (`update_from`), piles, the duel controls, the Hand layout and `gs.sacrifice.sync()`. It runs on every enter and exit of an effect button, and `set_preview` returns early only when both lists are empty, so moving between two buttons runs it twice. `_set_slot` itself is cheap when the card hash is unchanged (the repaint is `request_face`), so this is a few hundred dictionary lookups per hover, not a hitch, but the hover handler should not need to know that.
change: split `render()` into `render_marks()` (the per-slot mark block of `_set_slot`: dim, preview, ring, picked, ready) and the rest; `set_preview` calls `render_marks()`.
gain: hover cannot disturb anything but marks (for example it cannot re-run `_render_controls` and `gs.hand.layout([], true)` when the controls flip).
risk: low-medium: `_set_slot` mixes content (`setup`) and marks; split by the `it["hash"]` branch. Tests: board view and preview tests (ui_d9*).
behaviour: none.

### MATCH-28 A deferred `pick_option` answers whatever prompt is pending when it runs
type: practice      status: SUSPECTED (no trigger found)
where: game/game_details.gd:961 (`gs.selection.pick_option.call_deferred(int(o["i"]))` inside `consume_fusion_intent`, called from game_prompt_banner.gd:1532 during a render); game/game_selection.gd:325-353 (`pick_option` reads `gs.pending()` when it runs and sends `{"t": "choose", "id": pd["id"], "indices": [i]}`)
problem: the option index is chosen against the prompt that is pending at render time, but the call runs later and takes the id of the prompt pending then. If a new view arrives between the two (an online opponent's action, a bot answer, or a reconnect view delivered in the same frame) and it carries another prompt of mine, option `i` of that prompt is answered. The window is the rest of one frame, and a network view is processed in the poll, not in between, so I could not make it happen.
change: bind the id: `_pick_if_pending.bind(int(pd["id"]), int(o["i"]))`, a method that returns if `gs.pending().get("id") != id`.
gain: an intent can never answer a different prompt.
risk: low. Tests: the Fusion method picker tests.
behaviour: none.

### MATCH-29 Per-frame work sits in 17 `_process` functions with no shared rule for sleeping
type: practice      status: PROVEN (by reading)
where: board/hp_vial.gd:652-668 (`_animating_allowed`, `_wake`, `_needs_loop`: the vial stops its own `_process` when idle, a good pattern); the other `_process` files do not (the 16 others counted in MATCH-15; I did not check which ones sleep)
problem: HpVial sets `set_process(false)` when nothing animates and `_wake()` turns it back on. That is the right design and it is written only there. The other per-frame nodes either run always or hand-roll the same switch.
change: copy the HpVial rule (`_needs_loop() -> bool`, `_wake()`) as a short base helper or a documented convention in `.claude/docs` for scripts that animate; apply to the three most expensive per-frame nodes found by a profile first, not all.
gain: a documented pattern; idle matches do less work.
risk: low.
behaviour: none.

## Counts

Findings by type after the second pass: bug 1 (1 PROVEN: MATCH-01), dead 3 (02, 05, 06), duplication 4 (11, 12, 17, 26), patch 5 (07, 08, 16, 19, 21), structure 7 (03, 04, 09, 10, 13, 18, 22), practice 9 (14, 15, 20, 23, 24, 25, 27, 28, 29). Total 29. MATCH-07 and 16 moved from bug (SUSPECTED) to patch, because the trigger was not reproduced.

## Looked at and fine

- **`FxPlayer.add_cleanup_on` with a weakref and `shake`'s `node_ref`.** They look verbose but exist because Godot logs "Lambda capture ... was freed" even when the lambda guards with `is_instance_valid` (I reproduced it). Copy the pattern; do not "simplify" it.
- **`GameUi.clear` calls `remove_child` then `queue_free`.** Removing at once is deliberate (layouts update the same frame); do not replace with a plain `queue_free` loop.
- **`FxPlayer.finish_all`, `_tweens`/`_tails` split, `gating()` versus `busy()` versus `blocking()`.** Three similar predicates are three different meanings (queue hold, bot wait, any animation). Keep.
- **`GameScreen` is a coordinator with 21 components built in `_init`, then `_ready` builds in draw order.** The comment "child order is draw order among equal z_index values" is a real constraint; do not reorder the builds.
- **Static `GamePromptBanner._names_cache`, `_status_re`, `_status_by_name`.** Lazy read-only caches over CardDB data; no match state.
- **`GameScreen._notification(PREDELETE)` banks gems and closes the history tracker.** Odd place for side effects, but it is the single path that also covers a window close; `SeriesGems.bank` is idempotent by design (comment at line 174).
- **`FxViewQueue`.** Small, pure and test-driven; the model for the rest.
- **`hash([...])` signatures in `render()` paths (`prompt_sig`, `overlay_sig`, `details_sig`).** A cheap dirty check on a rebuild-on-change UI; fine as long as each render is event driven.
- **`ToastLabel`/`TrapChevron`/`MentionArrow` inner classes in the banner file.** Their placement is part of MATCH-03; the classes themselves are fine.
- **Constants named by owner batch (`TILE_*`, `WELL_*`, `HEADLINE_*`).** They look like magic numbers but are named, grouped and documented; moving them to a data file would not help since they are layout metrics tied to the code.
- **Typing.** 2,708 functions, no missing return types. Do not add more annotation work here.

## Files: read in full / not read (second pass)

Read in full: game/game_reward_panels.gd, game/game_targeting.gd, fx/fx_player.gd, fx/fx_view_queue.gd, fx/fx_banner.gd (first pass).
Read in part (named ranges; unchecked for bugs elsewhere): game/game_board_view.gd (1-120, 540-900 of about 960), game/game_prompt_banner.gd (first pass ranges, not 1-295, 2421-2527, 2647-2808), game/game_series_overlay.gd (549-626, 867-880), game/deck_select_view.gd (322-352, 960-1000), game/game_details.gd (925-1000), board/hp_vial.gd (630-760), fx/* tween_callback sites (grep only).
Not read: card_details_panel.gd (the rest), game_hover_controller.gd (300 onward), audio/sfx.gd, card/* (except grep hits), cursor/*, field/*, and every other fx/* file not listed above. The coordinator should not take the absence of findings there as a clean result.
