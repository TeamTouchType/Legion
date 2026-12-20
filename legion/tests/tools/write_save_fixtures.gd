extends SceneTree
## Writes one real file of every kind the game keeps for the player, through the game's own classes and to the paths a
## player's game uses, then copies them to a fixture folder. tests/unit/series/save_compat_test.gd loads the fixtures of
## each released version with today's code: a save key renamed on both sides passes every other test and loses the
## player's data.
##
## Run it on a copy of the released version, never on the working tree (the fixtures must come from the old code), with
## HOME set to an empty folder; it refuses to run when the user folder is outside --home or already holds files:
##   HOME=<empty dir> godot --headless --path <copy of the release> -s res://tests/tools/write_save_fixtures.gd -- \
##       --home=<the same dir> --out=<repo>/legion/tests/fixtures/saves/<version>
## Every name, id and token in the files is invented here.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")
const YOU := "Rowan"
const THEM := "Juniper"
const ACCOUNT := "5f1c0e2ab39d4c7786aa10b2c3d4e5f6"
const DEVICE := "a1b2c3d4e5f60718"
const SEATS := [76561190000000011, 76561190000000022]
const SERIES_TOKEN := "00112233445566778899aabbccddeeff"
const LOBBY := 109775240000000033

var out_dir := ""
var home := ""
var failed := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--home="):
			home = arg.trim_prefix("--home=")
	_run.call_deferred()


func _run() -> void:
	var user := OS.get_user_data_dir()
	if home == "" or out_dir == "" or not user.begins_with(home) or FileAccess.file_exists("user://decks.json") \
			or FileAccess.file_exists("user://ui_settings.cfg"):
		print("REFUSED: needs --out, --home and a user folder inside it without saves (it is %s)" % user)
		quit(2)
		return
	_use_player_paths()
	CardDB.ensure_loaded()
	BotBudget.no_time_cap()
	_settings()
	_collection()
	_decks()
	_series()
	_campaign()
	_stats()
	_history()
	_sessions()
	_telemetry()
	for f in ["decks.json", "card_collection.json", "player_stats.json", "run_history.json", "ui_settings.cfg",
			"legion_sessions.cfg", "telemetry/state.cfg",
			"telemetry/credential.cfg", "telemetry/stats_sync.cfg"]:
		_keep("user://" + f, f)
	_keep(Sfx.settings_path(), "audio_settings.cfg")
	_keep(Music.settings_path(), "music_settings.cfg")
	_keep("user://telemetry/outbox/game_fixture1.json", "telemetry/outbox/game_fixture1.json")
	print("FIXTURES %s" % ("FAILED" if failed else "DONE"))
	quit(1 if failed else 0)


## The files a player's game writes, not the test files a -s run uses.
func _use_player_paths() -> void:
	DeckStore.PATH = DeckStore.PLAYER_PATH
	UserSettings.PATH = UserSettings.PLAYER_PATH
	PlayerProgress.PATH = UserSettings.PATH
	DeckStore.PREFS_PATH = UserSettings.PATH
	SessionOptions.PREFS_PATH = UserSettings.PATH
	Telemetry.SETTINGS_PATH = UserSettings.PATH
	Telemetry.DIR = Telemetry.PLAYER_DIR
	NetSession.SESSION_FILE = "user://legion_sessions.cfg"
	CardCollection.PATH = CardCollection.PLAYER_PATH
	PlayerStats.PATH = PlayerStats.PLAYER_PATH
	RunHistory.PATH = RunHistory.PLAYER_PATH
	SeriesStore.DIR = SeriesStore.PLAYER_DIR
	PlayerProgress.persist = true
	TutorialProgress.enable_persistence()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		print("PROBLEM ", what)


func _keep(from: String, to: String) -> void:
	var dst := out_dir.path_join(to)
	DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
	_check(DirAccess.copy_absolute(ProjectSettings.globalize_path(from), dst) == OK, "copy %s" % from)


# ---------------------------------------------------------------- settings, profile, gems, progress

func _settings() -> void:
	UIStyle.load_settings()
	UIStyle.set_reduce_motion(true)
	UIStyle.set_fast_anim(true)
	UIStyle.set_window_mode("borderless")
	UIStyle.set_aa_level(2)
	CursorSkin.set_enabled(false)
	DuelControls.store_prompts(DuelControls.PREF_KEY, EffectEngine.TRAP_PROMPT_ALWAYS)
	SideTabs.store_chosen(SideTabs.LOG)
	_check(KeyBinds.bind(KeyBinds.CANCEL, 1, KEY_Q) == KeyBinds.OK, "bind cancel")
	_check(KeyBinds.bind(KeyBinds.ACCEPT, 1, KEY_F) == KeyBinds.OK, "bind accept")
	_check(Customisation.set_table("storm") and Customisation.set_card_back("tide"), "customise")
	var options := SessionOptions.new()
	options.set_choose_bot_deck(true)
	DeckStore.set_sort_mode(DeckStore.SORT_NAME)
	Telemetry.set_share_enabled(false)
	Sfx.load_settings()
	Sfx.set_volume(0.35)
	Sfx.set_muted(true)
	Sfx.set_mute_when_unfocused(true)
	Music.load_settings()
	Music.set_volume(0.65)
	Music.set_muted(true)
	PlayerProgress.mark_played()
	for lesson in TutorialLessons.all():
		TutorialProgress.mark_done(String(lesson["id"]))
	_check(TutorialReward.grant() > 0, "tutorial reward")
	GemBank.add(9000)
	GemBank.add_once("g:fixture_series:0:1", 200)
	GemBank.add_once("g:fixture_series:0:2", 80)


# ---------------------------------------------------------------- collection, mastery, decks

func _collection() -> void:
	for id in [29, 29, 47, 82, 1]:
		_check(not CardCollection.buy_copy(id).is_empty(), "buy %d" % id)
	CardCollection.grant(29, "foil")
	CardCollection.grant(29, "holo")
	CardCollection.grant(47, "gilded")
	CardCollection.grant(170, "holo", "alt", "ultra")
	CardCollection.grant(170, "common", "alt", "rare")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	_check(not CardCollection.spin(144, rng).is_empty(), "spin")
	CardCollection.record_plays({29: 12, 47: 4, 170: 20, 82: 1})
	for i in 5:
		CardCollection.record_win([29, 170], "fixture_game_%d" % i)
	_check(CardCollection.set_border(29, "gold"), "border 29")
	_check(CardCollection.set_border(170, "elemental"), "border 170")
	if DevMode.enabled():
		CardCollection.grant(84)
		CardCollection.dev_reset(84)
	PlayerProfile.save(YOU, PlayerProfile.portrait_icon(47))


func _decks() -> void:
	DeckStore.save_deck("Tide & Thunder", _deck_cards(), "Two lines:\nkeep the Serpent back.", 1765000000123,
		{"29": ["holo", "foil", "common"], "170": ["alt_ultra"]})
	DeckStore.save_deck("Épreuve n°2", [1, 1, 1, 110, 110, 47, 82, 46], "", 1765000100456)
	DeckStore.save_deck("Plain", [1, 2, 3], "", 1765000200789)


func _deck_cards() -> Array:
	var d: Dictionary = Series.load_starters()[2]
	return [29, 29, 29, 47, 82, 82, 83] + d["main"] + [170] + d["extra"].filter(func(i): return i != 170)


# ---------------------------------------------------------------- series

## Plays the game of `s` with two bots up to turn `turns`, then seat `loser` concedes (unless it ended before).
func _play(s: Series, loser: int, turns: int = 6) -> void:
	var bots := [BotBrain.new(0, 11), BotBrain.new(1, 12)]
	for b in bots:
		b.deep = false
	var steps := 0
	while s.stage == Series.STAGE_GAME and s.game.turn <= turns and steps < 600:
		steps += 1
		var p: int = int(s.game.pending["player"]) if not s.game.pending.is_empty() else s.game.active
		var cmd: Dictionary = bots[p].decide(s.game)
		if cmd.is_empty() or s.submit(p, cmd) != "":
			break
	if s.stage == Series.STAGE_GAME:
		s.submit(loser, {"t": "concede"})


func _do(s: Series, p: int, cmd: Dictionary) -> void:
	var err := s.submit(p, cmd)
	_check(err == "", "%s: %s" % [cmd, err])


## Invented ids in place of the random ones.
func _name_ids(s: Series, id: String) -> void:
	s.save_id = id
	s.telemetry_ids["series"] = id.sha256_text().substr(0, 32)


func _store(s: Series, as_name: String) -> void:
	SeriesStore.save(s)
	_keep("%s/%s.json" % [SeriesStore.DIR, s.save_id], "series/%s.json" % as_name)


func _series() -> void:
	# Against the bot, with a custom deck wearing its cosmetics: in the rewards of game 1, an offer open.
	var s := Series.new()
	s.setup({"seed": 5101, "best_of": 5, "deck_mode": "starter", "names": [YOU, "Bot"], "mode": "bot", "bot_deck_pick": true})
	_name_ids(s, "1765000001_0001")
	var deck: Dictionary = DeckStore.list().filter(func(d): return d["name"] == "Tide & Thunder")[0]
	_do(s, 0, {"t": "custom_deck", "name": deck["name"], "cards": deck["cards"], "looks": CardCollection.deck_looks(deck)})
	_do(s, 1, {"t": "pick_starter", "index": 4})
	s.view_for(0)   # the board asks for the bot's table and back, which rolls and keeps them
	_play(s, 0)
	_do(s, 0, {"t": "reward_upgrade", "deck_index": 0})
	_do(s, 0, {"t": "reward_upgrade_pick", "index": 0})
	_do(s, 0, {"t": "reward_type", "category": "extra"})
	_do(s, 1, {"t": "reward_duplicate", "deck_index": 2})
	_store(s, "bot_rewards")
	# The same series at the choice of who goes first, already chosen.
	_do(s, 0, {"t": "reward_add", "index": 1})
	_do(s, 0, {"t": "reward_finish"})
	_do(s, 1, {"t": "reward_upgrade", "deck_index": 1})
	_do(s, 1, {"t": "reward_upgrade_pick", "index": 0})
	_check(s.stage == Series.STAGE_FIRST, "stage %s" % s.stage)
	_do(s, s.last_loser, {"t": "first_player", "who": 1})
	_store(s, "bot_first_player")
	# Online, after game 2 (one win each): both seats' platform ids, the guest's token, looks and cosmetics; an upgrade
	# offer open.
	var o := Series.new()
	o.setup({"seed": 5102, "best_of": 3, "deck_mode": "starter", "names": [YOU, THEM], "mode": "steam"})
	_name_ids(o, "1765000002_0002")
	o.seat_ids = SEATS.duplicate()
	o.client_token = SERIES_TOKEN
	o.set_seat_cosmetics(0, {"table": "storm", "back": "tide"})
	o.set_seat_cosmetics(1, {"table": "volcano", "back": "wyrm"})
	_do(o, 0, {"t": "custom_deck", "name": deck["name"], "cards": deck["cards"], "looks": CardCollection.deck_looks(deck)})
	_do(o, 1, {"t": "custom_deck", "name": "Juniper's deck", "cards": [1, 1, 110, 47, 46, 82, 170],
		"looks": {"47": {"v": ["holo"], "b": "silver"}}})
	_play(o, 1)
	for p in 2:
		_do(o, p, {"t": "reward_finish"})
	_do(o, o.last_loser, {"t": "first_player", "who": 0})
	for p in 2:
		_do(o, p, {"t": "start_duel"})
	_play(o, 1 - o.last_loser)
	_check(o.stage == Series.STAGE_REWARDS and o.game_no == 2, "online stage %s" % o.stage)
	_do(o, 1, {"t": "reward_upgrade", "deck_index": 3})
	_store(o, "online_rewards")
	# A drafted series.
	var d := Series.new()
	d.setup({"seed": 5103, "best_of": 3, "deck_mode": "draft", "names": [YOU, "Bot"], "mode": "bot"})
	_name_ids(d, "1765000003_0003")
	var bots := [BotBrain.new(0, 21), BotBrain.new(1, 22)]
	for i in 200:
		if d.stage != Series.STAGE_DECKS:
			break
		for p in 2:
			var cmd: Dictionary = bots[p].series_command(d)
			if not cmd.is_empty():
				_do(d, p, cmd)
	_play(d, 1)
	_do(d, 0, {"t": "reward_basic", "to_type": "Fire", "to_race": "Mage"})
	_store(d, "draft_rewards")


# ---------------------------------------------------------------- campaign

func _campaign() -> void:
	var run := CampaignRun.create("WREN2345")
	run.started_at = 1765000300
	run.save()
	_keep(CampaignRun.path(), "campaign/before_draft.json")
	var s := Series.new()
	s.setup(run.series_config("draft"))
	var bot := BotBrain.new(0, 31)
	for i in 200:
		if s.stage != Series.STAGE_DECKS:
			break
		_do(s, 0, bot.series_command(s))
	run.finish_series(s)
	_room(run, _toward_rest(run))
	run.bank_gems()
	run.save()
	_keep(CampaignRun.path(), "campaign/on_map.json")
	var rested := false
	for i in 14:
		var id := _toward_rest(run)
		var kind := String(run.room(id)["kind"])
		if rested and kind == "boss":
			break
		_room(run, id)
		if run.state != "map":
			break
		if kind == "rest" and not rested:
			rested = true
			run.play_secs = 4321
			run.save()
			_keep(CampaignRun.path(), "campaign/after_rest.json")
		elif rested and run.upgrades.filter(func(u): return not u.is_empty()).size() >= 2:
			break
	_check(rested and run.state == "map", "campaign run %s" % run.state)
	_check(run.upgrades.any(func(u): return not u.is_empty()), "no upgrade on the run")
	run.save()
	_keep(CampaignRun.path(), "campaign/with_upgrades.json")


## The reachable room that leads to a rest in the fewest steps (the first one when none does).
func _toward_rest(run: CampaignRun) -> int:
	var best := -1
	var best_d := 99
	for id in run.reachable():
		var d := 0
		var level: Array = [id]
		while not level.is_empty() and d < 99 and not level.any(func(r): return String(run.room(int(r))["kind"]) == "rest"):
			var next := []
			for r in level:
				for l in run.room(int(r))["links"]:
					if not (int(l) in next):
						next.append(int(l))
			level = next
			d += 1
		if level.is_empty():
			d = 90
		if d < best_d:
			best_d = d
			best = int(id)
	return best


## Plays room `id` to its end: a fight is won by the bot's concession after a few turns.
func _room(run: CampaignRun, id: int) -> void:
	_check(run.enter(id), "enter %d" % id)
	var kind := String(run.room(id)["kind"])
	if kind == "unknown":
		run.finish_unknown()
		return
	var s := Series.new()
	s.setup(run.series_config(kind, id))
	if s.stage == Series.STAGE_GAME:
		_play(s, 1, 3)
	if s.stage == Series.STAGE_REWARDS:
		if kind == "rest":
			for c in [{"t": "reward_upgrade", "deck_index": 0}, {"t": "reward_upgrade_pick", "index": 0},
					{"t": "reward_duplicate", "deck_index": 0}, {"t": "reward_heal"}]:
				s.submit(0, c)
		else:
			s.submit(0, {"t": "reward_claim", "index": 1})
		_do(s, 0, {"t": "reward_finish"})
	run.finish_series(s)


# ---------------------------------------------------------------- statistics and history

func _stats() -> void:
	PlayerStats.use_account(ACCOUNT)
	PlayerStats.record_duel({"mode": "steam", "won": true, "turns": 9, "ms": 612000, "tms": 301000, "tn": 5, "deck": "Tide & Thunder",
		"cards": {"29": 3, "47": 1}, "plays": {"29": 2, "47": 1}, "summons": 6, "spells": 3, "damage": 74, "best_hit": 26})
	PlayerStats.record_duel({"mode": "lan", "won": false, "turns": 14, "ms": 800000, "tms": 420000, "tn": 7, "deck": "Plain",
		"cards": {"1": 1}, "plays": {"1": 1}, "summons": 4, "spells": 0, "damage": 31, "best_hit": 12})
	PlayerStats.record_duel({"mode": "campaign", "won": true, "turns": 5, "ms": 200000, "tms": 100000, "tn": 3, "deck": "",
		"cards": {"82": 2}, "plays": {}, "summons": 2, "spells": 1, "damage": 60, "best_hit": 30})
	PlayerStats.record_series("steam", true, [2, 1])
	PlayerStats.record_series("lan", false, [0, 2])
	for id in [29, 29, 47]:
		PlayerStats.record_draft_pick(id)
	PlayerStats.record_draft_done()


func _history() -> void:
	RunHistory.use_account(ACCOUNT)
	var run := CampaignRun.load_saved()
	RunHistory.record_campaign(run, "abandoned")
	var lost := CampaignRun.from_save(JSON.parse_string(JSON.stringify(run.to_save())))
	lost.started_at = 1765000400
	lost.enter(int(lost.reachable()[0]))
	lost.state = "lost"
	lost.hp = 0
	RunHistory.record_campaign(lost)
	# An online series played to its end, its rewards and time noted on the way as the game screen's tracker does.
	var s := SeriesStore.load_series("1765000002_0002")
	RunHistory.note_events(s.save_id, 1, ["Drafted Chaos Witch", "Upgraded Chaos Witch: Vitality", "Removed Plain"])
	RunHistory.note_time(s.save_id, 900)
	_do(s, 1, {"t": "reward_upgrade_pick", "index": 0})
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	_do(s, s.last_loser, {"t": "first_player", "who": 0})
	for p in 2:
		_do(s, p, {"t": "start_duel"})
	_play(s, 1)
	_check(RunHistory.record_series(s.view_for(0), 600), "series record")
	# A saved series still open.
	RunHistory.note_events("1765000003_0003", 1, ["Changed 3 basic units to Basic Mage (Fire)"])
	RunHistory.note_time("1765000003_0003", 77)


# ---------------------------------------------------------------- sessions and telemetry

## The tokens a guest keeps to take its seat back: one LAN identity, one per Steam lobby. By name: the network session's
## own members, reached only here.
func _sessions() -> void:
	var net: Object = load("res://src/net/net_session.gd").new()
	for e in [["enet", "a0a1a2a3a4a5a6a7a8a9aaab", 17], ["steam:%d" % LOBBY, "b0b1b2b3b4b5b6b7b8b9babb", 42]]:
		net.set("_session_key", e[0])
		net.set("_token", e[1])
		net.set("_seq", e[2])
		net.call("_save_seq")
	net.free()


func _telemetry() -> void:
	# The fake transport: nothing here can reach a server.
	var wire := TelemetryFakeTransport.new()
	var t := Telemetry.new()
	t.config = TelemetryConfig.new()
	t.config.target = "live"
	t.call("_load_state")
	t.install_pid = "pp_" + "c0ffee".repeat(5) + "00"
	for i in 3:
		t.call("_next_seq")
	t.call("_mark_profile_sent")
	t.free()
	var box := TelemetryOutbox.new("user://telemetry/outbox")
	box.load_all()
	_check(box.put({"id": "game_fixture1", "kind": "game", "state": "open", "created_at": 1765000500000, "updated_at": 1765000600000,
		"fields": {"schema_version": 2, "kind": "game", "env": "playtest", "build": "0.8.26", "mode": "steam", "seq": 2},
		"body": JSON.stringify({"kind": "game", "ids": {"game_id": "fixture1"}})}), "outbox")
	var auth := TelemetryAuth.new(wire, "http://fixture.invalid/up", "http://fixture.invalid/refresh", "user://telemetry/credential.cfg")
	wire.reply_signup("fixtureuid01")
	auth.ensure_token(func(_kind: String) -> void: pass)
	var sync := StatsSync.new(wire, auth, "http://fixture.invalid/v1/projects/p/databases/d/documents", ACCOUNT, "user://telemetry/stats_sync.cfg")
	wire.reply(200)
	sync.call("_link")
