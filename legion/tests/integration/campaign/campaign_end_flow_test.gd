extends GdUnitTestSuite
## Campaign flow through the real Main scene, owner feedback of 9 Dec 2026 (batch 4):
##   - the defeat flash: confirming the opening draft ended its Series, and the game screen drew that finished Series'
##     result modal ("SERIES OVER · BEST OF 1 / DEFEAT", 0-0 read as a loss) until the fade reached the map; a lost or
##     won fight showed the same modal before the run's own end page. A campaign room's end is never drawn as a series
##     result: the run moves on to its own pages.
##   - the end of a run waits CAMPAIGN_END_PAUSE after the victory / defeat presentation, then the defeat page.
##   - the defeat page's Try again starts a new run (a new seed) at its draft.
##   - the map's menu Quit saves the run (and quits).

## The waits of these flows (fades, presentations, timers) run this many times faster than in play; they all still run.
const SPEED := 4.0

## The gem total's settings file for these tests (never the player's).
const GEMS_FILE := "user://test_campaign_end_gems.cfg"

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	Engine.time_scale = SPEED
	SeriesStore.DIR = "user://test_saves_campaign_end"
	PlayerProgress.persist = false
	PlayerProfile.path_override = GEMS_FILE
	_wipe_gems()
	CampaignRun.delete_save()
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func after_test() -> void:
	Engine.time_scale = 1.0
	CampaignRun.delete_save()
	_wipe_gems()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe_gems() -> void:
	if FileAccess.file_exists(GEMS_FILE):
		DirAccess.remove_absolute(GEMS_FILE)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wait_until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs * SPEED and not cond.call():   # `secs` on the real clock
		await await_millis(50)
		t += 0.05
	return cond.call()


## A series result title ("Victory" / "Defeat") drawn by the game screen, or null.
func _series_result() -> Control:
	var rt = main.find_child("ResultTitle", true, false)
	return rt if rt != null and (rt as Control).is_visible_in_tree() else null


## Drafts the opening deck of a new run (from its map's Draft node, owner 10 Dec 2026) and confirms it; returns how many
## frames showed a series result until the map.
func _draft_to_map(code: String) -> int:
	main.campaign_flow.start_new(code)
	assert_bool(await _wait_until(func(): return main.menu is CampaignMapScreen and not UiProbe.fading(main), 5.0)).is_true()
	(main.menu as CampaignMapScreen).draft_chosen.emit()
	assert_bool(await _wait_until(func(): return main.local_host != null and main.screen != null and not UiProbe.fading(main), 5.0)).is_true()
	var host: LocalHost = main.local_host
	for cat in ["unit", "unit", "unit", "spell", "spell", "trap", "trap", "power"]:
		host.handle(0, {"t": "draft_category", "category": cat})
		host.handle(0, {"t": "draft_pick", "index": 0})
	host.handle(0, {"t": "draft_basic", "basic_type": "Fire", "basic_race": "Mage"})
	await await_idle_frame()
	Engine.time_scale = 1.0   # every frame of the change to the map is watched at play speed
	host.handle(0, {"t": "draft_confirm"})
	var flashes := 0
	var frames := 0
	while frames < 600 and not (main.menu is CampaignMapScreen):
		if _series_result() != null:
			flashes += 1
		await await_idle_frame()
		frames += 1
	assert_bool(main.menu is CampaignMapScreen).override_failure_message("never reached the map").is_true()
	return flashes


func test_confirming_the_draft_goes_to_the_map_without_a_series_result_flash() -> void:
	# Arrange / act: a fresh run's draft confirmed.
	var flashes := await _draft_to_map("FLASHONE")
	# Assert: no frame drew the finished draft Series as a "Defeat" modal.
	assert_int(flashes).is_equal(0)


func test_confirming_the_draft_after_abandoning_a_duel_shows_no_defeat_flash() -> void:
	# Arrange: a run abandoned from a duel's game menu (the owner's report), back on the main menu.
	var run := CampaignRun.create("ABANDUEL")
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	main.campaign_flow.show_map(run)
	await await_idle_frame()
	var id: int = run.reachable()[0]
	run.current = id
	main.campaign_flow.play_room(run, id, "combat")
	assert_bool(await _wait_until(func(): return main.screen != null and main.local_host != null, 4.0)).is_true()
	main.screen.leave.ask_abandon_run()
	assert_bool(main.screen.leave.dialog().press("Abandon")).is_true()
	assert_bool(await _wait_until(func(): return main.menu is MainMenu and not UiProbe.fading(main), 5.0)).is_true()
	# Act: a new run, drafted and confirmed.
	var flashes := await _draft_to_map("AFTERABN")
	# Assert
	assert_int(flashes).is_equal(0)


# ---------------------------------------------------------------- the end of a run

## A run of seed `code` on its map, then its first fight started; returns the run once the duel is under way.
func _in_a_fight(code: String, gems: int) -> CampaignRun:
	var run := CampaignRun.create(code)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	run.gems = gems
	main.campaign_flow.show_map(run)
	await await_idle_frame()
	var id: int = run.reachable()[0]
	run.enter(id)
	main.campaign_flow.play_room(run, id, "combat")
	assert_bool(await _wait_until(func(): return main.screen != null and main.local_host != null, 4.0)).is_true()
	# The duel's opening (the fade in and the coin flip, which starts a moment later) has played.
	await await_millis(1500)
	assert_bool(await _wait_until(func(): return not main.screen.opening.coin_playing() and not UiProbe.fading(main), 8.0)).is_true()
	await await_millis(500)
	return run


func test_a_lost_run_holds_the_field_after_the_defeat_presentation_then_shows_the_gems_then_defeat() -> void:
	# Arrange: a fight of a run that has earned 120 gems.
	var run := await _in_a_fight("LOSTGEMS", 120)
	# Act: the player loses.
	main.local_host.handle(0, {"t": "concede"})
	assert_bool(await _wait_until(func(): return main.screen != null and main.screen.game_ending(), 2.0)).is_true()
	assert_bool(await _wait_until(func(): return not main.screen.game_ending(), 12.0)).is_true()
	Engine.time_scale = 1.0   # the pause is measured on the real clock
	var fx_done := Time.get_ticks_msec()
	# Assert: the field stays, with no series result over it, for CAMPAIGN_END_PAUSE.
	await await_millis(int(CampaignFlow.END_PAUSE * 1000.0) - 400)
	assert_object(main.screen).is_not_null()
	assert_bool(main.screen.overlays.overlay.visible).is_false()
	assert_object(main.menu).is_null()
	# Then the post-game gem screen: the run's gems, the floor of the fight lost, the deck that won.
	assert_bool(await _wait_until(func(): return main.menu is PostGameScreen, 3.0)).is_true()
	assert_float(float(Time.get_ticks_msec() - fx_done) / 1000.0).is_greater_equal(CampaignFlow.END_PAUSE)
	var pg: PostGameScreen = main.menu
	assert_bool(pg.won).is_false()
	assert_int(pg.gems).is_equal(120)
	assert_str(pg.kicker).is_equal("FLOOR 1 OF 12")
	assert_str(pg.right_name).is_equal(run.enemy_name(run.current))
	# Its end leads to the Defeat page; the gems are in the bank.
	pg.finished.emit()
	assert_bool(await _wait_until(func(): return main.menu is CampaignEventScreen, 4.0)).is_true()
	assert_int(GemBank.total()).is_equal(120)
	assert_object(main.find_child("TryAgain", true, false)).is_not_null()


func test_the_gems_of_a_run_are_in_the_bank_before_its_save_goes() -> void:
	# Arrange: a fight of a run that has earned 120 gems
	await _in_a_fight("SAFEGEMS", 120)
	# Act: the fight is lost; its save goes at once, and the post-game screen is seconds away
	main.local_host.handle(0, {"t": "concede"})
	# Assert: a crash now loses nothing
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_int(GemBank.total()).is_equal(120)


## The gem counts on screen: every top bar's, and the post-game screen's.
func _shown_totals() -> Array:
	var bars := main.find_children("*", "HBoxContainer", true, false).filter(func(n): return n is GiltTopBar.GemCount)
	var out := bars.filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.label.text)
	if main.menu is PostGameScreen:
		out.append((main.menu as PostGameScreen).count_label.text)
	return out


func test_no_count_on_screen_tells_the_new_total_before_the_gems_land() -> void:
	# Arrange: 1,000 gems in the bank, a fight of a run that has earned 120
	GemBank.set_total(1000)
	await _in_a_fight("HIDEGEMS", 120)
	# Act: the fight is lost; every frame until Claim is watched
	main.local_host.handle(0, {"t": "concede"})
	var seen := {}
	var frames := 0
	while not (main.menu is PostGameScreen and not UiProbe.fading(main)) and frames < 4000:
		for t in _shown_totals():
			seen[t] = true
		await await_idle_frame()
		frames += 1
	# Assert: only the old total was ever shown, though the bank has the new one
	assert_int(GemBank.total()).is_equal(1120)
	assert_array(seen.keys()).is_equal([GemBank.text(1000)])
	# Claim lands the gems on it, and pays nothing more
	var pg := main.menu as PostGameScreen
	pg.claim()
	pg.skip()
	assert_str(pg.count_label.text).is_equal(GemBank.text(1120))
	assert_int(GemBank.total()).is_equal(1120)


func test_gems_that_cannot_be_written_still_count_and_are_shown_landing() -> void:
	# Arrange: the settings file cannot be written
	await _in_a_fight("NOWRITES", 120)
	var blocked := GEMS_FILE + AtomicFile.TEMP
	DirAccess.make_dir_recursive_absolute(blocked)   # a folder of that name: no write can succeed
	# Act
	main.local_host.handle(0, {"t": "concede"})
	var reached: bool = await _wait_until(func(): return main.menu is PostGameScreen, 20.0)
	DirAccess.remove_absolute(blocked)
	# Assert: as before the gems were paid early, they count for this session and the screen shows them
	assert_bool(reached).is_true()
	assert_int((main.menu as PostGameScreen).gems).is_equal(120)
	assert_int(GemBank.total()).is_equal(120)


func test_a_lost_run_without_gems_goes_straight_to_the_defeat_page() -> void:
	# Arrange
	await _in_a_fight("NOGEMSXX", 0)
	# Act
	main.local_host.handle(0, {"t": "concede"})
	# Assert: no gem screen at all, then the Defeat page.
	var saw_gems := false
	var frames := 0
	while not (main.menu is CampaignEventScreen) and frames < 2000:
		saw_gems = saw_gems or main.menu is PostGameScreen
		await await_idle_frame()
		frames += 1
	assert_bool(main.menu is CampaignEventScreen).is_true()
	assert_bool(saw_gems).is_false()
	assert_int(GemBank.total()).is_equal(0)


func test_leaving_during_the_end_pause_still_pays_the_runs_gems() -> void:
	# Arrange: a lost fight, its presentation over.
	await _in_a_fight("LEFTGEMS", 60)
	main.local_host.handle(0, {"t": "concede"})
	await _wait_until(func(): return main.screen != null and main.screen.game_ending(), 2.0)
	await _wait_until(func(): return not main.screen.game_ending(), 12.0)
	# Act: back to the menu during the pause (at play speed, so it is still running).
	Engine.time_scale = 1.0
	main.show_menu()
	await await_millis(int(CampaignFlow.END_PAUSE * 1000.0) + 300)
	# Assert: the menu stays, and the gems were paid.
	assert_bool(main.menu is MainMenu).is_true()
	assert_int(GemBank.total()).is_equal(60)


func test_try_again_starts_a_new_run_with_a_new_seed_on_its_map_at_the_draft_node() -> void:
	# Arrange: the Defeat page of a lost run.
	var run := CampaignRun.create("TRYAGAIN")
	run.state = "lost"
	main.campaign_flow.run = run
	main.campaign_flow.show_run_over(run)
	var again := main.find_child("TryAgain", true, false) as BaseButton
	assert_object(again).is_not_null()
	# Act
	again.pressed.emit()
	# Assert: the new run's map (owner, 10 Dec 2026: the map before the draft), its Draft node waiting.
	assert_bool(await _wait_until(func(): return main.menu is CampaignMapScreen and main.campaign_flow.run != run, 5.0)).is_true()
	assert_str(main.campaign_flow.run.seed_code).is_not_equal("TRYAGAIN")
	assert_str(main.campaign_flow.run.state).is_equal("draft")
	assert_bool((main.menu as CampaignMapScreen).draft_node.reachable).is_true()
	assert_bool(CampaignRun.has_saved()).is_true()


## Owner, 9 Dec 2026, batch 4: "the run complete screen should have an option for main menu, and try again".
func test_the_victory_page_offers_main_menu_and_try_again() -> void:
	var run := CampaignRun.create("WONRUNXX")
	run.state = "won"
	main.campaign_flow.show_run_over(run)
	assert_object(main.find_child("Continue", true, false)).is_not_null()
	var again := main.find_child("TryAgain", true, false) as BaseButton
	assert_object(again).is_not_null()
	again.pressed.emit()
	await await_millis(1500)
	assert_str(main.campaign_flow.run.state).is_equal("draft")
	assert_str(main.campaign_flow.run.seed_code).is_not_equal("WONRUNXX")


# ---------------------------------------------------------------- design review 1 (9 Dec 2026)

## The texts drawn on `page` (labels and gilded titles).
func _texts(page: Node) -> Array:
	var out := []
	for n in page.find_children("*", "", true, false):
		if n is Label or n is SeriesTitle:
			out.append(String(n.text).to_upper())
	return out


func test_the_end_pages_do_not_repeat_victory_or_defeat_nor_show_the_seed() -> void:
	for won in [false, true]:
		# Arrange
		var run := CampaignRun.create("PAGESEED")
		run.state = "won" if won else "lost"
		# Act
		main.campaign_flow.show_run_over(run)
		var texts := _texts(main.menu)
		# Assert: a calm title, the same layout either way; no VICTORY / DEFEAT, no seed.
		assert_array(texts).contains([(CampaignEventScreen.RUN_COMPLETE if won else CampaignEventScreen.RUN_OVER).to_upper()])
		assert_array(texts).not_contains(["VICTORY", "DEFEAT"])
		assert_bool(texts.any(func(t): return t.contains("PAGE") or t.contains("SEED"))).is_false()


func test_a_campaign_fights_sidebar_shows_the_floor_not_a_series() -> void:
	# Arrange: a lost fight on floor 1, its presentation over.
	await _in_a_fight("SIDEBARX", 0)
	main.local_host.handle(0, {"t": "concede"})
	await _wait_until(func(): return main.screen != null and main.screen.game_ending(), 2.0)
	await _wait_until(func(): return main.screen != null and not main.screen.game_ending(), 12.0)
	Engine.time_scale = 1.0   # read during the pause, before the run moves on
	await await_idle_frame()
	# Assert
	var box: Control = main.screen.sidebar.series_box
	assert_object(box.find_child("CampaignFloor", true, false)).is_not_null()
	assert_object(box.find_child("SeriesMedallion", true, false)).is_null()
	assert_array(_texts(box)).not_contains(["SERIES"])


## Owner, 9 Dec 2026, batch 4: the end of a run offers Save deck, which keeps the run's deck as a custom deck once.
func test_the_run_end_page_saves_the_deck_as_a_custom_deck() -> void:
	var run := CampaignRun.create("SAVEDECK")
	run.state = "lost"
	run.deck = [1, 1, 2, 3]
	main.campaign_flow.show_run_over(run)
	var save := main.find_child("SaveDeck", true, false) as SaveDeckButton
	assert_object(save).is_not_null()
	var before := DeckStore.list().size()
	save.pressed.emit()
	assert_int(DeckStore.list().size()).is_equal(before + 1)
	var d: Dictionary = DeckStore.list().filter(func(e): return String(e["name"]) == save.saved_name)[0]
	assert_bool(save.saved_name.begins_with("Campaign deck")).is_true()
	assert_array(d["cards"]).contains_exactly_in_any_order([1, 1, 2, 3])
	assert_bool(save.disabled).is_true()
	save.pressed.emit()
	assert_int(DeckStore.list().size()).is_equal(before + 1)


## Owner, 10 Dec 2026: "the main menu and save deck buttons should be side by side, and try again should be at the bottom
## in the center".
func test_the_run_end_page_has_main_menu_and_save_deck_side_by_side_and_try_again_centred_under_them() -> void:
	for won in [false, true]:
		# Arrange / act
		var run := CampaignRun.create("BTNSROWS")
		run.state = "won" if won else "lost"
		run.deck = [1, 2, 3]
		main.campaign_flow.show_run_over(run)
		await await_idle_frame()
		await await_idle_frame()
		var menu_b := main.find_child("Continue", true, false) as Control
		var save := main.find_child("SaveDeck", true, false) as Control
		var again := main.find_child("TryAgain", true, false) as Control
		# Assert: Main menu then Save deck on one row; Try again alone on the row under it, centred on the panel.
		assert_object(menu_b.get_parent()).is_same(save.get_parent())
		assert_int(save.get_index()).is_equal(menu_b.get_index() + 1)
		assert_int(again.get_parent().get_child_count()).is_equal(1)
		assert_float(again.global_position.y).is_greater(menu_b.global_position.y + menu_b.size.y)
		var panel := main.find_child("EventPanel", true, false) as Control
		var mid := panel.global_position.x + panel.size.x * panel.get_global_transform().get_scale().x / 2.0
		var amid := again.global_position.x + again.size.x * again.get_global_transform().get_scale().x / 2.0
		assert_float(amid).is_equal_approx(mid, 2.0)
