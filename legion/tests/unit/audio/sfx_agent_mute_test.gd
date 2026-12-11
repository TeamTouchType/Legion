extends GdUnitTestSuite
## Owner, 11 Dec 2026: "make it a setting so that when the agents open a new game to run/test something it turns
## music/sfx off by default". A windowed run started by a Claude agent (CLAUDECODE=1) or as a dev script (-s) holds
## the Master bus silent for that run only; LEGION_AGENT_AUDIO=on keeps the sound, =off silences any run.

var NO_ARGS := PackedStringArray()
var DEV_SCRIPT := PackedStringArray(["--path", "legion", "-s", "res://src/dev/lobby_chat_shots.gd"])


func after_test() -> void:
	Sfx.set_agent_muted(null)   # back to deciding from this run's own environment (headless: not muted)
	Sfx._mute_unfocused = false
	Sfx.set_window_focused(true)


func test_an_agents_windowed_run_starts_silent() -> void:
	assert_bool(Sfx.agent_mute_for("", "1", NO_ARGS, "macOS")).is_true()


func test_a_dev_script_run_starts_silent() -> void:
	assert_bool(Sfx.agent_mute_for("", "", DEV_SCRIPT, "macOS")).is_true()


func test_the_players_own_run_keeps_its_sound() -> void:
	assert_bool(Sfx.agent_mute_for("", "", NO_ARGS, "macOS")).is_false()


func test_the_setting_on_keeps_sound_in_an_agents_run() -> void:
	assert_bool(Sfx.agent_mute_for("on", "1", DEV_SCRIPT, "macOS")).is_false()


func test_the_setting_off_silences_any_run() -> void:
	assert_bool(Sfx.agent_mute_for("off", "", NO_ARGS, "macOS")).is_true()


func test_headless_runs_are_left_alone() -> void:
	assert_bool(Sfx.agent_mute_for("", "1", DEV_SCRIPT, "headless")).is_false()


func test_an_agent_run_mutes_master_without_saving_the_players_settings() -> void:
	# Arrange
	var before := FileAccess.get_file_as_string(Sfx.settings_path())
	# Act
	Sfx.set_agent_muted(true)
	# Assert: Master is silent, even when "mute when unfocused" would let it play, and nothing was written.
	assert_bool(AudioServer.is_bus_mute(0)).is_true()
	Sfx.set_window_focused(true)
	assert_bool(AudioServer.is_bus_mute(0)).is_true()
	assert_bool(Sfx.is_muted()).is_false()
	assert_str(FileAccess.get_file_as_string(Sfx.settings_path())).is_equal(before)
	Sfx.set_agent_muted(false)
	assert_bool(AudioServer.is_bus_mute(0)).is_false()
