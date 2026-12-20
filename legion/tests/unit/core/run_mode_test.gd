extends GdUnitTestSuite
## RunMode: which command lines are a player's game, a test or a screenshot run, and that every store follows it.

const GAME: PackedStringArray = ["--path", "."]


func test_engine_arguments_of_a_script_or_the_test_runner_are_a_test() -> void:
	for args in [["-s", "res://x.gd"], ["--headless", "--script", "res://x.gd"], ["res://addons/gdUnit4/bin/GdUnitCmdTool.gd"],
			["res://addons/gdUnit4/src/core/runners/GdUnitTestRunner.tscn"]]:
		assert_int(RunMode.kind_of(PackedStringArray(args), PackedStringArray())).override_failure_message(str(args)).is_equal(RunMode.Kind.TEST)


func test_a_shots_argument_is_a_screenshot_run_unless_a_script_runs() -> void:
	var shots := PackedStringArray(["--net-shots=out"])
	assert_int(RunMode.kind_of(GAME, shots)).is_equal(RunMode.Kind.SHOTS)
	assert_int(RunMode.kind_of(PackedStringArray(["-s", "res://x.gd"]), shots)).is_equal(RunMode.Kind.TEST)


func test_everything_else_is_the_players_game() -> void:
	for user in [[], ["--no-steam"], ["--bot", "--seed=4"], ["--some-driver"]]:
		assert_int(RunMode.kind_of(GAME, PackedStringArray(user))).is_equal(RunMode.Kind.PLAYER)


func test_a_driver_argument_is_a_test_for_telemetry_only() -> void:
	var driver := PackedStringArray(["--some-driver"])
	assert_bool(RunMode.telemetry_test(GAME, driver)).is_true()
	assert_bool(RunMode.telemetry_test(GAME, PackedStringArray(["--net-shots=out"]))).is_true()
	assert_bool(RunMode.telemetry_test(GAME, PackedStringArray(["--no-steam"]))).is_false()
	assert_str(SeriesStore.dir_for(GAME, driver)).is_equal(SeriesStore.PLAYER_DIR)


func test_this_run_uses_no_player_file() -> void:
	assert_bool(RunMode.automated()).is_true()
	assert_str(RunMode.user_path("real", "test")).is_equal("test")
	var real := ["user://decks.json", "user://card_collection.json", "user://player_stats.json", "user://run_history.json", "user://saves",
		"user://ui_settings.cfg", "user://audio_settings.cfg", "user://music_settings.cfg", "user://legion_sessions.cfg", "user://telemetry"]
	for path in [DeckStore.PATH, CardCollection.PATH, PlayerStats.PATH, RunHistory.PATH, SeriesStore.DIR, UserSettings.PATH, UIStyle.SETTINGS_PATH,
			DeckStore.PREFS_PATH, SessionOptions.PREFS_PATH, Customisation.settings_path(), KeyBinds.settings_path(), CursorSkin.settings_path(),
			DuelControls.settings_path(), SideTabs.settings_path(), Sfx.settings_path(), Music.settings_path(), PlayerProgress.PATH,
			NetSession.SESSION_FILE, Telemetry.DIR, Telemetry.SETTINGS_PATH]:
		assert_array(real).override_failure_message("%s is the player's" % path).not_contains([path])
