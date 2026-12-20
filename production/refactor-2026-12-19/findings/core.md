# CORE review (src/core/** and src/ai/**), frozen v0.8.26

Overall health: the rules engine is in better shape than its size suggests. It is deterministic in play (every random draw in a match, including card uids, goes through the engine's own seeded `rng`; no Dictionary-order or global-RNG hazard in the rules), MatchView redaction held up under a full read and I found no hidden-information leak, the bot decides on a copy of the engine and only reads its own piles plus the public opponent hand count, all 239 cards in data/cards.json have a script entry, and I compared the numbers, targets and triggers of every scripted card against its card text and found no mismatch (Hypnotise's "cannot be Sacrificed" is enforced by `sacrifice_check` via `control_until`). Public functions are almost all typed (798 functions in core, 22 untyped parameters; ai fully typed). The worst parts are accretion rather than error: an 8-deep inheritance chain that dispatches ops by string name; a 1470-line card table in GDScript patched after construction and narrated with dated history comments; a large amount of dead vocabulary (7 ops, 11 selector keys, 12 condition keys, 6 flags, a whole bot class) that stays harmless only because unknown selector and condition keys silently pass; the same rule written two or three times (play locks, battle immunity, Man's Best Friend lookup, twin buff/debuff copies, stand-in reset, prompt-answer fallback); a bot whose configuration is split between a JSON file and about 40 statics; and a Series class that carries six jobs. The second pass (every file the first pass only sampled, now read end to end) found three proven bugs: the Mirror of Metamorphosis ordering that differs between live and bot copy (CORE-01), a wrong cost shown on an opponent's card in a forced pile choice (CORE-09), and `Series.view_for` drawing from the series RNG so draft offers and the coin flip depend on which seat's view is built first (CORE-22). Nothing here needs a rewrite; most items are deletions and small extractions.

Method: dead-code claims were checked by whole-word search over src, tests (excluding the frozen tests/perf baselines, which carry their own copies of old bot files), data and tools. Proofs are headless Godot probes on the frozen copy (editor binary, so timings are an upper bound). Items marked PROVEN have a reproduction; SUSPECTED means read but not reproduced.

Second pass note: CORE-01 to CORE-21 are the first-pass items, with corrections where the second pass read the code around every site (CORE-09 settled, CORE-10, 13, 14 and 19 confirmed with corrected site lists, CORE-19 downgraded). CORE-22 onward are new.

---

### CORE-01 Looking-glass race ordering uses log length, so a bot look-ahead copy disagrees with the live game
type: bug   status: PROVEN
where: src/core/special_ops.gd:259 (`glass_at = log_entries.size() + 1`), `GameCore.looking_glass_race()` (game_core.gd:510), `_op_glass_race`; src/core/match_engine.gd:1226 `clone_for_sim`
problem: Mirror of Metamorphosis (212) declarations are ordered by `glass_at`, the log length at declaration time, and the newest declaration wins. `clone_for_sim()` does not copy `log_entries`, so inside a simulation the log restarts at 0 and a fresh declaration gets `glass_at` of about 1 while an older live declaration keeps a value in the thousands. Probe: two Mirrors on one side, live game declares Mage then Dragon (live result Dragon, correct); in the clone a Mirror re-declares Beast: its `glass_at` is 1, the other keeps 5561, and `looking_glass_race()` still returns Dragon instead of Beast. Trigger: two Mirrors of Metamorphosis in play and the bot looking ahead over a declaration.
change: add `var _decl_seq: int` to GameCore (copied in `clone_for_sim` next to `_next_log_seq`) and set `glass_at = _next_decl()` which increments it. No log dependence.
gain: look-ahead and live engine agree on which Race declaration wins; removes a hidden coupling between log length and rules state.
risk: low. Covering tests: add one in tests/unit/rules for two declarations plus `clone_for_sim`; existing Mirror tests.
behaviour: none for the live game; bot decisions in that corner may differ, which is the fix.

### CORE-02 Seven dead ops and the turn-effect machinery behind them
type: dead   status: PROVEN
where: src/core/special_ops.gd:633 `_op_no_loyalty`, :886 `_op_swap_unit` (named only in a comment at card_scripts.gd:887; Muscle of the Marked Claw no longer switches), :266 `_op_turn_effect`, :362 `_op_wukong_swap`, :209 `_op_near_self`; src/core/effect_ops.gd:325 `_op_set_base`, :10 `_op_log` (two tests only: tests/unit/rules/rules_playtest_2026_12_02_test.gd:422,431); src/core/game_core.gd:766-794 `TFX_TRAPS_COST_LESS`, `TFX_TRAPS_INDESTRUCTIBLE`, `start_turn_effect`, `turn_effect_active` and the `turn_fx` player field (game_core.gd:119)
problem: no script, data file or product code emits these `"op"` names. `turn_effect_active` has no caller at all and `start_turn_effect` is called only by the dead `_op_turn_effect`. `_op_near_self` has no producer, yet match_engine.gd:729-730, :807-808, :1046 and :1050 and `EffectEngine.PRE_USE_OPS` (effect_engine.gd:926) carry branches for it. Two tests named `test_c164_no_loyalty_*` test the card, not the op.
change: delete the seven functions, the TFX constants and the two turn-effect functions, the `turn_fx` field, the near_self branches in match_engine.gd and the `"near_self"` entry of `PRE_USE_OPS` and `_lead_choices`; rewrite the two `_op_log` tests with a real op or drop them. Fix the card_scripts.gd:887 comment.
gain: about 110 lines fewer in the files that are hardest to read, four branches fewer in the validation path, and the op vocabulary matches what cards use (110 defined, 103 live).
risk: low-medium (the near_self branches sit in `_spell_target_check`, `_ability_check` and `_lead_choices`). Covering tests: full rules suite; the pre-use and ability validation tests.
behaviour: none

### CORE-03 Eleven dead selector keys and twelve dead condition keys, and unknown keys silently pass
type: dead   status: PROVEN
where: src/core/effect_engine.gd `_matches` (:344, 122 lines) and `eval_cond` (:563, 141 lines); neither `match` has a default branch (checked)
problem: selector keys with no use beyond their case label: atk_above_self (one test, tests/unit/cards/cards_db_update_2026_11_17_test.gd:240), cost_min, protected_by_src, not_has_status, protects_src, face_down, cost_eq_printed, ordinary_unit, name_prefix, not_in, no_eternal. Condition keys: self_has_buff, event_flag, no_event_flag, var_nonempty, opp_more_cards, event_cost_min, event_target_unit, event_type, not (effect_engine.gd:651), pile_has_zero_cost (a pass-through), self_status, self_atk_above_base. A misspelt key in a card script (`"cost_mn": 2`) is treated as "always true" with no error: a script typo becomes a silently broader effect.
change: delete the dead cases; add `_: push_error("unknown selector key %s" % key)` to `_matches` and the same to `eval_cond` so a typo fails loudly in tests. Keep both as match tables; do not split them for length alone.
gain: two 120-140 line functions shrink by about a third, and typos in the card table can no longer pass unnoticed.
risk: low once the error branch has run through the full suite once (any live key not listed will surface). Covering tests: whole rules suite plus the CardScripts load test.
behaviour: none

### CORE-04 Card-specific rules and card ids in the generic base classes
type: structure   status: n/a
where: src/core/game_core.gd (Domain Tesseract block :1503-1625, about 120 lines; Old Way `old_way_applies` :1410; Mark of Desire `zero_cost_lock_reason` :1436; Bahatia `type_summon_locked` :1447; Instant Gratification `battle_blocked` :1499; `snow_tiger_active` :773 and `tiger_mage_active` :1488), src/core/match_view.gd:336 `OPP_ONGOING_IDS := [147, 189, 221]` and :368 `if int(m.cards[u]["id"]) == 189`
problem: most card mechanics are already driven by script flags (`has_flag(u, "tiger_mage")`), so the engine is better than a pile of `if id == n`; the real problems are narrower. (1) `snow_tiger_active` and `tiger_mage_active` are the same function with a different flag name (checked, byte for byte apart from the flag). (2) MatchView decides what an opponent's Ongoing card shows by comparing ids 147, 189 and 221, and special-cases 189 to attach a race; this is the only card-id comparison left in rules or view code and it can drift from the card table. (3) The Domain Tesseract block is a self-contained subsystem sitting in GameCore.
change: (1) `func _flag_team_active(p: int, flag: String, how: String) -> bool` and make both public functions one-line calls. (2) a script flag `shows_when_opposed` (and `shows_race` for 189) in card_scripts.gd; MatchView reads `CardScripts.get_entry(id)["flags"]` instead of the id list. (3) move the `domain_*` functions to `src/core/domain_rules.gd` as static functions taking the engine, only if the owner wants GameCore shorter; it is not needed for correctness.
gain: (1) one copy of a rule; (2) the id list cannot drift from the card table; (3) GameCore loses 120 lines of one card's mechanics.
risk: low for (1) and (2), medium for (3). Covering tests: Snow Tiger / Tiger Mage tests, MatchView persistent-effects tests, Domain Tesseract tests.
behaviour: none

### CORE-05 Eight-deep inheritance chain, string-name dispatch, and the base calling its subclass
type: structure   status: n/a
where: src/core/game_core.gd, effect_engine.gd, effect_ops.gd, special_ops.gd, fusion_ops.gd, battle_ops.gd, summon_ops.gd, match_engine.gd; dispatch in `EffectEngine._exec` (effect_engine.gd:141, `"_op_" + op["op"]`, `has_method`, `call`); upward calls `call("replay_op", ...)` at effect_engine.gd:873 and :1308 while `replay_op` is defined in SpecialOps (special_ops.gd:124)
problem: `GameCore <- EffectEngine <- EffectOps <- SpecialOps <- FusionOps <- BattleOps <- SummonOps <- MatchEngine`. The ops files are separated by theme but they are one linear class, so every method sees and can override every other, and the base class reaches up to a subclass through a string `call`, so nothing checks that `replay_op` exists. A misspelt op name in a card script is caught only when that effect first runs (`_exec` pushes an error and writes "[engine] unsupported operation" into the public game log).
change: do not change the inheritance (large blast radius; bot clones depend on `MatchEngine` being one class). Two cheap steps: (1) declare `func replay_op(uid: int, ops: Array) -> Array: return []` in EffectEngine, override it in SpecialOps, and call it directly at the two sites; (2) add one test that walks every `{"op": ...}` reachable from `CardScripts` (`spell`, `trap`, `on`, `abilities`, options, `then`) and asserts `has_method("_op_" + name)`.
gain: a broken op name or a missing virtual fails in one test instead of mid-game; the dead ops in CORE-02 become visible by construction.
risk: low. Covering tests: the new test, the rules suite.
behaviour: none

### CORE-06 Card table: patched after construction, dated batch builders, history comments, rules code in the data file
type: patch   status: n/a
where: src/core/card_scripts.gd (`_build` 777 lines at :414, `_build_2026_11_24_new` :1235, `_build_2026_12_03_new` :1375, `_build_2026_12_09_domain` :1422, `_mark_destroy_choices` :1198); post-hoc edits at :506 (`t[21]["on"][0]["filter"]`), :807, :810, :811 (`t[163]` trap `n`, `min`, `needs_target`), :1057 (`t[188]["abilities"][0]["cond"]`), :1137 (`t[170]["on"][0]["filter"]`); `SHORT_LABELS` :159 keyed by full ability label text; stale comment at t[170] says "cards on the Field" where the text and condition are about Units; `auras_for(g, uid)` and `_aura_applies` (:43-85) take an untyped engine `g` and run on every `atk_of` read
problem: the table is built in dated batches rather than by card, later batches overwrite earlier entries, and five assignments patch four finished entries by index. Comments carry the history ("Owner, 10 Dec 2026", "J31", "FB-15", "#24") rather than what the card does. `short_label` falls back to an auto-shortened label when a reworded ability no longer matches its `SHORT_LABELS` key, so a rewording silently changes what the card shows. The file mixes four jobs: script DSL helpers, the table, text summary generation (`effect_summary`, `short_label`) and rules code that reads engine state (`auras_for`).
change: (1) fold the four patched entries into their own definitions; (2) merge or rename the dated builders by subject; (3) key `SHORT_LABELS` by `[card id, ability index]` with a load-time check that every key resolves; (4) move `auras_for` and `_aura_applies` into GameCore (typed `self`), and `effect_summary` / `short_label` / `SHORT_LABELS` to `src/core/card_text.gd`; (5) rewrite history comments as present-tense rule comments in the same pass. Moving the table into JSON is a separate, larger decision and is not proposed here.
gain: one place per card; a reworded label cannot silently lose its short form; the data file holds data.
risk: low (mechanical), large diff. Covering tests: CardScripts load test, per-card rules tests; add a golden test that dumps the finished table to JSON before and after to prove equality.
behaviour: none

### CORE-07 Bot configuration split between data/bot_config.json and about 40 statics set by `tune()`
type: structure   status: n/a
where: src/ai/bot_config.gd (`BotConfig.num(section, key, default)`, used at bot_brain.gd:337, :728, :834, :886, :970, :1020 and bot_planner.gd:281); about 40 `static var` weights in BotBrain, BotForecast and BotPlanner; the hand-written `BotBrain.tune()` match (bot_brain.gd:~100-170); `W_SET_COST` (bot_brain.gd:67, default 0.0, used only in a branch at :741 that never runs unless `tune()` sets it)
problem: two mechanisms for the same thing; the bot_brain.gd header ("Weights live in data/bot_config.json") is only partly true. Adding a weight means a static, a case in `tune()` and a test hook. Statics are process-wide mutable state read from the bot's worker thread.
change: move the statics into data/bot_config.json sections and read them through one typed `BotWeights` RefCounted built once per BotBrain from `BotConfig`; `tune()` writes to that object. Delete `W_SET_COST` and its branch. Update the header.
gain: one source for bot weights, per-instance tuning (no leakage between bots in tests), a true header.
risk: medium (every weight affects play; tests/perf baselines exist). Covering tests: bot unit suite and the perf baseline comparison (tests/perf/bot_baseline_v2).
behaviour: none (values unchanged)

### CORE-08 Dead flags and a dead instance field
type: dead   status: PROVEN
where: flags read by code but defined by no script (checked against card_scripts.gd and data): `battle_immune_lightning` (effect_engine.gd:1530, battle_ops.gd:246, bot_forecast.gd:88), `cant_move` (special_ops.gd:381, match_engine.gd:618), `exhaust_on_destroy` (effect_engine.gd:1418; a test asserts the flag is absent), `no_attack` (bot_stance.gd:139, bot_forecast.gd:86), `no_buffs` (game_core.gd:1007, battle_ops.gd:254, bot_forecast.gd:77, bot_brain.gd:428; qa_f02_test.gd:7 says card 38 has it, it does not), `no_gain` (game_core.gd:679, effect_ops.gd:299); trap keys `target_unprotected` and `any_target`; instance field `last_col` read at effect_engine.gd:477 and written nowhere
problem: the engine, the battle preview and the bot forecast each carry branches for rules no card has, so each must be kept in step in up to three places.
change: remove each flag's reads (and the mirrored bot forecast code), the two unused trap keys and the `last_col` getter (it always returns the default).
gain: fewer paths in `destroy`, `stat_breakdown`, `_battle_survives` and the forecast; one fewer way for engine and bot to disagree.
risk: low. Covering tests: battle and stat tests, bot forecast tests, the 11-18 card test that asserts `exhaust_on_destroy` absent (update it).
behaviour: none

### CORE-09 `_forced_view` mutates a live card's owner, and the cost it shows is computed for the viewer
type: bug   status: PROVEN
where: src/core/match_view.gd:634 `_forced_view` (called from :415 and :485), `GameCore.current_cost` (game_core.gd:806, reads `inst["owner"]` for player flags)
problem: to show a viewer a card of the opponent's hidden pile they are forced to choose from, the builder sets `inst["owner"] = viewer`, calls `card_view`, and restores it. `current_cost` and `cost_text` read the owner's flags, so the cost shown is the viewer's, not the card owner's. Probe: player 0 has Power 139 (spells cost -1); player 1's Hypnotise (2 AP) sits in their Spent; `_forced_view(m, uid, 0)` shows cost 1 and "1 AP" while the owner's own view shows 2 and `current_cost` is 2. A view builder that writes to live state is also a hazard for any future threaded view building. The probe called `_forced_view` directly (the same function the prompt builders call at :415 and :485).
change: give `card_view` a parameter `force_seen: bool = false` that bypasses `can_see`, delete the owner swap, and compute cost with the real owner.
gain: pure view builder (no mutation), correct displayed cost.
risk: low-medium. Covering tests: MatchView redaction tests; add one for a forced pile with an owner-dependent cost (the probe above).
behaviour: CHANGES (the AP number on an opponent's card shown in a forced pile choice, Into the Void and Kingpin style prompts, now matches the owner's real cost)

### CORE-10 The "may this card be played" locks are composed by hand in four places, with three summon predicates
type: duplication   status: n/a
where: src/core/match_engine.gd:492-651 `validate` (branches "summon" :522, "set" :534, "cast" :547, "power" :567, plus "activate_set" :559 and "ability" :576); src/core/game_core.gd:1461 `effect_block_reason`; src/core/special_ops.gd:421 `_summon_blocked`; src/core/match_engine.gd:717 `_summon_blocked_by_type`; src/core/game_core.gd:1447 `type_summon_locked`
problem: (a) `validate` hand-rolls ownership, phase, AP, Domain lock, Mark of Desire lock in four branches, in different orders: "set" checks the Domain lock before AP, "cast" checks AP before the lock, "power" checks AP and a free zone before the lock. (b) `effect_block_reason` composes the same locks again for the hand's red border, so adding a lock means editing both and they can drift. (c) three summon-lock predicates: `type_summon_locked(p, t)` (Bahatia), `_summon_blocked_by_type` (a one-line wrapper of it) and `_summon_blocked(p, t)`, whose second half is a byte-for-byte copy of `type_summon_locked`'s body with `domain_summon_locked(p)` added in front.
change: `GameCore.play_lock_reason(p, uid) -> String` holding the shared sequence by category (Domain lock for the kind, `no_set`, Bahatia, Mark of Desire, Old Way) and used by `validate` and `effect_block_reason`; `_summon_blocked(p, t)` becomes `domain_summon_locked(p) or type_summon_locked(p, t)`; delete `_summon_blocked_by_type`.
gain: a new lock is added once; the refusal order is the same everywhere; `validate` drops by about 30 lines for a real reason.
risk: medium (refusal text and order are visible and tests assert messages). Covering tests: tests/unit/rules command-validation tests, the hand-border tests.
behaviour: CHANGES (which refusal message shows first when two rules apply at once, for example Mark of Desire plus insufficient AP)

### CORE-11 Test-mode path detection is copied into every store and every UI settings file
type: duplication   status: n/a
where: src/core/deck_store.gd:42 `_default_path` (scans the command line for `-s`, `--script`, "GdUnitCmdTool", "shots"); card_collection.gd:32 calls the private `DeckStore._default_path()` and compares with `DeckStore.TEST_PATH`; src/ui/audio/music.gd:22-27, sfx.gd:15-20, ui/menu/customisation.gd:57-70, session_options.gd:27-29, ui/board/duel_controls.gd:51/198, ui/cursor/cursor_skin.gd:112/262, ui/game/game_log.gd:102-106, ui/widgets/key_binds.gd:39/189, ui/collection/mastery_notice.gd:33 repeat `TEST_SETTINGS_PATH if DeckStore.PATH == DeckStore.TEST_PATH else ...`
problem: "are we under test" is decided in DeckStore and everyone else asks the deck store, through a private function in one case. Every new settings file copies the pattern, and a file that forgets writes to the player's real file during tests.
change: new `src/core/runtime_mode.gd` with `static func is_automated() -> bool` (one cached command-line scan) and `static func user_path(real: String, test: String) -> String`; DeckStore and CardCollection use it now, the UI files in the UI refactor.
gain: one definition of test mode, no private cross-file call, impossible to forget the test file.
risk: low. Covering tests: existing store tests (they already run on test paths).
behaviour: none

### CORE-12 Functions and a whole class with no product callers
type: dead   status: PROVEN
where: src/ai/bot_cards.gd (whole file, 51 lines: `rating`, `best_index`, `removal`; referenced only by tests/unit/ai/bot_l27_decisions_test.gd:220-235); src/ai/bot_synergy.gd:184 `clear_cache` (0 refs anywhere); src/core/card_db.gd:182 `kind_rank` (0) and :285 `unassigned_notes` (0; its `_notes` / `unassigned_source_notes` data key is empty); src/ai/bot_brain.gd:1024 `realized_only` and :1029 `unit_value` (0 refs outside the frozen tests/perf copies, which define their own), :1043 `upgrade_target` wrapper (one test, tests/unit/ai/bot_rewards_v2_test.gd:63, which can call `BotDrafter.upgrade_target`); src/core/card_upgrades.gd:53 `has_key` (1 test); src/core/deck_store.gd:161 `created_of` (4 tests); src/core/mastery_watch.gd:79 `has_pending` (5 tests); src/core/series.gd:139 `default_draft_quota` (3 tests); series.gd:1392 `basic_variant` (1 test); campaign_map.gd `connected` (1 test; it is a validator, keep it as a test helper)
problem: the first group has no callers at all; the rest are called only by tests, so product code carries them to keep tests green. The "kept for the pre-L27 API" comments name callers that no longer exist.
change: delete the zero-ref functions, `bot_cards.gd`, the empty notes key; for test-only ones delete and port the tests to the real API (or move the helper into the test file).
gain: less code in files the owner reads, and tests that test the code the game runs.
risk: low. Covering tests: the suites named above.
behaviour: none

### CORE-13 Board geometry (3 columns, back row at +3) written out by hand in six files
type: duplication   status: n/a
where: helpers exist (`slot_col` game_core.gd:236 `slot % 3`, `slot_row` :241 `slot / 3`); hand-written copies: game_core.gd:278 `units[slot + 3]` (`protected_by`), effect_engine.gd:1282 `[col, col + 3]`, summon_ops.gd:84 `slot - 3`, ai/bot_brain.gd:516 and :518 (`s - 3`, `s + 3`) and :737 (`slot >= 3`), ai/bot_forecast.gd:82 (`slot % 3`, `slot / 3`), :119 (`+ 3`), :327-328 (`% 3`, `/ 3`), and special_ops.gd:367 inside the dead `_op_wukong_swap` (goes with CORE-02). Ten live lines in six files.
problem: the board shape is a literal in six files; the bot re-implements the engine's geometry (`bot_forecast.gd:82` and :327 repeat `slot_col` and `slot_row` verbatim) and `/ 3` on ints triggers the integer-division warning.
change: add `const COLS := 3` and `static func behind_slot(slot: int) -> int`, `static func front_slot(slot: int) -> int` next to `slot_col` / `slot_row` in GameCore and use them at the sites above (bot included, as `MatchEngine.slot_col`).
gain: one place defines the board; bot and engine cannot disagree about "behind". Modest value, low effort.
risk: low. Covering tests: placement, column-effect and bot forecast tests.
behaviour: none

### CORE-14 Pile and zone lists written as literals although a constant exists
type: duplication   status: n/a
where: `HIDDEN_PILES` exists (effect_engine.gd:10, used at effect_ops.gd:382 and match_engine.gd:1070); literal `["hand", "draw", "spent", "exhaust", "extra"]` also at game_core.gd:418, effect_ops.gd:24 and :58 (both with `"spent_or_draw"` added, the same expression twice in one function), and as match arms at effect_engine.gd:327 and game_core.gd:1190; the field-zone literal `["unit", "backrow", "power"]` at game_core.gd:192 (`on_field` itself), :397, :1182, match_view.gd:411 and :861; pairs `["unit", "power"]` (match_engine.gd:577, game_core.gd:596) and `["backrow", "power"]` (effect_ops.gd:448, :480)
problem: adding a zone or pile means finding every literal; two spellings of the same hidden-pile set coexist, and `reveals_opp_pile` (match_engine.gd:1066) re-derives the third spelling.
change: `GameCore.HIDDEN_PILES` moved down from EffectEngine, `const PILE_KINDS := HIDDEN_PILES + ["spent_or_draw"]` (the selector kinds), `static func is_field_zone(zone: String) -> bool`; replace the five expression literals and the two selector-kind literals (effect_ops.gd:24, :58) with them. The two match arms stay (a `match` cannot take a constant list).
gain: one definition per set; the doubled expression in `_op_choose` disappears.
risk: low. Covering tests: rules suite, MatchView redaction tests.
behaviour: none

### CORE-15 `CardDB.DISABLED` duplicates the JSON `disabled` flag
type: duplication   status: n/a
where: src/core/card_db.gd:141 `const DISABLED := [44]` and :147 `is_disabled`; data/cards.json marks 44 (Draw Virus) and 168 (Options) `"disabled": true`
problem: two sources of truth; card 44 is in both, and a card disabled in only one place behaves differently depending on which one a caller reads.
change: delete the constant; `is_disabled(id)` reads the JSON flag only. Update the "CardDB.DISABLED" doc references (deck_store.gd:269, series.gd:863, match_engine.gd:61, card_browser.gd:1214).
gain: one place to disable a card.
risk: low. Covering tests: deck store, draft and card browser tests that mention disabled cards.
behaviour: none (44 is already disabled in the JSON)

### CORE-16 Core and ai depend on UI and network classes
type: structure   status: n/a
where: src/ai/bot_player.gd:22,28,89,150 (`LocalHost`, `GameScreen`, `UIStyle.fast_anim`); src/core/saved_games.gd:25 (`NetSession.lan_enabled`)
problem: `BotPlayer` is a scene-tree driver (Node, timers, thread) living in the AI folder that reads a UI setting and a screen's FX state; `SavedGames` in core asks the net layer which saves to list. Both point the wrong way (core and ai knowing ui and net), so neither can be tested headless without those classes.
change: give BotPlayer `var speed_scale: float` and `var wait_for_idle: Callable` set by its creator instead of reading UIStyle and GameScreen, and move the file next to LocalHost; give `SavedGames.entries(include_lan: bool)` the flag as a parameter.
gain: core and ai no longer need ui or net to load; clearer ownership of the bot driver.
risk: low-medium. Covering tests: bot player and saved-games tests.
behaviour: none

### CORE-17 Private members of other classes called across files
type: practice   status: n/a
where: ai/bot_brain.gd:912, :921, :933 (`BotForecast._behind`, `_virtual`, `_targets`); core/series.gd:1576 (`MatchView._rules_text`); core/card_collection.gd:32 (`DeckStore._default_path`, see CORE-11)
problem: underscore-named members are used as public API, so a rename or inline inside the class breaks another file, and the real public surface is unknown.
change: drop the underscore on these (`BotForecast.behind`, `virtual_unit`, `targets`; `MatchView.rules_text`) and add doc comments.
gain: honest public surface; refactors inside those classes cannot break callers silently.
risk: low. Covering tests: bot and series tests.
behaviour: none

### CORE-18 The bot's search is cut off by wall-clock time, and its header says otherwise; BotConfig loads lazily from a worker thread
type: practice   status: SUSPECTED
where: src/ai/bot_planner.gd:55 `TIME_CAP_MS` and `_late` (:317), used at :196, :206, :264, :301, :381, :426, :487; header lines 23-24 ("Budgets are counted in copies of the match (not time), so a seeded bot stays deterministic"); src/ai/bot_config.gd `_load` sets `_loaded = true` before reading the file
problem: how deep the planner searches depends on machine speed and load, so the same position can give different moves on a fast and a slow machine and under parallel test runs; the header claims the opposite (the constant's own comment admits it). Normally the copy budgets end the search first, so I could not prove a flip. `BotConfig._load` is first called from the bot's worker thread; because `_loaded` is set first, a second thread calling `num` while the first parses sees an empty config and the caller's default.
change: replace the clock with a node budget (`MAX_NODES`, in bot_config.json) and keep the time cap only as an emergency valve that is logged when hit; correct the header; in `BotConfig`, load into a local and assign `_data` then `_loaded` last, or load on the main thread when the BotBrain is created.
gain: reproducible bot decisions and stable tests; no config race.
risk: medium (bot strength and think time change). Covering tests: bot unit tests and the perf baseline.
behaviour: CHANGES (the bot may choose differently on slow machines; average strength unchanged)

### CORE-19 Card instances: fields created ad hoc across ten files
type: practice   status: n/a
where: src/core/game_core.gd:136-149 `_create_instance` declares 26 keys; keys created later and read with `.get(k, default)`: `attacks_n` (battle_ops.gd:12, :147), `stance_turn` (match_engine.gd:889; read only by the bot, bot_brain.gd:391), `summoned_from` (summon_ops.gd:141, :156), `type_t`, `lantern_t`, `glass_at`, `glass_race`, `control_slot`, `transformed_turn`, `fusion_mats`, `marks`, `revealed`, `look`, `runes_used`; about 286 `cards[x]["key"]` accesses and 291 `["ctl"]` across core and ai
problem: a key typo is `null` at run time, not an error, and the real shape of a card instance is spread over ten files. (Correction to the first pass: `clone_for_sim` uses `cards.duplicate(true)`, so cloning does not need to know the keys.) The practical risk is the stand-in reset in CORE-26, which lists twelve keys by hand.
change: keep the dictionary (it is cloned and serialised), but add `const INSTANCE_KEYS` and one `GameCore.blank_instance(def_id, owner) -> Dictionary` that sets every key including the ones now created later (`attacks_n: 0`, `stance_turn: -1`, ...); delete the `.get("k", default)` reads of keys that then always exist. Low value on its own, worth doing with CORE-26.
gain: one place documents the card instance; a debug test can compare a live instance's keys with the list.
risk: low-medium (the `erase` calls in `_reset_field_state` must become resets). Covering tests: clone parity test (clone, then compare dictionaries), rules suite.
behaviour: none

### CORE-20 Orphaned doc comments, stray blank lines, unused parameters, class layout
type: patch   status: n/a
where: orphaned or misplaced docs: game_core.gd:1086-1099 (the doc of `decrement_status` sits above `mark()`; `decrement_status` has none); effect_engine.gd doc "Script flags that apply regardless of zone" separated from `has_flag_raw` by a blank line; match_engine.gd:923-927 (the doc of `_fusion_lead` sits above `_push_ability`, and `_push_ability`'s body is indented one level too deep, :930-948); fusion_ops.gd:99-101 (the doc of `fusion_candidates`-style material rules sits above the `NO_EXTRA_IN_BATTLE` constant); special_ops.gd:612-613 (the Tyrant's Lantern doc above `_op_lantern_mark` belongs to `_op_type_turn`, which has none); stray blank lines straight after `func` or doubled: match_engine.gd:401-402, effect_ops.gd:497-498 and :464-465, summon_ops.gd:12-14, fusion_ops.gd:24-25; unused parameters: `_leave_field(uid, dest, cause, f=null)` (`cause` and `f` unused); `_unit_stat_ok` is a trivial wrapper of `is_unit`; campaign_run.gd:101-124 (vars declared after functions) and static `abandon_saved` mid-file; card_db.gd:207 `static var _rank` after the functions that use it
problem: small leftovers of edits; a doc that describes another function misleads the reader.
change: move each doc to its function, delete the stray blank lines and re-indent `_push_ability`, drop the two unused parameters and update callers, delete `_unit_stat_ok`, move declarations to the top of their files.
gain: docs match code; fewer parameters to keep consistent.
risk: low. Covering tests: rules suite and campaign tests.
behaviour: none

### CORE-21 Untyped parameters on a few core APIs
type: practice   status: n/a
where: 22 parameters in src/core without a type, for example `MatchEngine._int_array(a)` (match_engine.gd:483), `Series.validate_draft_quota(q)` (series.gd:150), `CardScripts.auras_for(g, uid)`; `MatchEngine.submit` (match_engine.gd:428) reads `cmd` fields with scattered `int()` / `String()` conversions per command type
problem: the network boundary (`submit` and `validate`) is where types matter most and where they are loosest.
change: type the 22 parameters (`Variant` where meant); add `static func normalise_cmd(cmd: Dictionary) -> Dictionary` that fixes the types of `uid`, `idx`, `target`, `stance`, `values` once at the top of `submit`.
gain: one parsing point for untrusted commands; explicit `Variant` where it is meant.
risk: low. Covering tests: command validation and network command tests.
behaviour: none

---

## Second pass

### CORE-22 `Series.view_for` draws from the series RNG, so draft offers and the coin flip depend on which seat's view is built first
type: bug   status: PROVEN
where: src/core/series.gd:1535 `_draft_view` calls `_ensure_offer(p)` (:923), which draws the offer from `rng` the first time it is called for a category; reached from `view_for` (:1461) on every refresh; the same `rng` later flips the coin (:743) and seeds each game (`rng.randi()` in `_start_game`, :977)
problem: reading a view mutates the series and consumes its RNG. Probe with `seed: 12345`: building seat 0's view first gives seat 0 the offer [67, 35, 16] and seat 1 [196, 73, 35]; building seat 1's view first swaps them. A second probe shows one `view_for(0)` moves the next `rng.randi()` from 2652859160 to 2881410877. So the same seed gives different draft offers, first player and game seed depending on UI or network timing, and a seeded series cannot be replayed. Trigger: any draft series; visible as non-reproducible seeded runs and tests that must avoid building views.
change: draw both seats' first offers when the draft starts (in `_new_draft` / `setup`, in seat order), so `_draft_view` only reads; keep `_ensure_offer` for category switches inside commands (already command-driven). Add a test: same seed, views built in either order, same offers.
gain: seeded series are reproducible; views become reads.
risk: low-medium (offers appear at setup instead of first view; saved series are saved after the draft so unaffected). Covering tests: draft tests, series flow tests; add the probe as a test.
behaviour: CHANGES only for seeded runs (offers for a given seed differ from today's); unseeded play looks the same.

### CORE-23 Battle immunity and the Man's Best Friend lookup are written two to three times
type: duplication   status: n/a
where: src/core/effect_engine.gd:1523 `battle_immunity` (high-ATK, Lightning, Earth) and battle_ops.gd:243 `_battle_survives` (the same three plus guard, Eternal, Magic Shield, with different wording); the guard lookup "a `warrior_guard` unit of the same controller in the same column" at effect_engine.gd:1557 (`guard_for`), :1614 (`_guardian_replacement`) and battle_ops.gd:251-252
problem: the preview (`battle_preview`) re-implements the engine's rules in prose form ("Mirrors destroy() for previews", its own comment). A change to an immunity edits two functions and a missed one makes the preview lie about what battle will do. `battle_immune_lightning` (dead, CORE-08) is in both.
change: have `_battle_survives` call `battle_immunity(uid, "battle", vs)` and `guard_for(uid, "battle", vs)` and only add the Eternal and Magic Shield lines; have `_guardian_replacement` re-check through one helper `is_guarding(g, uid) -> bool`.
gain: preview and battle share their rules; one definition of "the guard of this Warrior".
risk: medium. Covering tests: battle preview tests, Man's Best Friend tests (D13), battle immunity card tests.
behaviour: CHANGES (the wording of the preview notes shown on attack targets changes to the engine's wording, for example "cannot be destroyed by battle with a unit of 30+ ATK")

### CORE-24 Spell and ability pre-checks, and the Fusion "leaves the Field" scan, are written several times
type: duplication   status: n/a
where: src/core/match_engine.gd `_spell_target_check` (:721-753) and `_ability_check` (:795-826) both contain the same loop (stop at `draw`, run `near_self`, a non-optional `choose` with no candidates means "No legal target", then `column_summon_blocked`, then a Fusion check); the "an op moves or destroys `self` before the fusion op, so the paying unit leaves" scan is written in `fusion_methods` (:779-784), `_ability_check` (:818-821) and `_fusion_lead` (:954-957)
problem: three copies of one scan and two of one loop; the copies already differ (the spell version also checks `require` ops, `spell_cond` and Hypnotise's free zone; the ability version checks cost and cooldown), so a fix to the shared part is easy to miss in one of them.
change: `func _lead_target_check(f: Dictionary, ops: Array) -> String` for the shared loop, and `static func _fusion_leaves(ops: Array, ability: bool) -> bool` for the scan; the three callers use them.
gain: one rule for "is there a target and a zone for this effect", one for "the paying unit leaves".
risk: medium (this is validation for every spell and ability). Covering tests: rules command-validation tests, Fusion method tests (F03-08).
behaviour: none

### CORE-25 Twin functions that differ only in a predicate or a zone
type: duplication   status: n/a
where: src/core/special_ops.gd:293 `_op_copy_all_buffs` and :311 `_op_copy_all_debuffs` (identical apart from `is_buff` / `is_debuff` and the log text; the debuff version checks `unit_on_field(me)`, the buff version does not); src/core/match_engine.gd:378 `_return_power` and :401 `_return_control` (same structure: resolve home slot, fall back, move the instance, log, fx); special_ops.gd:511 `_op_take_control` and :572 `_op_take_power` (same swap of `ctl`, `slot` and the board arrays); special_ops.gd:231 `_op_set_type`, :757 `_op_set_type_to` (differ in where the Type comes from)
problem: four pairs of near-copies; the copy_all pair has already diverged (only one guards `me` being on the Field; both run from On Summon triggers, where a second trigger earlier in the same group can have removed `me`, so the buff version can apply Buffs to a card that is no longer on the Field; not reproduced, SUSPECTED).
change: `_copy_stacks(f, is_kind: Callable, label: String)` shared by the two copy ops (with the `unit_on_field(me)` guard in both); `_return_to_owner(u: int, zone: String)` for powers and units; `_take_over(u, new_ctl, slot, zone)` for the two take ops; `_op_set_type_to` can be `_op_set_type` with a literal source.
gain: about 70 fewer lines; the guard fixed in both copy ops at once.
risk: low-medium. Covering tests: Spirit Bomb, Necro, Hypnotise, A Great Heist tests.
behaviour: none (the added guard changes nothing unless the source left the Field)

### CORE-26 The stand-in reset and the "answer a prompt, else fall back" loop are written in several places
type: duplication   status: n/a
where: src/ai/bot_brain.gd:256-267 (`belief`: resets `st`, `mods`, `runes`, `cost_p`, `cost_t`, `base_atk`, `base_def`, `type_o`, `race_o`, `upgrades`, `upgrades_used`, `art_o`) and src/ai/bot_worlds.gd:209-220 (`_become`: the same twelve assignments); the fallback "if the move is refused, cancel when cancellable, else choose the first `min` options" at bot_brain.gd:681-686 (`resolve`), bot_planner.gd:457-462 (`_resolve`) and bot_player.gd:118-124 (`_recover`)
problem: the list of fields that make a card a stand-in is a copy; a field added to `_create_instance` is reset in neither unless someone remembers both (hidden-information fairness depends on the list being complete). The refusal fallback exists three times with small variations.
change: `GameCore.reset_to_standin(inst: Dictionary)` (next to `_create_instance`, CORE-19) used by both bot files; `BotBrain.answer_fallback(m: MatchEngine, who: int, pd: Dictionary) -> bool` used by the three loops.
gain: hidden-card fairness has one definition; one fallback to fix.
risk: low-medium. Covering tests: bot belief tests (fairness), bot resolve tests.
behaviour: none

### CORE-27 Series: the rewards literal is repeated, plus trivial wrappers and magic campaign defaults
type: patch   status: n/a
where: src/core/series.gd:1056-1057 (`_on_game_over` builds the reward dictionary inline; it is exactly `_new_rewards(int(cfg["rewards_per_game"]))` at :383, same nine keys); :1100 `reward_types()` returns the constant `REWARD_TYPES` (tests assert it equals the constant); :1086-1088 `reward_pool("all")` is reached only by tests/unit/campaign/campaign_decks_test.gd:412 (the comment says the campaign stopped using it on 10 Dec 2026); campaign defaults `max_hp` 60 and `heal` 30 (or `top / 2`) hard-coded at series.gd:1064, :1246, :1250, :1445, :1446, :1483, :1484, campaign_run.gd:140, :449 and stats/run_history.gd:621, plus ui/game/game_reward_panels.gd:1757 and ui/campaign/rest_site_view.gd:109
problem: the rewards dictionary has two spellings and a key added to one is missing from the other; the wrapper and the "all" branch are leftovers; the campaign defaults are written twelve times, two of them different (`heal` falls back to `top / 2` in one place and 30 in the view), which agree only while `max_hp` is 60.
change: `_on_game_over` calls `_new_rewards`; delete `reward_types()` (use `REWARD_TYPES`) and the `"all"` branch of `reward_pool` and its test; read both defaults from `mode_config.json` "campaign" once (`CampaignRun` already loads it, :169) and pass them in `campaign` (the series config) so `Series` never invents them.
gain: no missing-key bug waiting in the rewards dictionary; one source for campaign HP numbers.
risk: low. Covering tests: campaign and rewards tests.
behaviour: none

### CORE-28 `Series` carries six jobs in 1576 lines
type: structure   status: n/a
where: src/core/series.gd: stage machine and commands (:410-460), deck choice (:685-747), draft (:749-964, about 215 lines), game start and game over (:968-1081), reward economy (:1086-1388, about 300 lines, `_reward_command` alone 161), views (:1434-1560), save/load (`to_save` / `from_save`, :535-660), card summaries (:1563-1576); campaign hooks (`is_campaign()` branches in at least 14 places)
problem: every rewards or draft change edits the file that also holds the series state machine and the views, and the campaign is a set of `if is_campaign()` branches scattered through rewards and views. `view_for` and `spectator_view` repeat large parts of the same dictionary.
change: extract `SeriesDraft` and `SeriesRewards` as RefCounted helpers that own their per-seat dictionaries (`draft`, `rewards`) and expose `command(p, cmd) -> String` and `view(p) -> Dictionary`; `Series` keeps the stage machine, calls them, and merges their views. Do it after CORE-22 and CORE-27 so the moved code is already clean.
gain: Series drops to about 900 lines with one job; rewards and draft can be tested without a whole series.
risk: medium-high (many tests build a Series and poke `rewards[p]`). Covering tests: series flow, rewards v2, campaign and draft suites; do it as a pure move first.
behaviour: none

### CORE-29 `CardDB.all()` sorts 239 definitions on every call
type: practice   status: n/a
where: src/core/card_db.gd:84-88 `all()` (`_defs.values()` then `sort_custom(_order_before)` each call); 179 call sites including per-view loops (`Series.reward_pool` called once per reward type in `view_for`, :1466; `basic_races`, `basic_options`, `choose_pool`) and `BotWorlds.background` per decision
problem: measured on the editor binary: `CardDB.all()` takes 824 us per call, and one `Series.view_for(0)` at the rewards stage takes 11.6 ms (it calls `all()` about 10 times). In an export build it will be faster, but the sort is pure waste because the definitions never change after load.
change: cache the sorted array in `_all_sorted` (built in `ensure_loaded`) and return it; `src/ui/widgets/card_browser.gd:521` sorts the returned array in place (`var every := CardDB.all()` then `every.sort_custom`) and must take `.duplicate()` first (the only mutating caller found).
gain: removes the per-call sort; rewards views and bot setup get cheaper.
risk: low (returned array must not be mutated; one caller fixed). Covering tests: card browser tests, CardDB tests.
behaviour: none

### CORE-30 Small local duplications
type: duplication   status: n/a
where: (a) src/core/summon_ops.gd:223-287 `_op_tribute`: the "append to `tribute_bonus`" block appears twice (:255-258 and :279-283) and the "queue a tribute event" block inline for Field materials (:249-251) where `_queue_tribute_event` (:321) exists for the other two cases; (b) src/core/campaign_map.gd:160-165 (`_assign_kinds`), :196-201 (`_balance_kinds`) and :317 `parents()` each build the parent map; (c) src/core/campaign_map.gd:230 `_pick`, ai/bot_worlds.gd:190 `_weighted_key` and :223 `_weighted` are three weighted-random pickers
problem: each copy must be changed with the others; (a) is the largest function in summon_ops and hides the three paths' differences in the repetition.
change: (a) `_record_bonus(f, tb, name, hidden, p)` and use `_queue_tribute_event` for Field materials; (b) one static `_parent_map(rooms) -> Dictionary` used by both generators; (c) one `static func weighted_pick(weights: Dictionary, rng) -> String` in a small `RandomPick` helper (or leave (c): they take different shapes).
gain: about 40 fewer lines; the tribute function shows what differs by source.
risk: low-medium; (b) must keep draw order so seeds keep their maps (it only reads). Covering tests: Fusion/Arcane/Spirit tribute tests, campaign map seed tests (tests/unit/campaign).
behaviour: none

---

## Looked at and fine

- Trap response prompt shown to the opponent in the default "eligible" mode (reveals that a window opened): documented design (J6; "always" mode hides it). Keep.
- `log_for` per-viewer cache (`log_view_cache`, J31) versus `BattleOps._battle_fx` inserting into `log_entries` mid-list: the insert happens inside one command before any view is built, so the cache cannot go stale.
- `clone_for_sim()` hand-copies fields and leaves out `log_entries`, `log_view_cache`, `log_frame`, `played`, `summoned_extra`, `observer`, `stats_observer` and `fizzle_n`: all presentation or statistics, none read by rules (checked `played` / `summoned_extra`: only MatchView.mastery_plays and Series.mvp_of). Keep, except `glass_at` (CORE-01).
- `MatchView.mastery_plays` sends a seat only its own plays; `answer_choice` accepts raw uids in `values` but validates them against the options the chooser was given, so it is not an oracle for hidden uids.
- Card uids drawn from the seeded engine `rng` and `shuffle_array` instead of `Array.shuffle`: required for deterministic replay and sim parity.
- `SeriesStore.save` skipping campaign series and `CampaignRun.from_save` setting `current = -1`: campaign progress is saved by `CampaignRun`; `current` is rebuilt on entry. `Series.to_save` omitting `trap_prompts`, `draft`, `duel_ready`, `deck_ready`, `_seed`: re-sent or reset on resume.
- `trap_window_plausible`'s static `_pool_traps` cache: derived from immutable card data only.
- `BotBrain.belief()` marking hidden cards with placeholder id 1 and a `hidden` flag, and `BotWorlds.sample` building worlds only from the belief copy: this is the fairness boundary; keep it (only the field-reset list is duplicated, CORE-26).
- The long functions `eval_cond`, `_matches`, `destroy`, `_trap_eligible`, `validate`, `_op_battle`, `_reward_command`: long because they are tables or event pipelines of independent cases; only the dead cases (CORE-03) and the repeated checks (CORE-10) should go.
- `_identical_triggers` detecting "asks nothing" through `JSON.stringify(ops).contains(...)`: ugly but contained and covered.
- `CampaignMap`: 20000 seeds generated with the shipped config, none exceeds `max_links` and all are connected (probe), so the 40-attempt retry in `generate` is sound in practice. The `dx` / `dy` / `rot` draws that "no longer matter" must stay (seeds are shared as run codes, and removing a draw changes every map). `_assign_encounters` and the room `deck` index serve version-1 saves and the missing-file fallback; keep until SAVE_VERSION 1 is retired.
- `SummonOps.exact_subset`: checked the dynamic programme by hand (each value used once because sums are scanned downward; reconstruction by `prev`); correct and deterministic.
- `CardCollection`: `is_free` / `FREE_LIMIT` / `free_categories` are an owner-requested knob that is currently empty; `_stamp` mixes seconds (copies) and milliseconds (borders) but each is only compared with its own kind in `merge_states`. Keep.
- `BotPlanner.signature` uses the 32-bit `hash()` of a string: a collision would only drop one of two equal-scored beam positions or cause one extra replan; harmless.
- `_op_attack_target` blind path: `attack_targets` cannot be empty there because `_attack_check` already refused an attack with no legal target.

---

## Files read (second pass status)

src/core:
- battle_ops.gd: read in full
- campaign_decks.gd: not read
- campaign_intro.gd: not read
- campaign_map.gd: read in full
- campaign_run.gd: read in full (first pass)
- card_collection.gd: read in full
- card_db.gd: read in full (lines 1-160 first pass, 160-316 second)
- card_scripts.gd: read in full (first pass)
- card_upgrades.gd: not read
- deck_cosmetics.gd: not read
- deck_store.gd: partly read (lines 1-58 and 241-300 only)
- dev_commands.gd: not read
- dev_mode.gd: not read
- effect_engine.gd: read in full (first pass)
- effect_ops.gd: read in full
- fusion_ops.gd: read in full
- game_core.gd: read in the first pass (recorded then as fully or mostly read) and lines 1400-1625 again in the second; I cannot certify every line of 1-1400 was read line by line
- gem_bank.gd: not read
- gem_shop.gd: not read
- mastery_watch.gd: not read
- match_engine.gd: read in full
- match_view.gd: read in full (first pass)
- player_progress.gd: not read
- saved_games.gd: not read (grep only)
- series.gd: read in full (lines 225-355 and 464-673 in the first pass, the rest in the second)
- series_gems.gd: not read
- series_store.gd: not read
- special_ops.gd: read in full
- summon_ops.gd: read in full
- tutorial_reward.gd: not read

src/ai:
- bot_brain.gd: read in full (1-180 first pass, 180-1045 second)
- bot_cards.gd: not read (function list and callers only)
- bot_config.gd: read in full
- bot_deck_score.gd: not read (grep only)
- bot_drafter.gd: not read (grep only)
- bot_forecast.gd: not read (grep only)
- bot_planner.gd: read in full
- bot_player.gd: read in full
- bot_stance.gd: not read (grep only)
- bot_synergy.gd: not read (grep only)
- bot_targets.gd: not read (grep only)
- bot_worlds.gd: read in full
