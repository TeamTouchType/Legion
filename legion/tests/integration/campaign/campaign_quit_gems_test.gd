extends GdUnitTestSuite
## Gems on every way out, through the real Main scene and the game screen (owner, 10 Dec 2026: "Make sure gems are
## awarded even if they don't click claim, if they quit a series or campaign it should still award them gems they have
## accumulated before they do so"):
##   - leaving a campaign run for the main menu (and quitting) banks the gems it has earned; continuing it later and
##     leaving again pays nothing twice;
##   - Abandon campaign (the map's and the main menu's) pays the run's gems before its save is deleted;
##   - an online series' game screen closing (leaving, quitting, Save and quit) banks its finished games.

const GEMS_FILE := "user://test_campaign_quit_gems.cfg"

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_quit_gems"
	PlayerProgress.persist = false
	PlayerProfile.path_override = GEMS_FILE
	_wipe_gems()
	CampaignRun.delete_save()
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func after_test() -> void:
	CampaignRun.delete_save()
	_wipe_gems()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe_gems() -> void:
	if FileAccess.file_exists(GEMS_FILE):
		DirAccess.remove_absolute(GEMS_FILE)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


## A run of seed `code` with `gems` earned, shown on its map (saved).
func _on_map(code: String, gems: int) -> CampaignRun:
	var run := CampaignRun.create(code)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	run.gems = gems
	main.campaign_flow.show_map(run)
	await await_idle_frame()
	return run


func test_leaving_a_run_for_the_main_menu_banks_its_gems() -> void:
	# Arrange
	await _on_map("QUITGEMS", 140)
	# Act: the map's Main menu
	main.show_menu()
	# Assert
	assert_bool(main.menu is MainMenu).is_true()
	assert_int(GemBank.total()).is_equal(140)
	assert_int(CampaignRun.load_saved().gems_banked).is_equal(140)


func test_continuing_a_left_run_and_leaving_again_pays_nothing_twice() -> void:
	# Arrange: left once (banked), then continued
	await _on_map("AGAINGEMS", 80)
	main.show_menu()
	var back := CampaignRun.load_saved()
	main.campaign_flow.show_map(back)
	await await_idle_frame()
	# Act: left again without earning more
	main.show_menu()
	# Assert
	assert_int(GemBank.total()).is_equal(80)


func test_the_maps_abandon_pays_the_runs_gems() -> void:
	# Arrange
	var run := await _on_map("ABANDGEMS", 60)
	# Act: the map's Abandon campaign, confirmed
	(main.menu as CampaignMapScreen).abandon_requested.emit()
	assert_bool((main._confirm_panel as ConfirmDialog).press("Abandon")).is_true()
	await await_millis(100)
	# Assert: the save is gone and the gems were paid (once)
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_int(GemBank.total()).is_equal(60)
	assert_int(run.gems_banked).is_equal(60)


func test_the_main_menus_abandon_pays_the_saved_runs_gems() -> void:
	# Arrange: a saved run (left earlier without banking, as before 10 Dec 2026)
	var run := CampaignRun.create("MENUGEMS")
	run.state = "map"
	run.deck = [1, 2, 3]
	run.gems = 45
	run.save()
	main.show_menu()
	# Act
	(main.menu as MainMenu).abandon_campaign()
	# Assert
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_int(GemBank.total()).is_equal(45)


func test_a_bot_series_screen_closing_banks_its_finished_games() -> void:
	# Owner, 10 Dec 2026, batch b (#6, #19): the paying series is versus the bot (it picked its own deck); a series
	# against a friend pays nothing (test_a_friend_series_screen_closing_banks_nothing).
	# Arrange: a bot series view with one game won (no Claim ever shown: the series is not over)
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 3, "deck_mode": "starter", "mode": "bot", "names": ["Aster", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.award_game(0, "test")
	var gs := GameScreen.new()
	gs.view = s.view_for(0)
	# Act: the screen goes (the player left mid-series)
	gs.free()
	# Assert: one win (owner, 14 Dec 2026: "Double all gem rewards", 200; was 100)
	assert_int(GemBank.total()).is_equal(SeriesGems.for_game(true))
	assert_int(SeriesGems.for_game(true)).is_equal(200)
	# A second screen of the same series closing pays nothing more
	var again := GameScreen.new()
	again.view = s.view_for(0)
	again.free()
	assert_int(GemBank.total()).is_equal(200)


func test_a_friend_series_screen_closing_banks_nothing() -> void:
	# Owner, 10 Dec 2026, batch b (#6): "games you play against a friend ... should not award you gems".
	for mode in ["steam", "lan"]:
		var s := Series.new()
		s.setup({"seed": 7, "best_of": 3, "deck_mode": "starter", "mode": mode, "names": ["Aster", "Briar"]})
		s.submit(0, {"t": "pick_starter", "index": 0})
		s.submit(1, {"t": "pick_starter", "index": 1})
		s.award_game(0, "test")
		var gs := GameScreen.new()
		gs.view = s.view_for(0)
		gs.free()
	assert_int(GemBank.total()).is_equal(0)
