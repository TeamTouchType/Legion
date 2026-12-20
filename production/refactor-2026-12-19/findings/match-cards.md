# MCARD review (match screen: cards, cursor, field, audio, board panels, hover/hand/action/preview)

Frozen copy read: v0.8.26 (`base_0826`). Probes ran headless on a `cp -cR` copy, never on the frozen tree. All 45 files in my area were read end to end (list at the bottom). `findings/match.md` (MATCH-01..29) was read first; items it already holds are cross-referenced, not repeated.

## Overall health

The card code is carefully typed and the live path is good: one renderer (`GiltCardFace`) behind one widget (`CardWidget`), a face/overlay split with a hash gate (`face_key`) so a card repaints only when something visible changed, bounded text and texture caches, and a clean state model in `HpVial` (every animation is a pure function of a clock, so tests and screenshots can freeze any frame). `GameHoverController`, `GameHandView.spread_x` and `PlayerPlate` are readable and well commented. The worst part is not bugs but fossils. The Gilt redesign of 5 Dec replaced the whole card renderer, and the old painter (`CardLayouts.draw_square/power/tall`, `CardFaceParts`, `CardStatBadge.draw`, `CardArt.draw`, `CardStamps.draw_row`, `CardStatusIcons.draw_rows`, plus their text-fit helpers) was left behind: about 700 lines that no code path in the product reaches (MCARD-01). MATCH-06 listed the roots of that cluster; this review proves the closure. Around it sit three more kinds of leftovers: write-only flags, fallbacks for assets that now all exist, and a 644-line mesh recorder built to save a few draw calls that no longer exist. I found three bugs and proved all three with headless probes: a null ATK/DEF prints "0" on the Gilt face, reduce motion makes the hover flip log an engine error, and the first unaffordable card hitches for 22 to 26 ms while a greyscale cost gem is baked in GDScript. Duplication is concentrated in `GiltCardFace` and `CardRulesBack` (cover-fit UV maths seven times, the squeezed-name drawing five times).

Method for dead code: a script indexed every function in the area, marked as live any function whose name is referenced from live code (so same-named methods of other classes only make it more conservative), iterated to a fixed point, then I confirmed each root with qualified-name greps over `src/`, `tests/`, `data/` and scenes.

---

### MCARD-01 The pre-Gilt card painter is dead: about 700 lines behind three callerless roots
type: dead      status: PROVEN (no caller in src, tests, data or scenes outside the cluster itself)
where: `CardWidget._draw_face` only calls `GiltCardFace.draw_front / draw_rules_back / draw_card_back / draw_set_card`; the roots `CardLayouts.draw_square` (card_layouts.gd:70), `draw_power` (90), `draw_tall` (106), `draw_set_name` (247) have no caller (MATCH-06 lists these four). What only they reach:
- `CardLayouts`: `tall_text_rect`, `tall_rules_para`, `power_text_rect`, `power_rules_para`, `_art_corners`, `_gem`, `gem_center`, `pip_center`, `_jewel`, `_icons`, `_r`, `_is_unit`, `jewel_outlines`, `engraved_mark`, `_lip`, `art_radius` and the `FIELD` / `TALL` / `TEXT_*` / `FRAME_W` / `RADIUS_*` data they read (about 170 lines). `draw_empty*`, `inner_shadow`, `flourish`, `zone_rim`, `empty_scale` are live (empty zones, `GiltCardFace`).
- `CardFaceParts`: `frame`, `_bevel`, `_plate_trim`, `name_plate`, `gem`, `gem_outer`, `gem_reach`, `type_pip`, `race_type_line` (about 140 lines). Live and kept: `cost_text`, `cost_color`, `COST_CHEAP`, `COST_DEAR`.
- `CardStatBadge`: `draw`, `shape_rect`, `_inset`, `_preview_decor` and their constants (about 100 lines). Live and kept: `trend()` (read by `GiltCardFace.stat_value`).
- `CardArt`: `draw`, `_sheen`, `_band`, `_uvs`, the `FOIL*` / `INNER_SHADOW` constants (about 80 lines). Live and kept: `texture_for`, `draw_glyph`, `art_id_of`, `_radial_tex`, `_glyph_kind`.
- `CardStamps`: `draw_row`, `column_layout`, `column_bottom` (43 lines). `CardStatusIcons`: `draw_rows`, `draw_icon`, `_more_token` (42 lines; `draw_token`, `badge`, `texture`, `entries` are live).
- `CardTextLayout`: `fit_para`, `_clip_para`, `fit_name`, `split_name`, `ellipsize`, `fit_stat_fs` (about 86 lines; `fit_name_line` and `shown_text` are live). `CardGeometry.diamond_pts`, `shield_pts` (about 25 lines). `CardPainter.text_at`, `para_text` (no live caller). `CardWidget.split_name` forwarder.
problem: the Gilt redesign replaced the renderer but not the library under it. The dead code is not harmless: it is the only user of `CardJewel.gem` at card scale, drags a second `CardLayouts.FIELD/TALL` geometry table that `CardStamps.column_layout` still reads, and makes `CardPainter` look like it has more responsibilities than it has (the live `GiltCardFace` uses the painter only as a context object). Anyone fixing "the stat badge" today can edit `CardStatBadge.draw` and see nothing change. Tests that still call the dead helpers: `tests/unit/ui/card_stamps_test.gd`, `card_badge_inset_l17_test.gd`, `card_face_h21_test.gd`; dev driver `src/dev/l_status_shots.gd` (reads `CardLayouts.FIELD/TALL`). `ui_n_batch_test.gd` only uses `CardStatBadge.trend`, which stays.
change: delete the listed functions and constants in one commit, from the roots down, rerunning the closure script after each file until it prints nothing for the area. Port the three tests to the live code (`GiltCardFace` rects: `atk_rect_m`, `def_rect_m`, `gem_rect`-style helpers) or delete the assertions that only pin the old geometry; point `l_status_shots.gd` at `GiltCardFace`. Move `CardStatBadge.trend` into `GiltCardFace` (its only caller) and delete `card_stat_badge.gd`.
gain: about 700 lines and one fewer face renderer to reason about; `CardLayouts` shrinks to the empty-zone code it still serves, so it can be renamed `EmptyZone` later without a debate.
risk: low for the code (compile check plus the full suite finds any stray caller); medium for the tests (three files assert the old geometry).
behaviour: none.

### MCARD-02 A unit with no printed ATK/DEF shows "0" on the Gilt card face instead of "?"
type: bug      status: PROVEN (probe: `GiltCardFace.stat_value` on a view with `atk = null` returns `[0, colour]`)
where: src/ui/card/gilt_card_face.gd:568 (`var val := int(raw) if raw != null else 0`) and its use in `_stat` (line ~600, `str(sv[0])`)
problem: some units have a printed ATK/DEF that "varies" (`data/cards.json`: Shapeshifter Loak has `atk: null`; `MatchView` also sends `atk: null` for a unit whose stats are copied). The old badge drew `"?" if shown_v == null` (`CardStatBadge.draw` line 81), the details pane draws `?` (`CardDetailsPanel._gilt_stat`: `"?" if cur == null`), and the cost gem draws `?` for an unknown cost (`CardFaceParts.cost_text`). Only the Gilt face turned `null` into `0`, so Loak in a hand or on the board reads 0/0 while its details pane beside it says `?`. The probe: view `{atk: null, def: null, race: "Mage", ...}` gives `stat_value(pt, true) -> [0, ...]` and `stat_value(pt, false) -> [0, ...]`.
change: make `stat_value` return the text, not an int: `static func stat_value(pt, atk) -> Array` returns `["?" if raw == null else str(int(raw))]` (keep `[text, colour]`), and have the preview branch return `str(pt.pv_value)`. `_stat` then uses `sv[0]` directly (it already `str()`s it, and sizes the font from `s.length()`).
gain: the face agrees with the pane and with the printed card; removes a silent null-to-0 coercion.
risk: low: `tests/unit/ui/card_face_h21_test.gd` and `gilt_card_test.gd` read the badge text and use real numbers, so they still pass; add one test with `atk = null`.
behaviour: none (plain bug fix); the owner will see "?" on Loak and its copies where a "0" showed. If the owner decided on 0, say so, because the details pane would then be the odd one out.

### MCARD-03 Reduce motion: hovering a flip-on-hover card logs "Tween ... started with no Tweeners"
type: bug      status: PROVEN (probe below)
where: src/ui/card_widget.gd:858-867 (`_flip_to`)
problem: `UIStyle.restart_tween(self, "flip_tw")` creates a Tween first, and only then does the function test `UIStyle.reduce_motion` and return after setting `flip_t` directly. The empty Tween is then started by the engine on the next frame and Godot prints an error. Probe (headless, `UIStyle.reduce_motion = true`, a `CardWidget` with `flip_on_hover = true` and a unit view, then `_flip_to(true)` and four frames): `ERROR: Tween (bound to /root/@Control@2): started with no Tweeners. at: step (scene/animation/tween.cpp:366)`. `flip_on_hover` is set by 25 callers (collection, inspect, deck screens), so every flip under reduce motion logs it.
change: in `_flip_to` test `UIStyle.reduce_motion` before calling `restart_tween`; when reduced, also kill a running `flip_tw` (`UIStyle.restart_tween` already does that, so simply move the call below the early return and kill the old tween explicitly: `if has_meta("flip_tw"): (get_meta("flip_tw") as Tween).kill()`). Cleaner: give `UIStyle` a `restart_tween` variant that returns null under reduce motion, but that touches every caller; the local fix is enough.
gain: no engine error spam under reduce motion (it also shows up in CI logs of any reduce-motion test).
risk: low; no flip test sets reduce motion; add one that does (a `CardWidget` with `flip_on_hover`, `_flip_to(true)`, wait a frame, no error).
behaviour: none.

### MCARD-04 Write-only and never-visible leftovers (flags, a hidden rail, half a badge)
type: dead      status: PROVEN
where:
- `CardWidget.show_tooltip` (card_widget.gd:75): declared, never read. 26 code sites and 1 test write it (`w.show_tooltip = false` in `GameHandView.render` line 321, collection, deck, inspect...). Its doc says "Kept as a flag for old callers; it no longer shows anything".
- `GameHandView.HandRail` (game_hand_view.gd:369-381), `RAIL_H`, `RAIL_A`, `RAIL_LINE`, the `rail` field and its placement in `layout` (lines 202-204) and `build`: `HandRail._init` sets `visible = false` and `render` sets `rail.visible = false` every render ("the hand floats over the table (no rail)"); no test references it.
- Rest of the chevron "can act" badge in `CardOverlays` that the owner removed on 5 Dec (MATCH-06 lists only `ready_badge_draw` and `BOUNCE_PX`): `_ready_badge` (card_overlays.gd:349), `ready_badge_center`, `ready_badge_radius` (kept alive by one test, `ui_board_surfaces_test.gd:28`), `ready_bounce` (256), `BOUNCE_PERIOD_MS`, `BADGE_RIM`, `BADGE_SHADOW_READY`, `CHEVRON`.
- `GameActionRow.ActionButton.set_lit` (game_action_row.gd:426): no caller (MATCH-06 lists the same name on the row; the inner class is where it lives).
- `StatusHelp.describe(key, mine = null)` ignores `mine`, yet `card_widget.gd:628` and `card_status_icons.gd:153, 202` pass `view.get("mine")` and `GiltCardFace._status_chips` (737) does not. Nothing differs; the argument is a fossil of a "your own cards show their status text" idea the owner removed.
- `PlayerPlate.PlateLook.sweep` (always `-1`) and `PileStack.LAYER_STEP` ("Kept for callers": read once, in `_layers`, so it is a normal constant with a wrong comment).
problem: each of these looks like a live knob. `show_tooltip` in particular makes 26 call sites carry a line that does nothing, and a future reader will assume a card can show a tooltip.
change: delete `show_tooltip` and the 26 assignments (a regex `^\s*\w+\.show_tooltip = (true|false).*$` removes them; the one test that sets it loses the line); delete `HandRail` and the `rail` plumbing (`GameHandView.rail`, `build`, the `layout` lines); delete the chevron remainder and the test `test_ready_badge_sits_inside_the_card_top_border`; delete `ActionButton.set_lit`; drop the `mine` parameter of `StatusHelp.describe` and the three arguments; drop `PlateLook.sweep`.
gain: about 110 lines and 30 fewer misleading lines at call sites.
risk: low; compile check finds every caller.
behaviour: none.

### MCARD-05 Fallback drawings for assets that all exist (procedural wax seal, action glyphs, raw PNG loader)
type: dead      status: PROVEN for the shipped data (no key or action kind reaches them today)
where:
- `CardStamps.draw_seal` procedural branch (card_stamps.gd:303-350, from `var w := wax(key)` on), `_blob`, `draw_glyph` (370, 62 lines), `wax_colours`, `wax`, `used_col`, `WAX`/`OTHER_WAX` constants, and the `colours` field of `data/card_upgrades.json`: the seal draws its PNG whenever `texture(key) != null`. `assets/art/upgrades/` holds `stamp_<key>.png` for all 13 keys of `card_upgrades.json` (script-checked: none missing). The data's `_comment` calls it "the seal art's fallback drawing".
- `CardStamps._load_art` second branch (reads the raw PNG when the editor has not imported it).
- `GameActionRow.ActionButton.draw_glyph` (game_action_row.gd:571-633, 63 lines): reached only when `Gilt.icon(icon_for(kind, stance))` is null. Every `ICONS` entry has its SVG in `assets/icons/gilt/` (checked: ban, circle-arrow-up, wand-sparkles, sparkles, layers, zap, gem, sword, flame, bell, move, rotate-3d, git-merge, shield) and the authority's card actions (`attack, cast, set, activate_set, ability, power, sacrifice, sacrifice_pick, move, arcane, arcane_tribute, stance, summon`) are all mapped.
problem: about 230 lines (one fifth of `card_stamps.gd`'s length is the dead glyph and blob code) that exist for a missing-file case the build already prevents. They also keep `CardStamps` doing two jobs (data and art).
change: delete the procedural seal, `draw_glyph`, `_blob`, wax helpers and the `colours` data field; keep one placeholder branch (a plain gold circle) if a missing key must still draw something. Delete `ActionButton.draw_glyph` and the `ic == null` branch (a missing icon then draws nothing, as `_draw_plain` already does).
gain: about 230 lines and the `colours` field out of the data file.
risk: low for code; `tests/unit/ui/card_stamps_test.gd` must still find the PNGs (they exist).
behaviour: CHANGES (only if a future upgrade is added before its PNG, or an action kind before its icon: nothing would draw instead of a placeholder). The owner decides whether that safety net is worth 230 lines; I would keep the circle placeholder.

### MCARD-06 ZoneMesh and MeshPen (644 lines) batch two style boxes
type: structure      status: SUSPECTED (no draw-call measurement possible headless)
where: src/ui/card/zone_mesh.gd (55 lines), src/ui/card/mesh_pen.gd (589 lines, a port of Godot 4.6's `StyleBoxFlat` and canvas tessellation); users `CardWidget._draw_empty_zone` (card_widget.gd:766-777), tests `tests/unit/ui/ui_zone_mesh_test.gd`, `ui_card_face_redraw_test.gd`, `tests/perf/perf_screens.gd`
problem: the file header says the recording replaced "~92 draw calls" per empty zone (recess, tint, 8-ring inner shadow, rim, lip, mark three times). Today `CardLayouts.draw_empty_base` is `pt.round_rect(...)` plus `pt.ring(...)`: two style boxes. `ZoneMesh.for_zone(..., mark)` is only ever called with `mark = false` (card_widget.gd:770), so the `if mark:` branch (zone_mesh.gd:44) cannot run, and `draw_empty_mark` returns at once when `pt.pen != null` anyway. The doc comment still describes the 92-call design. So 589 lines of tessellator (MeshPen's `draw_line`, `draw_polyline`, `_polyline` (136 lines), `draw_arc`, `draw_circle`, `_ellipse`, `draw_colored_polygon`, `draw_polyline_colors` are used only by tests; the one product method is `draw_style_box`) turn about 2 draw items per empty zone into 1, for roughly 30 zones: a saving of about 30 draw items per frame, in exchange for a hand-maintained copy of an engine tessellator whose header pins it to 4.6 while the project is on 4.7.2. Any engine change to `StyleBoxFlat` corner or border maths makes the live zones differ from every other panel in the game, silently.
change: first measure with the perf harness (`tests/perf/perf_screens.gd`, windowed, on the board with `ZoneMesh.enabled = false`). If the difference is within noise, delete `zone_mesh.gd`, `mesh_pen.gd`, `CardPainter.pen` and the branches that read it (`CardLayouts.draw_empty_mark` first line, `CardWidget._zone_merged`, `is_zone_merged`), and draw empty zones live as the `ZoneMesh.enabled = false` path already does. If it matters, keep `ZoneMesh` but cut `MeshPen` to `draw_style_box` plus `emit` and delete the unused primitives and the `mark` parameter.
gain: 450 to 640 lines gone and no engine-pinned copy; or, in the second case, a 150-line recorder.
risk: high to touch blind (the pixel-parity tests `ui_zone_mesh_test` and the diff driver exist because this was hard to get right); low once measured.
behaviour: none if pixel parity holds (the live path is the reference the mesh was proved against).

### MCARD-07 The first unaffordable card hitches 22 to 26 ms while a cost gem is greyed in GDScript
type: practice      status: PROVEN (measured headless on this Mac)
where: src/ui/card/gilt_card_face.gd:482-505 (`grey_texture`), called from `_cost_gem` (line 449) when `pt.unaffordable`
problem: `grey_texture` copies the gem image, converts to RGBA8, and runs `get_pixel`/`set_pixel` over every pixel in two nested GDScript loops, then regenerates mipmaps. Measured on the three gem parts: `cost_gem` 436x512 took 22.4 ms, `cost_gem_arcane` 496x512 took 25.8 ms, `cost_gem_spirit` 432x512 took 21.9 ms. A 60 fps frame is 16.7 ms, so the frame in which the first unaffordable card of each gem kind is drawn (the player's first turn with any card they cannot pay for, or an Arcane or Spirit in hand) drops at least one frame, up to three in a row when the three kinds first appear together. The result is cached, so it happens once per kind per run.
change: either draw the existing gem texture through a tiny `canvas_item` shader with a `grey` uniform (luma times `UNPAID_GREY` plus `UNPAID_LIFT`, alpha kept), which needs no image work and no cache, or bake the three greys once during the splash (`Gilt.part` is already warmed there) so the hitch lands on a loading screen. The shader is the smaller change: `GiltDraw.tex` gets an optional material, or `_cost_gem` sets `pt.ci.material` around the one draw.
gain: removes a visible hitch at the moment the player is reading their hand.
risk: low to medium: the shader result must match the baked pixels closely enough for any screenshot of an unaffordable card; baking at splash keeps pixels identical and is the zero-risk variant.
behaviour: none (baking) or a sub-visible difference (shader); owner confirms if it takes the shader.

### MCARD-08 The "cover-fit" UV maths is written out seven times
type: duplication      status: PROVEN (read side by side)
where: `CardCosmetics.art_fit(ts, face_size)` (card_cosmetics.gd:634) is the shared helper; the same `kk = max(w/ts.x, h/ts.y); vis = size / (ts * kk); off = (1 - vis) / 2` is re-derived in `CardRulesBack.draw` (card_rules_back.gd:86-92), `GiltCardFace._art` (gilt_card_face.gd:203-209), `GiltCardFace.cover_rounded` (764), `GiltCardFace.set_back_uvs` (809), `CardBack.cover_region` (card_back.gd:117), `CardCosmeticLayers._draw_art` (uses `art_fit`), and `CardDetailsPanel.ArtCrop` / `GiltArt._draw` (card_details_panel.gd:100-104 and 263-267, a variant with a focus offset).
problem: a bug in the rounding or in the focus handling has to be fixed in each. `ArtCrop._draw` and `GiltArt._draw` are also copies of each other (the first is dead with MATCH-02).
change: add one `static func cover_uvs(tex_size: Vector2, dst: Vector2, pts: PackedVector2Array, focus: Vector2 = Vector2(0.5, 0.5)) -> PackedVector2Array` to `CardGeometry` (it already owns `round_rect_pts`) returning the per-point UVs, and make the five `GiltCardFace`/`CardRulesBack`/`GiltArt` sites call it; `CardBack.cover_region` and `art_fit` become one-liners over a shared `cover_rect(tex_size, dst) -> Rect2` (visible UV rect).
gain: about 60 lines out, one place for the fit rule.
risk: low to medium: art alignment is visible; there is no pixel test for art alignment, so compare screenshots of a unit, a spell and a card back before and after.
behaviour: none.

### MCARD-09 Squeezed (condensed) text with a shadow is drawn five different ways
type: duplication      status: PROVEN (read side by side)
where: `CardPainter.text_squeezed` (card_painter.gd:182), `GiltCardFace._name_banner` (gilt_card_face.gd:243-270), `_compact_name` (285-315), `set_card_name` (835-868) and `CardRulesBack._ribbon` (card_rules_back.gd:127-165); plus name fitting twice (`CardTextLayout.fit_name_line` and `GiltCardFace.name_fit`), and the six-argument `draw_string` tail `TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os` written 16 times (14 in `gilt_card_face.gd`, 2 in `card_rules_back.gd`)
problem: each does "compute `xk`, if `xk < 0.999` set a horizontal-scale transform about `x`, draw shadow then text (and a `pt.trace` record for tests), reset the transform". They differ in details that look accidental (shadow offset formula, whether the tracing record is before or after the transform), so a fix in one (for example the Defense-stance upright transform) does not reach the others.
change: one `GiltDraw.squeezed_line(pt_or_ci, font, text, pos, fs, col, xk, shadow_col, shadow_off, os)` in `src/ui/widgets/gilt_draw.gd` (or `CardPainter.line`), with an optional trace; a `draw_text(ci, font, pos, text, fs, col, os)` helper for the repeated 6-argument tail. The five sites keep their layout code and delegate the draw.
gain: about 80 lines out, one tracing seam instead of five (also helps MATCH-20: the `pt.tracing` branches shrink from ten to one).
risk: medium: name text is the most-looked-at pixel on a card; the `card_face_h21_test` and `ui_feedback_*` trace tests pin positions exactly, which is what makes the refactor safe.
behaviour: none.

### MCARD-10 The test-mode settings path is copied seven times, and Music/Sfx are twin copies with different guards
type: duplication      status: PROVEN (copies), SUSPECTED (the guard difference matters)
where: `return TEST_SETTINGS_PATH if DeckStore.PATH == DeckStore.TEST_PATH else ...` in `Music.settings_path` (music.gd:26), `Sfx.settings_path` (sfx.gd:19), `CursorSkin.settings_path` (cursor_skin.gd:259), `DuelControls.settings_path` (duel_controls.gd:197), `GameLog` (game_log.gd:106), `Customisation` (customisation.gd:70), `KeyBinds` (key_binds.gd:189). `Music` and `Sfx` repeat `set_volume`, `get_volume`, `set_muted`, `is_muted`, `load_settings`, `_save`, `rescaled`, `_ensure_bus`, `_apply`.
problem: UI and audio code depend on `DeckStore` only to learn whether a test is running, and a new settings file has to remember the switch (seven times so far). The two audio channels have drifted: `Music.load_settings` is idempotent (`if _loaded: return`) and its getters self-load; `Sfx.load_settings` re-reads the file every call and resets `_mute_unfocused`, `Sfx.get_volume()` and `is_muted()` do not self-load, so `Sfx.load_settings()` is called defensively from `game_screen.gd:184`, `game_menu.gd:982`, `settings_form.gd:56` and about 20 dev drivers. The mute threshold is `<= 0.001` in Music and `<= 0.0` in Sfx.
change: one `UserSettings.path(name: String) -> String` in `src/core/` (test-mode aware, injected once at startup by `DeckStore`) replacing the seven copies; one `VolumeChannel` class (volume, muted, bus name, config section, `load_once()`, `save()`) that `Music` and `Sfx` each own an instance of. Make `Sfx.load_settings` idempotent like Music's and drop the defensive calls.
gain: about 120 lines out; one rule for mute and load.
risk: medium: audio settings are persisted user data (`SCALE_KEY` migration must stay); covered by `tests/unit/audio/music_volume_scale_test.gd`, `sfx_agent_mute_test.gd` and `tests/unit/ui/sfx_test.gd`.
behaviour: none intended; the mute threshold becomes one value (a volume between 0 and 0.001 would now mute in Sfx like Music), which the owner cannot hear.

### MCARD-11 Small duplicated literals and hand-rolled animation clocks
type: duplication      status: PROVEN
where:
- `UNIT_CATS` is defined in `CardWidget` (card_widget.gd:44), `GiltCardFace` (gilt_card_face.gd:42) and `MenuCardFan` (menu_card_fan.gd:49, in a different order), while `CardDB.is_unit_category` and `CardLayouts._is_unit` (dead) say the same thing.
- `FieldGeo.CARD (94.7, 142.05)`, `HAND_REST (110, 165)`, `HAND_CARD (152.8, 229.2)` repeat `CardWidget.SIZES` for "board", "mini", "hand".
- `CursorSkin.ART` lists `wait_0` ... `wait_11` by hand (lines 69-72) while `ANIMATED[&"wait"]["frames"]` says 12.
- `CardOverlays` hand-rolls five `sin(Time.get_ticks_msec() / PERIOD * TAU)` breathing loops (card_overlays.gd:92, 107, 168, 252, 259) although `UIStyle.breathe(t, amp, period)` exists and `PlayerPlate` and `CardLayouts.draw_empty_pick` already use it; `ActionButton._draw` does the same at game_action_row.gd:521.
problem: a card category or size change must be remembered in several places; the breathing loops ignore `UIStyle`'s reduce-motion handling in three of five places (the reduce-motion test is repeated by hand).
change: `CardDB.is_unit_category` everywhere; derive `FieldGeo` sizes from `CardWidget.SIZES` (or the other way round, in one table in `FieldGeo`); build the `wait_*` art keys in a loop; use `UIStyle.breathe` in the five overlays.
gain: about 40 lines out; fewer places to forget.
risk: low.
behaviour: none (the breathing curves are already sines of the same period; check the three that skip reduce motion).

### MCARD-12 Per-frame work that is never needed after startup
type: practice      status: PROVEN (by reading), cost small
where: `CursorSkin.PressDriver._process` calls `warm_one()` every frame forever (cursor_skin.gd:539): once all 12 tilt frames (2 arts x `PRESS_STEPS` 6) are cached it still builds 12 key strings with `"%s_%d_%d" % ...` and does 12 dictionary lookups per frame to learn there is nothing left. `GameCursor.update` (per frame) calls `gs.sacrifice.changed.is_connected(...)` and connects lazily instead of wiring once (game_cursor.gd:42-43). `CursorSkin.rotate_about` allocates an Array per output pixel (startup only).
problem: pure waste (microseconds per frame), but it is the only reason the press driver cannot sleep (compare MATCH-29).
change: `warm_one` sets a static `_warm_done` once it returns false, and `PressDriver` stops calling it (or `set_process(false)` until the button goes down); `GameCursor` connects `sacrifice.changed` once from `_init` or a one-shot `bind()` after the screen builds `gs.sacrifice` (check `GameScreen._init` order).
gain: removes a constant per-frame cost on every screen; one fewer lazy-connect.
risk: low.
behaviour: none.

### MCARD-13 Cost "trend" is decided by comparing colour values
type: practice      status: PROVEN (by reading)
where: `GiltCardFace.cost_ink` and `cost_changed` (gilt_card_face.gd:518-536) test `CardFaceParts.cost_color(v) == CardFaceParts.COST_CHEAP` and `== COST_DEAR`
problem: the answer to "is this card cheaper than printed" is read back out of a colour constant, so retuning `COST_CHEAP` (the green) to equal another value, or any change in `cost_color`, flips game-state-looking logic. `CardStatBadge.trend` does the right thing for ATK/DEF (returns -1/0/+1).
change: `static func cost_trend(v: Dictionary) -> int` (the comparison now inside `cost_color`) in `CardFaceParts`; `cost_color`, `cost_ink` and `cost_changed` call it.
gain: 15 lines clearer; no behavioural coupling to colour values.
risk: low (`tests/unit/ui/card_details_cost_sources_test.gd` and `card_face_h21_test.gd` exercise the cost ink).
behaviour: none.

### MCARD-14 Records are untyped dictionaries with string keys (card rules back, change sources, keyword spans)
type: practice      status: PROVEN (by reading)
where: `CardRulesBack` layout items (about 15 keys: `kind, text, font, fs, col, xk, h, ...`, built at card_rules_back.gd:303 and read at 100-160), `ChangeSources.entries` (11 keys), `CardKeywords.spans` marks (`from, to, kind, key, col, plain`), `CardPainter.hits` and `text_hits`, `OppHandFan.card_place` (`{c, rot}`), `FieldShade.vignette_uv`
problem: GDScript cannot check a mistyped key (`item["xk"]` against `"xK"`); all are produced and consumed in the same file or pair of files, which is the safest place to give them a class. The code base is otherwise very strongly typed (MATCH review: no function without a return type).
change: small `RefCounted` records (`CardRulesBack.Item`, `ChangeSources.Entry`, `CardKeywords.Span`) with typed fields; the layout cache stores them; only the builders and the one reader per file change.
gain: typo-proof keys and autocompletion in the three most key-heavy structures.
risk: low to medium: `CardRulesBack` has trace tests that read the items.
behaviour: none.

### MCARD-15 Three ways to own a per-node tween, and a stale-click check written by hand
type: duplication      status: PROVEN (by reading)
where: `GameHoverController._kill_tween` with meta `hv_tw` (game_hover_controller.gd:359) and its two `create_tween` calls in `lift`/`unlift`; `GameHandView._stop_move` with meta `hand_move_tw` (game_hand_view.gd:284) beside its own `UIStyle.restart_tween(holder, &"hand_move_tw")` at line 271; `UIStyle.restart_tween` (ui_style.gd:455) does exactly the kill-then-create-and-store. `GameActionRow.run_action` (lines 268-282) rebuilds the full legal-action list on every click and compares six fields by hand, with a line that mixes tabs inside the `and` chain (line 279).
problem: the hover tweens bypass the helper that exists for the purpose, so `_kill_tween` and `restart_tween` can disagree about the meta key's type (`String` "hv_tw" vs `StringName`); the stale-click check duplicates the action signature that `_act_sig` already computes.
change: `lift`/`unlift` use `UIStyle.restart_tween(w, &"hv_tw")` (the parallel flag is set on the returned tween); `GameHandView._stop_move` becomes `UIStyle.kill_tween(holder, &"hand_move_tw")` (one new three-line helper beside `restart_tween`); `run_action` compares `_act_sig([a])` with `_act_sig` of the candidates instead of six `b.get(...)` tests.
gain: about 25 lines and one convention.
risk: low (hover and action-row tests are plentiful).
behaviour: none.

---

## Looked at and fine

- `CardWidget` face/overlay split and `face_key()` hash gate: unusual (two internal canvas items and a hash of everything visible) but it is what keeps hovering a hand of 10 cards cheap; the `_follow_text_k` settle logic looks odd and is correct.
- `CardPainter._sb` and `CardOverlays._ring_sb`: one shared `StyleBoxFlat` mutated between `draw_style_box` calls looks like a bug; it is safe because the canvas copies the style box into the draw list immediately.
- `CardCosmetics` registry of `WeakRef`s (`_live`) and `CardCosmeticLayers.sync` applying new parameters to an existing material (`apply`) instead of rebuilding it: I checked for per-redraw mesh or material rebuilds and found none.
- `CardRulesBack` layout cache (bounded at 240 entries) and `CardTextLayout` paragraph cache (bounded, cleared past `PARA_CACHE_MAX`): bounded caches, not leaks.
- `Sfx.debug_played`, `debug_ui`, `debug_hover`: look like product state growing forever; each is trimmed at 200 entries (the test-hook concern is MATCH-20).
- `Sfx._play_ui` per-frame priority coalescing and `FALLBACKS`: correct and simple; `Music`/`Sfx` crossfade design is sound.
- `HpVial`: 1,050 lines for one bar, but every state is a pure function of `_now()` and a start time, so the many `_t0 = -INF` fields are the design, not a smell; the sleep in `step()` is why MATCH-29 found it healthy.
- `HpVial.set_hp` is 62 lines with a long branch tree; each branch is one event (damage, heal, snap, reduced motion) and the tests per branch are thorough.
- `PileStack._notification(NOTIFICATION_READY)` re-sleeping `_process` after Godot enables it: documented fix for a real frame-cost bug (H7).
- `GameHoverController` per-frame polling (MATCH-15): the `_close_at` grace period and `target_rect` geometry are the right way to do hover on moving, scaled holders.
- `FieldShade` embedding its shader source as a string and `FieldButton.LinePulse.SHADER` loading a `.gdshader` path: inconsistent but both small; not worth a change.
- `ApGemRow` `clock` Callable and `FieldGeo` constants authored on the 1600x1000 frame: test seam and design frame, deliberate.
- `CardStamps.entries` and `CardKeywords` regex built once at class load: fine.

---

## Files

read in full: src/ui/card/card_art.gd
read in full: src/ui/card/card_back.gd
read in full: src/ui/card/card_cosmetic_layers.gd
read in full: src/ui/card/card_cosmetics.gd
read in full: src/ui/card/card_face_parts.gd
read in full: src/ui/card/card_geometry.gd
read in full: src/ui/card/card_icons.gd
read in full: src/ui/card/card_jewel.gd
read in full: src/ui/card/card_keywords.gd
read in full: src/ui/card/card_layouts.gd
read in full: src/ui/card/card_overlays.gd
read in full: src/ui/card/card_painter.gd
read in full: src/ui/card/card_rules_back.gd
read in full: src/ui/card/card_stamps.gd
read in full: src/ui/card/card_stat_badge.gd
read in full: src/ui/card/card_status_icons.gd
read in full: src/ui/card/card_text.gd
read in full: src/ui/card/card_text_layout.gd
read in full: src/ui/card/gilt_card_face.gd
read in full: src/ui/card/mesh_pen.gd
read in full: src/ui/card/transform_glyph.gd
read in full: src/ui/card/zone_mesh.gd
read in full: src/ui/card_widget.gd
read in full: src/ui/cursor/cursor_skin.gd
read in full: src/ui/cursor/game_cursor.gd
read in full: src/ui/field/card_shadow.gd
read in full: src/ui/field/field_button.gd
read in full: src/ui/field/field_geo.gd
read in full: src/ui/field/field_shade.gd
read in full: src/ui/field/opp_hand_fan.gd
read in full: src/ui/audio/music.gd
read in full: src/ui/audio/sfx.gd
read in full: src/ui/board/ap_gems.gd
read in full: src/ui/board/card_details_panel.gd
read in full: src/ui/board/change_sources.gd
read in full: src/ui/board/details_empty_art.gd
read in full: src/ui/board/duel_controls.gd
read in full: src/ui/board/hp_vial.gd
read in full: src/ui/board/pile_stack.gd
read in full: src/ui/board/player_effects.gd
read in full: src/ui/board/player_plate.gd
read in full: src/ui/game/game_hover_controller.gd
read in full: src/ui/game/game_hand_view.gd
read in full: src/ui/game/game_action_row.gd
read in full: src/ui/game/game_combat_preview.gd
not read: (none; `game_preview*.gd` matches only `game_combat_preview.gd`)
