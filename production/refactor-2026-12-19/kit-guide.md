# Which shared class to use (for the screen agents)

One page. If a screen needs something that is not here, look in `src/ui/gilt` and `src/ui/widgets` before writing it.
Adopt by keeping the numbers the screen has today: every helper takes them as arguments.

## Pages and popups

| You have | Use |
|---|---|
| A full-window page with `closed`, `_leaving`, `_on_back`, an Esc handler, `_modal_open` | `extends ScreenPage` (`ui/menu`): `add_backdrop`, `add_top_bar`, `back()`, `leave()`, `is_leaving()` |
| "Is something open over my page?" | `popup_open()`: menu, Settings section, modal, question, dropdown, card inspector. Start every key handler with it (MKIT-02) |
| Esc that first closes an editor or a panel inside the page | Override `step_back() -> bool` |
| Tweens of an intro or a count that a skip or close must stop | `own_tween()`, `kill_tweens()`; then set your final values yourself |
| A 1600 x 1000 stage scaled to the window | `StageLayout.make`, `.place`, `.fit`, `.STAGE` |
| A modal | `GiltModal` (`open`, `close`); its opening alone: `GiltModal.play_open(root, panel)`. A question: `ConfirmDialog` |
| "A click outside closes it" | `GiltPress.is_click(e)`: never test `pressed` alone, the wheel is a button too |
| Up / Down through a menu's rows | `GiltDropdown.step_focus(rows, step)` |
| A message that goes by itself | `Toast`: `say(text, secs)`, `hold`, `fade_in`, `fade_out`, `place`. The dark pill look: `Toast.pill` |
| A saved-game style row | `ListRow`: `info` at the left, the rest in `row` |
| A scrolling list | `ScrollArea` (edge shadows) or `SmoothScroll`; the thin bar: `UIStyle.apply_thin_scrollbar` |

## Buttons

`extends GiltPress` for anything you draw and click. Draw from `hover_k` (0..1), `down` and `is_lit()`; set `hover_in`,
`hover_out` (seconds, 0 = at once), `focus_lights`, `hit_margin`. Call `super()` in `_init`. Override `_lit_changed()` to
move more than your own drawing. Do not write `_hover`, `_has_point` or a hover tween again.
A lit control that cannot be a button: `GiltPress.activated(self, e)` in `_gui_input`.
Ready-made: `GiltButton` (words), `GiltIconButton`, `GiltRoundButton`, `GiltTab`, `GiltCheck`, `GiltSelect`, `GiltSlider`,
`MenuItem`, `ChartButton`. Fields: `GiltField`, `GiltSearch`.

## Motion (all obey Reduced motion unless noted)

| Instead of | Use |
|---|---|
| `if _tw != null and _tw.is_valid(): _tw.kill()` + `create_tween()` | `_tw = UIStyle.retween(self, _tw)` |
| kill, `create_tween`, `tween_method(func(k): ...)` | `_tw = UIStyle.ease_to(self, _tw, setter, from, to, secs)` (does not check Reduced motion) |
| A number counting up | `_tw = UIStyle.count_to(self, _tw, func(n): ..., from, to, secs)`; null = shown at once |
| Fade, or fade then free | `UIStyle.fade(node, to, secs)`, `UIStyle.fade_free(node, secs)` |
| A refusal's shake | `UIStyle.shake(c, swings, step)`: always returns to rest |
| A swell or a give | `UIStyle.pop(c, from, secs)`: 1.06 swells, 0.96 gives |

`set_process(false)` belongs in `_ready`, not `_init`: Godot switches `_process` on as a node becomes ready.

## Drawing and text

`GiltDraw`: `wash` (left to right), `wash_down`, `empty_pip` and `diamond`, `check_badge`, `dashed_box`, `dial_ring`, `glow`,
`glow_rect`, `sparkle`. `Gilt`: `gold_at(t)`, `fit_text(font, text, px, width)`, `label(text, px, colour, font)`, `PIP_DARK`.
Round gradients: `RadialTexture.of(colours, offsets, px)` (shared with the effects). Art that covers a rect:
`CardGeometry.cover_uv` / `uvs_in`. Condensed card text: `CardPainter.line_condensed`.

## Moved

| Was | Now |
|---|---|
| `MainMenu._run_stat` | `RunStat.make` |
| `DeckSelectView.gilt_scrollbar` | `UIStyle.apply_thin_scrollbar` |
| `GameSeriesOverlay.copy_entries`, `deck_modal_card`, `FLOW_*`, `COPIES_*`, `SECTION_GAP` | `DeckView.copy_entries`, `modal_card`, same names |
| `GameRewardPanels.card_view` | `DeckView.card_view` |
| `CampaignMapScreen.Badge`, `KIND_ICON`, `KIND_COL`, `BACK_ART` | `RoomBadge`, same names |
| `CardSpinFx.radial` / `sparkle`, `PostGameScreen._radial` | `GiltDraw.glow` / `sparkle`, `GiltDraw.glow_rect` |
| `GiltNavItem`, `GiltMedallion`, `ConfirmDialog.DialogButton` | `MenuItem`, `SeriesDial`, `GiltButton.focus_ring` |
| `gilt_top_bar.gd`, `gilt_seat.gd`, `player_profile.gd`, `stats_dialog.gd` | same classes, files now in `ui/menu` |

## Still written by hand in your files

- Wash polygon: gilt_lesson_list, friends_panel, customise_parts, customise_card_screen, mastery_notice, reward_row,
  answer_tile, game_action_row.
- Empty pip: card_pips, player_plate, game_action_row, deck_select_view, menu_series_panel.
- Messages: DeckBuilder `_say` can become a `Toast`. `ToastLabel` (match notices, campaign map) points at a card: keep it.
- Dashed box: deck_list_screen, history_parts (pass `antialiased` true there).
- Gold gradient: customise_parts. Hover eases of MENUS-33: the five widgets in customise_parts.
- Cutting a long name: gilt_seat, friends_panel and menu_series_panel take two letters on the first cut, `fit_text` takes
  one, so a name can end one letter later. Leave them unless the owner agrees.
