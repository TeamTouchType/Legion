extends GdUnitTestSuite
## The player's files other than saved series and runs, written by release 0.8.26 (tests/fixtures/saves/0.8.26), still
## load with every value, and saving through today's classes keeps every key, the sections of other classes included:
## decks, collection, statistics, history, gems, progress, settings, key binds, session tokens, telemetry state.
## Saved series and runs: tests/unit/series/save_compat_test.gd.

const SaveFixture := preload("res://tests/helpers/save_fixture.gd")
const VERSION := "0.8.26"
const SETTINGS := "ui_settings.cfg"
const OWN := "user://test_compat_settings.cfg"
const TEL := "user://test_compat_telemetry"

var _paths := {}


func before_test() -> void:
	CardDB.ensure_loaded()
	_paths = {"collection": CardCollection.PATH, "prefs": DeckStore.PREFS_PATH, "options": SessionOptions.PREFS_PATH,
		"stats": PlayerStats.PATH, "history": RunHistory.PATH, "tel": Telemetry.DIR, "share": Telemetry.SETTINGS_PATH,
		"progress": PlayerProgress.persist, "tutorial": TutorialProgress.persist}
	CardCollection.PATH = "user://test_compat_collection.json"
	PlayerStats.PATH = "user://test_compat_stats.json"
	RunHistory.PATH = "user://test_compat_history.json"
	for set_path in [PlayerProfile, Customisation]:
		set_path.path_override = OWN
	KeyBinds.settings_path_override = OWN
	CursorSkin.settings_path_override = OWN
	DeckStore.PREFS_PATH = OWN
	SessionOptions.PREFS_PATH = OWN
	Telemetry.SETTINGS_PATH = OWN
	Telemetry.DIR = TEL
	SaveFixture.install(VERSION, SETTINGS, OWN)
	_forget()


func after_test() -> void:
	for p in [OWN, CardCollection.PATH, PlayerStats.PATH, RunHistory.PATH, DuelControls.settings_path(), SideTabs.settings_path(),
			Sfx.settings_path(), Music.settings_path(), DeckStore.PATH, TEL + "/state.cfg", TEL + "/credential.cfg", TEL + "/stats_sync.cfg",
			TEL + "/outbox/game_fixture1.json"]:
		SaveFixture.remove(p)
	CardCollection.PATH = _paths["collection"]
	PlayerStats.PATH = _paths["stats"]
	RunHistory.PATH = _paths["history"]
	PlayerProfile.path_override = ""
	Customisation.path_override = ""
	KeyBinds.settings_path_override = ""
	CursorSkin.settings_path_override = ""
	DeckStore.PREFS_PATH = _paths["prefs"]
	SessionOptions.PREFS_PATH = _paths["options"]
	Telemetry.SETTINGS_PATH = _paths["share"]
	Telemetry.DIR = _paths["tel"]
	PlayerProgress.persist = _paths["progress"]
	TutorialProgress.persist = _paths["tutorial"]
	_forget()


## Every class reads its file again.
func _forget() -> void:
	for c in [CardCollection, PlayerProfile, Customisation, GemBank, KeyBinds, PlayerProgress, TutorialProgress, DuelControls, SideTabs]:
		c.reset_cache()
	PlayerStats.forget()
	RunHistory.forget()
	CursorSkin._loaded = false
	CursorSkin.load_settings()
	KeyBinds.load_settings()
	Music._loaded = false
	Sfx.load_settings()
	Telemetry._share_loaded = false


func _alike(saved: Variant, now: Variant, what: String, skip: Array = []) -> void:
	var d := SaveFixture.diff(saved, now, skip)
	assert_array(d).override_failure_message("%s: %s" % [what, "\n".join(d)]).is_empty()


func _raw_cfg(name: String = SETTINGS) -> Dictionary:
	return SaveFixture.cfg(SaveFixture.ROOT + VERSION + "/" + name)


# ---------------------------------------------------------------- decks and collection

func test_saved_decks_keep_cards_description_order_and_variants() -> void:
	# Arrange
	SaveFixture.install(VERSION, "decks.json", DeckStore.PATH)
	var raw: Array = SaveFixture.json(VERSION, "decks.json")
	# Act
	var decks := DeckStore.list()
	# Assert
	assert_int(decks.size()).is_equal(3)
	for i in raw.size():
		for k in ["name", "cards", "description", "created"]:
			_alike(raw[i][k], decks[i][k], "deck %d %s" % [i, k])
		_alike(raw[i].get("variants", {}), decks[i]["variants"], "deck %d variants" % i)
	assert_int((decks[0]["variants"] as Dictionary).size()).is_equal(2)
	# Act: another deck is saved
	DeckStore.save_deck("New", [1])
	# Assert: the old ones are written as they were
	var now: Array = SaveFixture.json_file(DeckStore.PATH)
	for i in raw.size():
		if not raw[i].has("variants"):
			raw[i]["variants"] = {}   # a deck without choices gets the empty entry on the next save, in 0.8.26 too
		_alike(raw[i], now[i], "deck %d saved again" % i)


func test_saved_collection_keeps_copies_mastery_and_borders() -> void:
	# Arrange
	SaveFixture.install(VERSION, "card_collection.json", CardCollection.PATH)
	var raw: Dictionary = SaveFixture.json(VERSION, "card_collection.json")
	# Act
	var copies := CardCollection.all_copies()
	# Assert
	_alike(raw["copies"], copies, "copies")
	assert_int(copies.size()).is_greater(8)
	assert_array(copies.map(func(c): return c["finish"])).contains(["common", "foil", "gilded", "holo"])
	assert_array(copies.map(func(c): return c["alt_rarity"])).contains(["rare", "ultra"])
	for id in raw["mastery"]:
		_alike(raw["mastery"][id]["plays"], CardCollection.mastery(int(id))["plays"], "plays of " + id)
		_alike(raw["mastery"][id]["wins"], CardCollection.mastery(int(id))["wins"], "wins of " + id)
	assert_int(raw["borders"].size()).is_equal(2)
	for id in raw["borders"]:
		assert_str(CardCollection.border_of(int(id))).is_equal(String(raw["borders"][id]["b"]))
	assert_bool(CardCollection.record_win([29], String(raw["won"][0]))).is_false()   # a win counted before stays counted
	# Act: anything is saved
	CardCollection.grant(1)
	# Assert
	var now: Dictionary = SaveFixture.json_file(CardCollection.PATH)
	now["copies"].pop_back()
	_alike(raw, now, "collection saved again")


# ---------------------------------------------------------------- statistics and history

func test_saved_statistics_keep_every_row() -> void:
	# Arrange
	SaveFixture.install(VERSION, "player_stats.json", PlayerStats.PATH)
	var raw: Dictionary = SaveFixture.json(VERSION, "player_stats.json")
	# Act
	var data := PlayerStats.load_data()
	# Assert
	_alike(raw, data, "statistics")
	assert_int(data["duels"].size()).is_equal(3)
	assert_int(data["series"].size()).is_equal(2)
	assert_int(PlayerStats.drafts_completed(data)).is_equal(1)
	assert_int(int(PlayerStats.draft_picks(data)["29"])).is_equal(2)
	assert_str(String(StatsText.facts()[0]["value"])).is_equal("3")
	PlayerStats.save()
	_alike(raw, SaveFixture.json_file(PlayerStats.PATH), "statistics saved again")


func test_saved_history_keeps_every_run_and_series() -> void:
	# Arrange
	SaveFixture.install(VERSION, "run_history.json", RunHistory.PATH)
	var raw: Dictionary = SaveFixture.json(VERSION, "run_history.json")
	# Act
	var data := RunHistory.load_data()
	# Assert
	_alike(raw, data, "history")
	assert_int(RunHistory.filtered(RunHistory.KIND_CAMPAIGN).size()).is_equal(2)
	var series: Dictionary = RunHistory.filtered(RunHistory.KIND_SERIES)[0]
	assert_int((series["games"] as Array).size()).is_equal(3)
	assert_array(series["games"][0]["events"]).is_equal(["draft", "upgrade", "remove"])
	assert_int((data["open"] as Dictionary).size()).is_equal(1)
	RunHistory.save()
	_alike(raw, SaveFixture.json_file(RunHistory.PATH), "history saved again")


# ---------------------------------------------------------------- the shared settings file

func test_saved_profile_gems_and_rewards_are_kept() -> void:
	var raw := _raw_cfg()
	assert_str(PlayerProfile.custom_name()).is_equal(String(raw["profile"]["name"]))
	SaveFixture.install(VERSION, "card_collection.json", CardCollection.PATH)   # the icon is one mastery unlocked
	CardCollection.reset_cache()
	assert_str(PlayerProfile.icon_id()).is_equal(String(raw["profile"]["icon"]))
	assert_int(GemBank.total()).is_equal(int(raw["progress"]["gems"]))
	assert_int(GemBank.spent()).is_equal(int(raw["progress"]["spent"]))
	assert_bool(GemBank.has_saved()).is_true()
	assert_int(raw["progress"]["paid"].size()).is_equal(2)
	for key in raw["progress"]["paid"]:
		assert_bool(GemBank.was_paid(key)).is_true()
	assert_bool(TutorialReward.claimed()).is_true()


func test_saved_choices_and_key_binds_are_kept() -> void:
	var raw := _raw_cfg()
	assert_str(Customisation.table_id()).is_equal("storm")
	assert_str(Customisation.card_back_id()).is_equal("tide")
	_alike(raw["keys"]["cancel"], KeyBinds.keys(KeyBinds.CANCEL), "cancel keys")
	_alike(raw["keys"]["accept"], KeyBinds.keys(KeyBinds.ACCEPT), "accept keys")
	assert_array(KeyBinds.keys(KeyBinds.CANCEL)).is_equal([KEY_ESCAPE, KEY_Q])
	assert_bool(CursorSkin.is_enabled()).is_false()
	assert_str(DeckStore.sort_mode()).is_equal(DeckStore.SORT_NAME)
	assert_bool(SessionOptions.load_choose_bot_deck()).is_true()
	assert_bool(Telemetry.share_enabled()).is_false()
	SaveFixture.install(VERSION, SETTINGS, DuelControls.settings_path())
	SaveFixture.install(VERSION, SETTINGS, SideTabs.settings_path())
	DuelControls.reset_cache()
	SideTabs.reset_cache()
	assert_str(DuelControls.load_prompts(DuelControls.PREF_KEY)).is_equal(EffectEngine.TRAP_PROMPT_ALWAYS)
	assert_str(SideTabs.load_chosen()).is_equal(SideTabs.LOG)


## Every class that writes the shared settings file writes the values it has: the file must come out as it went in.
func test_saving_settings_again_keeps_every_section() -> void:
	# Arrange
	var raw := _raw_cfg()
	# Act
	PlayerProfile.save(PlayerProfile.custom_name(), "")
	Customisation.set_table(Customisation.table_id())
	Customisation.set_card_back(Customisation.card_back_id())
	GemBank.set_total_spent(GemBank.total(), GemBank.spent())
	assert_bool(KeyBinds.bind(KeyBinds.CANCEL, 1, KEY_X) == KeyBinds.OK).is_true()
	assert_bool(KeyBinds.bind(KeyBinds.CANCEL, 1, KEY_Q) == KeyBinds.OK).is_true()
	CursorSkin.set_enabled(CursorSkin.is_enabled())
	DeckStore.set_sort_mode(DeckStore.sort_mode())
	SessionOptions.new().set_choose_bot_deck(true)
	Telemetry.set_share_enabled(Telemetry.share_enabled())
	# Assert: the icon alone was changed on purpose (no card icon is unlocked here).
	raw["profile"]["icon"] = ""
	_alike(raw, SaveFixture.cfg(OWN), "settings saved again")
	for path in [DuelControls.settings_path(), SideTabs.settings_path()]:
		SaveFixture.install(VERSION, SETTINGS, path)
	DuelControls.reset_cache()
	SideTabs.reset_cache()
	DuelControls.store_prompts(DuelControls.PREF_KEY, DuelControls.load_prompts(DuelControls.PREF_KEY))
	SideTabs.store_chosen(SideTabs.load_chosen())
	for path in [DuelControls.settings_path(), SideTabs.settings_path()]:
		_alike(_raw_cfg(), SaveFixture.cfg(path), path)


func test_saved_sound_and_music_settings_are_kept() -> void:
	# Arrange
	SaveFixture.install(VERSION, "audio_settings.cfg", Sfx.settings_path())
	SaveFixture.install(VERSION, "music_settings.cfg", Music.settings_path())
	# Act
	Sfx.load_settings()
	Music._loaded = false
	Music.load_settings()
	# Assert
	assert_float(Sfx.get_volume()).is_equal_approx(0.35, 0.0001)
	assert_bool(Sfx.is_muted()).is_true()
	assert_bool(Sfx.mute_when_unfocused()).is_true()
	assert_float(Music.get_volume()).is_equal_approx(0.65, 0.0001)
	assert_bool(Music.is_muted()).is_true()
	Sfx.set_volume(Sfx.get_volume())
	Music.set_volume(Music.get_volume())
	_alike(_raw_cfg("audio_settings.cfg"), SaveFixture.cfg(Sfx.settings_path()), "sound saved again")
	_alike(_raw_cfg("music_settings.cfg"), SaveFixture.cfg(Music.settings_path()), "music saved again")


# ---------------------------------------------------------------- telemetry state

func test_saved_telemetry_identity_and_queue_are_kept() -> void:
	# Arrange
	for f in ["state.cfg", "credential.cfg", "stats_sync.cfg", "outbox/game_fixture1.json"]:
		SaveFixture.install(VERSION, "telemetry/" + f, TEL.path_join(f))
	var state: Dictionary = _raw_cfg("telemetry/state.cfg")["state"]
	var cred: Dictionary = _raw_cfg("telemetry/credential.cfg")["auth"]
	var wire := TelemetryFakeTransport.new()
	# Act
	var t: Telemetry = auto_free(Telemetry.new())
	t.config = TelemetryConfig.new()
	t.config.target = "live"
	t._load_state()
	var auth := TelemetryAuth.new(wire, "", "", t.config.credential_path(TEL))
	var sync := StatsSync.new(wire, auth, "", "5f1c0e2ab39d4c7786aa10b2c3d4e5f6", TEL.path_join("stats_sync.cfg"))
	var box := TelemetryOutbox.new(TEL.path_join("outbox"))
	box.load_all()
	# Assert
	assert_str(t.install_pid).is_equal(String(state["install_pid"]))
	assert_bool(t._profile_sent()).is_true()
	assert_int(t._next_seq()).is_equal(int(state["seq"]) + 1)
	state["seq"] = int(state["seq"]) + 1
	_alike({"state": state}, SaveFixture.cfg(TEL.path_join("state.cfg")), "state saved again")
	assert_str(auth.uid).is_equal(String(cred["uid"]))
	assert_bool(auth.has_account()).is_true()
	auth._save()
	_alike({"auth": cred}, SaveFixture.cfg(TEL.path_join("credential.cfg")), "credential saved again")
	assert_bool(sync.linked).is_true()
	assert_array(box.items.keys()).is_equal(["game_fixture1"])
	assert_bool(box.put(box.get_item("game_fixture1"))).is_true()
	_alike(SaveFixture.json(VERSION, "telemetry/outbox/game_fixture1.json"), SaveFixture.json_file(TEL.path_join("outbox/game_fixture1.json")), "queue saved again")
	assert_array(wire.requests).is_empty()


# ---------------------------------------------------------------- files without a test path

## These classes write the player's real path whatever runs them, so the tests run only in a private home.
func test_saved_display_settings_are_kept(_do_skip: bool = not SaveFixture.private_home(),
		_skip_reason: String = "writes user://ui_settings.cfg: needs a home of its own (tools/run_tests_parallel.py)") -> void:
	# Arrange
	var before := [UIStyle.reduce_motion, UIStyle.fast_anim, UIStyle.window_mode, UIStyle.aa_level, UIStyle.aa_explicit, UIStyle._settings_loaded]
	var had := FileAccess.get_file_as_string(UIStyle.SETTINGS_PATH)
	SaveFixture.install(VERSION, SETTINGS, UIStyle.SETTINGS_PATH)
	UIStyle._settings_loaded = false
	PlayerProgress.persist = true
	PlayerProgress.reset_cache()
	TutorialProgress.enable_persistence()
	# Act
	UIStyle.load_settings()
	var got := [UIStyle.reduce_motion, UIStyle.fast_anim, UIStyle.window_mode, UIStyle.aa_level, UIStyle.aa_explicit]
	var played := PlayerProgress.has_played()
	var done := Array(TutorialProgress.done_ids())
	UIStyle.save_settings()
	var same := SaveFixture.diff(_raw_cfg(), SaveFixture.cfg(UIStyle.SETTINGS_PATH))
	# Act: every option changed the way the settings page does, then read afresh
	UIStyle.set_reduce_motion(false)
	UIStyle.set_fast_anim(false)
	UIStyle.window_mode = "windowed"
	UIStyle.set_aa_level(8)
	UIStyle.reduce_motion = true
	UIStyle.fast_anim = true
	UIStyle.window_mode = "fullscreen"
	UIStyle.aa_level = 0
	UIStyle.aa_explicit = false
	UIStyle._settings_loaded = false
	UIStyle.load_settings()
	var changed := [UIStyle.reduce_motion, UIStyle.fast_anim, UIStyle.window_mode, UIStyle.aa_level, UIStyle.aa_explicit]
	TutorialProgress.mark_done("fixture_lesson")
	var after := SaveFixture.cfg(UIStyle.SETTINGS_PATH)
	# Clean up before asserting
	UIStyle.reduce_motion = before[0]
	UIStyle.fast_anim = before[1]
	UIStyle.window_mode = before[2]
	UIStyle.aa_level = before[3]
	UIStyle.aa_explicit = before[4]
	UIStyle._settings_loaded = before[5]
	UIStyle.apply_aa()
	CardCosmetics.apply_motion()
	SaveFixture.remove(UIStyle.SETTINGS_PATH)
	if had != "":
		var f := FileAccess.open(UIStyle.SETTINGS_PATH, FileAccess.WRITE)
		f.store_string(had)
		f.close()
	# Assert
	assert_array(got).is_equal([true, true, "borderless", 2, true])
	assert_bool(played).is_true()
	assert_array(done).is_equal(_raw_cfg()["tutorial"]["done"])
	assert_array(same).is_empty()
	assert_array(changed).is_equal([false, false, "windowed", 8, true])
	var want := _raw_cfg()
	want["ui"] = {"reduce_motion": false, "fast_anim": false, "window_mode": "windowed", "aa_level": 8, "aa_explicit": true, "custom_cursor": false}
	want["tutorial"]["done"].append("fixture_lesson")
	_alike(want, after, "the file after changing every display option")


func test_saved_session_token_is_used_again_on_the_local_network(_do_skip: bool = not SaveFixture.private_home(),
		_skip_reason: String = "writes user://legion_sessions.cfg: needs a home of its own (tools/run_tests_parallel.py)") -> void:
	# Arrange
	var path := NetSession.SESSION_FILE
	SaveFixture.install(VERSION, "legion_sessions.cfg", path)
	var raw := _raw_cfg("legion_sessions.cfg")
	var net: NetSession = auto_free(NetSession.new())
	add_child(net)
	# Act: nobody listens there; the token is read before any answer.
	net.join_enet("127.0.0.1", 9)
	var token := String(net.get("_token"))
	var seq := int(net.get("_seq"))
	net.call("_save_seq")
	var now := SaveFixture.cfg(path)
	net.queue_free()
	SaveFixture.remove(path)
	# Assert
	assert_str(token).is_equal(String(raw["enet"]["token"]))
	assert_int(seq).is_equal(int(raw["enet"]["seq"]))
	_alike(raw, now, "sessions saved again")
