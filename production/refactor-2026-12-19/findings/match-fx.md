# Match screen, second pass: fx/** and the rest of game/** (MFX)

Reviewer: lead-programmer, read only, frozen copy of v0.8.26 (`/private/tmp/claude-501/s/284471744846/scratchpad/base_0826`). Probes ran headless on a copy (`.../scratchpad/mfx_copy`). Items of `findings/match.md` are not repeated; where I passed one I say "confirms MATCH-nn".

**Coverage warning, read first.** I did NOT read the whole assigned area. Read in full: all of `src/ui/fx/` except `fx_player` (only `play` and its helpers, lines 300-649), `fx_view_queue`, `fx_banner`; and in `src/ui/game/`: `game_ui`, `game_board_view`, `game_details`, `game_series_overlay`, `game_log`, `game_sacrifice_mode`, `prompt_options_modal`, `duel_clock`, `duel_clock_view`, `idle_clock`, `game_inspect`, `game_combat_preview`. `game_prompt_banner.gd` I read only at 1-420, 2405-2528, 2640-2808 plus a full function inventory (its other lines rest on MATCH). `deck_select_view`, `game_menu`, `game_chat`, `game_spectate`, `game_sidebar`, `game_appendix`, `game_dev_window` and about 20 small widget files were NOT read: I only ran function-length scans, `_process`/static/cross-file-private greps and read a few fragments. The per-file list at the end is exact. Any "no problem found" for an unread file is worth nothing.

## Overall health

The fx layer is better than its size suggests. Every effect is a small `FxPart` with `new_tween`, `add_node`, `add_cleanup` and a `length_for()` the scheduler can read; reduced motion is handled in almost every effect; per-frame work is gated well (CtaCue, PromptArrow, duel clock redraw signature). The pure-timing statics (`FxSummon.length_for`, `FxStrike.hp_after`, `DuelClock.Glass`) are testable and tested. The best parts: `DuelClock` (injectable clock, no scene dependencies), `GameInspect`, `GameSacrificeMode`, `PromptOptionsModal`, `FxResourceEffects`, `FxFizzle`.

The worst parts are not the effects but what surrounds them. (1) Everything that two effects both need is written once per effect: a pseudo-random hash (4 copies), `_out` easing (3), `_span` (2), the additive CanvasItemMaterial (11 files), the dissolve shader constant (2) and its material setup (5), the radial gradient (MATCH-11), "mote flies to pile and sparks" (3), the Trail setup (2), "card origin = slot or pile anchor" (3), the big-card-plus-pill-plus-backdrop stage (2), the struck-plate z-raise (2), and nine copies of `settings_path()`. (2) Slots, events and per-effect state travel as untyped Dictionaries (`{p, zone, slot}` unpacked 42 times, the slot item with ten string keys, `ctx` with ten keys in `FxStrike._run`), and the kind of summon, sigil and status art is a free string with silent fallbacks. (3) The host is duck-typed (`FxPlayer.screen: Control` with ~25 `call`/`has_method` uses), so a renamed screen method silently turns an effect into a no-op. (4) Two functions carry the schedule: `FxPlayer.play` (312 lines, sched entries are untyped arrays of varying length) and `GamePromptBanner` (3,005 lines, five modules). Splits for both are proposed below. One real bug (ghost size at small windows) and one dead field (`CoinFlip.winner_is_me`) were found with proof; the rest are structure and duplication. Nothing here needs a redesign; most items are mechanical.

Counts: see the end of the file.

---

### MFX-01 Field ghosts ignore field_scale below 1 (wrong size at small windows)
type: bug      status: PROVEN
where: `src/ui/fx/fx_pile_effects.gd:97-102` (`_ghost`), against `src/ui/fx/fx_summon.gd:240-251` (`fit_field`)
problem: `_ghost` builds a CardWidget (`setup` sets its minimum size to the base board size) and then shrinks it with `custom_minimum_size = sz; size = sz`, with `sz = g.size * field_scale`. A Control that is not in the tree keeps a stale combined minimum size, so a smaller `size` is clamped back up. Probe (`mfx_copy/probe_tmp/p.gd`): base `(94.7, 142.05)`, wanted at 0.8 `(75.76, 113.64)`, got `(94.7, 142.05)`, still `(94.7, 142.05)` after a frame. `FxSummon.fit_field` exists exactly for this ("Godot refreshes a Control's minimum-size cache deferred, so a smaller size is applied again once it has": `set_deferred("size", sz)` and `.round()`), but `_ghost` (destroy, sacrifice, material, hold ghosts, summon ghost) never got it. `field_scale()` is `FieldGeo.board_scale` and goes below 1 in windows smaller than the 1600x1000 design (`SCALE_MIN` floor), so ghosts of destroyed or sacrificed field cards are bigger than the slot they stand in. Only `FxSummon._mat_ghost` and `FxTransform.prepare` use the correct path.
change: Move `fit_field(g: CardWidget, screen: Object) -> Vector2` from `FxSummon` to `FxPart` (static, next to `fx_slot_global_rect`) and call it from `FxPileEffects._ghost` (replace lines 98-102 by `FxPart.fit_field(g, _fx.screen)`), `FxSummon._mat_ghost` (line 289) and `FxTransform.prepare` (line 76). Keep `FxSummon.fit_field` as nothing (the unit test `hud_feedback_2026_12_07_test.gd:314` should call `FxPart.fit_field`). Also give `FxHost` (MFX-09) a typed `field_scale()`.
gain: ghosts match their slot at every window size; one implementation of "fit a ghost to the field" instead of two that disagree.
risk: low. Covering tests: `tests/unit/ui/hud_feedback_2026_12_07_test.gd` (fit_field), `fx_f03_test`, `fx_f04_test`, `fx_f12_unit_lethal_test`. Add one test: `_ghost` at a screen with `field_scale() == 0.8` returns `size == (base * 0.8).round()` after one frame in the tree.
behaviour: none (bug fix; only visible in windows below the design size)

### MFX-02 FxPlayer.play: split into a plan object and per-event planners
type: structure      status: n/a
where: `src/ui/fx/fx_player.gd:318-629`
problem: see "Split proposal B" below for the exact function list. Summary: 312 lines, 36 match arms, 14 local accumulators, the schedule is `Array` of arrays `[time, Callable, tag, inner]` whose length varies (callers `sched[-1].append(tag)` after `_prehide`, consumers test `.size() > 2` and `.size() > 3`), holds are `[index, seconds]`, the "fast" ternary `(0.3 if fast else 0.9)` appears 8 times, and the batch compression (612-624) is pure math buried in the same function. Confirms and sharpens MATCH-04.
change: Split proposal B.
gain: each event type is readable and testable alone; compression becomes a pure static function that can be unit-tested without a scene (today only `last_plan`, a test-only field, exposes the result); removes the variable-length array protocol.
risk: medium (timing is tuned by hand and many tests assert it). Covering tests: `fx_set_piece_timing_test`, `fx_k4_trap_window_attack_test`, `fx_m5_status_clear_order_test`, `fx_av_sync_test`, `fx_k1_spotlight_sound_test`, `fx_fizzle_2026_12_14_test`, `ui_l9_control_move_test`, `ui_l8_status_fx_test`, `ui_l4_animation_queue_test` (they read `last_plan`). Keep `last_plan` as `Array[Dictionary]` produced from the new steps until the tests move.
behaviour: none

### MFX-03 GamePromptBanner: split into rules, widgets, toast, response strip, well
type: structure      status: n/a
where: `src/ui/game/game_prompt_banner.gd` (3,005 lines)
problem: see "Split proposal A". Of its ~140 functions, 29 are pure static rules (no UI), 5 inner widget classes plus 12 builders are widgets, and 3 groups of instance state (toast/wait, peek, tray/well) are independent of the pending-choice banner. Confirms MATCH-03 and gives the function lists.
change: Split proposal A.
gain: the pure rules become unit-testable without building a banner (today every `can_peek`, `option_value`, `exact_payment` test needs a GameScreen); `PromptOptionsModal` stops depending on `GamePromptBanner` for `CONFIRM_H`, `SOURCE_HEAD_PX` and `pane_view` (wrong-direction dependency, MFX-17); the banner proper drops to about 900 lines.
risk: medium-high (the file is the most-tested UI file: `ui_f03_prompt_test`, `ui_fb08_prompt_test`, `ui_fb1207_prompts_test`, `ui_fb1207b_prompts_test`, `ui_fb1210_engine_prompts_test`, `ui_feedback_2026_12_08_prompt_test` call these by name). Do it in the order given (rules first, then widgets) and keep thin forwarding statics on `GamePromptBanner` for one release so the tests move one at a time.
behaviour: none

### MFX-04 One FxMath: random hash, easing and spans written four times
type: duplication      status: n/a
where: `fx_blast.gd:38` (`rnd`), `fx_transform.gd:247` (`h`), `fx_status_art.gd:75` (`_rnd`, with a seed), inline in `fx_sigil.gd:151` (`_draw_ash`): all `sin(i * 12.9898 + k * 78.233) * 43758.5453` fractional. Easing `_out(x, p)`: `fx_blast.gd:71`, `fx_summon_art.gd:57`, `fx_transform.gd:252`. `_span(a, b, t)`: `fx_serpent_art.gd:50`, `fx_summon_art.gd:66` (instance methods that do not use `self`). `_ss` wrapper of `smoothstep` (`fx_status_art.gd:80`), `_smooth` (`fx_serpent_art.gd:54`). `collection/card_spin_fx.gd` and others use the same `_out` shape (grep `func _out`).
problem: the same tuned constants are four copies; a fix to the hash (it repeats visibly for small i) would have to be made in four files. Instance methods that never use `self` cannot be called from tests or other effects.
change: new `src/ui/fx/fx_math.gd`, `class_name FxMath extends RefCounted`, statics: `rnd(i: float, k: float = 0.0, seed: float = 0.0) -> float`, `ease_out(x: float, p: float) -> float`, `span(t: float, a: float, b: float) -> float`, `smooth(x: float) -> float`. Replace the copies (keep argument order of each caller by adding thin call sites, no behaviour change; `FxStatusArt._rnd` passes its seed as the third argument).
gain: one definition, testable, about 40 lines fewer.
risk: low. Covering tests: fx and effect tests listed in MFX-02 (visual draws are not asserted); add a golden test that `FxMath.rnd(3.0, 7.0)` equals the old value from each copy.
behaviour: none

### MFX-05 One FxGfx for the additive material, the dissolve shader and the radial gradient
type: duplication      status: n/a
where: additive `CanvasItemMaterial` (`blend_mode = BLEND_MODE_ADD`) built in 11 ui files: `fx_status.gd`, `fx_serpent_art.gd`, `fx_blast.gd`, `fx_resource_effects.gd`, `fx_control_move.gd` (twice), `fx_player.gd`, `fx_sigil.gd`, `fx_summon_art.gd`, `fx_transform.gd` (twice), `post_game_screen.gd`, `ambient_motes.gd` (grep count 11 files, 13 sites). `DISSOLVE_SHADER` const in `fx_card_effects.gd:8` AND `fx_transform.gd:34` (same path); `FxSerpent`, `FxPileEffects`, `FxSummon` reach for `FxCardEffects.DISSOLVE_SHADER`; the "ShaderMaterial + dissolve parameters" block is repeated in `FxSerpent._rise_and_merge`, `FxPileEffects._dissolve`, `FxSummon._shatter_up`, `FxTransform` (2). Radial gradient textures (confirms MATCH-11): `fx_player`, `fx_part._make_backdrop`, `fx_strike._vignette`, `coin_flip._radial` (+ `_pool_tex`, `_glow_tex` statics), `fx_status_art._soft_tex`.
problem: each additive node allocates its own material (a draw-call state, harmless alone, wasteful for 30 motes per burst); two constants name the same shader.
change: new `src/ui/fx/fx_gfx.gd` (`class_name FxGfx`), statics with a cached resource each: `additive() -> CanvasItemMaterial` (one shared instance; safe because no caller mutates it, check `fx_control_move` which sets nothing on it), `dissolve(edge: Color, progress: float = 0.0) -> ShaderMaterial` (new instance per card, shader loaded once), `soft_disc(px: int = 64) -> GradientTexture2D` (cached; `coin_flip` and `fx_status_art` call it). Delete `FxTransform.DISSOLVE_SHADER`.
gain: one place to tune; fewer allocations per effect; removes the shader-path duplicate.
risk: low. Covering tests: effect tests plus `fx_cleanup_weak_test`. A shared CanvasItemMaterial must never be modified by a caller: add a note in the doc comment.
behaviour: none

### MFX-06 Three copies of "mote flies to the pile, sparks, frees" and ~15 of "node, tween t 0 to 1, free"
type: duplication      status: n/a
where: `fx_pile_effects.gd:467-479` (`material` tail), `fx_summon.gd:298-312` (`_to_pile`), `fx_serpent.gd:222-233` (`_rise_and_merge` mote). The "spawn a node, tween `t` from 0 to 1 over a life, free it" shape: `FxSummon._climax` (3), `FxSerpent` crack and ring, `FxPileEffects.exhaust` void sigil and `_sigil`, `FxStrike` rings and numbers, `FxSpotlight`, `FxTransform` (2); `FxPileEffects._sigil` is the only helper and it is private to that file.
problem: each copy re-implements lifetime handling (`add_node`, tween on `_fx.new_tween`, `free_node` at the end, `add_cleanup`); one of them is the place a leak or a freed-lambda log (MATCH-17) will be fixed and the other two will keep it.
change: add to `FxPart`: `play_t(node: Node, life: float, step: Callable, layer: Node = null) -> Tween` (adds node, tweens a float 0 to 1 calling `step`, frees node on finish or cleanup) and `mote_to(from: Vector2, to: Vector2, col: Color, life: float, on_arrive: Callable) -> void`. Call from the 3 + ~15 sites.
gain: about 150 lines fewer; one lifetime rule for all effect nodes.
risk: medium (touches 9 files; tweens order matters for `finish_all`). Covering tests: `fx_cleanup_weak_test`, `fx_f03_test`, `fx_f04_test`, `fx_set_piece_timing_test`.
behaviour: none

### MFX-07 settings_path() written nine times, one of them hosted by GameLog
type: duplication      status: PROVEN
where: `func settings_path()` in `board/duel_controls.gd:197`, `cursor/cursor_skin.gd:259`, `audio/sfx.gd:19`, `audio/music.gd:26`, `gilt/player_profile.gd:53`, `game/game_log.gd:105` (with `TEST_SETTINGS_PATH := "user://test_ui_layout.cfg"`), `game/side_tabs.gd:221` (forwards to `GameLog.settings_path()`), plus two more (grep `func settings_path` in src: 9). Each has its own `TEST_SETTINGS_PATH` const and the same `DeckStore.PATH == DeckStore.TEST_PATH` test.
problem: production code branching on a test switch in nine places; `SideTabs` depends on `GameLog` only to read a file name (wrong-direction dependency); a tenth user will copy it again.
change: `src/core/user_settings.gd` (`class_name UserSettings`), `static func path(channel: String) -> String` returning `UIStyle.SETTINGS_PATH` or `"user://test_%s.cfg" % channel` in tests, and a `static var test_mode := false` set by the test harness instead of reading `DeckStore.PATH`. Replace the nine functions with `UserSettings.path("ui_layout")` etc. Keep file names so existing test fixtures still find them.
gain: one rule for where settings live; removes `GameLog.settings_path` and `SideTabs.settings_path`.
risk: low-medium (the test file names must stay the same; tests that delete those files). Covering tests: `duel_clock_test`, settings tests in `tests/unit/ui` (grep `test_ui_layout`).
behaviour: none

### MFX-08 Slot references and slot items are untyped Dictionaries unpacked 42 times
type: practice      status: n/a
where: `at`/`to`/`from` records `{p, zone, slot}` unpacked as `int(at["p"]), String(at["zone"]), int(at["slot"])` 42 times in `src/ui/fx/` (12 in `fx_card_effects.gd` alone) with `_fx.fx_slot_item(...)` 23 times; slot-key string builders in three files: `GameBoardView.key` (`"side:zone:slot"`), `FxStatus._slot_key` (`"p:zone:slot"`), `FxPlayer.transient_key`; `GameBoardView.slots` values are Dictionaries with ten string keys (`zone_node, bg, holder, widget, hash, pidx, label, zone, rot, ring`) read by fx, hover, selection by name.
problem: a misspelt key is `null` at run time (`it["widget"]` on a missing key errors only when that path runs); the key format differs between files so a lookup built in one will not match another.
change: `src/ui/field/slot_ref.gd`, `class_name SlotRef extends RefCounted` with `var p: int, zone: String, slot: int`, `static func from_event(d: Dictionary) -> SlotRef` (returns null for `{}`), `func key() -> String`. `class SlotItem` (or `board/slot_item.gd`) with typed fields for the ten keys, returned by `GameBoardView.slot_item()`. `FxHost.slot_item_at(ref: SlotRef) -> SlotItem` (MFX-09). Migrate effect by effect; fx first, since `GameBoardView.render` fills the dictionary.
gain: typed access, one key format, removes about 100 lines of unpacking; compile-time catch of misspelt fields.
risk: medium (hover and selection use the dictionary too; migrate the board last). Covering tests: `ui_hand_selection_1211_test`, `cards_board_1207b_screen_test`, the fx tests.
behaviour: none

### MFX-09 FxPlayer.screen is a Control used through 25 duck-typed calls
type: practice      status: SUSPECTED
where: `fx_player.gd` (`screen: Control`), calls such as `screen.call("field_scale")` guarded by `has_method` (`fx_pile_effects.gd:99`, `fx_summon.gd:242`), `screen.call("is_spectator")` in `fx_game_end.gd`, and direct calls to `fx_slot_item`, `fx_slot_global_rect`, `plate_of`, `pile_anchor`, `hand_anchor`, `me`, `view`, `mv`, `banner_layer`, `fx_layer`, `board_global_rect`, `side_center`, `gone_hand_cards`.
problem: `project.godot` has no override for UNSAFE_METHOD_ACCESS (default: ignore), so a method called on a `Control` that does not declare it compiles and fails only at run time; the `has_method` guards mean that a renamed `field_scale` makes MFX-01's size silently 1.0. Unit tests substitute fakes (`ScaledScreen`) that only work because of duck typing.
change: `src/ui/fx/fx_host.gd`, `class_name FxHost extends Control` (or an interface by convention: `RefCounted` with typed abstract methods, `@abstract` is available in 4.5+, see `docs/engine-reference/godot/`) declaring each method the fx layer needs with a typed signature; `GameScreen extends FxHost`; `FxPlayer.screen: FxHost`; delete the `has_method` and `call` guards. Test fakes extend `FxHost`.
gain: renamed methods fail at parse time; guards disappear (about 30 lines).
risk: medium (test fakes change). Covering tests: all fx tests.
behaviour: none

### MFX-10 String kinds with silent fallbacks (summon kind, sigil kind, status art mode)
type: practice      status: n/a
where: `FxSummon` tables `LEN`, `CLIMAX`, `CHARGE_PEAK`, `SOUND_*`, `PALETTE` keyed "fusion"/"arcane"/"spirit" with `.get(kind, 0.8)` repeated ~10 times and `LEN.get(kind, 1.7)` ~5 times, plus inline dictionaries in `_climax` (blast look and radius per kind); `FxSigil.kind` (8 strings; an unknown one silently draws a mote; `_draw_rays` assigns `material` inside `_draw`); `FxSummonArt.kind` (a `match` with no default arm); `FxStatusArt.mode`/`key`; `FxPileEffects.KIND_ACCENT := {"fusion": "fusion", "arcane": "arcane", "spirit": "spirit"}` is an identity map (line 16; `kind_color` at 24 only reads it).
problem: a fourth kind or a typo compiles and plays the wrong effect or none; the per-kind defaults are literals, so a new kind needs eight edits.
change: `enum SummonKind { FUSION, ARCANE, SPIRIT }` plus `class SummonLook extends RefCounted` (len, climax, charge_peak, sound, palette, blast look, radius) and one `const LOOKS: Dictionary[SummonKind, SummonLook]` loaded from `data/` if tuning is meant to be data (house rule: configuration from data files). Delete `KIND_ACCENT` and use the kind name directly. `enum SigilKind {...}` for `FxSigil` with a `match` that has a typed default.
gain: adding a kind is one entry; typos fail at compile time; about 60 lines fewer.
risk: medium. Covering tests: `fx_set_piece_timing_test`, `fx_f03_test`.
behaviour: none

### MFX-11 CoinFlip.winner_is_me is assigned and never read
type: dead      status: PROVEN
where: `src/ui/fx/coin_flip.gd:53` (declaration), `:140` (the only write); grep over `src/`, `tests/`, scenes and data for the name: no other use. Also in the same file the doc "Player names [winner, other]." sits above `signal finished` (line ~40) while `names` has no doc.
problem: dead state plus a misplaced comment (the signal looks documented as a name array).
change: delete `winner_is_me`; move the comment to `names` and give `finished` its own.
gain: removes a field a reader will try to find a user for.
risk: low. Covering tests: `coin_flip` tests under `tests/unit/ui` (grep `CoinFlip`).
behaviour: none

### MFX-12 GameBoardView.opp_hand_chip and GameDetails.pile_hint are dead, the latter still leaves a gap
type: dead      status: PROVEN
where: `game_board_view.gd:55` (declared, assigned `:291`, never read: grep `opp_hand_chip` over src and tests returns only these two), "Kept for callers" comment with no caller. `game_details.gd:37, 102-104, 428, 431, 433`: `pile_hint` is set to `""` in both branches of `render_pile_list` (the owner removed the hint, N batch, 16 Nov), so `pile_hint.visible = pile_hint.text != ""` is always false; only tests read it (`n_batch_series_screens_test.gd:190`, `ui_match_batch_a5_test.gd:288`, `dev/n_batch_a_shots.gd:150`), asserting it is hidden. `pile_head` itself is set `visible = true` and still contains this empty label.
problem: a hidden Label that exists only so tests can assert it is hidden. Removing it may change the pile head's layout by the VBox separation (one 12 px gap if the label were counted; hidden children are not laid out, so likely none, but the Label is still constructed and themed on every build).
change: delete `opp_hand_chip` (and its assignment), delete `pile_hint` and lines 102-104, 428, 431, 433; change the three test assertions to check that the pile head has no label child. Also see MATCH-06 for the test-only symbols.
gain: removes a field and a widget whose only purpose is to be absent.
risk: low. Covering tests: the three named above.
behaviour: none

### MFX-13 FxPileEffects.exhaust and FxSpotlight._show share about 40 lines
type: duplication      status: n/a
where: `fx_pile_effects.gd:327-424` (`exhaust`) and `fx_spotlight.gd` (`_show`, ~97 lines with a calm and a full branch).
problem: both build a big card, a `_make_backdrop`, a caption pill (`_pill_style`, `_title_label`, `TitleText.apply`) and the reduced-motion fade-in, hold, fade-out timeline with a `done` lambda. A change to the pill (it is text, CLAUDE.md "show don't tell" applies) must be made twice. `exhaust` also builds its origin ("slot centre if on board, else pile or hand anchor") exactly like `material` (440-445) and `FxSummon._mat_origin` (272-279).
change: `FxPart.stage_card(view: Dictionary, kind: String, caption: String, sub: String, hold: float) -> Stage` (a RefCounted holding card, backdrop, pill and a `finished` signal) and `FxPart.origin_of(at: Variant, pile_zone: String) -> Vector2` (replacing the three origin copies). `FxSpotlight` and `exhaust` configure it.
gain: one stage, one origin rule; about 70 lines fewer.
risk: medium. Covering tests: `fx_k1_spotlight_sound_test`, `fx_f03_test`, `ui_l4_animation_queue_test`.
behaviour: none

### MFX-14 Struck-plate z-raise and Trail setup are copy-pasted
type: duplication      status: n/a
where: z-raise (`z0`, `STRUCK_PLATE_Z`, `add_cleanup_on(..., weakref restore)`) in `FxSerpent._impact` (249-258, restored by a tween) and `FxStrike._overflow` (412-419, restored by a `SceneTreeTimer`); the 11-line `Trail` block in `FxControlMove.move` (76-86) and `swirl_at` (126-136).
problem: two copies each with different restore mechanisms (tween vs timer), so a cleanup fix reaches one only; the Trail block differs by nothing.
change: `FxPart.raise_plate(plate: Control, secs: float)` (one restore path via `add_cleanup_on`); `FxControlMove._trail(w: Control, col: Color) -> Trail`.
gain: about 35 lines fewer, one restore rule.
risk: low. Covering tests: `ui_l9_control_move_test`, `fx_f04_test`.
behaviour: none

### MFX-15 FxGameEnd.start: patch residue and a bottom line that may never be placed
type: patch      status: SUSPECTED (bottom line); n/a (rest)
where: `fx_game_end.gd` (`start` ~100 lines; `_band` 180-193; `field_rect`, `veil_rect`, `_title`, `_sub_label`)
problem: `field_rect(screen)` returns `veil_rect(screen)` (both `screen.get_global_rect()`), so `field == area`, `centre = field.get_center() - area.position`, `band.position.x = field.position.x - area.position.x` is always 0; `fx_node.position = centre if won else Vector2(centre.x, centre.y)` has two identical branches; `_title(won, series, col)` and `_sub_label(won, series, view, col)` take `col` and never use it; `var d := func(x): return UIStyle.dur(x)` / `d.call(...)` wraps a static; `screen.call("is_spectator") if screen.has_method(...)` (MFX-09); the 4 `LEN_*` consts are each used once. Suspect: `_band` places the bottom accent line only from `tr.resized`, connected after `tr.size` is set; if the band height happens to equal the default size no `resized` fires and both lines sit at y 0 (not reproduced, depends on text height).
change: delete `field_rect`, the dead `col` parameters, the identical ternary, the `d` lambda; place the bottom line directly after the band height is known (`_place_lines()` called once after `size` is set and from `resized`). Fold `LEN_*` into one `LENGTHS: Dictionary` keyed by (won, series).
gain: about 25 lines fewer and the placement no longer depends on a signal.
risk: low. Covering tests: `series_end_2026_12_14_test`, `fx_f04_test`.
behaviour: none

### MFX-16 GameCombatPreview: a sentence builder plus a 10-field state bag
type: patch      status: n/a
where: `game_combat_preview.gd` (`update` ~45 lines, `preview_text` ~40 lines, fields `ws, text, target, verdict, eternal, hp, direct, _opt`), `has_eternal` (test-only, MATCH-06).
problem: `text` and `target` hold a full English outcome sentence ("Favourable: A 7 vs B ATK 5, B destroyed, opponent takes 2 Damage") composed from the engine's preview dictionary; the arrow layer already draws the HP result and verdict (`ArrowLayer.hp`, `eternal`), so this is likely the "explains what the UI already shows" text of CLAUDE.md. State is copied into the arrow layer by comparing arrays (`ar.hp != hp`). `gs == null or not is_instance_valid(gs)` in `_sync_arrow` papers over ownership (the preview is owned by the screen). `pv["av"]`, `pv["dv"]`, `pv["bonus"]` are raw keys.
change: Owner decision first: where is `text`/`target` shown (the banner sub-line, `update_banner_sub`)? If it duplicates the arrow and card-preview badges, drop `preview_text`, `text`, `target` and `has_eternal` and keep verdict and hp; otherwise leave. Independent of that: replace the preview dictionary by `class CombatPreview` (typed `av, dv, bonus, adv, outcome, t_dies, a_dies, dmg_opp, dmg_you, verdict, notes, hidden_risk`) built once in `GamePending`; delete the `is_instance_valid(gs)` guard.
gain: removes ~60 lines and the English sentence builder in UI code (it is logic about rules wording), or makes the sentence testable.
risk: low (typed record) / medium (text removal). Covering tests: `ui_fb08_prompt_test`, `ui_fb1207b_prompts_test`.
behaviour: CHANGES (if the text is dropped: the banner sub-line no longer reads the outcome). Owner decides.

### MFX-17 PromptOptionsModal depends on GamePromptBanner and mutates its input
type: structure      status: n/a
where: `prompt_options_modal.gd:20` (`CONFIRM_H := GamePromptBanner.CONFIRM_H`), `:~120` (`GamePromptBanner.SOURCE_HEAD_PX`), `_build` (`GamePromptBanner.pane_view(o["card"])`), `o["_grid"] = by_head[h]` / `o.erase("_grid")` (writes a Node into the caller's option dictionaries and removes it again), `_grid = _grids[0] if not _grids.is_empty() else GridContainer.new()` (an orphan node never freed when `options` is empty), `Vector2(1600, 1000)` literal, `_hold_panel` connected to `_panel.resized` AND called deferred AND from `_relayout` (re-forces the panel size each time a container resizes it).
problem: the modal is opened by the banner and imports it back (a cycle that blocks MFX-03); `_build` is 103 lines; `_grid` fallback leaks an orphan; the `_grid` temp key is a side effect on input; `_hold_panel` is a flag fight with the container.
change: constants and `pane_view` move to `PromptRules`/`PromptButtons` (MFX-03); keep a local `var grid_of: Array = []` parallel to `options` instead of `o["_grid"]`; build `_grid` lazily (`null` when empty, `current_layout()` returns `{cols: 0, w: 0}`); delete `_hold_panel` and make `_panel` a child of a `CenterContainer` with `custom_minimum_size = _psz`.
gain: removes a cycle, a leak and a mutation of caller data.
risk: low-medium. Covering tests: `ui_fb1207_prompts_test` (modal opens and layout), `ui_fb1210_engine_prompts_test`.
behaviour: none

### MFX-18 Statics that hold game state: DuelClock.clocks, GameLog name tables, side tabs cache
type: structure      status: n/a
where: `duel_clock.gd:13` `static var clocks: Dictionary` (keyed `save_id#game_no`, evicted oldest-first at 8); `game_log.gd:32-34` `_name_re`, `_name_cat`, `_name_id` (built once from `CardDB.all()` on first `_tint_names`; never rebuilt if the catalogue changes, e.g. a test that loads a different `CardDB`); `side_tabs.gd:57` `_chosen_cache`; `game_prompt_banner.gd:1899, 2178-2179` (`_names_cache`, `_status_re`, `_status_by_name`); `fx_player.gd:48` `sequence_views := DisplayServer.get_name() != "headless"` (a static test switch).
problem: house rule "all dependencies injected, no static singletons for game state". `DuelClock.clocks` outlives the screen: a second match with the same `save_id` and `game_no` (a retry, or a test) finds the old clock with `started` in the past, so the plaque shows a time from the previous run. `for_view`'s `now` injection only applies when the key is new.
change: `DuelClock.for_view` becomes an instance method of a `DuelClocks` registry owned by `GameScreen` (`gs.clocks`), cleared in `reset()`; `GameLog` name tables move to a `CardNameIndex` built by `GameScreen` and passed to `GameLog` (also usable by the banner's `_names_cache`); keep `side_tabs._chosen_cache` but expose `reset_cache` via the registry. Check the "retry" claim first: not reproduced, SUSPECTED for the stale clock.
gain: no state surviving a screen; tests stop having to call `reset_cache`/clear statics.
risk: medium. Covering tests: `duel_clock_test`, log tests.
behaviour: none (possibly fixes a stale plaque time on retry)

### MFX-19 DuelClockView redraws the plaque at 30 Hz for the whole match, each redraw bisecting polygons
type: practice      status: PROVEN (cost); SUSPECTED (impact)
where: `duel_clock_view.gd` `_process` (signature includes `game_ms / SAND_STEP_MS`, 33 ms, whenever not reduced motion), `settle` (18 bisection steps of `Geometry2D.intersect_polygons`, called twice per redraw), `_draw_hourglass`.
problem: the plaque never sleeps during a match: 30 redraws a second, each two `settle` calls. Probe (`mfx_copy/probe_tmp/p.gd`, headless, macOS): 2,000 `settle` calls took 202 ms, i.e. 101 us per call, 202 us per redraw, about 6.1 ms of CPU a second (0.6 percent of one core at 60 fps on this machine, perhaps 3 to 5 times that on a low-end laptop). The sand level changes by 1/4,200 of the glass per millisecond, so most of those bisections return the same polygon as the previous one.
change: cache `settle` results keyed by `(round(share * 400), shape, flowing)` in `DuelClockView` (`_sand_cache: Dictionary`, cleared when `bulb_outline` changes) or quantise the share to 1/200 before calling. Alternatively compute the sand polygon analytically (the bulb is a function of y; integrate area).
gain: removes the per-frame polygon boolean work; the plaque costs one `draw_string` per redraw.
risk: low. Covering tests: `duel_clock_test`.
behaviour: none (quantisation to 1/200 of a bulb is less than a pixel)

### MFX-20 The pause veil and the "Waiting" count are rebuilt on every view; the series overlay holds three jobs
type: structure      status: n/a
where: `game_series_overlay.gd`: `render_pause` (222-295, 82 lines) calls `GameUi.clear(pause_box)` and rebuilds every child on each view; `render` (549-622, 74 lines) and the series screens (`_render_first`, `_render_over`, `_render_spectator`, `series_panel`, `fill_games`, `page_header`, `score_line`, `place_right/left/centre_rect`) plus the View deck modal (`_show_deck`, `show_deck_list`, `_host_deck_modal`, `_fit_deck_modal`, `deck_modal_size`, `deck_modal_card`, `copy_entries`, `card_grid`, `_card_flow`, `_fill_flow`, `deck_sections`, `fit_card_size`) plus the pause veil, plus 5 inner classes. Confirms MATCH-22.
problem: three unrelated jobs and two kinds of duplication in one file. Duplication: the series winner `0 if scores[0] > scores[1] else 1` and the forfeit override (`1 - forfeit`) appear in `result_head` (1134-1137) and `_render_over` (1149-1152) and the "Waiting for X" plate (WaitPlate + `SeriesPage.set_wrap_width(wp, WAIT_PLATE_W - WAIT_PLATE_PAD)` + width/flags) in `_render_first` (1103-1107) and `_render_spectator` (1349-1353); `_page_tools` builds three near-identical `GiltIconButton` blocks (map, deck, plus the two PageTool classes); `place_right/left` and `centre_rect` hard-code 48, 330, 340, 32 and 104 (the 1600 px design). Hard-coded spectator strings ("The players are choosing", "Choosing a deck...") are fine as labels but `Series.view_deck_mode` is called per seat inside loops.
change: (a) `src/ui/game/series_pause_veil.gd` (`SeriesPauseVeil`): `build`, `layout`, `render`, plus `Elapsed`, `PauseRunes`, and update the existing nodes in place by name (`PauseRunes`, `ClaimGame`, `LeaveMatch`, `PauseElapsed` already have names) instead of clear-and-rebuild; (b) `src/ui/game/series_deck_modal.gd` (`SeriesDeckModal`) for the View deck group (it needs only `gs`, `pile_popup`, `pile_box`); (c) `static func winner_of(view: Dictionary) -> int` in `Series` (also used by `SeriesGems`, grep `forfeit_by`) and one `_wait_plate(title, sub, chips)`; (d) `PageLayout` constants (`LEFT_X`, `LEFT_W`, `RIGHT_W`, `GUTTER`, `TOP`) replacing the literals.
gain: file drops from 1,399 to about 700 lines; the winner rule exists once; the pause veil no longer flickers or loses focus on every view (rebuilding a Button under the pointer drops its hover).
risk: medium. Covering tests: `series_end_2026_12_14_test`, `n_batch_series_screens_test`, `ui_fb08_leave_series_test`, `series_end_review_2026_12_11_test`.
behaviour: none

### MFX-21 FxCardEffects and others repeat the same unpack-and-reset skeleton; hard-coded colours and tuning literals
type: duplication      status: n/a
where: `fx_card_effects.gd` handlers `move/arrive/attack/declare/stance/trigger`: each does the lookup, `it["widget"]`/`it["holder"]`, `add_cleanup(reset_widget.bind(w, holder))` and a reduced-motion glow branch; `Color("ffd27a")` six times (`fx_pile_effects.gd:281, 298`, `fx_strike.gd:366, 374, 394, 423`), `Color("ff6b5e")` in `FxResourceEffects.hp` (line 28) while the const `HURT_COL` with the same value sits at the top of the file and is used once; stance colours `Color("8ec5ff")`, `Color("ff9a7a")`, `Color("ffe08a")` inline; `FxFizzle._seeds` is sized `PUFFS * 3 + SPARKS * 2` but 6 entries more than it reads; constants mid-file (`MOVE_S`, `MOVE_GLOW` in `fx_card_effects.gd`, `FIELD_KINDS` in `fx_pile_effects.gd:85`).
problem: tuning that is meant to be in one place is spread through the files; a palette change (gold glow) is a grep.
change: `src/ui/fx/fx_palette.gd` (`const GOLD_GLOW`, `HURT`, `STANCE_ATK`, `STANCE_DEF`, ...) or entries in `UIStyle`; one `FxCardEffects._with_widget(at, fn)` helper that does lookup, cleanup registration and the reduced-motion branch. Move consts to the top (class layout order).
gain: palette and handler skeleton once; about 80 lines fewer.
risk: low-medium. Covering tests: `fx_f03_test`, `fx_move_2026_12_08_test`.
behaviour: none

### MFX-22 Per-frame and per-call allocations in widgets that are otherwise gated
type: practice      status: n/a
where: `cta_cue.gd` `_draw` allocates a `StyleBoxFlat` every redraw (60 per second while the cue shows); `game_sidebar.gd:599` `PromptArrow._process` calls `queue_redraw()` unconditionally (gated by `set_process` on visibility, fine) but redraws a 3-point polyline; `GameSacrificeMode.sacrificable()` rebuilds a Dictionary from `mv["actions"]` on every call, and is called per slot by `can_sacrifice` during `board.render` and per unit in `cycle`; `GameBoardView._set_slot` hashes each slot's whole card dictionary (`hash(cv)`) 26 times per render (MATCH-25 region).
problem: each is small, together they are the per-frame churn on the main screen.
change: cache the StyleBoxFlat in `CtaCue` (rebuild only when `k` changes by more than 0.01); cache `sacrificable()` per `gs.view` identity (`is_same`), as `_sent_view` already does; use a revision counter on the match view for slot hashes.
gain: fewer allocations on the hot redraw path; no behaviour risk.
risk: low. Covering tests: sacrifice tests (`ui_final_popover_close_test` region, grep `GameSacrificeMode`).
behaviour: none

### MFX-23 GameLog classifies rules text by English substrings
type: practice      status: SUSPECTED
where: `game_log.gd:232-` `entry_kind(t)`: `t.contains(" Damage") and t.contains("(HP ")`, `l.contains("summon")`, `l.contains(" draw")`, `l.contains("destroyed")`, `l.contains("apply")`, `l.contains(" gains ")` ...; the turn header is recognised by `t.begins_with("—")` and parsed by splitting on `": "`; `GAME OVER` by `begins_with`. Also consts and `var`s declared mid-file (`ENTRY_PX`, `ICON_PX`, `top_fade`, `well`, `ENTRY_ICONS` after `build`), `panel` and `well` are the same node, `reset()` does not clear `_full` or `_fresh_until`.
problem: the log line's kind is guessed from wording the engine produced; a card named "Summoner of ...", or a card text with " draw" in it, is filed under another icon; reworded engine text silently changes icons. SUSPECTED: I did not find a concrete mislabelled line; `entry_kind` has no test.
change: the engine adds `kind` to each log entry (`{seq, text, kind}`), and `entry_kind` becomes a fallback only for old saves; or at least add `tests/unit/ui/game_log_kind_test.gd` over a table of real log lines.
gain: icons cannot drift from wording; the substring list is deleted.
risk: medium (touches the engine log record and save format). Covering tests: none today.
behaviour: none (icons stay the same on current text)

### MFX-24 Cross-file private use and misplaced helpers in the area
type: structure      status: n/a
where: `game_reward_panels.gd:966` `gs.overlays._show_deck`, `game_details.gd:1023` `gs.overlays._lift` (private, called from two other files; confirms MATCH-10), `fx_serpent.gd:194` and `fx_summon.gd:325` use `FxSummonArt._in` (private). `DeckSelectView.gilt_scrollbar` is a general Gilt helper used by `game_series_overlay.card_grid` and other screens. `GameSeriesOverlay._dominant_types/_dominant_race/_key_cards` (static, test-only, MATCH-06) are deck-tile helpers that belong to `DeckTile`.
problem: private names are the stable interface by accident; renaming `_lift` or `_in` breaks three other files and nothing flags it until the line runs.
change: rename to public and document: `GameSeriesOverlay.show_deck()`, `GameSeriesOverlay.lift_card(cw, to)`, `FxSummonArt.ease_in()`; move `gilt_scrollbar` to `Gilt` (`Gilt.style_scrollbar`) and the deck-tile statics to `DeckTile`.
gain: renaming is safe; helpers are where a reader looks.
risk: low. Covering tests: the callers' tests.
behaviour: none

### MFX-25 Duplicated action-button block and mid-file declarations in GameDetails
type: duplication      status: n/a
where: `game_details.gd` `_row_actions` (814-823) and `extra_summons` (830-847) build the same action-button dictionary and lambda; `show_card_def` and `show_effect_card` repeat the sequence deselect, `log_card`, `details_sig`, `Sfx`, `board.render`, `render`; `method_label`, `method_action`, `method_full` are three near-identical ability lookups; local `abs` shadows the global function at three sites (`var abs := ...`); `pile_summary` ~105 lines, `_pile_row` ~95 lines, `render_pile_list` ~65 lines; consts and vars declared between functions (`INTENT_MS` 58, `empty_art` 66, `ART_MIN_H` 71, `_draft_shown` 474, `row_preview` 498, `PILL_CARD`/`ROW_*` 643-652, `METHOD_CARD` 1065); pseudo-uid sentinels (`-7` log card, `-3000 - i` draft rows, `-2`, `-99`); `public_doc "The host screen..."` comment sits above `ROW_PAD` (line 13).
problem: four jobs (selected-card details, pile list, fusion method picker ~350 lines, draft list) in 1,150 lines; the sentinels are magic numbers a collision of which would select the wrong card.
change: `GameDetails` keeps details; move the fusion picker (`fusion_methods_for`, `run_fusion`, `MethodTile`, `close_method_picker`, `consume_fusion_intent`, `method_*`) to `game_fusion_picker.gd` (`GameFusionPicker`), the pile list to `game_pile_list.gd`; `class DetailsKey` constants for the sentinel uids; one `_action_button(a: Dictionary, host: Control) -> Control`. Rename `abs` locals.
gain: the picker (the most-changed part) is testable alone; removes the duplicated builder and a global-name shadow.
risk: medium. Covering tests: `ui_ingame_modals_2026_12_09_test`, `ui_hand_selection_1211_test`, `cards_board_1207b_screen_test`.
behaviour: none

### MFX-26 GameBoardView._set_slot layers overriding flags
type: patch      status: n/a
where: `game_board_view.gd:760-822` (`_set_slot`, 63 lines): `dim` set by targeting, overridden by the preview, overridden again by sacrifice mode (`dim = not sac_ok`), `is_sel` overridden by the keyboard focus; consts declared between functions (`HAND_CLEAR` 604, `BLOCK_W` and `NORM_ORIGIN` 850-852); local `var key` shadows static `key()`; `layout()`, `own_plate_y`, `_render_hidden_own_hand` carry design literals (1600, 1000, 18, 520, 400, 200, 24) that duplicate `FieldGeo`; `prompts_pref_key()` is a pass-through; `.size() > 0` on a dictionary.
problem: the last writer wins, so adding a fifth mode (a new targeting overlay) means reading all four to see which one overrides which; the literals duplicate `FieldGeo` constants.
change: compute a `SlotLook` once: `static func look_for(ctx: SlotContext) -> SlotLook` with a fixed priority list (selection > sacrifice > preview > targeting) in one place; pass it to `_set_slot` which only applies. Move the literals into `FieldGeo`.
gain: the priority is a readable table; new modes add a row.
risk: medium. Covering tests: `cards_board_1207b_screen_test`, `ui_hand_selection_1211_test`, sacrifice and targeting tests.
behaviour: none

### MFX-27 Smaller fx structure notes (grouped)
type: practice      status: n/a
where: (a) `FxStrike._run` ~72 lines with an untyped `ctx` Dictionary (keys `c, col, dmg, pl, info, plate_c, unit, destroy_e, prev_mv, ghost`), `_numbers` records `{l, at, slot}`, `_trail` uses a one-element Array `state` as a mutable counter, `_accent` nested ternaries, `flourish` computes `_number_pos(c)` twice. (b) `FxSerpent`: `LEN/FORM_AT/REAR_AT/STRIKE_AT/IMPACT_AT` repeated as defaults in `FxSerpentArt` (life 2.15, form_at .35, rear_at .95, strike_at 1.3, impact_at 1.48); `for prop in ["col", "rim", ...]: glow.set(prop, art.get(prop))` (stringly property copy, fx_serpent.gd:149); `_rise_and_merge` 66 lines with 3-deep nested lambdas; `_hold_hp` guard repeated in `prepare`, `play`, `_hold_hp`. (c) `FxSummon`: doc comments stacked above the wrong function (109-112 two blocks over `buildup_cue`, `charge_cue` at 119 undocumented), `for m in mats` with a manual `i += 1`, multi-line lambdas with trailing `tween_method` arguments (`fx_summon.gd:360-362`, `fx_control_move.gd:97-103`), `FxPlayer.DISTORT_Z + 2` magic. (d) `FxStatus`: `expire()` appends to `(_live.get(key, []) as Array)`, a temporary array, so an expiry for an unknown key is silently dropped; `_held` entries are `{w, final, shown, left}` dictionaries. (e) `FxResourceEffects.discard` creates its tweens with `screen.create_tween()` and adds to `layer` directly (outside `finish_all`), its `fly` lambda and `tween_callback(w.queue_free)` have no freed-capture guard if the layer is cleared (confirms MATCH-24). (f) `FxFizzle` is a static `play(fx, at)` while all other effects are `FxPart` instances.
change: typed records (`class StrikeCtx`, `class HeldBadge`), one `FxSerpentArt.from_serpent_constants()`; fix the doc comments; replace `_trail`'s array counter with a `class Counter`/a captured int in a field; add a test that `FxStatus.expire` for an absent key is a no-op and make it explicit (`if not _live.has(key): return`); give `FxFizzle` an `FxPart` base.
gain: readable lambdas, typed records, correct doc comments.
risk: low. Covering tests: `fx_f04_test`, `ui_l8_status_fx_test`, `fx_fizzle_2026_12_14_test`.
behaviour: none

### MFX-28 Banner small items: stray protocol strings and wrapper (confirms MATCH-19)
type: patch      status: n/a
where: `game_prompt_banner.gd`: `show_wait` uses `text.substr(8)` after `begins_with("Opponent ")` (the 8 is the length of "Opponent" and keeps the following space); `wait_chip` typed `Control` though always `WaitNotice` (cast on every use); `place_tray` ("Kept for callers") is called from `GameScreen._relayout` and duplicates the `place_banner` call; meta keys `"option"`, `"overpay"`, `"source_head"` are string protocol between the banner, `PromptOptionsModal` and tests; triple blank lines before `show_toast` (2801-2803).
change: `PromptRules.strip_actor(text)`; type `wait_chip: WaitNotice`; remove `place_tray` and its caller line; `const META_OPTION` etc. in `PromptRules`.
gain: removes magic numbers and a duplicate call.
risk: low. Covering tests: prompt tests listed in MFX-03.
behaviour: none

### MFX-29 Hint text that the CLAUDE.md "show, don't tell" rule asks the owner to rule on
type: practice      status: n/a
where: `FxPileEffects.exhaust` pill sub-line (`"%s  ·  %s to Exhaust"`, `"A card from %s"`), FX captions ("Spell activated", "Trap activated", "%s casts") (`fx_spotlight.gd`), `GameCombatPreview.text` (MFX-16), the spectator wait "The players are choosing" and the pause message "Waiting for the connection to be restored." (`game_series_overlay.gd:257`), `DuelClockView.tooltip_text = "Turn time, and the whole game's time"`.
problem: each is a caption for something already shown (a card in the spotlight, a clock with two numbers); I did not remove any because the rule says to mention the choice.
change: owner decides which of these stay; a removal is a one-line change per site.
gain: less text on screen, per the rule.
risk: low.
behaviour: CHANGES (text disappears)

---

## Split proposal A: GamePromptBanner

Target: seven files; the banner keeps the layout engine and the pending-choice banner. Line numbers are from the frozen copy. State (instance vars) moves with its functions. Order of work: 1 rules, 2 buttons, 3 toast, 4 strip, 5 well, 6 peek.

1. `src/ui/game/prompt_rules.gd`, `class_name PromptRules extends RefCounted`, all `static`, no UI, takes dictionaries (typed `PromptOption` record later): `can_peek` (521), `mentions_for` (650), `is_decline` (685), `trap_trigger` (736), `response_effect_text` (908), `transform_stats` (1070), `exact_payment` (1564), `option_value` (1578), `payable_option` (1587), `would_overpay` (1597), `exact_status` (1607), `is_main_answer` (1773), `declare_cards` (1879), `_card_names` (1903, rename `card_names`), `_has_decline` (1920, `has_decline`), `has_long_option` (1953), `split_title` (2091), `short_question` (2109), `headline_px` (2121), `headline_lines` (2131), `wants_alert` (2157), `is_type_choice` (2163), `status_key_of` (2184), `is_status_choice` (2198), `stance_of` (2257), `well_card_w` (2440), `option_source` (2452), `well_groups` (2471), `source_rank` (2491), plus the consts they use (`CONFIRM_H`, `SOURCE_HEAD_PX`, meta keys). Delete while moving (MATCH-05): `_has_activate` (1912), `pair_fits` (1929, test-only), `type_fill` (2231). The statics `_names_cache`, `_status_re`, `_status_by_name` move here (MFX-18).
2. `src/ui/game/prompt_buttons.gd`, `class_name PromptButtons extends RefCounted`, statics: `decline_button` (1829), `list_button` (1961), `stance_button` (2237), `type_button` (2293), `status_button` (2304), `tinted_button` (2315), `even_type_widths` (2359), `compact_type_button` (2372), `icon_box` (2405), `type_text_color` / `_lum` / `_contrast` (2213-2230), `_fit_name` (1435), `pane_view` (581), `wait_dock` (2787). Inner classes each to its own file: `TrapChevron` (1202-1251) to `trap_chevron.gd`, `AnswerTile` (1252-1434) to `answer_tile.gd`, `MentionArrow` (1451-1472) and `DirectToken` (1473-1490) to `mention_marks.gd`, `StanceGlyph` (2268-2292) to `stance_glyph.gd`, `ToastLabel` (2981-3005) to `game_toast.gd`.
3. `src/ui/game/game_toast.gd`, `class_name GameToast extends RefCounted` (instance; state `toast`, `wait_chip`, `_sent_uid`, `_sent_ms`, `seen_toast_seq`, `_toast_game`): `build_notices` (1491), `show_wait` (2762), `wait_anchors` (2779), `wait_wanted` (2794), `show_toast` (2809), `place_toast` (2831), `toast_anchor_rect` (2861), `hide_toast` (2904), `on_status` (2914), `_is_connection_text` (2924), `show_log_toasts` (2935), `log_toast_anchor` (2963), `_tray_widgets` (2889, needs the tray reference passed in). This is where MATCH-01 (toast identity) is fixed: `show_toast(text, col, secs, key: Variant)` stores the key, not the text.
4. `src/ui/game/prompt_response_strip.gd`, `class_name PromptResponseStrip` (instance; state `mention_box`, `mention_row`, `respond_col`, `trap_box`, `trap_tiles`, `transform_compare`, `_tile_*`, `_lit_trap`): `_build_mentions` (603), `_render_mentions` (689), `_render_choices` (753), `_trigger_row` (782), `_choice_tile` (822), `_tile_hover` (849), `_light_trap` (864), `_unlight_trap` (879), `_trap_intro` (888), `_mention_figure` (930), `_arm_transform_compare` (1004), `_transform_row` (1021), `_transform_arrow` (1077), `_transform_glow` (1087), `_fit_mentions` (1097), `_tile_layout` (1146), `_fit_trap` (1155), `_tile_room_guess` (1172), `_refit_trap` (1180).
5. `src/ui/game/prompt_well.gd`, `class_name PromptWell` (instance; state `tray`, `tray_box`, `tray_cards`, `_well_opts`, `_tray_key`, `_well_settle_gen`, `options_modal`): `_fit_well` (2505), `well_card_max_h` (2521), `_settle_well` (2536), `_render_tray` (2561), `open_options` (2648), `options_open` (2670), `close_options` (2675), `_modal_pick` (2686), `_modal_confirm` (2694), `_mark_options_modal` (2701), `_source_head` (2712), `_mark_well_card` (2735); delete `place_tray` (2498).
6. Peek (state `_peek_w`, `_peeking`, `_peek_sel`, `_peek_log`) into `GameDetails`/a new `GamePeek` (MATCH-09): `_peek_subject` (473), `peek_card` (482), `end_peek` (502), `peeked` (516), `_repeek` (527), `_well_hover` (2746).
7. Remains in `GamePromptBanner` (about 900 lines): `_init`, `build` (317), `_build_subject` (425), `subject_for` (545), `_render_subject` (589), `build`/`render`/`_multi_status` (1545), `_render_banner` (1620; 153 lines, split into `_render_title`, `_render_answers`, `_render_declines` while moving), `enter_button` (1794), `enter_option` (1807), `_order_declines` (1845), `_sync_choice_area` (1852), `_update_scroll_min` (1863), `place_banner` (1971), `_set_top_strip` (2015), `_check_side_fit` (2029), `_size_banner` (2052), `_fit_subject` (2064), `_animate_banner` (2140), `_fit_type_buttons` (2386), `update_banner_sub` (2411). It owns one `PromptWell`, one `PromptResponseStrip`, one `GameToast`.

## Split proposal B: FxPlayer.play

Target: new file `src/ui/fx/fx_plan.gd` (data and pure math) and `src/ui/fx/fx_batch_planner.gd` (the per-event planners); `FxPlayer.play` becomes about 25 lines. Line numbers are from `fx_player.gd`.

Data (in `fx_plan.gd`):
- `class FxStep extends RefCounted { var at: float; var call: Callable; var tag: String; var inner: float }` replaces the arrays `[time, Callable, tag, inner]`. `inner` is seconds into an effect (never compressed).
- `class FxHold extends RefCounted { var from_index: int; var seconds: float }` replaces `[index, seconds]`.
- `class FxPlan extends RefCounted { var steps: Array[FxStep]; var holds: Array[FxHold]; var t := 0.0; var attack_end := 0.0 }` with `add(at, call, tag, inner := 0.0) -> FxStep`, `add_prehidden(...)` (the `_prehide` + `sched[-1].append(tag)` pair at 474-475, 484-485, 501-502, 558-559), `hold(seconds)` (= `holds.append([sched.size(), s])`, called after `add`), and `static func timeline(steps, holds, max_batch: float, dur: float) -> Array[float]` (lines 612-624: `last`, `kc`, `shift`, `inner`, `* UIStyle.dur(1.0)`), pure, unit-testable.
- `const FxTiming`: `fast` pairs used 8 times, `LETHAL_END = (0.3, 0.9)`, `LETHAL_NEXT = (0.1, 0.3)`, `ATTACK_END = (0.2, 0.46)`, `ATTACK_NEXT = (0.1, 0.2)` plus the per-event advances 0.06, 0.04, 0.16, 0.12, 0.1, 0.3, 0.05, 0.0 (these are `t +=` after each arm; put them in one `const ADVANCE: Dictionary` keyed by event kind).

Batch context (`class BatchCtx extends RefCounted` in `fx_batch_planner.gd`): `events`, `prev_mv`, `fast`, `turn_in_batch`, `lethal`, `lmode`, `lstrike`, `ldestroy`, `serpent`, `serpent_owned`, `claimed`, `mats`, `status_next`, `status_after`, `fizzle_cue_t`.

Functions in `FxBatchPlanner` (each one match arm or block of the current `play`):
- `static func context(player, events, prev_mv) -> BatchCtx` (lines 321-348, 367)
- `_hold_serpent_hp(ctx)` (349-353) and `_hold_loser_vial(ctx, prev_mv)` (354-364, D4)
- `_status_start(ctx, i, e, t) -> float` (373-382, L8 stagger and badge step)
- `_late_lethal(ctx, plan, i)` (384-388, F12)
- `_sound_for(ctx, i, e, t, st_status) -> String` (393-414: the 8-way "which sound is silenced" ladder) and `_plan_sound(ctx, plan, i, e, snd, st_status)` (415-437, including arrive cue, Power flourish and hit sound)
- one `_plan_<kind>(ctx, plan, i, e)` per arm: `_plan_attack` (439-462, split direct/lethal/unit/plain), `_plan_declare`, `_plan_summon` (467-486, split set piece / ghost / plain), `_plan_material`, `_plan_sacrifice`, `_plan_exhaust`, `_plan_play`, `_plan_hp` (504-516), `_plan_ap`, `_plan_draw`, `_plan_discard`, `_plan_destroy`, `_plan_status` (one function for the four `status*` arms: they differ only by the bound call and tag; table `STATUS_PLAN`), `_plan_control` (544-561), `_plan_stat`, `_plan_move`, `_plan_stance`, `_plan_trigger`, `_plan_fizzle`, `_plan_transform` (583-588, covers "copy_form"), `_plan_spotlight`, `_plan_turn`, `_plan_phase`, `_plan_game_over`
- `_plan_loose_materials(ctx, plan)` (606-611)
- `func plan(events, prev_mv) -> FxPlan` ties them: loop over events, call `_plan_status_start`, `_late_lethal`, `_plan_sound`, then `match ctx.kind` to the `_plan_*`.

`FxPlayer.play(events, prev_mv)` becomes: empty check (319-320); `stage_attacks` (321); `gating`/clear (322-325); `speed` (326-328); `var plan := _planner.plan(events, prev_mv)`; `_schedule(plan)` which runs `FxPlan.timeline`, calls `_later(at, step.call)` for each step, keeps `last_plan` for tests, and sets `_stall_at` (626-629) from the last time. Keep `_lethal_call` (632) and `_prehide` (861) where they are; `_prehide` moves into `FxPlan.add_prehidden`.

Order of work: (1) introduce `FxStep`/`FxPlan` and convert `play` mechanically (same single function, no logic change), run all fx tests; (2) extract `timeline`; (3) move arms out one by one into `_plan_*`, running tests after each; (4) move the planners to `fx_batch_planner.gd`. The 14 accumulators are the only subtle part: `t` and `attack_end` live on `plan`, the rest on `ctx`.

---

## Confirmations and corrections of MATCH items I passed

- MATCH-05/06 (dead and test-only): confirmed `FxSummon.charge_delay`, `settle_end`, `vignette_end` (test-only; script over all fx files found no other dead public symbol except those); `GameLog.crown_texture` is unused (the log uses `Gilt.icon`); `GameCombatPreview.has_eternal` test-only. Correction: `GameBoardView.opp_hand_chip` and `GameDetails.pile_hint` are not in MATCH-05/06 and are dead (MFX-12); `CoinFlip.winner_is_me` too (MFX-11).
- MATCH-10 (cross-file private): confirmed `FxSummonArt._in` from `fx_serpent.gd:194` and `fx_summon.gd:325`; `gs.overlays._lift` (`game_details.gd:1023`) and `_show_deck` (`game_reward_panels.gd:966`).
- MATCH-11 (gradients): confirmed; 11 files build `Gradient.new()` in `src/ui` (18 including non-fx); folded into MFX-05.
- MATCH-12 (chip builders): confirmed `_row_chip` in `game_details.gd:791-811`.
- MATCH-15 (per-frame polling): the fx and duel clock paths are better gated than MATCH implies: `CtaCue`, `PromptArrow`, `PauseRunes`, `DuelClockView` all stop or redraw only on a changed signature; the exception is MFX-19 (continuous 30 Hz, but cheap).
- MATCH-19 (history comments, "kept for callers"): confirmed `place_tray` (still called) and `opp_hand_chip` (not called, MFX-12).
- MATCH-22 (GameSeriesOverlay two jobs): confirmed and extended to three, see MFX-20; `render_pause` rebuilds on every view as suspected.
- MATCH-24 (effect tweens belong to the screen): confirmed for `FxResourceEffects.discard` (MFX-27 e).

## Looked at and fine

- `DuelClock`/`DuelClock.Glass`: pure, injectable `now_ms`, tested; only the static registry is a problem (MFX-18).
- `IdleClock`: advance/reset logic is correct (stretch start after overshoot is handled); `awaiting(gs)` takes an untyped `gs` but is a one-line type fix.
- `GameInspect`: small, closes both inspector and browser consistently; the `browser = null` after `close()` is safe.
- `GameSacrificeMode`: state machine is clear; `reset` and `stop` clear overlapping state but differently on purpose (sound, signal); only the string reasons of `end_reason` would be better as an enum.
- `FxRuneRing`, `FxBurst`, `FxBlast`, `FxSigil` (apart from MFX-10), `FxResourceEffects.hp/ap/draw_opp`, `FxStatusArt` drawing, `FxFizzle`, `FxControlMove.move`: no bug found; per-frame draws are bounded by node counts set in consts.
- Constants listed by the usage scan with a single use (about 50 in the fx files, for example `FxGameEnd.LEN_*`, `FxStrike.NUMBER_NEAR`): used once, not dead.
- `FxStatus` `gap_after`, `badge_delay`, `sound_for` statics: pure and tested.
- `PromptOptionsModal` input handling (dim click closes with sound, close button, Esc via `close`): correct; issues listed in MFX-17 are structural.
- `GameLog.render` tail walk (`seq` cursor) is correct and avoids reparsing; the `[fresh]` effect is switched off after settling (H7).
- `GameSeriesOverlay.render` early returns (game-end hold, campaign room end, results closed) are ordered correctly; `overlay_sig` hashing excludes `match` deliberately.

## Counts by type

29 items: bug 1, duplication 8 (04, 05, 06, 07, 13, 14, 21, 25), patch 4 (15, 16, 26, 28), dead 2 (11, 12), structure 6 (02, 03, 17, 18, 20, 24), practice 8 (08, 09, 10, 19, 22, 23, 27, 29). PROVEN: 01, 07, 11, 12, 19 (cost).

## Per-file coverage (exact)

fx/ (src/ui/fx/):
- fx_rune_ring.gd: read in full
- fx_burst.gd: read in full
- fx_part.gd: read in full
- fx_fizzle.gd: read in full
- fx_blast.gd: read in full
- fx_sigil.gd: read in full
- fx_resource_effects.gd: read in full
- fx_spotlight.gd: read in full
- fx_control_move.gd: read in full
- fx_serpent_art.gd: read in full
- fx_game_end.gd: read in full
- fx_serpent.gd: read in full
- coin_flip.gd: read in full
- fx_card_effects.gd: read in full
- fx_summon_art.gd: read in full
- fx_transform.gd: read in full
- fx_pile_effects.gd: read in full
- fx_summon.gd: read in full
- fx_strike.gd: read in full
- fx_status.gd: read in full
- fx_status_art.gd: read in full
- fx_player.gd: partly read (lines 300-649, the `play` function and `_lethal_call`); rest not read (excluded: already read by MATCH)
- fx_view_queue.gd, fx_banner.gd: not read (excluded by the task)

game/ (src/ui/game/):
- game_ui.gd: read in full
- game_board_view.gd: read in full
- game_details.gd: read in full
- game_series_overlay.gd: read in full
- game_log.gd: read in full (comment-only and blank lines skipped when reading)
- game_sacrifice_mode.gd: read in full (comment-only and blank lines skipped)
- prompt_options_modal.gd: read in full (comment-only and blank lines skipped)
- duel_clock.gd: read in full (comment-only lines skipped)
- duel_clock_view.gd: read in full (comment-only lines skipped)
- idle_clock.gd: read in full (comment-only lines skipped)
- game_inspect.gd: read in full (comment-only lines skipped)
- game_combat_preview.gd: read in full (comment-only lines skipped)
- game_prompt_banner.gd: partly read (1-420, 2405-2528, 2640-2808 by me; the rest from function inventory and MATCH only)
- cta_cue.gd: partly read (lines 1-60)
- game_sidebar.gd: not read (only lines 580-610 and a function-length scan: `build` 113 lines, `render_turnbar` 114 lines)
- deck_select_view.gd: not read (first ~60 lines and a function-length scan: `_deck_page` 101, `_draft_side` 80, `confirm_pane` 62, `_draft_wait` 59)
- game_menu.gd: not read (function-length scan: `build_popups` 110 lines)
- game_chat.gd: not read (scan: `build` 101 lines; `_process` fragment at 741)
- game_spectate.gd: not read (scan: `build` 87 lines)
- game_appendix.gd: not read (scan: `build_plate` 55; `_process` fragment at 427)
- game_dev_window.gd: not read (header comment and a scan only)
- wait_notice.gd: not read (a `_process` fragment at 223-233 only)
- side_tabs.gd: not read (`settings_path`/`load_chosen` fragment only)
- arrow_layer.gd, board_deco.gd, card_thumb.gd, cost_pips.gd, deck_crest.gd, deck_tile.gd, fit_card.gd, gold_purse.gd, lobby_deck_builder.gd, log_fresh_fx.gd, phase_pips.gd, pick_pips.gd, prompt_plate.gd, reward_row.gd, sacrifice_vignette.gd, scroll_cue.gd, spectator_cursor.gd, transform_compare.gd, zone_ring.gd: not read (function-length scan only; `arrow_layer._draw_one` is 90 lines and `phase_pips._draw` 57)
- game_reward_panels.gd, game_targeting.gd, game_selection.gd, game_keyboard.gd, game_hover_controller.gd, game_hand_view.gd, game_action_row.gd: not read (excluded by the task)
