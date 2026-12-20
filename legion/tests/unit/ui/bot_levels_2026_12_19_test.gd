extends GdUnitTestSuite
## The bot's difficulty in Versus Bot (19 Dec 2026): chosen in the New series panel only, remembered, carried by the
## series and its save, and played by the BotPlayer. Expert sees the player's cards, and the panel says so.

const DIR := "user://test_saves_bot_levels"
const PREFS := "user://test_bot_levels.cfg"

var _dir: String
var _prefs: String


func before_test() -> void:
	_dir = SeriesStore.DIR
	_prefs = SessionOptions.PREFS_PATH
	SeriesStore.DIR = DIR
	SessionOptions.PREFS_PATH = PREFS
	DirAccess.make_dir_recursive_absolute(DIR)


func after_test() -> void:
	SeriesStore.DIR = _dir
	SessionOptions.PREFS_PATH = _prefs
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])
	if FileAccess.file_exists(PREFS):
		DirAccess.remove_absolute(PREFS)


## A series with `over` in its settings, at its first checkpoint (the rewards after game 1).
func _checkpoint_series(over: Dictionary) -> Series:
	var s := Series.new()
	var cfg := {"seed": 19, "best_of": 3, "deck_mode": "starter", "mode": "bot", "names": ["Ana", "Bot"]}
	cfg.merge(over, true)
	s.setup(cfg)
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(s.game.active, {"t": "concede"})
	return s


func _panel(id: String, options: SessionOptions) -> Control:
	var mm: MainMenu = auto_free(MainMenu.new(options))
	return auto_free(UiProbe.leaf_panel(mm, id))


# ---------------------------------------------------------------- the remembered choice

func test_level_is_hard_until_chosen_then_remembered() -> void:
	# Arrange / Act
	var first := SessionOptions.new().bot_level
	SessionOptions.new().set_bot_level("easy")
	# Assert
	assert_str(first).is_equal("hard")
	assert_str(SessionOptions.new().bot_level).is_equal("easy")


func test_an_unknown_remembered_level_reads_as_the_default() -> void:
	# Arrange
	UserSettings.store(SessionOptions.BOT_SECTION, {SessionOptions.BOT_LEVEL_KEY: "nightmare"}, PREFS)
	# Act / Assert
	assert_str(SessionOptions.load_bot_level()).is_equal(BotWeights.DEFAULT_LEVEL)


func test_remembering_the_level_keeps_the_other_bot_choice() -> void:
	# Arrange
	var o := SessionOptions.new()
	o.set_choose_bot_deck(true)
	# Act
	o.set_bot_level("expert")
	# Assert
	assert_bool(SessionOptions.load_choose_bot_deck()).is_true()


# ---------------------------------------------------------------- the panels

func test_versus_bot_offers_the_levels_under_best_of_and_sets_the_choice() -> void:
	# Arrange
	var o := SessionOptions.new()
	var p := _panel("bot", o)
	var row := p.find_child("BotLevel", true, false) as GiltSegments
	# Assert: the four levels, Hard lit, right under Best of
	assert_array(row.buttons.map(func(b: GiltButton) -> String: return b.text)).is_equal(["Easy", "Normal", "Hard", "Expert"])
	assert_int(row.selected).is_equal(BotWeights.LEVELS.find("hard"))
	assert_int(row.get_parent().get_index()).is_equal(1)
	# Act
	row.buttons[3].pressed.emit()
	# Assert
	assert_str(o.bot_level).is_equal("expert")
	assert_str(SessionOptions.load_bot_level()).is_equal("expert")
	assert_int((_panel("bot", SessionOptions.new()).find_child("BotLevel", true, false) as GiltSegments).selected).is_equal(3)


func test_only_expert_says_it_sees_your_cards() -> void:
	# Arrange
	var row := _panel("bot", SessionOptions.new()).find_child("BotLevel", true, false) as GiltSegments
	# Act / Assert: what the panel says matches what the level's weights do
	for i in row.buttons.size():
		var open_cards: bool = BotWeights.for_level(BotWeights.LEVELS[i]).sees_all
		var b := row.buttons[i]
		assert_str(b.tooltip_text).override_failure_message(b.text).is_equal("Sees your cards" if open_cards else "")
		assert_str(b.icon_name).override_failure_message(b.text).is_equal("eye" if open_cards else "")


func test_the_lobby_has_no_level_and_sends_none() -> void:
	# Arrange
	var o := SessionOptions.new()
	o.set_bot_level("expert")
	# Act
	var p := _panel("host_online", o)
	# Assert
	assert_object(p.find_child("SeriesLength", true, false)).is_not_null()
	assert_object(p.find_child("BotLevel", true, false)).is_null()
	assert_bool(o.series.has("bot_level")).is_false()


# ---------------------------------------------------------------- the series and its save

func test_the_launcher_starts_the_bot_at_the_chosen_level() -> void:
	# Arrange
	var o := SessionOptions.new()
	o.bot_level = "expert"
	var root: Control = auto_free(Control.new())
	add_child(root)
	var launcher := SessionLauncher.new(root, o)
	# Act
	launcher.start_bot({"seed": 19, "best_of": 1, "deck_mode": "starter"})
	# Assert
	var bots := launcher.local_host.get_children().filter(func(n: Node) -> bool: return n is BotPlayer)
	assert_str(launcher.local_host.series.bot_level()).is_equal("expert")
	assert_bool((bots[0] as BotPlayer).brain.w.sees_all).is_true()
	launcher.clear()


func test_the_level_is_saved_listed_and_restored() -> void:
	# Arrange
	var s := _checkpoint_series({"bot_level": "easy"})
	# Act
	SeriesStore.save(s)
	var entry: Dictionary = SeriesStore.list()[0]
	var back := SeriesStore.load_series(s.save_id)
	# Assert
	assert_str(BotPlayer.level_for(back)).is_equal("easy")
	assert_str(SavedSeriesList.info_line(entry)).is_equal("Best of 3  ·  Game 2  ·  Easy")


func test_a_save_without_a_level_loads_and_plays_the_default() -> void:
	# Arrange
	var s := _checkpoint_series({})
	SeriesStore.save(s)
	# Act
	var entry: Dictionary = SeriesStore.list()[0]
	var back := SeriesStore.load_series(s.save_id)
	# Assert
	assert_bool(back.cfg.has("bot_level")).is_false()
	assert_str(BotPlayer.level_for(back)).is_equal(BotWeights.DEFAULT_LEVEL)
	assert_str(SavedSeriesList.info_line(entry)).is_equal("Best of 3  ·  Game 2")


func test_an_unknown_level_plays_the_default() -> void:
	for junk: Variant in ["nightmare", "", 7, null]:
		# Arrange
		var s := _checkpoint_series({"bot_level": junk})
		# Act / Assert
		assert_str(BotPlayer.level_for(s)).override_failure_message(str(junk)).is_equal(BotWeights.DEFAULT_LEVEL)


func test_only_bot_series_have_a_level_and_campaign_rooms_play_their_own() -> void:
	# Arrange
	var online := _checkpoint_series({"mode": "lan", "bot_level": "expert"})
	var room := _checkpoint_series({"bot_level": "expert"})
	# Act
	room.campaign = {"kind": "combat"}
	# Assert
	assert_str(online.bot_level()).is_equal("")
	assert_str(BotPlayer.level_for(room)).is_equal(BotPlayer.CAMPAIGN_LEVEL)
	assert_array(BotWeights.LEVELS).contains([BotPlayer.CAMPAIGN_LEVEL])
