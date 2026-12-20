extends GdUnitTestSuite
## The boss / elite intro through the real Main scene (owner, 10 Dec 2026 b, #7): entering an elite (or the boss) from
## the map shows CampaignIntroScreen first, then (once the player clicks on from the complete line, or at once on Skip)
## the fight; a plain fight goes straight to its battle.

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_intro_flow"
	PlayerProgress.persist = false
	CampaignRun.delete_save()
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func after_test() -> void:
	CampaignRun.delete_save()


func _wait_until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs and not cond.call():
		await await_millis(50)
		t += 0.05
	return cond.call()


## A run of seed `code` standing on a room that leads to a room of `kind`; returns [run, that room's id].
func _run_before(code: String, kind: String) -> Array:
	var run := CampaignRun.create(code)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	for r in run.map["rooms"]:
		if String(r["kind"]) == kind and int(r["tier"]) > 0:
			var from := int(CampaignMap.parents(run.map, int(r["id"]))[0])
			run.position = from
			run.visited = [from]
			main.campaign_flow.show_map(run)
			await _wait_until(func(): return not UiProbe.fading(main), 4.0)
			return [run, int(r["id"])]
	return [run, -1]


func test_entering_an_elite_shows_its_intro_then_the_fight() -> void:
	# Arrange
	var pair := await _run_before("INTROELI", "elite")
	var run: CampaignRun = pair[0]
	var id: int = pair[1]
	assert_int(id).is_not_equal(-1)
	# Act
	main.campaign_flow.enter_room(run, id)
	# Assert: the intro first, with its opponent's name.
	assert_bool(await _wait_until(func(): return main.menu is CampaignIntroScreen, 4.0)).is_true()
	var page: CampaignIntroScreen = main.menu
	assert_str(String(page.info["name"])).is_equal(run.enemy_name(id))
	assert_object(main.local_host).is_null()
	# Owner, 14 Dec 2026 (#9): its clock run on, it waits for the player (no fight by itself)...
	page.set_process(false)
	page.advance(CampaignIntroScreen.wait_at(page.line.get_total_character_count()) + 5.0)
	await await_millis(300)
	assert_object(main.menu).is_same(page)
	assert_object(main.local_host).is_null()
	assert_str(page.phase()).is_equal("waiting")
	# ...and a click goes on to the fight.
	page.accept()
	assert_bool(await _wait_until(func(): return main.screen != null and main.local_host != null, 6.0)).is_true()
	assert_str(main.local_host.series.stage).is_equal(Series.STAGE_GAME)
	assert_str(String(main.local_host.series.campaign["room_kind"])).is_equal("elite")


func test_skip_goes_straight_to_the_fight() -> void:
	# Arrange
	var pair := await _run_before("INTROSKP", "elite")
	main.campaign_flow.enter_room(pair[0], pair[1])
	assert_bool(await _wait_until(func(): return main.menu is CampaignIntroScreen and not UiProbe.fading(main), 4.0)).is_true()
	# Act
	(main.menu as CampaignIntroScreen).skip.pressed.emit()
	# Assert
	assert_bool(await _wait_until(func(): return main.local_host != null, 4.0)).is_true()
	assert_str(main.local_host.series.stage).is_equal(Series.STAGE_GAME)


func test_a_plain_fight_has_no_intro() -> void:
	# Arrange
	var pair := await _run_before("INTROCMB", "combat")
	# Act
	main.campaign_flow.enter_room(pair[0], pair[1])
	# Assert
	assert_bool(await _wait_until(func(): return main.local_host != null, 4.0)).is_true()
	assert_bool(main.menu is CampaignIntroScreen).is_false()
