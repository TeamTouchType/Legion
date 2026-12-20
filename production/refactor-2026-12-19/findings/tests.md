# TESTS: tests/** and src/dev/** (0.8.26 frozen copy, 19 Dec 2026)

The rules, card and series tests are strong. 472 suites hold 5,343 tests, every card is mapped to a named test by a
manifest gate, and real two-peer ENet suites cover the lobby, reconnects, spectators and hidden information. All 472 suites
appear in the last release logs. The weak parts matter for a refactor. Nothing compares pixels, though UI is the largest part
of the code. The Steam / invite half of `main.gd` is named by no test. The suite stays green while the engine prints errors.
No save file written by an older build is kept as a fixture. Isolation is mostly good, but three real player files have no
test path, and only the parallel runner's private HOME protects them. Helpers were copied rather than shared (51 `_screen()`
functions in 30 forms). `src/dev` is the worst part: 231 scripts and 38,197 lines, nearly all one-off screenshot drivers. All
of them ship in the playtest build, and 19 are wired into `main.gd`.

How this was checked: reading, scripts over the frozen copy, the 0.8.26 packs in `build/`, and the logs and HOME folders
kept from the full run of 18 Dec (`scratchpad/full_1218`). **I ran no tests.** My command to run every suite alone in its own
process was denied, so order dependence is proven only where those logs show it. I read the base drivers, the helpers, the
slowest and net suites and samples of the rest. I did not read all 738 files line by line; totals come from scripts.

Scope changed mid-review: duplicate tests, no-value tests and slow suites belong to another agent. What I had already found is
in the last section.

---

## A. Coverage gaps that could let the refactor break something unnoticed (riskiest first)

### TESTS-01 No test compares what the game looks like
type: structure      status: n/a
where: src/ui/** (about 90k lines); src/dev/campaign_1218_shots.gd (`audit` mode), src/dev/card_face_parity_shots.gd (`--diff=`), src/dev/zone_mesh_diff.gd
problem: suites assert sizes, text and some rects. No test or tool in the gate compares an image, so a changed colour, font, margin, draw order or z-index in a moved widget passes everything. "Pixels stay the same" is the first rule of the change brief and has no automatic check.
change: before UI work starts, build one gallery run (TESTS-17) with a fixed seed, frozen clocks and reduced motion. Run it on the frozen copy and on the live tree, and diff the PNGs with the comparison code already in `card_face_parity_shots.gd`. Cover: every full-page screen at the four shapes of the 1218 `audit` mode, the match board (rest, prompt, trap response, pile browser, inspector, game end), every card kind and size, and the Gilt kit.
gain: the only check that covers the largest area being refactored.
risk: low (tooling only). Animated shaders need their clocks frozen, or the diff is noise.
behaviour: none

### TESTS-02 The Steam, invite and resume paths of main.gd are named by no test
type: structure      status: n/a
where: src/ui/main.gd:796-971 (`_start_steam_host`, `join_steam_lobby`, `_enter_guest_lobby`, `_on_steam_join_requested`, `_open_host_lobby`, `_lobby_config_changed`, `_invite_to_lobby`, `_start_lobby_series`, `_on_lobby_series_started`, `_enter_lobby_game`, `_on_lobby_changed`, `_push_lobby`, `_resume`), also `_parse_cmdline`, `_on_retry_requested`, `_on_menu_requested`, `_confirm_leave`; src/ui/menu/session_launcher.gd:130-175
problem: a search of tests/ for the main lobby functions finds nothing. `net_lobby_launcher_test` and `net_try_again_lobby_2026_12_14_test` cover SessionLauncher and NetSession over ENet, one level below. The wiring in Main (which screen is up, what a settings change pushes, an invite accepted mid-series) is covered only by hand, and it needs two Steam accounts.
change: add `tests/integration/ui/main_lobby_flow_test.gd`. Use the real `main.tscn`, the launcher's ENet twins (`open_host_lobby_enet`, `join_lobby_enet`) and the `SteamBridge` seams that exist (`fake_friends`, `join_handler`, `_ok`). Cases: open lobby, change a setting, guest joins, ready, start, game screen; guest leaves; host closes; invite accepted on the menu, in a lobby and during a series; resume of a bot, campaign and online save; Try again back to the lobby.
gain: covers the flow players use to play each other, which is also the costliest to test by hand.
risk: low. Main calls the Steam variants directly, so a small seam may be needed there.
behaviour: none

### TESTS-03 Engine errors do not fail a run
type: practice      status: PROVEN
where: tools/run_tests_parallel.py:128-160; addons/gdUnit4/src/core/GdUnitSettings.gd:137-138 (`push_error` false, `script_error` true); scratchpad/full_1218/shard1-3.log
problem: gdUnit reports script errors as failures, but not engine errors or `push_error`. The last full run printed these, and none of the suites failed for them:
  - 82 x `Lambda capture at index N was freed. Passed "null" instead` (pile_views_batch4_test 11, ui_m5_status_badge_order_test 8, collection_gating_2026_12_11_test 8, others)
  - 28 x `Drawing is only allowed inside this node's _draw()` (all in cards_board_1207b_test)
  - 26 x `does not have any 'meta' values with the key 'gold_tint'` (ui_m5_status_badge_order_test 10, others)
  - 3 x `Must be an ancestor of the control`, 1 x a Tween error in card_unlock_anim_test
  - 1,038 to 1,378 leaked ObjectDB instances at the exit of each of the three large shards
A refactor that frees a node too early would add to these lines and still pass.
change: in the runner, count `ERROR:` / `WARNING:` lines per suite with numbers normalised, compare with a checked-in baseline (`tools/test_error_baseline.json`), and fail on a new kind or a higher count. Keep expected errors (bad JSON in the cloud and store tests) in the baseline.
gain: turns freed-node, tween and ownership mistakes into failures. This is the cheapest strong safety net here.
risk: low. Timing-dependent counts may need a margin.
behaviour: none
note for the UI reviewers: the lambda, `gold_tint` and drawing lines may come from product code. I did not trace their causes.

### TESTS-04 No save file from an older build is kept as a fixture
type: structure      status: n/a
where: src/core/series.gd:476, 567-640; src/core/campaign_run.gd:429-480; src/stats/player_stats.gd; src/stats/run_history.gd; src/core/card_collection.gd; src/core/deck_store.gd; only data fixture: tests/unit/campaign/fixtures/campaign_decks_fixture.json
problem: save tests write with today's code and read with today's code. The "old save" tests take today's output and remove a key (campaign_gems_bank_test.gd:119). Renaming a key in both writer and reader passes every one of them and loses the player's series, run, decks, collection or statistics.
change: before refactoring, write one real file of each kind with 0.8.26 into `tests/fixtures/saves/0.8.26/`: a series at rewards and at first-player choice, an online series, a campaign run (map, draft, after a rest), decks, collection, player stats, run history, ui / audio / music settings, key binds. Add `tests/unit/series/save_compat_test.gd` to load each and check every field, and that saving again keeps the same keys.
gain: protects the players' data, the one thing a refactor cannot put back.
risk: low
behaviour: none

### TESTS-05 Network compatibility between builds is not pinned, and the game does not check it
type: structure      status: n/a
where: src/net/net_session.gd:396-1736 (13 `@rpc` functions), :1053 (`_c2s_hello(token, player_name, have_log_seq)`)
problem: the hello carries no version and `net_session.gd` has no version check, so a 0.8.26 player and a refactored build can meet in one lobby. RPCs are matched by node path and declared methods, so renaming, adding or removing one, changing its arguments or moving the node can break that pairing. The ENet suites run new code against new code and cannot see it.
change: add a test that pins the RPC names, argument counts, modes and channels, the session node path, and the top-level keys of the client view, welcome and chat messages. State in the refactor rules that RPCs on NetSession keep their names. A version check in the hello would be a behaviour change: owner's list.
gain: a rename that cuts off players on the previous build fails a test.
risk: low
behaviour: none for the test; CHANGES for a version check

### TESTS-06 Calls by name fail silently after a rename
type: practice      status: n/a (every op literal resolves today)
where: src/core/effect_engine.gd:142-146 (`"_op_" + op`); src/ui/menu/menu_cog.gd:111-139, main_menu.gd:698 (`quit_to_desktop`, `return_to_menu`, `guard_quit`); deck_builder.gd:771, ownership_ui.gd:183, customise_card_screen.gd:892 (`count_from`); main.gd:814 (`invite_friend`); fx_summon.gd:242, fx_pile_effects.gd:99 (`field_scale`); fx_game_end.gd:60 (`is_spectator`); enter_key.gd:197 (`is_closing`)
problem: a missing op prints an error, writes a log line and continues, so the card quietly does nothing. The `has_method(...)` guards skip the call when the name is gone: Quit, Main menu or the gem count would just stop working. I checked the ops by script: 111 `_op_` functions, 103 names used as literals, none undefined.
change: (1) a test that collects every `"op": "<name>"` in src/core and asserts that EffectEngine's chain has `_op_<name>`; (2) a test that the named classes have the methods above; (3) where the type is known, replace `has_method` + `call` with a typed call in the refactor.
gain: makes these renames safe.
risk: low
behaviour: none

### TESTS-07 Saving the display settings has no test
type: structure      status: n/a
where: src/ui/ui_style.gd:222-270 (`save_settings`, `set_reduce_motion`, `set_fast_anim`, `set_window_mode`, `set_aa_level`)
problem: only `aa_from` is tested (ui_aa_default_test). No suite calls the save path, so a renamed key or a dropped section would reset window mode, reduced motion or anti-aliasing, or erase `[progress]`, `[tutorial]` and the other sections of the same file.
change: a round-trip test on a test path (needs TESTS-10): set every option, save, clear the cache, load, compare; and check that foreign sections survive.
gain: protects settings that several classes write into one shared file.
risk: low
behaviour: none

### TESTS-08 The rules fingerprint is the right net for src/core; three things are missing
type: structure      status: n/a
where: tests/perf/behaviour_fingerprint.gd (added to the frozen copy during this review; not in the live tree when I looked)
problem: it hashes random games, bot games, series, campaign maps and card summaries. It does not restore a saved series or run and play on, send commands through NetSession, or check that enough cards and ops were reached (it prints "cards seen" but does not judge it).
change: keep it in the live tree. Add: after each checkpoint, rebuild with `Series.from_save(JSON.parse_string(JSON.stringify(s.to_save())))` and continue from the copy; the same for CampaignRun; print the implemented cards never seen and the ops never executed. Run it before and after every change to src/core or src/ai.
gain: covers save / load and shows its own blind spots.
risk: low
behaviour: none

### TESTS-09 Match input and effect classes no suite names directly
type: structure      status: n/a
where: src/ui/game/game_targeting.gd, game_keyboard.gd, game_spectate.gd, game_inspect.gd; src/ui/fx/fx_resource_effects.gd, fx_blast.gd, fx_serpent_art.gd; src/ui/collection/deck_inline_edit.gd, card_spin_fx.gd
problem: no suite names these classes. Some are reached through GameScreen members (`gs.keyboard`, `gs.targeting`, `spectate`), so this shows weak coverage, not none. Least covered: the targeting arrow's source and target rects, and the keyboard path through a sacrifice prompt.
change: before splitting or moving one of these, add a short characterisation test through GameScreen: Tab / Enter / Esc through a summon, a sacrifice and a trap prompt; the arrow's start and end rect for a hand card, a field card and a pile card.
gain: covers the input code most likely to be restructured.
risk: low
behaviour: none

---

## B. Isolation from the player's real files

### TESTS-10 Three real player files have no test path, and the suite writes them
type: bug      status: PROVEN
where: src/core/player_progress.gd:12 (`user://ui_settings.cfg`), src/net/net_session.gd:95 (`user://legion_sessions.cfg`), src/telemetry/telemetry.gd:15 (`user://telemetry`); also unguarded: src/ui/ui_style.gd:162; tests/unit/tutorial/tutorial_f04_test.gd:98-104
problem: decks, saves, statistics, history, collection, audio and customisation all switch to a test path in automated runs. These do not. The HOME folders kept from the 18 Dec run hold:
  - home1: `ui_settings.cfg` with `[progress] has_played=true`
  - home1-3: `legion_sessions.cfg` with `[enet]` test tokens, and `telemetry/state.cfg`
The parallel runner is safe because each shard has its own HOME. **Trigger:** run gdUnit any other way (the editor panel, or the command in .claude/docs/coding-standards.md) and these are the owner's own files. On a fresh profile the menu would then offer Resume instead of Play tutorial.
It also depends on order. `SessionLauncher._new_screen` calls `PlayerProgress.mark_played()`. Nine suites set `PlayerProgress.persist = false` and never restore it, so later suites are protected by accident, and `tutorial_f04_test` ends by setting it back to `true`. Only home1 got the file. In that shard the only suite naming SessionLauncher before the first `persist = false` is `net_leave_then_join_test`, the likely writer.
The test meant to guard this cannot fail: `assert_bool(on_disk and false).is_false()` (tutorial_f04_test.gd:100).
change: one `src/core/run_mode.gd` (`class_name RunMode`, `static func automated() -> bool`) holding the argument scan now written out in deck_store.gd:42, player_stats.gd:53, run_history.gd:73, series_store.gd:23 and telemetry_config.gd:98. Use it to give PlayerProgress, UIStyle, NetSession and Telemetry a test path as the others have. Keep the existing differences (SeriesStore's DEV_DIR for `shots` arguments, telemetry's `driver` match). Make the f04 assertion real, with a file it owns.
gain: no test can touch the owner's files however it is started; one rule instead of five copies.
risk: medium (start-up paths). Covered by the `dir_for` tests, telemetry_service_test, sfx_agent_mute_test.
behaviour: none for players. `-s` dev scripts stop reading the owner's real display settings.

### TESTS-11 Static state leaks from suite to suite
type: structure      status: PROVEN (that it is not restored); no failure seen
where: 126 suites set `SeriesStore.DIR`, 117 without restoring it in `after*`; `PlayerProgress.persist` 10 set, 0 restored in `after*`; `UIStyle.reduce_motion` 99 set, 16 not restored in `after*` (about half of those restore it inside the test body)
problem: a suite's starting state depends on which suites ran before it in its shard, and `deal()` reorders them whenever timings change. A refactor that changes timings can therefore move a failure to an unrelated suite. 69 places set `SeriesStore.DIR = "user://test_saves"`, which is already the default in automated runs. They matter only because earlier suites leave another folder set.
change: `tests/helpers/test_state.gd` with `static func reset()`: SeriesStore.DIR, PlayerProgress, UIStyle flags, PlayerProfile, GemBank, CardCollection, DeckStore, PlayerStats, RunHistory, SteamBridge fakes, `GameScreen._coin_shown`, BotBrain / BotPlanner tunables, Sfx / Music mutes. The base suites (TESTS-13) call it before and after each test. Then remove the 69 repeated lines.
gain: every suite starts from the same state, so a failure belongs to the suite that shows it.
risk: medium. Suites that pass thanks to leaked state will show up; that is the point, so do it before the refactor.
behaviour: none

### TESTS-12 Network suites share fixed ports, which private HOMEs do not separate
type: bug      status: SUSPECTED
where: tests/integration/net/net_leave_then_join_test.gd:17, 141 and net_try_again_lobby_2026_12_14_test.gd:11 (both 24871; the first also uses `PORT + 10 * round`); tests/integration/qa/qa_net_base.gd:14; 16 suites with a fixed `const PORT`
problem: shards run at the same time on one machine. **Trigger:** the two 24871 suites fall in different shards at the same moment, or two agents run net suites at once, which the change brief makes likely. The second host cannot bind, or a client joins the wrong host.
change: a helper `NetPorts.free()` that tries ports from an offset derived from the process id until `create_server` succeeds; use it in the net base suite. Until then, only one agent at a time should run `tests/integration/net` and `tests/integration/qa`.
gain: no false network failures during parallel work.
risk: low
behaviour: none

---

## C. Shared helpers

### TESTS-13 Screen, wait and host helpers are copied into each suite
type: duplication      status: PROVEN
where: tests/unit/ui (201 suites), tests/integration/ui (79), tests/integration/net (15); pattern to follow: tests/integration/qa/qa_net_base.gd, already extended by 10 suites
problem: functions with the same name, and how many forms they take:
  | helper | copies | forms | note |
  |---|---|---|---|
  | `_screen` | 51 | 30 | 11 are the same 4 lines (GameScreen at 1600 x 1000) |
  | `_wipe` | 35 | - | 9 are the same recursive delete |
  | `_settle` | 26 | 13 | waits 2, 3, 4 or n frames |
  | `_host` | 23 | 9 | 7 the same LocalHost resume |
  | `_answer_all` | 19 | - | 11 identical |
  | `_wait` | 15 | 1 | identical wall-clock poll (a 16th has another name) |
  | `_frames` | 10 | 2 | |
  216 suites have their own `before_test`. Identical function bodies repeat 2,494 lines across tests/ (this includes the frozen bot baselines, which should stay).
change: three base suites in tests/helpers, using names that are already common:
  - `ui_suite.gd` extends GdUnitTestSuite: `game_screen(size)`, `host_control(size)`, `mount(control)`, `settle(frames := 4)`, `wait_until(cond, secs)`, `find_button(root, text)`, `labels(root)`, `click(control)`, `press_key(key)`; calls TestState.reset()
  - `match_suite.gd` extends ui_suite: `local_match(cfg)` (LocalHost, starters picked, coin flip skipped), `open_trap_window()`, `view_seat(p)`
  - `net_suite.gd`: qa_net_base.gd moved here, with `wait_until` and NetPorts
  Put `answer_all` and `drain` in `TB` (tests/helpers/test_board.gd) beside `choose`.
  Order: helpers first, then convert only files whose copy is byte-identical, by script. Convert the rest when a suite is touched.
gain: about 100 copies fewer; when the refactor changes how a screen is built, one helper changes instead of 51.
risk: low for identical copies; medium for `_settle`, where the frame count can matter. A suite with its own `before_test` must call `super()`.
behaviour: none

### TESTS-14 Tests reach into private members 742 times
type: structure      status: n/a
where: most used: `main._fader` 33, `mm._menu_leaf` 27, `mm._menu_center` 22, `m._create_instance` 16, `mm._leaf_panel` 15, `s._on_game_over` 12, `mm._rows_decks` 10
problem: each is a place where a pure rename breaks a test, and the pressure is then to edit the test during the refactor.
change: wrap the common ones once in the helpers of TESTS-13 (`menu_leaf(mm)`, `wait_fade(main)`, `TB.card`). Where a test needs the state, give the class a small read-only accessor.
gain: renames touch one helper, and fewer tests change together with the code they check.
risk: low
behaviour: none

### TESTS-15 Suites named after feedback dates: leave them until after the refactor
type: structure      status: n/a
where: 191 of 472 suites by name pattern (`*_2026_12_07b_*`, `*_batch4_*`, `*_fb1210_*`, `*_l13_*`)
problem: a date does not say what is covered, so it is hard to pick suites for a changed file or to see that a behaviour is already tested.
change: no mass regrouping now. It would collide with the test-suite agent, break the manifest, timings and blame, and protect nothing. Instead: (1) a generated index, `tools/test_index.py`, listing for each src class the suites that name it, to choose targeted runs; (2) new suites use `[system]_[feature]_test.gd`; (3) after the refactor, rename by system as suites are edited, starting with the card database suites.
gain: most of the benefit (finding the right tests) without the churn.
risk: low
behaviour: none

---

## D. src/dev

### TESTS-16 All 231 dev scripts ship in the playtest build
type: structure      status: PROVEN
where: export_presets.cfg:9-11 and 53-55 (`all_resources`; `exclude_filter` has no `src/dev/*`); tools/export_all.py:88 (`FORBIDDEN_IN_PCK` omits it); src/ui/main.gd:100-210; src/tutorial/tutorial_driver.gd (398 lines, also a dev driver)
problem: `Legion-playtest-0.8.26.pck` holds 927 distinct `src/dev/` paths, compiled scripts included, and none from `tests/`. A player can start the game with `--shots=<dir>` and the other flags and run the drivers. The size is small beside a 399 MB pack; what matters is that test code and unreleased tools are public and every class there is loadable.
change: after TESTS-17 to 19: add `src/dev/*` to both `exclude_filter`s and `"src/dev/"` to `FORBIDDEN_IN_PCK`; move `tutorial_driver.gd` into src/dev; have `_run_driver` and the `--debug-margins` branch do nothing when `ResourceLoader.exists(path)` is false. Windows playtest and dev are the same export under two names, so the dev build loses the drivers too. The dev window and dev commands are unaffected: they live in src/core and src/ui.
gain: no test tooling in the public build, and the export check keeps it so.
risk: medium: without the `exists` guard, a flag on an exported build would call `.new()` on null. Check with one export.
behaviour: none in play. The dev command-line flags stop working in exported builds.

### TESTS-17 One driver base and one gallery instead of copied boilerplate
type: duplication      status: PROVEN
where: src/dev: 164 copies of `_initialize` (1,923 lines), 90 `_shot`, 81 `_frames` (70 identical), 76 `_wait` (54 identical), 55 `_check`, 34 `_zoom`, 24 `_until`; 151 files set the window size, 70 set their own quit timer, 26 set NO_FOCUS
problem: each driver copied its start-up, capture, input and save-folder code, and they differ in ways that matter: only 26 ask not to take the owner's focus, and some set test paths while others rely on defaults. The chain f02_driver -> fb1207d_match_driver -> fb1210_match_driver is a real base under names that hide it.
change:
  - `src/dev/dev_driver.gd` (`extends SceneTree`): parses `<out dir> [--only=] [--size=WxH] [--tag=]`; window, NO_FOCUS, vsync off, 60 fps, mute, watchdog; its own save folders; `shot()`, `zoom()`, `check()`, `wait()`, `until()`, `move()`, `click()`, `key()`, `boot_main()`; a report and exit code 1 on a failed check
  - `src/dev/match_stage.gd` (RefCounted): staging from f02_driver and the two match drivers (`put`, `give`, `set_trap`, `drain`, `to_turn`)
  - `src/dev/gallery.gd`: one entry point with named scenes (`--scene=screens|match|prompts|cards|kit|fx|net|all`) and `--diff=<dir a>,<dir b>`
  A future one-off driver is then about 20 lines and is deleted once its evidence is saved.
gain: about 5,700 kept lines shrink to a small set, and the gallery is the visual baseline of TESTS-01.
risk: low
behaviour: none

### TESTS-18 Keep list (23 files, 5,688 lines)
type: structure      status: n/a
where / change:
  - **Tools, keep as they are:** `debug_margins.gd` (main.gd `--debug-margins`), `cursor_bake.gd` (named by assets/cursors/src/gen_svgs.py), `telemetry_tool.gd` (docs/telemetry/README.md:129-133), `campaign_deck_arena.gd` (design/campaign/campaign-decks.md)
  - **Move to tests/helpers:** `history_fixtures.gd` (`HistoryFixtures`): run_history_test, run_history_room_cards_test and ui_history_screen_test use it. Do this before src/dev leaves the export.
  - **Fold into the gallery, then delete:** `campaign_1218_shots.gd` (all screens at four shapes), `card_face_gallery.gd`, `card_face_parity_shots.gd` (image diff), `card_cosmetics_gallery_shots.gd`, `gilt_gallery_shots.gd`, `polish_components_gallery.gd`, `cursor_gallery_boot.gd`, `cursor_gallery_shots.gd`, `zone_mesh_diff.gd`, `f03_fx_driver.gd`, `eog_shots.gd`, `series_gilt_driver.gd`, `series_gilt_shots.gd`, `fb1210_match_driver.gd`, `fb1210_match_shots.gd`, `fb1207d_match_driver.gd`, `f02_driver.gd`, `net_shot_driver.gd`
gain: every screen family keeps a way to be looked at.
risk: low
behaviour: none

### TESTS-19 Delete list: 208 one-off drivers (32,509 lines)
type: dead      status: PROVEN unused by the product, tests, scenes, data and tools, except as stated
proof: a script followed every `extends`, `load` and path reference between dev files (comments ignored) and searched every .gd, .tscn, .tres, .cfg, .json, .py and .gdshader outside src/dev for each name. No kept file depends on a deleted one, and lists A and B do not depend on each other. Neither `class_name` in src/dev is deleted. All files are tracked in git.
evidence: I looked for each driver's literal shot names under production/qa. Most December drivers have theirs on disk. Names built with a suffix are missed, so that check undercounts. The October and November drivers mostly have **none**: the oldest evidence folder is 2026-12-03, and git has no October or November evidence folders. Deleting a driver loses no evidence, but for those the script in git history is the only record.

**A. Nothing calls them (192 files, 29,406 lines). Delete each with its .uid:**
a1210b_tesseract_driver a1210b_tesseract_shots a1214_economy_shots attack_numbers_shots b1214_finish_shots b1214_menu_shots b1_1210b_match_driver b1_1210b_shots b2_1210b_driver b2_1210b_shots b3_1210b_driver b3_1210b_shots batch4_cards_driver batch4_cards_shots box_prompt_shots c1_rest_intro_shots c2_1210b_shots c_1211b_shots c_1211b_topbar_shots campaign_1210_shots campaign_1214_shots campaign_batch4_shots campaign_flow_shots campaign_shots card_cosmetics_board_driver card_cosmetics_board_shots card_db_1207_shots card_feedback_shots card_redesign_shots card_spin_shots card_text_fit_shots card_unlock_1211b_shots catalogue_flow_shots collection_1211b_shots collection_batch4_shots collection_gating_shots collection_redesign_shots customise_card_shots d1214_board_driver d1214_board_shots d1_1210b_shots d2_1210b_shots d3_1210b_shots d4_history_shots d_1211b_driver d_1211b_shots db1103_extra_shots db18_cards_shots deck_builder_transform_shots deck_pane_shots decks_feedback_shots details_sources_1214_driver details_sources_1214_shots dev_card_reset_shots draft_feedback_driver draft_feedback_shots draft_menu_shots e1211b_match_driver e1211b_match_shots e1211b_rewards_shots e1214_series_end_driver e1214_series_end_shots f03_inspect_shots f03_net_series_driver f06_modal_shots f1211b_upgrades_shots fb08_c_shots fb1203_match_boot fb1203_match_shots fb1207_board_boot fb1207_board_shots fb1207_card_category_icons fb1207_card_match_boot fb1207_card_match_shots fb1207_card_shots fb1207_collection_game_driver fb1207_collection_game_shots fb1207_collection_shots fb1207_decks_b_shots fb1207_decks_shots fb1207_draft_driver fb1207_draft_shots fb1207_hud_boot fb1207_hud_shots fb1207_menus_b_shots fb1207_menus_c_shots fb1207_menus_shots fb1207_net_shots fb1207_prompts_b fb1207_prompts_boot fb1207_prompts_o9 fb1207_prompts_shots fb1207_prompts_tooltips fb1207_rules_boot fb1207_rules_shots fb1207_rules_trace fb1207_rules_trace_boot fb1207_tooltip_probe fb1207b_board_boot fb1207b_board_shots fb1207b_collection_game_driver fb1207b_collection_game_shots fb1207b_collection_shots fb1207b_hud_boot fb1207b_hud_shots fb1207c_hud_boot fb1207c_hud_shots fb1207d_collection_shots fb1207d_match_shots fb1207d_series_driver fb1207d_series_shots fb1208_collection_shots fb1208_match_driver fb1208_match_shots fb1208_series_driver fb1208_series_shots fb1209_draft_shots fb1209_match_driver fb1209_match_shots fb1209_menu_b4_shots fb1209_menu_shots fb1210_cards_driver fb1210_cards_shots fb1210_engine_driver fb1210_engine_shots fb1211b_h_shots feedback_1206_collection_shots first_turn_pips_shots fizzle_1214_driver fizzle_1214_shots g10_menu_bg_driver g_1211b_seal_shots game_menu_1209_shots gilt_card_compare_shots gilt_field_boot gilt_field_shots gilt_menus_shots gilt_tutorial_shot h1_duel2_shots h1_duel_gallery h1_polish_c_shots h1_polish_shots h2_panels_shots h_board_shots ingame_modals_1209_shots j_1211b_deck_remove_shots k2_tick_shots l_fx_shots l_menus_shots l_polish_shots l_rules_shots l_rules_shots_boot l_series_shots l_status_shots l_status_shots_boot leave_coin_1218_shots lobby_chat_shots m1211b_series_end_driver m1211b_series_end_shots m5_status_order_boot m5_status_order_shots m_batch_cards_shots m_batch_ui_shots m_batch_ui_shots_boot m_ingame_shots mastery_notice_shots menu_keys_1218_shots menu_width_1218_shots menus_1210_shots menus_feedback_shots modes_cleanup_shots n_1211b_shots net_release_shots offers_driver offers_shots options_groups_shots post_game_shots price_1211b_shots prompt_layout_shots reaction_choice_1217_shots rules_back_ribbons_shots rules_ribbons_panes_shots rules_sections_shots scoreboard_shots series_length_shots splash_1211_shots star_card_check stats_clock_shots stats_dialog_shots status_chip_shots telemetry_settings_shot trap_choice_1216_shots

Mentions that remain: `sfx_agent_mute_test.gd:7` (lobby_chat_shots) and `telemetry_service_test.gd:132` (stats_clock_shots) use the path only as an example argument and never load it; point them at `gallery.gd`. One test header names fb1203_match_shots. Older design notes name a few drivers as history.

**B. Reached only from a flag in main.gd (16 files, 3,103 lines). Delete with that flag's branch (TESTS-20):**
appendix_shield_shots bot_driver card_db_1110_shots card_db_1117_shots dec02_browser_perf dec02_shots deck_builder_shot_driver duel_controls_shots duel_ui_release_driver l_interaction_shots n_batch_a_shots n_batch_b_shots p_batch_b_shots rewards_v2_shots shot_driver transform_shots

**C. Leftover .uid files with no script (5, tracked in git):**
_d1211_check_parse.gd.uid c2_fire_preview.gd.uid zz_batch4_probe.gd.uid zz_batch4_probe_boot.gd.uid zz_restart_probe.gd.uid

change: C now. A and B once the gallery covers their screens and the TESTS-01 baseline is taken; until then they are the only way to look at some states.
gain: 32.5k lines fewer to keep compiling through every rename in the refactor.
risk: low
behaviour: none

### TESTS-20 main.gd holds a history of screenshot flags
type: patch      status: PROVEN
where: src/ui/main.gd:22, 133-192, 205-210
problem: 18 near-identical `if a.begins_with("--x-shots=")` branches, named after feedback batches with dated comments, sit in the entry scene. Newer drivers do not need them: they start with `-s` and load main.tscn themselves.
change: remove the branches of list B. Move `--net-shots` and `--f02-shots` into the gallery, then delete `_run_driver` and `DECKBUILDER_SHOT_DRIVER`. Keep `--bot`, `--seed`, `--draft`, `--bo`, `--host`, `--join`, `--calm`, `--debug-margins`, and the rule that any `shots` argument uses the dev save folder.
gain: about 75 lines of test plumbing out of the entry scene; the product no longer names dev files, apart from debug_margins.
risk: low; splash_screens_test uses `--shots=` and `--deckbuilder-shots=` only as arguments that skip the splash.
behaviour: none for players

### TESTS-21 tests/smoke_run.gd is superseded
type: dead      status: PROVEN (no reference in code, tools, docs or design)
where: tests/smoke_run.gd
problem: random legal play, not in the gate (its name does not end in `_test.gd`), and its option order comes from an unseeded `idx.shuffle()`, so a failure cannot be replayed. behaviour_fingerprint.gd and tests/perf/qa_soak.gd do the same with seeds and more checks.
change: delete it with its .uid once behaviour_fingerprint.gd is in the live tree. Fold the five galleries in tests/visual (also referenced by nothing) into the gallery.
gain: one random-play tool instead of three.
risk: low
behaviour: none

---

## Looked at and fine

- **tests/perf/bot_baseline, _v1, _v2** look like copied product code. They are frozen opponents for bot_arena; sharing code with src/ai would defeat them.
- **A suite that no longer parses** does not vanish: gdUnit stops with "Script errors were detected during test discovery", the shard has no summary, and the runner reports failure. It takes its whole shard with it, so after a rename run the targeted suites first.
- **The card manifest failure** in the 18 Dec log (`test_manifest_lists_every_card_test_function`) is gone in the frozen copy: my script finds no unlisted card test.
- **rules_status_sheet_2026_12_09_test** reads `../rules/sources/...` outside the project. It works in the repo and fails in the frozen copy, which has no `rules/` beside it. That is not a regression.
- **Tests without a literal `assert`** (8) all call a helper that asserts.
- **`clock` members marked "tests and the gallery"** (HpVial, ApGemRow, CardLayouts, scoreboard) are what make frozen screenshots possible. Keep them.
- **TB and CF** (board and card fixtures) are good and widely used. Extend them rather than replace them.
- **NetSession's two "Test hook" functions** are called only by tests but cannot be done from outside. Keep them.

## For the test-suite agent

Found before the scope change; not followed up.

- **Five tests take about 794 s of the suite's 1,542 s**: `test_f06_05_bot_completes_a_draft_series` 425 s, `test_review_bots_finish_mixed_custom_deck_series_legally` 167 s, `test_bot_vs_bot_games_complete_without_stalemate` 108 s, `test_bots_play_the_new_cards_with_only_legal_commands` 55 s, `test_two_bots_finish_a_series_with_only_legal_commands` 40 s. The first had a shard to itself and set the length of the 427 s run, so no number of shards makes it faster. It checks that commands are legal, which `BotBrain.DEEP = false` also checks (see rules_review_batch_2026_10_17_test.gd:70-80).
- **The bot's time cap reads the wall clock** (`BotPlanner.TIME_CAP_MS` = 10 s, bot_planner.gd:318). No suite sets it to 0, so a loaded machine could change a deep bot's choice. Set it to 0 in bot tests.
- **net_full_series_test.gd:108** uses `idx.shuffle()`, which ignores the test's seeded generator, so a failure there cannot be replayed. Use a seeded shuffle.
- **Cannot fail:** tutorial_f04_test.gd:100 (`on_disk and false`); see TESTS-10.
- **Same test body twice:** feedback_batch2_2026_12_03_test:125 and rules_sections_2026_12_03_test:49; ui_card_back_test:130 and ui_customisation_test:98; bot_l27_decisions_test:43 and bot_v2_test:126.
- **Orphan nodes:** 2, both in ui_history_screen_test.
