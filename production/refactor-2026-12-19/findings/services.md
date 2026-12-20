# SERVICES findings (net, stats, telemetry, tutorial, project, tools)

Reviewed on the frozen copy of version 0.8.26 (`/private/tmp/claude-501/s/284471744846/scratchpad/base_0826`) and, for the export, on the built `Legion-playtest-0.8.26.pck` (398 MB, 3853 entries). `legion/private` was never opened (names only). Nothing in the repo was changed.

## Health of the area

The code in this area is careful and well commented. The security-sensitive parts are the best: the Firestore rules are strict and tested, `NetChat`, `CursorTrack`, `sanitize_command`, `HistorySync.decode_body`, the outbox eviction and quarantine design and the CRDT merges are all deliberate and covered by tests. The tutorial lesson data and `TutorialScript`/`TutorialSetup` are clean pure data and functions. The worst parts are not bugs in logic but copy-paste and missing ownership. The three account sync clients (`CloudProfile`, `StatsSync`, `HistorySync`) are about 200 lines of near-identical HTTP, retry, auth and link code, and the telemetry uploader repeats the backoff a fourth time. Persistence has no owner: four different atomic-write variants coexist with a dozen plain `FileAccess.WRITE` stores, and about ten classes read-modify-write the single `user://ui_settings.cfg` (including the gem balance). Test detection by sniffing the command line is copied into six product files. `NetSession` (1776 lines) and `SteamBridge` (16 statics) are god objects. At project level, the export filter is the real problem: the shipped game contains 904 scratch files from `legion/private/tmp`, all of `src/dev` (231 scripts, about 19k lines of which are referenced nowhere) and a few retired assets, and the telemetry build label is wrong (0.9.1 against 0.8.26). The repo is 2.9 GB, almost all of it tracked QA screenshots.

---

### SERV-01 The exported game ships scratch files, dev scripts and retired assets
type: bug      status: PROVEN
where: `legion/export_presets.cfg` (both presets, `exclude_filter`, `include_filter`), `legion/private/tmp/claude-501/...`, `legion/src/dev/**`, `legion/addons/godotsteam/editor/*`, `legion/src/tutorial/tutorial_driver.gd`
problem: Listed from the exported pck (`work/pck.txt`). (1) `private/tmp/claude-501/...` is imported and shipped: 452 `.import` files plus about 440 `.ctex` copies of a scratch `logo.png`, 904 entries and 19.3 MB. It is created when gdUnit reports are written inside the project (see the comment near line 113 of `tools/run_tests_parallel.py`). `legion/private` is untracked and not in any `.gitignore`. (2) `src/dev/**` ships: 462 pck entries, 1.26 MB of compressed bytecode, 231 one-shot screenshot, probe and driver scripts. (3) `addons/godotsteam/editor/*` ships. (4) The retired tables (`table_leather`, `table_parquet`, `table_dragon`) are excluded, but `map_background.webp` (1.28 MB ctex), the three unused Alegreya fonts, `icon.svg`, and the 1024 px macOS icon are not. The two presets also carry identical hand-copied filters that already drift risk.
change: Add `legion/private/` and `legion/reports/` as folders with a `.gdignore` file (so Godot never imports them) and to `.gitignore`. Add `private/*, src/dev/*, addons/godotsteam/editor/*` to both presets' `exclude_filter`. Check that `main.gd` flags that use `src/dev` (20 files referenced from product code, mostly command-line flags) are loaded with `load()` behind the flag, so excluding them does not break startup; the dev preset (`dev_copy_export.gd`) can keep them by setting its own filter. `FORBIDDEN_IN_PCK` in `tools/export_all.py` should list `private/` and `src/dev/` so the export tool fails loudly next time.
gain: About 20 MB less on disk and in download, 462 + 904 fewer entries to mount at startup, no dev code reachable by a player, and the export tool stops depending on the owner's scratch folders being clean.
risk: low for the scratch folder; medium for `src/dev` (a product reference to a dev script would fail at runtime; tests covering `main.gd` flags are `tests/integration/ui/*` and `tests/unit/ui/main_menu_*`). Verify with a headless run of the exported pck.
behaviour: none

### SERV-02 The telemetry build label is hard-coded and wrong
type: bug      status: PROVEN
where: `legion/data/telemetry_config.json` (`"build": "0.9.1"`), `src/telemetry/telemetry_config.gd` (`build_label()`), `tools/bump_version.py`, `src/net/steam_bridge.gd` (`build_version()`)
problem: The project version is 0.8.26. Every telemetry record and the cloud profile are stamped with `0.9.1`, a value that was added in commit e7d539ca and never changed. `bump_version.py` edits `project.godot`, the macOS preset and one test, but not this file. `SteamBridge.build_version()` already reads the real version and is not used.
change: Make `build_label()` return the project setting `application/config/version` (keep the json key only as an override, or remove it); also drop the duplicated default dictionaries in `TelemetryConfig` and keep the json as the single source.
gain: Statistics can be split by real build; the label stops lying.
risk: low; `tests/unit/telemetry/telemetry_identity_env_test.gd` and `telemetry_service_test.gd` check the label.
behaviour: none (the label sent to the owner's Firestore changes to the true version)

### SERV-03 Four copies of the sync client (HTTP, retry, auth, link)
type: duplication      status: PROVEN
where: `src/stats/stats_sync.gd`, `src/stats/history_sync.gd`, `src/net/cloud_profile.gd`, `src/telemetry/telemetry_uploader.gd`, `src/telemetry/telemetry_http.gd`
problem: Compared function by function: `refresh`, `_headers`, `_doc_root`, `_transient` are line-for-line identical in StatsSync and HistorySync; `reset` 9 of 10 lines, `tick` 14 of 16, `_start` 12 of 14, `_refused` 11 of 13, `_backoff` 9 of 10, `_ok_step` 8 of 9, `_pulled` 8 of 9, `_pull` about half, `_link` and `_push` are the same logic written slightly differently (about 214 duplicated lines in HistorySync alone). CloudProfile has the same fields (`busy`, `next_try_ms`, `failures`, `refusals`, `backoff_base_s`, `backoff_cap_s`, `rng`, `now_ms`) and the same helpers; the uploader repeats `_backoff` and `_doc_root`. The backoff formula `min(cap, base * 2^min(n-1,16)) * rng(0.5..1.0)` exists in four places and `_refused` differs slightly (no jitter), which looks accidental. The clients also reach into each other: CloudProfile calls `StatsSync.decode_body`, HistorySync calls `StatsSync.encode_body` and the private `StatsSync._precondition`. The decoders are inconsistent about trust: `HistorySync.decode_body` and `decode_doc` have length caps and typed fields, `StatsSync.decode_body` does not, and the raw size caps differ (4 MB against 2 MB). `TelemetryHttp` does not bound the response size.
change: One `DocSyncClient` base (RefCounted) holding the scheduling state, auth step, headers, backoff, link file and the Firestore commit/precondition helpers; the three clients override only encode, decode, merge and document path. Move the shared body codec to a small `SyncCodec` with the stricter caps applied to all. Cap the response body in `TelemetryHttp`.
gain: About 400 lines removed, one place to fix a retry or auth bug (today a fix needs 3 to 4 edits that are easy to miss), and the inconsistent trust handling disappears.
risk: medium; covered by `tests/unit/stats/stats_sync_test.gd`, `history_sync*` tests, `tests/unit/cloud/cloud_profile_sync_test.gd`, `tests/unit/telemetry/telemetry_uploader_test.gd` and `telemetry_security_test.gd`. Do it one client at a time.
behaviour: none (a stricter cap on StatsSync bodies could reject a body that is accepted today; check against the 4 MB limit before choosing)

### SERV-04 Persistence has no owner: four atomic-write variants, many unsafe writers, one shared settings file
type: practice      status: PROVEN (non-atomic writes, probed in headless Godot: the target file exists and is written in place); data loss in a crash SUSPECTED
where: atomic: `src/core/card_collection.gd:414-422`, `src/net/cloud_profile.gd:506-513`, `src/telemetry/telemetry_outbox.gd:292-305`, `src/telemetry/telemetry_auth.gd:168-171`. Non-atomic: `src/stats/player_stats.gd:90,236`, `src/stats/run_history.gd:101,138`, `src/core/deck_store.gd:234`, `src/core/series_store.gd:52`, `src/core/campaign_run.gd:96,488`. Shared file: `ConfigFile.save` onto `user://ui_settings.cfg` from `ui_style`, `customisation`, `session_options`, `player_profile`, `gem_bank` (4 places), `player_progress`, `tutorial_progress`, `deck_store.PREFS`, `telemetry.set_share_enabled`, `cloud_profile.write_local_profile`
problem: Statistics, history, decks, saved series and campaign runs (the things the player cares about most) are written with a plain `FileAccess.WRITE`, so a crash or power loss mid-write leaves a truncated file; `PlayerStats` and `RunHistory` then silently treat it as empty and reset it on the next save. The atomic writers are four separate implementations with different failure behaviour (`.bak` scheme, rename retry, ignoring a failed temp save). The gem balance (a purchase currency) lives in the shared settings file, and several writers do `cf.load(path)` without checking the result and then `save`, which wipes the other sections if the load failed (for example `gem_bank.gd` `set_total`, `set_total_spent`).
change: One `AtomicFile` helper (write temp, flush, rename, one retry, return an error) and one `SettingsFile` owner for `ui_settings.cfg` (load once, per-section set, checked save through `AtomicFile`). Switch the stores above to it. Keep the cloud sync as the safety net it is today.
gain: A crash can no longer lose or empty a player's statistics, decks or gems; four implementations become one; the order of writes between ten owners stops mattering.
risk: medium; many tests redirect paths (`path_override`, test paths), so run `tests/unit/stats`, `tests/unit/cloud`, `tests/unit/core` deck, series and campaign store tests and the ui settings tests.
behaviour: none

### SERV-05 Assets that nothing loads
type: dead      status: PROVEN (grep of path, basename and stem across src, tests, data, tscn, tres, shaders; dynamic names checked)
where: `assets/art/campaign/map_background.webp` (+ `.import`), `assets/fonts/AlegreyaSans-Bold.ttf`, `-BoldItalic.ttf`, `-Italic.ttf` (+ `.import`), `icon.svg` (+ `.import`), `assets/icon/legion_icon_macos_1024.png`, retired `assets/art/tables/{table_leather,table_parquet,table_dragon}.jpg` and their `thumbs/`, six gilt icons: chevrons-left, cloud-check, egg, paw-print, sword-cross, zap-off
problem: `map_background.webp` is only the input of `tools/gen_campaign_map_art.py`; the runtime uses `map_parchment.webp` (about 1.3 MB shipped). The three Alegreya fonts are never loaded (only `-Regular` at `gilt.gd:102`; the `body_*.tres` use EBGaramond): about 428 KB shipped. The retired tables (about 5 MB on disk) are only hidden by the export filter and `Customisation.TABLES` says they are retired. `icon.svg` is the default Godot icon (the project icon is `legion_icon_256.png`). The macOS 1024 icon is only needed at export time but is imported and shipped (855 KB). The six gilt icons have no reference by stem; I did not prove a dynamic icon lookup cannot reach them, so remove them last.
change: Delete the files (or move the generator inputs under `tools/`). Then the export filter entries for the tables become unnecessary.
gain: About 3 MB less in the shipped game, 5 MB less in the repo, and no more "is this used" questions for these files.
risk: low; the unused-resource scan is repeatable with `work/unused2.py`; tests that list assets: `tests/unit/art` style asset tests.
behaviour: none

### SERV-06 PlayerStats and RunHistory are the same store written twice, and they hold display text
type: duplication      status: PROVEN
where: `src/stats/player_stats.gd` (608 lines), `src/stats/run_history.gd` (763 lines), `src/stats/player_stats.gd:56-59`, `run_history.gd:76-79`
problem: Both have the same `PATH`, `revision`, `_cache`, `load_data`, `save`, `forget`, `clear`, `use_account`, `stash_path`, `_stash_files`, and identical validators (`_int`, `_text`; `_hex` against `_hex32`). Both also contain player-facing strings and layout logic (`facts()` is 77 lines; `time_facts`, `clock`, `_duration`, `RunHistory.date_text`, `duration_text`, `subline`, `kind_text`; `_duration` and `duration_text` are near copies), so data classes depend on UI wording. `RunHistory._record` is 63 lines.
change: An `AccountStore` base (path, cache, revision, stash, atomic save from SERV-04, validators) and a `StatsText` / `HistoryText` helper for the display methods.
gain: About 250 lines fewer, one place for the corrupt-file policy, and text changes no longer touch the persistence classes.
risk: medium; `tests/unit/stats/*`.
behaviour: none

### SERV-07 NetSession: repeated series set-up, an unclean guest name, test hooks and dead lobby browsing (outside transport)
type: structure      status: PROVEN for duplication and dead code; SUSPECTED for the name
where: `src/net/net_session.gd` `_start_series` (twice), `start_lobby_series`, `reopen_lobby`, `_resume_lobby_series`, `:1098`, `:131-134`, `:731-746`, `:816`, `:1040`, `:1212`, `:1765`, `:1769-1775`
problem: (1) The block "new `Series`, duplicate the config, set names, set `cosmetics` to local plus guest, `setup`" is written four times, and the log-resend reset in two places. (2) `_c2s_hello` stores `player_name.substr(0, 24)` as the client seat name without `NetChat.clean_name` (spectator names are cleaned); `game_log.gd` renders with `append_text` (BBCode), so a modified guest could put markup in the log. I did not trace the whole log path. (3) `browse_steam`, `_on_lobby_list` and the `lobbies_found` signal have no callers anywhere (public lobbies were removed). (4) `raw_received` deep-duplicates every view received just for redaction tests, and `simulate_drop` and `send_raw` are test-only. (5) `_save_seq()` loads and saves a ConfigFile on every client command. (6) `_status()` routes by string prefix (`begins_with("Could not")` or `"Lost"`), so changing a message silently changes behaviour. (7) The class mixes lobby state machine, spectators, chat, cursor relay, presence, view shipping, command sanitising and token persistence.
change: A `_new_series(cfg, names, guest)` helper; clean the guest name at `_c2s_hello`; delete the dead lobby browse code; move test hooks to a test subclass or a `NetSessionTestHooks`; save the sequence number only on change of session or on leave; pass an enum to `_status`. Splitting out `NetSpectators` and `NetLobby` is possible but only worth it after the transport rewrite lands.
gain: Each fix is local; one fewer way for a hostile guest to inject log text; about 60 lines gone.
risk: low to medium; `tests/integration/net/*` and `tests/unit/net/*`. Coordinate with the specialist rewriting transport (this touches the same file).
behaviour: none (guest names would be cleaned, which could change a name that contains markup characters)

### SERV-08 SteamBridge is a static grab bag with test hooks and a repeated app id
type: structure      status: PROVEN
where: `src/net/steam_bridge.gd:12,25,52,127,481` and the 16 statics (`_avatars`, `_listeners`, `_owner_id`, `_owned`, `_lobby_waiters`, `_poll_sig`, `presence`, `fake_friends`, `join_handler`, `invite_handler`, `_polling`, ...)
problem: Init, identity, presence ownership, the friends list and its poll loop, avatars and lobby waiters all share one static namespace, so state survives from one session or test into the next (`reset_session_state` exists to clean it). `fake_friends` and the handlers are test hooks in product code. App id 480 appears as `app_id`, `DEV_APP_ID`, a literal 480 and the project setting. `LOBBY_PUBLIC` is used only by a manual probe. `name_of()` returns the raw lowercase persona name while `display_name()` formats it. `_start_poll` is an `await` loop inside a static function.
change: Group into small objects held by the Steam autoload or `Main`: `SteamPresence`, `SteamFriends` (with avatars and the poll) and a thin `SteamBridge` for init and identity; one `APP_ID` constant; remove `LOBBY_PUBLIC`. Keep the static API as thin wrappers so callers do not change.
gain: State is owned and reset in one place, tests get fakes by injection instead of static fields.
risk: medium; `tests/unit/net/steam*`, friends panel tests.
behaviour: none

### SERV-09 Telemetry wiring repeated three times, plus dead and duplicated setup
type: duplication      status: PROVEN
where: `src/telemetry/telemetry.gd:199-300` (`_maybe_start_cloud_profile`, `_maybe_start_sync`, `_maybe_start_history_sync`), `:126` (`settings_control`), `:301` (`_apply_share`), `telemetry_collector.gd:19` (`PLAY_KINDS`), `telemetry_auth.gd:43` (`has_account`), `telemetry_uploader.gd:65` (`reset_backoff`)
problem: The three starters repeat the same timeout, backoff, debounce and rng wiring and the same root-dir expression (`DIR if config.target == "live" else DIR.path_join(config.target)`, 3 times). `state.cfg` is read-modified-written in four different ways. `_emit_item` has a literal 200000 that also lives in the Firestore rules. `Telemetry.settings_control` has no callers (the settings form builds its own toggle with `PRIVACY_NOTE`); `PLAY_KINDS` is unused; `has_account` and `reset_backoff` are only used by tests and dev tools.
change: One `_start_client(client)` that applies the common wiring (this falls out of SERV-03); one `_root_dir()`; delete `settings_control` and `PLAY_KINDS`; move test-only methods to the tests or mark them.
gain: About 120 lines gone, one place for the timing knobs.
risk: low; `tests/unit/telemetry/telemetry_service_test.gd`.
behaviour: none

### SERV-10 Tutorial: a dead menu, a dev driver in product code, unused constants and a rebuilt lesson list
type: dead      status: PROVEN
where: `src/tutorial/tutorial_menu.gd` (`add_lessons`, `LessonRow`, `Medal`, layout constants, FOOTER), `src/tutorial/tutorial_driver.gd` (397 lines), `src/tutorial/tutorial_deco.gd` (`divider`), `tutorial_highlight.gd` (`flash_level`, `RING_W`), `tutorial_progress.gd` (`done_ids`), `tutorial_markup.gd` (`_TAGS`), `tutorial_lessons.gd` (`BASIC_DRAGON_FIRE`, `ACCURSED_ZEALOT`, `BOOM`), `TutorialLessons.all()`
problem: `src/ui/menu/gilt_lesson_list.gd` replaced the menu; only `TutorialMenu.lesson_name` and `subtitle` are still used in product, and `add_lessons`/`LessonRow` have a single test caller (`tests/unit/ui/ui_menus2_polish_test.gd:263`). Its FOOTER text also breaks the show-don't-tell rule if it were ever shown. `tutorial_driver.gd` is an `extends SceneTree` dev script that sits in product code and ships. The constants and functions listed have no caller outside tests. `TutorialLessons.all()` rebuilds all 7 lessons on every call and `count()`, `get_lesson()`, `index_of()` each call it: measured about 0.22 ms per call, so minor, but it is a trap if one is ever called per frame.
change: Remove the dead menu code and the unused constants (and the test that covers the dead path), move the driver to `src/dev`, cache the lesson array in a static after the first build.
gain: About 250 lines out of the shipped game, and one fewer look-alike lesson list.
risk: low; `tests/unit/tutorial/*`, `ui_menus2_polish_test.gd`.
behaviour: none

### SERV-11 About 100 unreferenced one-shot scripts in src/dev
type: dead      status: PROVEN
where: `src/dev/**` (231 scripts, about 38k lines)
problem: Referenced by product code: 20 files (command-line flags in `ui/main.gd`, 4.25k lines). Referenced from tests: 5. Only from other dev files: 87. Only from docs: 18. Referenced nowhere: 101 files, about 19k lines, which are one-shot screenshot scripts for old features (list in `work/unref.txt`). They fail to compile when an API changes and make every refactor of core code touch them.
change: Delete the 101 unreferenced scripts (git history keeps them) and review the 18 doc-only ones. Keep the 20 used by flags.
gain: About 19k lines less to keep compiling and to search through; a refactor no longer has to update dead scripts.
risk: low (no references); run the full suite once.
behaviour: none

### SERV-12 project.godot: no warning settings, a renderer label that disagrees with the real renderer
type: practice      status: PROVEN (renderer, Steam init); SUSPECTED (warning counts, I could not read the editor warnings headlessly)
where: `legion/project.godot`
problem: There is no `[debug] gdscript/warnings/*` section, so every warning is at the default level (for example `untyped_declaration`, `unused_signal`, `unsafe_*` are off, and the self-capturing lambdas in `NetSession._kick_later` and `TutorialHost._schedule_opponent` are not flagged). `rendering/renderer/rendering_method` is unset, so the desktop game runs Forward+ (confirmed headless) while `config/features` says "GL Compatibility" and only `.mobile` is set to `gl_compatibility`; this is probably not what was intended and decides the shader and 2D performance profile. `steam/initialization/initialize_on_startup=true` means even headless test runs initialise Steam (seen in the output of the runs), which makes tests depend on a Steam client being installed.
change: Decide the renderer on purpose and set it (and the feature tag) to match. Turn on `unused_signal`, `unused_variable`, `unused_parameter`, `return_value_discarded` as warnings for `src/` first, then `untyped_declaration` per folder. Turn off Steam init for headless runs (`--headless` check in the Steam autoload).
gain: The compiler finds the dead signals and parameters that this review had to find by script, and tests no longer start Steam.
risk: low for warnings (they do not change behaviour); medium for the renderer (rendering would look different if it changed to Compatibility), so do not change it without a screenshot comparison.
behaviour: none for warnings; CHANGES if the renderer is switched (look and speed of the whole game)

### SERV-13 The repository is 2.9 GB because QA screenshots are tracked
type: practice      status: PROVEN
where: `production/qa/` (2020 tracked files, 2.8 GB on disk), `.git` (2.9 GB, pack 2.92 GiB), root `.gitignore`
problem: `.gitignore` ignores `legion/production/` but not the root `production/qa/evidence/`, which holds the screenshots the coding standard requires to be retained. Each feedback batch adds hundreds of full-resolution PNGs, so every clone and every checkout pays for all of them. Only 7488 files are tracked in the whole repo, and 2572 of those are images.
change: Keep the evidence rule but store old batches compressed (zip or downscaled webp), or put `production/qa/evidence` under Git LFS, or archive evidence older than the current milestone to a tag or separate repo. Add a size line to the release checklist.
gain: Clone size and `git status` time drop by an order of magnitude without losing proof for open stories.
risk: low as a policy; rewriting history is high risk and should not be done as part of this refactor (do not rewrite history).
behaviour: none

### SERV-14 Card art is 57 percent of the game (227 MB of 398 MB)
type: practice      status: PROVEN (sizes), SUSPECTED (visible quality effect)
where: `assets/art/cards/*.webp` (239 files, each 1000x1500) and their `.import` (`compress/mode=2`, mipmaps on, no size limit); `assets/art/tables`, `menu_background.jpg` (4096x4096, 3 MB source, about 19 MB ctex)
problem: Each card is shipped as a 1000x1500 VRAM-compressed texture with mipmaps (about 1 MB each). The inspect view and art viewer show the full art, so any reduction is visible there. `menu_background.jpg` is 4096x4096.
change: Measure at the largest size the UI draws a card; if inspect never exceeds about 750 px wide, set a `size_limit` or ship 750x1125. Candidates for `menu_background` and tables: lossless-to-lossy mode or fewer pixels.
gain: Possibly 40 to 100 MB less download and VRAM; faster first load of the collection screen.
risk: medium (look). No automated test for this.
behaviour: CHANGES (card art is slightly less sharp in the inspect view if reduced)

### SERV-15 StatsObserver: two roles in one class, static instances that outlive sessions, unvalidated remote views
type: structure      status: PROVEN (structure); SUSPECTED (leak between sessions)
where: `src/stats/stats_observer.gd` (`current`, `client` statics, `client_*` fields, `_on_view`), `src/telemetry/telemetry_collector.gd` (`on_client_view`)
problem: One class is the host-side observer and also the network-client observer, which is why it carries `client_*` fields and two statics (`current`, `client`) that stay set after a session ends unless every exit path clears them. A client feeds `CardCollection.record_win` and the stats from views sent by the host, with arbitrary card ids and game keys; a hostile host could only inflate the player's own local collection, so impact is local. The deck-from-view parsing is duplicated between `on_client_view` and `StatsObserver._on_view`, and `_on_view` has a convoluted early-return structure.
change: Split into `HostStatsObserver` and `ClientStatsObserver` sharing one `ViewDeckParser`; own the instances in the session (not statics) and free them on leave; validate ids with `CardDB.has` before recording.
gain: No state carried between sessions, simpler flow, and the self-cheat path is closed.
risk: medium; `tests/unit/stats/stats_observer*` and `tests/integration/net/*`.
behaviour: none

### SERV-16 Python tools: hard-coded Godot paths, a retired generator and stale docs
type: practice      status: PROVEN
where: `tools/run_tests_parallel.py`, `tools/export_all.py:63` (`DEFAULT_GODOT` is a Windows Downloads path), `tools/godot_bg.sh`, `tools/card_test_manifest.py` (`GODOT` is the project dir), `tools/gen_sfx.py` (1277 lines, "RETIRED (L1)", refuses to write), `legion/tools/campaign_decks.py`, `tools/tests/test_import_2026_12_10b.py`, `design/art/art-bible.md:165`, `design/design-review-2026-10-20.md`
problem: The Godot binary is configured separately in three tools (macOS app path, a Windows path, and a macOS path in the shell script), so a Godot upgrade needs three edits. `card_test_manifest.py` calls the project dir `GODOT`. `gen_sfx.py` is kept "as a record" but the art bible and a design review still describe it as the current pipeline. `legion/tools/campaign_decks.py` is the only tracked file in a second `tools` folder. A test named by date may be obsolete. The art-generator scripts depend on images in `~/Pictures/legion/...` that are not in the repo, so they cannot be re-run by anyone else (that is a documented choice but should be said in `tools/README`). `tools/card-art-studio` is 3.0 GB locally.
change: One `tools/godot_path.py` (read `GODOT` env, then a per-OS default) used by all tools; move `campaign_decks.py` into `tools/`; delete `gen_sfx.py` (history keeps it) and fix the two docs; rename the date-named test after checking what it covers.
gain: A Godot upgrade is one edit, and the docs stop pointing at a dead tool.
risk: low.
behaviour: none

### SERV-17 Test detection by command-line sniffing is copied into six product files
type: duplication      status: PROVEN
where: `src/stats/player_stats.gd:56-59`, `src/stats/run_history.gd:76-79`, `src/core/deck_store.gd:45-48`, `src/core/series_store.gd:25-28`, `src/core/card_collection.gd`, `src/telemetry/telemetry_config.gd:105-108`, `src/ui/audio/sfx.gd:681`, `src/ui/main.gd:78,88`
problem: Each file decides for itself whether it runs under a test or a screenshot driver by looking for `-s`, `--script`, `GdUnitCmdTool`, "shots" or "driver" in the arguments, and then picks a test path. The rules differ slightly between copies, so one class can think it is in a test while another thinks it is a real run. A real player who starts the exe with an argument containing "shots" would write into the test files.
change: One `RunContext` (static, read once) exposing `is_test()` and `is_capture()`; users call it. Better, let tests inject the path (the stores already have `PATH`) and remove the sniffing.
gain: One definition of "test run", a smaller risk of real saves being redirected, and about 60 lines gone.
risk: medium; every test that relies on the redirection must still get it, so run the full suite.
behaviour: none

### SERV-18 TutorialOverlay reaches into the game screen's internals and runs work every frame
type: structure      status: SUSPECTED (frame cost not measured)
where: `src/tutorial/tutorial_overlay.gd` (988 lines; `_process`, `_build_panel` 117 lines, `_show_complete` 126 lines, `avoid_rects`), `src/tutorial/tutorial_host.gd`
problem: The overlay accesses about 50 fields of `GameScreen` (`gs.action_row.stack`, `gs.prompt.tray`, `gs.sidebar.pips`, `gs.hand.items`, `gs.board.*`, `gs.selected_uid`, ...), so renaming any of them breaks the tutorial without a compile error. `_process` runs every frame and calls `_place_panel` and `target_rects`; `avoid_rects` does a `find_children` over the sidebar every 6 frames. `TutorialHost.broadcast` and `_run_opponent_now` duplicate the view-build plus restrict loop.
change: Give `GameScreen` one method, `target_rect(name)`, and make the overlay ask for rects by name; recompute positions on layout or turn change signals rather than every frame; factor the duplicated host loop.
gain: UI changes no longer break the tutorial silently and the tutorial stops costing frame time when nothing moved.
risk: medium; `tests/unit/tutorial/*` and the tutorial integration tests; verify with screenshots.
behaviour: none

---

## Looked at and fine

- `NetChat` (sanitising, rate limit), `CursorTrack`, `NetSeat`, `SeatClient`: small and clean. `_s2c_cursor` does not validate the host's vector, which is acceptable under the documented trust model (the host is trusted, clients are not).
- `sanitize_command` is type-strict; the host-authority model is documented and tested.
- Telemetry: the outbox eviction and quarantine design, the auth refresh flow, the Firebase web API key in `telemetry_config.json` (public by design and documented), the Firestore rules (228 lines) and their emulator tests.
- The CRDT-style merge for statistics and history.
- Tutorial lesson data, `TutorialScript`, `TutorialSetup`: pure data and functions, no problems.
- Assets: all 134 sfx are referenced by name; the 21 cursor names times 9 sizes are all used; card part names built by `Gilt.part_for`, upgrade stamps, brand key templates and `card_fx/wreath_%s` are all reached; every card id has a webp and every webp has a card.
- `addons/legion_export` (`dev_copy_export.gd`, `plugin.gd`): clean, documented, excluded from the export.
- `main.tscn`: one Control with `src/ui/main.gd`, as intended.
- Export settings otherwise: `script_export_mode=2` (compressed bytecode) and `export_filter="all_resources"` are consistent with the data-driven `data/*.json` include.
- `tools/bump_version.py` correctly updates the project, macOS preset and the identity test (it only misses the telemetry label, see SERV-02).
