class_name Telemetry
extends Node
## Background gameplay statistics service (docs/telemetry/README.md). Started once by the main
## scene (Telemetry.boot); absent in GdUnit runs and every other process that does not boot it,
## where all static entry points are silent no-ops. Nothing here ever shows UI, raises an error to
## the player or waits on the network: records go to a durable outbox and a background uploader
## sends them when it can.
##
## Player control: Settings > "Share anonymous gameplay statistics" (on by default, stored in
## user://ui_settings.cfg [privacy] share_gameplay_stats). Off: nothing new is collected, the
## uploader stops and the local queue of not-yet-sent records is deleted. Records already sent
## stay in the database until the owner deletes them (firebase/tools: delete-uid).

## Storage roots (automated runs: TEST_DIR and the settings' test file); tests may point them at a scratch folder.
static var DIR := RunMode.user_path(PLAYER_DIR, TEST_DIR)
static var SETTINGS_PATH := UserSettings.PATH
const PLAYER_DIR := "user://telemetry"
const TEST_DIR := "user://test_telemetry_run"
const PRIVACY_NOTE := "Sends anonymous match statistics (draft picks, decks, cards played, game times and results) to help balance Legion, and keeps your own statistics and game history with a one-way code made from your Steam account so they follow you to other computers. It also backs up the name, icon and decks you save. No Steam name, chat or Steam profile details are sent. Turning this off stops collection and syncing and deletes statistics not yet sent."

## The running service, or null.
static var instance: Telemetry = null
static var _share_loaded := false
static var _share := true
static var _share_path := ""
## The Steam ID used for the statistics key (0 without Steam). Tests inject their own.
static var steam_id_provider: Callable = func() -> int: return SteamBridge.my_id() if SteamBridge.available() else 0

var config: TelemetryConfig
var outbox: TelemetryOutbox
var auth: TelemetryAuth
var uploader: TelemetryUploader
var collector: TelemetryCollector
## Cloud copy of the player's own statistics (null without Steam or when inactive).
var stats_sync: StatsSync
## Cloud copy of the player's game history (null without Steam or when inactive; HistorySync).
var history_sync: HistorySync
## Cloud copy of the player's profile and decks (null when inactive, sharing is off, or in automated runs).
var cloud_profile: CloudProfile
var http: TelemetryHttp
var _transport
var content_hash: String = ""
var session_id: String = ""
var install_pid: String = ""
var steam_hash: String = ""
var _seq: int = 0
var _tick_accum := 0.0
## Bounded developer diagnostics (never shown to players; printed only by the dev tool).
var diagnostics: Array = []

## The cloud copy restored a missing local profile and/or decks (["profile"], ["decks"]): screens showing
## them may refresh.
signal cloud_profile_restored(parts: Array)


# ------------------------------------------------------------------ static entry points

## Starts the service under `parent` (once per process). Safe to call when telemetry is off.
static func boot(parent: Node, cfg: TelemetryConfig = null, transport = null) -> Telemetry:
	if instance != null and is_instance_valid(instance):
		return instance
	var t := Telemetry.new()
	t.name = "Telemetry"
	t.setup(cfg if cfg != null else TelemetryConfig.resolve(), transport)
	parent.add_child(t)
	instance = t
	return t


## Observe a Series run in this process (the campaign or a network host). A series against the bot is not
## observed (G1, owner 7 Dec 2026: bot games are sent nowhere); it ends the observation of an earlier
## series as any new series does.
static func attach_series(s: Series, mode: String, role: String) -> void:
	if not _live():
		return
	if not reported_mode(mode):
		instance.collector.detach()
		return
	instance.collector.attach(s, mode, role)


## True for the modes whose games are reported (G1: every mode but the bot's).
static func reported_mode(mode: String) -> bool:
	return mode != "bot"


## A network client received a view (corroborating report).
static func client_view(v: Dictionary, transport: String) -> void:
	if _live():
		instance.collector.on_client_view(v, transport)


## The network host paused (true) or resumed (false) the duel for a disconnect.
static func net_pause(on: bool) -> void:
	if _live():
		instance.collector.set_paused(on)


static func _live() -> bool:
	return instance != null and is_instance_valid(instance) and instance.collecting()


## The player's choice (default on).
static func share_enabled() -> bool:
	if not _share_loaded or _share_path != SETTINGS_PATH:
		_share_path = SETTINGS_PATH
		_share_loaded = true
		_share = bool(UserSettings.value("privacy", "share_gameplay_stats", true, SETTINGS_PATH))
	return _share


## Sets and saves the player's choice; off deletes the unsent local queue.
static func set_share_enabled(on: bool) -> void:
	share_enabled()
	_share = on
	UserSettings.store("privacy", {"share_gameplay_stats": on}, SETTINGS_PATH)
	if instance != null and is_instance_valid(instance):
		instance._apply_share()


# ------------------------------------------------------------------ service

## Wires the service. `transport`: a TelemetryHttp-compatible object (tests inject a fake).
func setup(cfg: TelemetryConfig, transport = null) -> void:
	config = cfg
	process_mode = Node.PROCESS_MODE_ALWAYS
	content_hash = FileAccess.get_sha256("res://data/cards.json")
	_load_state()
	session_id = Series.new_telemetry_id()
	steam_hash = _steam_hash()
	outbox = TelemetryOutbox.new(_root_dir().path_join("outbox"), int(config.outbox["max_items"]), int(config.outbox["max_bytes"]), int(config.outbox["quarantine_max"]))
	if transport == null:
		http = TelemetryHttp.new()
		add_child(http)
		transport = http
	_transport = transport
	auth = TelemetryAuth.new(transport, config.signup_url(), config.refresh_url(), config.credential_path(DIR))
	auth.timeout_s = float(config.upload["http_timeout_s"])
	uploader = TelemetryUploader.new(outbox, auth, transport, config.firestore_base())
	_tune(uploader)
	uploader.idle_poll_s = float(config.upload["idle_poll_s"])
	collector = TelemetryCollector.new()
	collector.emit_item = _emit_item
	collector.max_events = int(config.collect["max_events_per_game"])
	collector.profile_pid = install_pid
	collector.steam_hash = steam_hash
	if not config.active():
		_diag("inactive: target=%s enabled=%s %s" % [config.target, config.enabled, config.off_reason])
		StatsSync.set_status("local", "")
		return
	outbox.load_all()
	_recover_open_items()
	_apply_share()
	if collecting():
		_emit_item("session", "session_" + session_id, "ready", "none", {"kind": "session",
			"ids": {"session_id": session_id}, "session": {"session_id": session_id, "started_at": _now(),
				"participant_id": install_pid, "steam_hash": steam_hash, "steam_link": "unverified" if steam_hash != "" else "none",
				"platform": OS.get_name(), "end_tracked": false}})
		if not _profile_sent():
			_emit_item("profile", "profile_" + install_pid, "ready", "none", {"kind": "profile",
				"ids": {"participant_id": install_pid}, "profile": {"participant_id": install_pid, "created_at": _now(),
					"steam_hash": steam_hash, "steam_link": "unverified" if steam_hash != "" else "none"}})
			_mark_profile_sent()
	_maybe_start_sync()
	_maybe_start_history_sync()
	_maybe_start_cloud_profile()


## Where this target's outbox and link file live (emulator and test data never mix with the live ones).
func _root_dir() -> String:
	return DIR if config.target == "live" else DIR.path_join(config.target)


## Gives a cloud client the configured waits.
func _tune(client: CloudClient) -> void:
	client.timeout_s = float(config.upload["http_timeout_s"])
	client.backoff_base_s = float(config.upload["backoff_base_s"])
	client.backoff_cap_s = float(config.upload["backoff_cap_s"])
	client.rng.randomize()


## True when a cloud copy with `settings` (a TelemetryConfig section) may start.
func _may_start(settings: Dictionary) -> bool:
	return config != null and config.active() and bool(settings.get("enabled", true))


static func _debounce_ms(settings: Dictionary, seconds: float) -> int:
	return int(float(settings.get("debounce_s", seconds)) * 1000.0)


## The Steam account's hash, asked again while there is none: Steam may come up after the game. "" without Steam.
func _known_steam_hash() -> String:
	if steam_hash == "":
		steam_hash = _steam_hash()
		collector.steam_hash = steam_hash
	return steam_hash


## Starts the cloud copy of the player's profile and decks (docs/cloud-profiles.md). Never in an automated run, whose deck
## and settings files are the test ones.
func _maybe_start_cloud_profile() -> void:
	if cloud_profile != null or not _may_start(config.cloud_profile):
		return
	if DeckStore.PATH == DeckStore.TEST_PATH or not share_enabled():
		return
	var cp := CloudProfile.new(_transport, auth, config.firestore_base(), config.profile_collection(),
		config.environment, config.build_label())
	_tune(cp)
	cp.debounce_ms = _debounce_ms(config.cloud_profile, 5)
	cp.steam_hash_provider = func() -> String: return steam_hash
	cp.restored_cb = func(parts: Array) -> void: cloud_profile_restored.emit(parts)
	cp.diag = _diag
	cloud_profile = cp


## Starts the cloud copy of the statistics. Without Steam or with sharing off they stay on this computer, and an automated
## run's test file never reaches anyone's copy.
func _maybe_start_sync() -> void:
	if stats_sync != null or not _may_start(config.stats_sync):
		return
	if PlayerStats.PATH == PlayerStats.TEST_PATH:
		StatsSync.set_status("local", "automated run")
		return
	if not share_enabled():
		StatsSync.set_status("local", "statistics sharing is off")
		return
	if _known_steam_hash() == "":
		StatsSync.set_status("local", "Steam is not running")
		return
	stats_sync = StatsSync.new(_transport, auth, config.firestore_base(), steam_hash, _root_dir().path_join("stats_sync.cfg"))
	_tune(stats_sync)
	stats_sync.debounce_ms = _debounce_ms(config.stats_sync, 4)


## Starts the cloud copy of the game history, under the same conditions and with the same link file.
func _maybe_start_history_sync() -> void:
	if history_sync != null or not _may_start(config.history_sync):
		return
	if RunHistory.PATH == RunHistory.TEST_PATH or not share_enabled() or _known_steam_hash() == "":
		return
	history_sync = HistorySync.new(_transport, auth, config.firestore_base(), steam_hash, _root_dir().path_join("stats_sync.cfg"))
	_tune(history_sync)
	history_sync.debounce_ms = _debounce_ms(config.history_sync, 4)


## The History page opened: fetch the cloud copy of the history again if it is a minute old.
static func refresh_history() -> void:
	if instance != null and is_instance_valid(instance) and instance.history_sync != null:
		instance.history_sync.refresh()


## The Statistics dialog opened: fetch the cloud copy again if it is a minute old.
static func refresh_stats() -> void:
	if instance != null and is_instance_valid(instance) and instance.stats_sync != null:
		instance.stats_sync.refresh()


## True when records are collected now (configured, not killed, and the player agrees).
func collecting() -> bool:
	return config != null and config.active() and share_enabled()


func _process(delta: float) -> void:
	if uploader == null:
		return
	_tick_accum += delta
	if _tick_accum >= 1.0:
		_tick_accum = 0.0
		uploader.tick()
		if cloud_profile != null:
			cloud_profile.tick()
		if stats_sync != null:
			stats_sync.tick()
		elif collecting() and steam_hash == "":
			_maybe_start_sync()           # Steam came up after start-up
		if history_sync != null:
			history_sync.tick()
		elif collecting():
			_maybe_start_history_sync()   # Steam came up after start-up


func _apply_share() -> void:
	var on := collecting()
	if uploader != null:
		uploader.enabled = on
	if stats_sync != null:
		stats_sync.enabled = on
		if on:
			stats_sync.reset()
	if history_sync != null:
		history_sync.enabled = on
		if on:
			history_sync.reset()
	elif on and outbox != null:
		_maybe_start_history_sync()
	if cloud_profile != null:
		cloud_profile.enabled = on
		if on:
			cloud_profile.reset()
	elif on and outbox != null:
		_maybe_start_cloud_profile()
	if not on and config != null and config.active():
		StatsSync.set_status("local", "statistics sharing is off")
	elif on and stats_sync == null and outbox != null:
		_maybe_start_sync()
	if not share_enabled() and outbox != null:
		if collector != null and collector.series != null:
			collector.series.observer = null
			collector.series = null
		outbox.clear_all()


func _now() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


## Collector sink: stamps the header and writes the record to the outbox (open records are
## rewritten in place and keep their first created_at and seq).
func _emit_item(kind: String, doc_id: String, state: String, mode: String, body: Dictionary) -> void:
	if not collecting():
		return
	var prev := outbox.get_item(doc_id)
	if not prev.is_empty() and prev.get("state", "") == "ready":
		return                            # already final: duplicate completion signal
	var created: int = int(prev["fields"]["created_at"]) if not prev.is_empty() else _now()
	var seq: int = int(prev["fields"]["seq"]) if not prev.is_empty() else _next_seq()
	# An open record keeps the environment it was first queued under (owner answers section 7).
	var env: String = String(prev["fields"].get("env", config.environment)) if not prev.is_empty() else config.environment
	var meta := {"schema_version": TelemetryConfig.SCHEMA_VERSION, "env": env, "build": config.build_label(),
		"content_hash": content_hash, "session_id": session_id, "created_at": created, "seq": seq, "updated_at": _now()}
	var b := body.duplicate()
	b["meta"] = meta
	var text := JSON.stringify(b)
	if text.length() > CloudClient.MAX_BODY and b.has("events"):
		var n: int = (b["events"] as Array).size()
		b["events"] = []
		b["completeness"]["events"] = false
		b["completeness"]["events_dropped"] = n
		text = JSON.stringify(b)
	if text.length() > CloudClient.MAX_BODY:
		_diag("record %s too large (%d)" % [doc_id, text.length()])
		return
	outbox.put({"id": doc_id, "kind": kind, "state": state, "created_at": created, "updated_at": _now(),
		"fields": {"schema_version": TelemetryConfig.SCHEMA_VERSION, "kind": kind, "env": env,
			"build": config.build_label(), "content_hash": content_hash, "mode": mode, "created_at": created, "seq": seq},
		"body": text})
	if state == "ready":
		uploader.poke()


## Open records from an earlier process older than abandon_after_hours become abandoned reports.
func _recover_open_items() -> void:
	var limit := _now() - int(float(config.outbox["abandon_after_hours"]) * 3600000.0)
	for id in outbox.items.keys():
		var it: Dictionary = outbox.items[id]
		if it.get("state", "") != "open" or int(it.get("updated_at", 0)) > limit:
			continue
		var body = JSON.parse_string(String(it.get("body", "")))
		if body is Dictionary:
			it["body"] = JSON.stringify(TelemetryCollector.abandon_body(String(it["kind"]), body))
		it["state"] = "ready"
		outbox.put(it)


func _state_path() -> String:
	return DIR.path_join("state.cfg")


func _next_seq() -> int:
	_seq += 1
	_store_state({"seq": _seq, "install_pid": install_pid})
	return _seq


func _store_state(values: Dictionary) -> void:
	AtomicFile.update_config(_state_path(), "state", values)


func _load_state() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var cf := AtomicFile.read_config(_state_path())
	_seq = int(cf.get_value("state", "seq", 0))
	install_pid = String(cf.get_value("state", "install_pid", ""))
	if install_pid == "":
		install_pid = "pp_" + Series.new_telemetry_id()
		_store_state({"install_pid": install_pid, "seq": _seq})


func _profile_sent() -> bool:
	return bool(AtomicFile.read_config(_state_path()).get_value("state", "profile_queued_" + config.target, false))


func _mark_profile_sent() -> void:
	_store_state({"profile_queued_" + config.target: true})


## Salted one-way HMAC-SHA256 of the Steam ID (first 32 hex chars), "" without Steam. Pseudonymous
## grouping only: it is NOT verified (a client could send any value) and, because SteamIDs are
## enumerable, it is reversible by anyone holding both the salt and the data.
func _steam_hash() -> String:
	if config.steam_hash_salt == "":
		return ""
	var id: int = int(steam_id_provider.call())
	if id == 0:
		return ""
	return hash_steam_id(id, config.steam_hash_salt)


static func hash_steam_id(steam_id: int, salt: String) -> String:
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, salt.to_utf8_buffer())
	ctx.update(("steam:%d" % steam_id).to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 32)


func _diag(text: String) -> void:
	diagnostics.append("%d %s" % [_now(), TelemetryOutbox.redact(text)])
	if diagnostics.size() > 50:
		diagnostics.pop_front()
