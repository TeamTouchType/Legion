# Regression review, core half

Old = HEAD (0.8.26). New = refs/checkpoints/20-screens, with the 20 -> 25-warnings-locked diff read for my half.
Scope: src/core, net, stats, telemetry, tutorial logic, ai, main.gd + campaign_flow + lobby_flow, data, project.godot, export_presets.cfg, tools/export_all.py.

## Findings (most serious first)

### 1. reward_heal in a non-campaign series raises a script error (PROVEN)
- Old: accepted harmlessly (`campaign.get("max_hp", 60)`): sets campaign_hp 30, charges points, returns "".
- New: `legion/src/core/series_rewards.gd:250` `int(s.campaign["max_hp"])` on `{}` -> "Invalid access to property or key 'max_hp'"; call returns null, campaign_hp stays 0.
- Trigger: only a modified client (UI offers heal in campaign rooms only); reaches a LAN/Steam host through `_c2s_command`. Found by a differential command fuzz (old and new, 120 seeds, identical otherwise).
- Severity: low to medium (new engine error class reachable from the network).
- Fix: `s.campaign.get("max_hp", 60)` or `if not s.is_campaign(): return "Choose a reward."`.

### 2. Steam failure now moves a hosting session to LAN even when LAN is not open (SUSPECTED)
- Old: a failed Steam lobby/socket left transport "steam". New: `net_session.gd:741-744` `_on_steam_failed` sets `transport = LanTransport.KIND` and broadcasts when host. With LAN off the lobby state then has steam=false, lan=false (Invite disabled, "open" false).
- Trigger: Steam up, lobby creation fails (result != 1), LAN switch off.
- Severity: low. Fix: only switch when `lan_session != ""`.

### 3. A failed Steam join now also goes to session_status and the log (SUSPECTED, cosmetic)
- Old: "Could not join the lobby..." only `local_seat.status_changed`. New: `steam_transport.gd:123,130` -> `_on_steam_failed` -> `_status(text, true)` -> log + session_status + status_changed. Only dev drivers listen to session_status, so no visible change in the game.
- Severity: negligible.

### 4. Guest seat names are cleaned differently (SUSPECTED)
- Old: `player_name.substr(0, 24)`. New `net_session.gd` `_c2s_hello` uses `NetChat.seat_name`: control and zero-width characters become spaces, ends trimmed, empty -> "Player".
- Visible only for odd names (leading spaces, an empty name now "Player"). Check it is listed in MASTER-LIST. Severity: low.

### 5. Client command counter saved less often (design change, low)
- Old saved `seq` to legion_sessions.cfg on every send; new only on welcome and `close()` (`net_session.gd` `_save_seq`, `close`). After a crash the file lags; the host's welcome corrects it (`_seq = max`). No loss found; only risk is a host that restarted and a client whose file lags (both start low, accepted).

### 6. Telemetry build label changes (probably intended, SERV-02)
- Old stamped "0.9.1" (stale key in telemetry_config.json); new `SteamBridge.build_version()` (project version). Server-side filters keyed on "0.9.1" would see a new value.

### 7. Negligible
- `BotBrain.simple_answers` with an empty option list picks index 0 (old: empty list). `DeckStore.rename_deck` bumps `revision` once, old twice. `DeckStore._write` sets a non-array decks file aside as `.corrupt` before overwriting (old overwrote). Removed test hooks `simulate_drop`, `send_raw`, `raw_received`, `created_of`, `unassigned_notes`: no non-test caller.

## Checked and equal
- All 239 card definitions and scripts (old vs new dump): equal except flag additions on 147, 189, 221 and op rename set_type_to -> set_type on 220; consistent with code.
- Ops removed from the engine (log, near_self, no_loyalty, set_base, swap_unit, turn_effect, wukong_swap), removed selector/condition keys and flags: none used by any card or data. New default arms in `_matches`/`eval_cond` push_error: no card uses an unhandled key.
- Series/campaign/draft/reward/combat commands: 120-seed differential fuzz, identical views and save hashes (after finding 1).
- main.gd, campaign_flow.gd, lobby_flow.gd: read; differences are the intended ones (go_next, gems banked at run end, --host/--join ungated).
- NetSession RPC signatures and node name equal. Spectator/log-delta/lobby-state logic compared line by line: equal (LobbyState defaults match old dict defaults, steam default true as the old consumer's default).
- bot_config.json constants vs old constants: equal; removed ones were dead.
- AtomicFile, GemBank, UserSettings, RunMode, SeriesStore, DeckStore, TutorialProgress, telemetry outbox/auth/config, upgrade play-key order: read, equal.
- Export: no non-dev source names src/dev or tests; dev hooks guarded by ResourceLoader.exists; deleted art/fonts/icons have no remaining reference in src/data (fonts are body_*.tres on EB Garamond).

## Added after the first write

### 8. Going back to 0.8.26 after the new version (no breaking change found)
- Series saves: the fuzz compared `to_save()` hashes old vs new at every checkpoint: identical content. decks.json, legion_sessions.cfg, telemetry credential/outbox files keep their keys and names. New extra data 0.8.26 ignores: `paid_runs` in the [progress] section of ui_settings.cfg, `.bak`/`.tmp`/`.corrupt` side files (0.8.26 lists only `*.json`).
- One real risk, SUSPECTED, low: the new campaign gem payout records the payment in GemBank first and marks the run save afterwards (`campaign_run.gd`, comment: "a crash between the two changes nothing (load_saved reads GemBank's record)"). 0.8.26 does not read GemBank's record, so a run left unmarked by a crash and then opened in 0.8.26 would pay its gems again. Needs a crash in that window plus a downgrade.

### 9. Exported build (no break found)
- No non-dev source, scene, data file or project setting names `src/dev`, `tests`, `private` or `addons/godotsteam/editor`; the one reference (`main.gd` DEV_HOOKS) is guarded by `ResourceLoader.exists`. No dev `class_name` is used outside src/dev. No remaining reference to the deleted tables, map background, Alegreya Bold/Italic files or icons (RichText fonts are the `body_*.tres` EB Garamond variations).
- macOS preset: `application/icon` still points at `assets/icon/legion_icon_macos_1024.png`, which the new exclude_filter removes from the pack. The exporter reads the icon from the project folder, not from the pack, so this should be fine, but I did not run an export to prove it. Worth one real macOS export.
- I did not export a build.

### 10. Cross-version play over ENet/LAN (PROVEN fine)
- Two headless processes over 127.0.0.1: new host (25-warnings-locked) with an 0.8.26 guest, and 0.8.26 host with a new guest. Both: join, starter pick, game, guest connection dropped and reconnected (host shows paused, then resumed), concede, series over. Identical view signatures both ways, no script errors. RPC set and node name are equal.
- Not exercised: lobby-hold mode (my harness never got a hello through in either version, so no comparison), Steam transport (no second account), spectators across versions.

### 11. 20 -> 25-warnings-locked in my half
- Read in full. Integer divisions became `int(x / 2.0)` style, parameters and locals renamed, `_op` parameters underscored, unused signal `NetTransport.progress` and unused locals removed, two `await timer` calls became `timer.timeout.connect(...)`, `@warning_ignore` added, three more warnings enabled in project.godot. Truncation of the changed divisions is identical for the value ranges used (non-negative, below 2^40). No behaviour change found.

## Ledger
- Compared fully: src/core (all 164 changed functions, 239 card definitions and scripts), main.gd, campaign_flow.gd, lobby_flow.gd, net_session.gd, net_spectators.gd, lobby_state.gd, net_chat.gd, steam_bridge.gd, deck_store.gd, series_store.gd, tutorial_progress.gd, telemetry config/auth/outbox, GemBank/UserSettings/AtomicFile/RunMode, project.godot, export_presets.cfg, the 20 -> 25 diff.
- Compared by running: Series commands and saves (120-seed differential fuzz); ENet host/guest across versions including drop and rejoin.
- Compared partly: bot (constants all equal, behaviour only through the fingerprint), cloud_profile, account_store, account_doc_sync, history_sync, stats_sync, player_stats, run_history, stats_text, history_text (read for data keys, divisions and paths, not every branch; no stats differential was run), telemetry uploader/collector, tutorial overlay/menu/targets (logic only).
- Not compared: card-focused random games for cards 14, 197, 203 and the rarely reached ops (the run was too slow and was stopped without a result; I read the changed functions side by side instead and compared the card table); Steam transport; spectators across versions; lobby-hold leave; a real export.
