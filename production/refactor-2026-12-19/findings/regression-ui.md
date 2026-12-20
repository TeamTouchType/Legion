# UI regression review (src/ui, tutorial_overlay, tutorial_targets)

Old = HEAD (0.8.26), new = refs/checkpoints/20-screens. Read-only review; nothing in the repo was changed except this file.

Result: no proven regression. Two low-severity differences nobody listed, plus a few harmless unlisted improvements.

## Findings

### F1. Gem count: the label shows the new total before count_from starts (SUSPECTED, low)
- Old: `GemCount` refreshed only from `_process` and skipped while `counting()`. `count_from(prev)` set `_rev` first, so the label kept the OLD total until the first tween frame.
- New: `GemBank.events().changed` calls `refresh()` immediately on `spend()`. `refresh()` writes the new total at once, then `count_from(prev)` starts the count from `prev`.
- Trigger: spend gems, then call `count_from(prev)` (Customise purchase, gem shop). Headless script, same sequence in both trees:
  - old: right after `spend` + `count_from`, label = 500; one frame later 487
  - new: right after `spend` + `count_from`, label = 380; one frame later 487
- Effect: invisible when both calls happen in the same frame, as the test did. A one-frame flash of the final total appears only if a frame passes between `spend()` and `count_from()`. I did not check every caller for that.
- File: `legion/src/ui/menu/gilt_top_bar.gd` `GemCount._enter_tree` / `refresh` / `count_from`.
- Smallest fix: in `count_from`, set `label.text = GemBank.text(prev)` before starting the tween (`count_to` may already do this; I did not confirm).

### F2. Gem shop and card list ignore Esc while a Settings section is open (SUSPECTED, low, arguably an improvement)
- Old gem shop checked only `menu_open`. New `ScreenPage.popup_open()` also covers `section_open`.
- Same idea as MKIT-02 for History, extended to two more screens. Not on the lists.
- File: `legion/src/ui/menu/screen_page.gd` `popup_open`.
- Fix: none needed if the owner agrees; otherwise narrow `popup_open`.

### F3. Unlisted visible improvements (no fix needed, noted so the owner knows)
- Series pause veil (`series_pause_veil.gd`) updates in place, so hover on its buttons survives a refresh. Old `render_pause` rebuilt the buttons. Listed only in the per-area notes as MFX-20, not in MASTER-LIST section 1.
- `GiltModal.close()` also releases focus from descendants (MKIT-11 mentions only the mouse behaviour).

## Ruled out
- Gamepad cancel: `ui_cancel` has only the Escape key in both trees, so Pad B does nothing before or after (proven with a headless script).
- `[Effect not implemented]` prefix: dead. `CardScripts.support_status` is "full" for all 239 cards.
- Removed `main_menu.pick()` targets ("builder", "cards", "invite", "host_online", "join_online", "@bot/..."): no remaining callers except dev shot scripts.
- Hover sounds: `game_details` tile hover moved to `game_fusion_picker.gd`. `lobby_list_panel` and `choice_tile` were deleted dead code. The remaining hover_item/hover_card sites match.
- AnswerTile: the move out of `game_prompt_banner.gd` is line-for-line equal. `card.show_tooltip = false` was dropped, but the flag is dead (set to false by default, shows nothing).
- `deck_list_screen`: `_saved_n` is refreshed in `refresh()`, which runs after every save, rename and delete.
- Run history: `HistoryScreen` now listens to `RunHistory.store.changed` (deferred) instead of polling `revision`. Equivalent; not connected when the list is fixed, as before.

## Ledger

Compared fully (old vs new, line by line or by diff, plus headless proof where noted):
- GiltPress against the old GiltNavItem/GiltButton/GiltCheck/GiltTab/GiltIconButton/GiltRoundButton; MenuItem; GiltDropdown rows; customise_parts price/variant/border tiles; GiltModal and ConfirmDialog.
- ScreenPage and History, CardList, GemShop, DeckBuilder (Esc order), DeckList, CustomiseCard screens (Esc and back).
- GameMenu and GameLeave; series_pause_veil; AnswerTile; post_game_screen; menu_cog and MenuLeaf fade; toasts and the undo toast; coin_flip and game_opening; radial_texture; GiltTopBar (GemCount, proven by script); tutorial_overlay and tutorial_targets; tutorial_menu removal.
- String-literal diff across src/ui (wording): nothing vanished that was live.
- Name lookups: find_child/get_node names, has_method/call/connect strings, groups.

Compared partly:
- Sfx call sites (back, select, panel_open, deny, hover). Per-site list checked; hover_item and install_button_sounds count drops explained, not every call traced to runtime.
- settings_form (slider save timing), cursor_skin, music, mouse_filter removals (17 files, all dead or moved into helpers).
- main_menu.gd footer/leaf code (UI side only).

Not compared (time):
- series_scoreboard.gd and the removed `scoreboard.compact = true` in the in-match menu; series_results.gd.
- game_reward_panels / reward_rules (MSCR-03/07); game_series_overlay; campaign_map_screen and map_room (room burn); card_filter_menu, card_grid, card_browser (filters, wheel, scroll); smooth_scroll and scroll_area (MKIT-03); history_detail, history_parts and series_rows (MKIT-01); saved_series_list, profile_dialog, stats_dialog, credits_view; game_chat, game_spectate, game_appendix; resize behaviour at wide, narrow and small windows.

---
# Second pass (new side = refs/checkpoints/22-isolation; src/ui is unchanged between 20-screens and 22-isolation)

## Group 1: game_reward_panels, reward_rules, spread_gaps, reward_row, gold_purse, category_banner
Method: every old function compared with its new home by normalised body diff (script `fdiff.py`), constants and palette compared.
- RewardRules is a verbatim move (costs, availability, effective_mode, deck_groups, offer/upgrade sigs). `deck_groups(deck, by_upgrades)` lost its flag; the only caller passed `true`.
- SpreadGaps is a verbatim move (class to its own file). Identical bodies.
- Deleted as dead: `_ledger`, `ledger_chip`, `LedgerChip`, `equal_size`, `remove_order` (callers were tests and dev shot scripts only), `take_offer` (tests only), `_collapsing` (never set true), `_hover_sel` (written, never read), `BASIC_GAP_COMPACT`, `DECK_CARD_COMPACT` (same value as `DECK_CARD`), `filter_tail` removal in `_add_pane` (nothing ever called `set_filter_tail`), `CategoryBanner.offers` (not drawn), `GoldPurse.total` (unused), `CostGems` (unused), `RewardRow.set_icon_size` (no caller).
- `remove_selection`/`toggle_remove` became `pick_copy`; click handler body identical (select sound, toggle, mark grid, sync confirm).
- `_reveal_next_frame` replaces the inline hide-then-reveal; same alpha, same one-shot next frame. The old `is_instance_valid(offer)` guard is replaced by binding to the offer.
- `StampChoice._set_hot` now kills the previous glow tween (old stacked tweens on a fast hover in/out). Improvement; not on any list. Low.
- `RewardRow._ease`, `CategoryBanner._ease` moved to `UIStyle.ease_to`: same durations, linear / sine in-out as before.
- No regression found in this group.

## Group 2: game_series_overlay, draft_view, series_deck_modal, deck_select_view, series_scoreboard, series_results, series pages
Method: normalised per-function diffs (old file against every new home), constants compared.
- DraftView is the draft half of the old DeckSelectView; its function bodies are identical apart from renamed callees. `render()` is split: `owns_stage()` decides draft or deck page. The old branch "deck chosen and opponent drafts" still lands on `_draft_wait` (the old `held.clear()` there cannot matter, `held` is only set for the bot-deck pick).
- Not cleared any more when the draft owns the stage: `DeckSelectView._tiles` / `list_area`. Both are guarded by `is_instance_valid` and cleared at the next deck-page render.
- `deck_open` (in the overlay signature) was only ever set by dev shot scripts; dropping it changes nothing in the product.
- SeriesDeckModal replaces `pile_popup`/`pile_box`: same host z-index, same size formula (margin 28x22, chrome 36*2+8*2+12), same card fit, same show/hide-on-close. `layout()` no longer calls `_place()` by hand; it sets `panel_size` first and relies on the host resize to re-place the panel (GiltModal connects `resized` to `_place`). Read, not run at a changed window size. SUSPECTED-ok.
- Esc order (`GameSelection._layers`) is the old order line for line (inspector, options list, fusion picker, leave dialog, menu, deck modal, pile, settings, spectate list, sacrifice), with the same "back" cue flags. `hover_blocked` and the keyboard guard cover the same set (deck modal, pause veil, menus, fusion picker).
- Fusion picker (`game_fusion_picker.gd`, old code in game_details): identical except `pick_option_of(prompt id, option)` replaces `pick_option(option)` in the deferred answer. A prompt that changed in the same frame is no longer answered wrongly. Edge-case improvement, unlisted. Low.
- SeriesScoreboard: the plaque (non-compact) mode was deleted. The only product caller (GameMenu) set `compact = true`, so the product always drew compact. Compact geometry, fonts, sizes, name fitting (`Gilt.fit_text` = old `_fit`, same loop), dot sizes, breathing outline, pop and hold logic compared line by line: identical. `empty_pip` is the same colours (`Gilt.PIP_DARK` = `2a221a`).
- SeriesResults lost only classes with no remaining callers (CoinArt, Laurel, the plaque drawing). `game_row` is identical.
- Series pages: SeriesDial no longer extends GiltMedallion; same ring colours (`Gilt.GOLD_GRAD[2]` = `8a6230`), same 128 segments. `SeriesPage.appear`, `_fit` equal. `SpoilsOffer.reveal` and `fold_others` now kill a card's running open tween first (before, the open and fold tweens of one card could fight for a moment). Unlisted, invisible in normal play.
- Settings veil: a mouse-wheel turn over it no longer closes Settings (`GiltPress.is_click`): this is MKIT-04.
- No regression found in this group.

## Group 3: campaign_map_screen, map_room, run_bar, room_badge
Method: every old function (including the inner classes MapRoom, CardFrame, Badge, BarStat, FloorTrack) matched to its new home and diffed; all constants compared (all equal; only `TOKEN`, `MENU_ICON`, `BOSS_LINE`, `CHARRED_MARK`, `TRACK_BOSS_ICON` dropped or renamed).
- Dead code removed: the rest "token" drawing (`token` was never set true), `_glyph()` and the charred "UnknownGlyph" tween (no node of that name exists), `boss_at`.
- MSCR-03 (intended): `changing` is true from the call of `burn`/`flip` (before the delay), and `apply()` does nothing to the card while it is true, so a second call during the burn cannot reset the shader or the mark. Before, `apply()` could reset `char_amt` mid-burn.
- `show_toast`: the same warning shown again restarts its time (old: the first timer hid the repeated text early). One tween per toast. This is MATCH-01 / MENUS-28 (intended). Fade 0.12 s as before (`ToastLabel.FADE`).
- `set_hover` (room lift) and `focus_on` (pan) now use shared `ease_to`/`retween`: same sine ease-out, same `HOVER_S`; a pan under reduce motion jumps as before.
- `MapRoom.make` + `_placed` give the same size, pivot, home and position as `_room_node`/`_draft_node`; Esc/back handling, `_gui_input` (release enters a room, right click inspects) identical.
- No regression found in this group.

## Group 4: card_browser, card_grid, card_query, card_filter, card_filter_menu, smooth_scroll, scroll_area
Method: every old function matched to its new file and diffed; every function with no counterpart traced to its callers in the old product code.
- Removed with no product caller (checked by grep over `src` without `dev`): the paged grid (`paged_rows` was never set, so `Pager`, `page`, `set_page`, `_on_grid_wheel`, `_align_filter_row`, `layout_done`, `page_inset`), `reset_filters`, `set_marked` (the `marked` glow state), `select_glow` / `selection_glow` (always 1.0 / auto), `filters_changed` (emitted, never connected), `set_search_width`, `set_filter_tail` / `filter_tail`, `popup_toggled` (emitted, never connected), `MultiFilter`'s hidden `MenuButton` popup and its labels (the filters were only models behind the Filters popover; it is now the plain `CardFilter` RefCounted with the same `values` / `set_values` / `reset` / `active_values`).
- Kept equal: `fit_card_size` (the `rows` branch only mattered when paged), `CardGrid` layout (inset and index maths), click pulse (`UIStyle.pop(.., 0.96, 0.16)` = old `_pulse`), sort and match functions (moved to `CardQuery`, bodies unchanged), the tint, size and wording of the filter menu and the Clear button.
- Gem price colour: `CardBrowser` listened by polling `GemBank.revision` every frame (only with pips); now `GemBank.events().changed` (deferred, one frame later at most). Same result.
- Filters and Clear buttons moved onto `GiltPress` (focus none, pointing hand as before; hover on the pointer only, same light).
- SmoothScroll (feel): same wheel step (96 px x factor), same ease (`1 - exp(-16 dt)`). Old rounded each step to a whole pixel from the integer position, so the last few pixels could stall about 0.6 px short (the cause of MKIT-03, intended). New keeps a fractional position and lands exactly on the target (half a pixel), then stops its `_process`: idle cost is now zero where before every scroll area ran `_process` each frame. Reduced motion still jumps. Dragging the bar, focus scrolls and code scrolls are still picked up by `_sync` at the next wheel step or glide. PROVEN equal only by reading; I did not time a glide.
- `ScrollArea` only gained `set_fade_tint`.
- No regression found in this group.

## Group 5: main_menu, bot_panel, lobby_panel, campaign_panel, series_rows (and the pages built from them)
Method: per-function diff of the old `main_menu.gd` against its 8 new homes, plus a headless run of the old and the new tree: the menu opened on Play, Online, Solo, Versus Bot, Host Game, Campaign, Tutorial, Saved games, Settings, Customisation, Credits and Statistics at 1600x900, 1000x640, 2560x1080; every node dumped with class, name, text, visibility, mouse filter, focus mode, rectangle, tooltip, cursor and disabled state, then diffed (scripts in the scratch folder, `dump_menu.gd`).
- Result of the run: every page except Versus Bot and Host Game is identical node for node. Versus Bot differs by one wrapper node (`SeriesRows`, same rectangles) and the VS label is now named `Versus`. Host Game differs by the new LAN switch row (intended, LAN hosting) and, because of it, a 46 px taller panel. Nothing else.
- BotPanel, LobbyPanel, CampaignPanel, SeriesRows: read line by line against `_leaf_panel`, `_series_rows`, `_bot_deck_box`, `_gate_start`, `_footer_start`, `set_lobby`, `lock_series_rows`, `_lock_deck_picker`, `_sync_seat_decks`, `_show_resume_lobby`, `_set_lobby_score`, `_campaign_panel`, `_fit_campaign`. Conditions, texts, sizes, sounds and the order of the deck-mode handlers are equal. Dropped: `opts.erase("draft_quota")` (the dictionary is only in memory and never gets that key), `delete_save_requested` (emitted, no listener), the `host_lan`/`join_lan` leaf panels (replaced by the LAN work).
- Differences in the lobby that come from the LAN work: the open seat shows an empty sub-line (not "Invite a friend") and is not clickable while Steam is off, and is faded only when neither Steam nor LAN is open. Intended by the LAN design; noted so it is not mistaken for a regression.
- `MainMenu.pick` lost the dead targets ("builder", "cards", "invite", "host_online", "join_online", "@bot/tutorial/solo/campaign" aliases); no caller.
- The lobby state is now a `LobbyState` object kept by the panel. A panel built again while the page stays open starts from an empty state until `LobbyFlow.push()` sends the next one (the old menu kept the last state dictionary). I found no flow that rebuilds the Host Game panel without going through `lobby_opened`, which pushes the state: SUSPECTED, not triggerable by me.
- No regression found in this group.

## Group 6: history_detail, history_parts
- Old and new functions matched one by one (`HistoryDetail._init`, `_games`, `_deck_row`, `Hero`, `StatTile`, `PathStrip`, `RoomTip`, `GameCard`, `MoreTile`, `Row`). The date/kind text moved to `HistoryText`, the room badge to `RoomBadge` (same constants and values), `card_art` to `CardArt.texture_for`; all equal.
- The page body is now a `PartsScroll` inside `PartsMargin`, the games row always sits in a sideways scroller, and the spacer is gone: this is MKIT-01 (a long series scrolls, its buttons stay in the window). Intended. Not run against wide screens by me; the owner's 42 pictures cover History.
- `MoreTile` is now a `GiltPress`: same hover sound (`Sfx.hover_item` plus the button hover cue, as before), same colours (`is_lit()` is on while hovered or held; `hover_in` is 0, so no easing, as before), no focus (`FOCUS_NONE`), same hand cursor. Equal.
- `Row._ease` / `RoomTip._hover` now use `UIStyle.ease_to` / `retween`: they also kill the running tween when motion is reduced (the old code left a running tween there). Invisible.
- No regression found.

## Group 7: saved_series_list, profile_dialog, stats_dialog, credits_view
- `SavedSeriesList`: `Row` became `ListRow` (same 18/18 margins, 3 separation, `MOUSE_FILTER_PASS`, hover edge `LINE` against `LINE_SOFT`; the old code used `lerp(.., 0 or 1)`, which is the same two colours). Names, order, button names, meta, tooltips equal. Abandon calls `on_delete.call(id, mode)` directly where the old `_delete` helper called `on_delete.call(id)` for a callable taking one argument. A caller whose callable takes ONE argument would now get an error: I searched both trees for callers; the only product caller (`MainMenu`, `SessionLauncher`) passes the two-argument form, tests aside. SUSPECTED-ok, no product impact.
- `ProfileDialog.IconChoice` is a `GiltPress` with `focus_lights`; lit on hover or focus as before (old `_hot`, `focus_exited` set it to `is_hovered()`). Equal.
- `StatsDialog` (moved from `widgets/`): the open animation is `GiltModal.play_open`, which does the same fade (0.16) and scale (0.97 to 1, 0.2, cubic out), and under reduced motion only the fade (the old code scaled anyway: the scale is 0.97 for 0.2 s, imperceptible; unlisted, low). The count-up tween is now killed on a refill (an improvement). Gold gradient helper `Gilt.gold_at` is the old expression. Equal.
- `CreditsView`: tree dump identical (only the class of the root node changed from `ScrollArea` to `CreditsView`), at 1600x900, 1000x640, 2560x1080, 1280x600 where it finished.
- The old `MainMenu.credits_view`, `credit_line`, `local_address`, `default_link_opener`: moved with the credits or removed with the LAN panel; the credits page is identical in the dump, so the content is equal.
- No regression found.

## Group 8: game_chat, game_spectate, game_appendix
- `ChatPeek`: now remembers `_rest_y`; the fade-out and the hold put it back at rest. Old: a message arriving during a fade started from the half-lifted position. Unlisted, invisible except for a 6 px jitter, an improvement. (Low.)
- `GameSpectate`: the always-hidden `View lobby` button (visible = false in every path, "L12: View lobby is in the in-game menu only") is gone; the chip sits on the Menu button as before (the old fallback to the lobby button only applied when the menu had none: never in the product). `close_list` now returns whether it closed something (Esc layers). `LobbyToggle` uses `is_lit()`. Tooltip "Menu" is set in `GameMenu.build` (line 147), so the removed line in `render` loses nothing. The list tooltip of the hidden button was never seen.
- `GameAppendix`: `Fold` and `FoldHead` use `retween` / `ease_to`; `FxGfx.soft_dot()` replaces `FxStatusArt.soft_texture()` (checked: same texture). `ChatGlyph` and `BookGlyph` classes were unused in the old code too (grep over the old tree): dead.
- `hide_now()` in chat, spectate and appendix equals the old `close_popups` lines (`panel.visible = false`, null-guarded).
- No regression found.

## Group 9: deck_select_view (deck page half) and draft_view
- Old functions listed one by one (`locate.py`): 44 moved to `DraftView` (or `RewardRules`/`SpreadGaps`), 7 are gone: `_set_deck_status` (now `DeckSelectView.set_deck_status`, same body), `restore_scroll` (comment: "kept for callers of the old modal"), `gilt_scrollbar` (now `UIStyle.apply_thin_scrollbar`), `_close_picker` (empty body; only a dev script called it), `CategoryList.add_section` / `set_foot` (no callers), `drafted_counts` (only a test called it).
- Opponent status line: the draft side's four-way rule (`Deck ready` / `Choosing a deck…` / `Confirming…` / `Drafting · n of m` / `Drafting…`) is the same in `_set_opponent_status`, used by both `_draft_side` and `update_in_place` (old: copied twice).
- `draft_rest_sig` no longer hashes `ov.deck_open`, `tab` and `held`: none of them is read by the draft page (`held` and `tab` belong to the deck page; `deck_open` was only set by dev scripts). No rebuild is lost.
- `wide_room(frame)` = old `frame.x - 48 - 340 - 32 - 48`; `wait_rect` and the deck page use it. Equal.
- No regression found.

## Group 10: settings_form
- One behaviour change not in the lists: the Music and Sound-effects sliders no longer write the settings file on every tick of a drag. `set_volume(v, not dragging)` applies the volume at once; the file is written on `drag_ended`, when the form is hidden, and when it leaves the tree (`_save_volumes`). A keyboard or click change (not dragging) still saves at once. Audible result is identical; only a crash or kill during a drag loses the last value (old: file was current to the last tick). SUSPECTED (read, not run), severity low, no fix needed.
- `style_dropdown` / `style_dropdown_button` removed with no callers (only a comment mentions them).
- Mute toggles, tick sound per 5 steps (`TICK_STEP`), `select` on release of the effects slider: equal.
- No regression found.

## Group 11: mouse_filter removals
Method: every `mouse_filter =` line of the old `src/ui` and `src/tutorial` (862) was matched to the new tree (788) by variable, enclosing function and neighbouring lines; the 68 unmatched were then read one by one.
- Dead code deleted, so nothing clickable or blocking is lost: `ChoiceTile`, `FolderTabs` (and its `GameUi.pill`), `OrnatePanel`, `PreviewFacts`, `RoundCloseButton`, `LobbyListPanel` (replaced by the Join Game list), `TutorialMenu.LessonRow` and `build` (the menu uses `GiltLessonList`; only `lesson_name`/`subtitle` are called), `UIStyle.chip`, `StatusHelp.card_tooltip`/`tooltip_for_card` (nothing sets the `tip_card` meta), `CardBrowser.Pager`, `GameSeriesOverlay._card_flow`, the ledger chips, `CardThumb`, `CtaCue`, `EngravedIcon`, `GiltMedallion`/`GiltSideNav`/`GiltStatBox`/`PickPips` (the last three were only named in comments; `PickPips.draw_gem/draw_socket/_hex` moved verbatim into `CostPips`, `GEM_R` = 15 as `R`; `SeriesDial` no longer extends `GiltMedallion` and draws the same ring, same sizes).
- Replaced by one shared helper that sets the same filter: the eight `stage.mouse_filter = IGNORE` (`StageLayout.make`: IGNORE), the FX textures (`RadialTexture.rect`: IGNORE; pills in `FxBanner` and `FxPart`), body rows of the collection pages (`CollectionUi.body_row`: IGNORE for the margin and the row), `MenuLeaf.fade_away` (old page: IGNORE on itself and every descendant while it fades, same as `_retire` and `SectionHost.swap` before), the prompt column (`PromptWell`, `PromptResponseStrip`, `PromptMarks`: same PASS/IGNORE per node), `PriceLabel` (IGNORE), history chips (`_chips`: IGNORE), `GameSeriesOverlay` pause veil (`SeriesPauseVeil`: STOP, as before).
- Moved with a variable renamed: `house_panel._head_end`, `show_row_preview`, `history_detail._games` (`row`).
- Removed on purpose (MKIT-01): the History spacer.
- `MainMenu._retire`: the old code moved the retired page by `_menu_center.position`, which the same file set to zero on every page change (`_menu_center.position = Vector2.ZERO`); the new code drops both. Equal.
- `PileBrowser` title label was PASS (it has no tooltip), now the Label default IGNORE: a click on the title now reaches the panel under it instead of stopping there; the same panel gets the click either way. Unlisted, invisible.
- `CustomiseCardScreen.close` set IGNORE on itself after emitting; `ScreenPage.leave()` does the same (line 897). Equal.
- No regression found.

## Editor-only code (coordinator's question)
Searched `src/ui` and `src/tutorial` of `22-isolation` for `get_stack`, `print_stack`, `OS.has_feature("editor")`, `Engine.is_editor_hint`, `OS.is_debug_build`, `assert(` and bare `free()`.
- `FxPlayer.capture := OS.has_feature("editor")` (fx_player.gd:54, new): `last_plan` is filled only in the editor now. The scheduling itself does not read it (the stall time uses its own `end`), only tests and `f03_fx_driver.gd`. Safe in an exported build; a test run from an export would see an empty `last_plan`. SUSPECTED, low.
- `assert()` at ui_style.gd:289 and :401 and `CardBrowser.set_filter` (card_browser.gd:407): conditions have no side effects (token lookups); in an export a wrong token falls through to a runtime error instead of an assertion. All three existed in 0.8.26.
- Bare `free()`: `PileBrowser._show` (inspect/pile_browser.gd:79, called on `self` when `parent == null`; the coordinator says it is fixed in a later change, it is still in 22-isolation), and on nodes that were never added to the tree: `draft_view.gd:557` (`tools`), `menu_cog.gd:153` (`host`), `gilt_theme.gd:102` (a local `PopupMenu`), `card_info.gd:79`, `card_details_panel.gd:659` (children removed first). Those are legal in an export.

## Group 12: resizing (narrow, wide, small)
- The project uses `canvas_items` stretch with `expand`, so the layout canvas is at least 1600x1000 and a window only grows it sideways or down; small windows scale. Headless tree dumps of the main menu pages Play, Versus Bot, Host Game, Campaign, Tutorial, Settings, Customisation, Credits and Statistics were made old and new at 1600x900, 1000x640, 2560x1080 and 1280x600: all identical except the intended LAN switch row (Host Game, +46 px) and the `SeriesRows` wrapper and `Versus` name (Versus Bot).
- The eight stage screens (campaign event, intro and map; card spin; customise card; gem purchase and shop; post game) now share `StageLayout.make/place/fit`. Same stage size (1600x1000), same scale `min(w/1600, h/1000)`, same floor of the offset. One difference: the old campaign event screen guarded `size.x > 0` only; the new one needs both sides above zero and uses scale 1 otherwise. Only matters for a window of height 0 for one frame. Invisible.
- Other screens (game table, History, collections) were not dumped at several sizes; they were compared by code. Not run at the sizes above: SUSPECTED-ok.

## Group 13: every Sfx call site
Method: every `Sfx.*(` call and every `BUTTON_META` / `FAMILY_META` string in old and new (341 against 313 hits, comments skipped), counted per sound and per file, then each difference traced.
- `back` 15 to 10: six screens (card list, gem shop, history, customise card, deck list, and the old lobby list) play it through `ScreenPage.back()` now (one call, first-pass check); stats dialog moved file.
- `deny` 34 to 33: `CustomiseCardScreen.spin` lost its fallback that spun in place when the spin screen script did not exist (the screen is always present). The others moved (`game_details` to `game_fusion_picker`, `game_prompt_banner` to `game_notices`).
- `reward_pick` 7 to 6: `take_offer` (tests only). `reward_reveal` 5 to 4: the same fallback in `CustomiseCardScreen`.
- `select` 28 to 26: `show_card_def` and `show_effect_card` of `GameDetails` share `_show_view` (one call, still once per click); the credits link moved to `CreditsView`; `game_menu`'s own volume sliders (`audio_controls`, no caller) are gone; the pile list moved to `GamePileList` (same `select`).
- `panel_open` 21 to 20 and `panel_close` 12 to 11: `OrnatePanel` (no users). `click_primary`, `tab`, `play("s")`, `hover_item`: `ChoiceTile` and `FolderTabs` (no users). `hover_item` 9 to 8 live (the counter says 7 because `MoreTile` now connects it without a lambda).
- `hover_at`: the old lobby list rows; the Join Game list is new.
- `FAMILY_META "primary"` 15 to 12: `_add_primary` of `CampaignPanel` makes both Continue and Start run; `MenuLeaf.add_start` makes the footer start; the lobby list is gone.
- `Sfx.for_fx(e, ...)` in `FxPlayer.play_destroy` (no caller left) became a direct call in `FxStrike` (same arguments, volume 0, jitter 0).
- `_apply_focus_mute` renamed `apply_focus_mute`. `install_button_sounds` 7 to 5 (explained in the first pass).
- New calls with no old twin: none found.
- Result: no sound lost or added.

# Final ledger (both passes)

Compared fully:
- First pass: all items listed above under Ledger.
- GameRewardPanels, RewardRules, SpreadGaps, RewardRow, GoldPurse, CategoryBanner; DraftView and DeckSelectView (both halves); GameSeriesOverlay, SeriesDeckModal, SeriesPauseVeil, SeriesScoreboard (compact), SeriesResults, SeriesDial and the series pages; GameFusionPicker.
- CampaignMapScreen, MapRoom, RunBar, RoomBadge.
- CardBrowser, CardGrid, CardQuery, CardFilter, CardFilterMenu, SmoothScroll, ScrollArea (code; timing and feel not measured).
- MainMenu, BotPanel, LobbyPanel, CampaignPanel, SeriesRows, MenuLeaf, MenuIdentity (12 pages, headless trees at four window sizes).
- HistoryDetail, HistoryParts, SavedSeriesList, ProfileDialog, StatsDialog, CreditsView, GameChat, GameSpectate, GameAppendix, SettingsForm.
- All 862 old `mouse_filter` assignments (68 traced by hand), all Sfx call sites, the editor-only patterns.

Compared partly:
- Smoothness of `SmoothScroll` (same step 96 and ease constant 16, stops when idle; I did not time a frame by frame run).
- Resizing of screens other than the main menu (code only; the eight stage screens share `StageLayout`).
- `LobbyPanel` rebuild without a fresh `LobbyState` (read, no trigger found).
- Cursor skin and music (only the volume and focus-mute parts).

Not compared: nothing left from the coordinator's list. Not mine and not touched: `main.gd`, `campaign_flow.gd`, `lobby_flow.gd`, core, net, stats, ai.

Findings of both passes, most serious first: none proven. Suspected and low: F1 gem label shows the final total before it counts (first pass); F2 Esc is ignored on gem shop and card list while a Settings section is open; unlisted tiny changes: volume saved at drag end instead of every tick, `FxPlayer.capture` is editor-only (a test seam), spin fallback in `CustomiseCardScreen` removed, `PileBrowser._show` bare `free()` (known, fixed later).
