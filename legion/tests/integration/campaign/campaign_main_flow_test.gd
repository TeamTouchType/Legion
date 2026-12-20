extends GdUnitTestSuite
## Campaign runs through the real Main scene (owner feedback, 9 Dec 2026): a run is saved before its opening draft
## has a single pick, so leaving the draft cannot re-roll it; and leaving to the menu drops the run being played, so a
## lost fight's pending Defeat page cannot show over the menu or a new run.

## The waits of these flows (fades, presentations, timers) run this many times faster than in play; they all still run.
const SPEED := 4.0

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	Engine.time_scale = SPEED
	SeriesStore.DIR = "user://test_saves_campaign_main"
	PlayerProgress.persist = false
	CampaignRun.delete_save()
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func after_test() -> void:
	Engine.time_scale = 1.0
	CampaignRun.delete_save()


func _wait_until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs * SPEED and not cond.call():   # `secs` on the real clock
		await await_millis(50)
		t += 0.05
	return cond.call()


## A new run of seed `code` on its map (owner, 10 Dec 2026: the map before the draft); true once the map shows.
func _new_run_on_map(code: String) -> bool:
	main.campaign_flow.start_new(code)
	return await _wait_until(func(): return main.menu is CampaignMapScreen and not UiProbe.fading(main), 4.0)


## Clicks the map's Draft node (a release of the left button on it); true once the draft's game screen shows.
func _click_draft_node() -> bool:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	(main.menu as CampaignMapScreen).draft_node._gui_input(ev)
	return await _wait_until(func(): return main.local_host != null and main.screen != null, 4.0)


func test_new_run_opens_on_its_map_saved_before_any_draft_pick() -> void:
	# Arrange / act: a new run from a seed, nothing drafted yet.
	assert_bool(await _new_run_on_map("SAVEDRAF")).is_true()
	# Assert: the map shows (no draft yet), its Draft node waiting; the run is on disk, still in its draft, no deck.
	assert_object(main.local_host).is_null()
	assert_bool((main.menu as CampaignMapScreen).draft_node.reachable).is_true()
	assert_array(main.campaign_flow.run.reachable()).is_empty()
	assert_bool(CampaignRun.has_saved()).is_true()
	var saved := CampaignRun.load_saved()
	assert_str(saved.seed_code).is_equal("SAVEDRAF")
	assert_str(saved.state).is_equal("draft")
	assert_bool(saved.deck.is_empty()).is_true()


func test_clicking_the_draft_node_opens_the_draft() -> void:
	# Arrange
	assert_bool(await _new_run_on_map("CLIKDRAF")).is_true()
	# Act
	assert_bool(await _click_draft_node()).is_true()
	# Assert: the opening draft, 3 units, 2 spells, 2 traps and 1 power to pick (owner, 10 Dec 2026).
	assert_str(main.local_host.series.stage).is_equal(Series.STAGE_DECKS)
	assert_dict(main.local_host.series.draft[0]["left"]).is_equal({"unit": 3, "spell": 2, "trap": 2, "power": 1})


func test_resuming_a_run_left_in_its_draft_opens_its_map_and_offers_the_same_cards() -> void:
	# Arrange: a run's opening draft, and its first offer.
	assert_bool(await _new_run_on_map("SAMEDRAF")).is_true()
	assert_bool(await _click_draft_node()).is_true()
	var first: Dictionary = (main.local_host.series.draft[0]["offers"] as Dictionary).duplicate(true)
	# Act: leave to the menu, then resume the saved run (the menu's Continue).
	main.show_menu()
	assert_bool(await _wait_until(func(): return not UiProbe.fading(main), 4.0)).is_true()
	main.menu.campaign_resume_requested.emit()
	# Assert: back on the map at the Draft node; its draft gives the same offer, not a new roll.
	assert_bool(await _wait_until(func(): return main.menu is CampaignMapScreen and not UiProbe.fading(main), 4.0)).is_true()
	assert_bool(main.campaign_flow.run.drafting()).is_true()
	assert_bool(await _click_draft_node()).is_true()
	assert_dict(main.local_host.series.draft[0]["offers"]).is_equal(first)


func test_the_drafts_map_icon_shows_the_map_with_a_draft_button_back() -> void:
	# Arrange: the opening draft's page.
	assert_bool(await _new_run_on_map("PEEKDRAF")).is_true()
	assert_bool(await _click_draft_node()).is_true()
	assert_bool(await _wait_until(func(): return not UiProbe.fading(main) and main.screen.overlays.overlay.tools.find_child("ViewMapTool", false, false) != null, 4.0)).is_true()
	var tools: Control = main.screen.overlays.overlay.tools
	# Assert: the map icon, the deck (owner, 18 Dec 2026, #4), then the appendix, as on the rewards.
	var names := tools.get_children().map(func(c): return String(c.name))
	assert_array(names).is_equal(["ViewMapTool", "ViewDeckTool", "AppendixTool"])
	# Act
	(tools.find_child("ViewMapTool", false, false) as BaseButton).pressed.emit()
	# Assert: the read-only map, the first floor still locked, a Draft button back that returns to the draft.
	var peek := main.find_child("CampaignMapPeek", false, false) as CampaignMapScreen
	assert_object(peek).is_not_null()
	assert_bool(peek.peek).is_true()
	assert_array(peek.run.reachable()).is_empty()
	var back := peek.find_child("RewardsButton", true, false) as GiltIconButton
	assert_str(back.tooltip_text).is_equal("Draft")
	back.pressed.emit()
	assert_bool(main.screen.visible).is_true()


func test_leaving_to_the_menu_drops_the_run_being_played() -> void:
	# Arrange: a run being played.
	main.campaign_flow.start_new("DROPRUN2")
	assert_bool(await _wait_until(func(): return main.campaign_flow.run != null, 4.0)).is_true()
	# Act
	main.show_menu()
	# Assert: no run is current, so a pending fight end (Defeat after its hold) finds nothing to show.
	assert_object(main.campaign_flow.run).is_null()


# ---------------------------------------------------------------- leaving a room (owner, 9 Dec 2026)

## A run of seed `code` on its map with a small deck, `hp` and `gold`, saved; returns it once the map has settled (a
## frame: its deferred after-room step runs before a room is entered, as in play).
func _run_on_map(code: String, hp: int = 60, gold: int = 0) -> CampaignRun:
	var run := CampaignRun.create(code)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	run.hp = hp
	run.gold = gold
	main.campaign_flow.show_map(run)
	await await_idle_frame()
	return run


## Starts room `id` of `run` as the map would (a fight or a rest) and waits for its game screen.
func _play_room(run: CampaignRun, id: int, kind: String) -> bool:
	run.current = id
	main.campaign_flow.play_room(run, id, kind)
	return await _wait_until(func(): return main.screen != null and main.local_host != null, 4.0)


## The first room of `kind` on `run`'s map.
func _first(run: CampaignRun, kind: String) -> int:
	for r in run.map["rooms"]:
		if String(r["kind"]) == kind:
			return int(r["id"])
	return -1


func _leave_with(choice: String) -> void:
	main.screen.menu.item("return").pressed.emit()
	var d: ConfirmDialog = main.screen.leave.dialog()
	assert_object(d).is_not_null()
	assert_bool(d.press(choice)).override_failure_message(choice).is_true()


func test_leaving_a_campaign_duel_ends_the_run() -> void:
	# Arrange: a fight under way.
	var run := await _run_on_map("DUELLEAV")
	assert_bool(await _play_room(run, run.reachable()[0], "combat")).is_true()
	assert_str(main.local_host.series.stage).is_equal(Series.STAGE_GAME)
	# Act
	_leave_with("Abandon and leave")
	# Assert: the run's save is gone (no retry from the map) and the main menu shows.
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_bool(await _wait_until(func(): return main.menu is MainMenu, 4.0)).is_true()
	assert_object(main.campaign_flow.run).is_null()


func test_leaving_won_fight_rewards_keeps_the_win_and_gold_and_burns_the_room() -> void:
	# Arrange: a won fight on its rewards; the beaten deck's card taken, then one card removed (100 gold).
	var run := await _run_on_map("WINLEAVE", 41, 50)
	var id: int = run.reachable()[0]
	assert_bool(await _play_room(run, id, "combat")).is_true()
	var host: LocalHost = main.local_host
	host.handle(1, {"t": "concede"})
	assert_str(host.series.stage).is_equal(Series.STAGE_REWARDS)
	host.handle(0, {"t": "reward_add", "index": 0})
	host.handle(0, {"t": "reward_remove", "deck_index": 0})
	var gold := host.series.campaign_gold
	var deck: Array = host.series.decks[0].duplicate()
	var hp := host.series.campaign_hp
	# Act
	_leave_with("Save and leave")
	# Assert: saved with the room done, what was bought and the gold left.
	var saved := CampaignRun.load_saved()
	assert_object(saved).is_not_null()
	assert_int(saved.position).is_equal(id)
	assert_array(saved.visited).contains([id])
	assert_int(saved.just_done).is_equal(id)
	assert_int(saved.gold).is_equal(gold)
	assert_int(gold).is_equal(50 + int(run.cfg["gold"]["combat"]) - int(run.cfg["reward_costs"]["remove"]))
	assert_array(saved.deck).is_equal(deck)
	assert_int(saved.hp).is_equal(hp)
	assert_bool(await _wait_until(func(): return main.menu is MainMenu and not UiProbe.fading(main), 4.0)).is_true()
	# Resuming lands on the map, the room burned (just done) and the next floor reachable.
	main.campaign_flow.show_map(CampaignRun.load_saved())
	assert_bool(main.menu is CampaignMapScreen).is_true()
	assert_int(main.campaign_flow.run.just_done).is_equal(id)
	assert_bool(main.campaign_flow.run.reachable().all(func(r): return int(main.campaign_flow.run.room(r)["tier"]) == int(main.campaign_flow.run.room(id)["tier"]) + 1)).is_true()


func test_leaving_won_fight_rewards_with_the_card_offer_open_still_saves() -> void:
	# Arrange: a won fight, the beaten deck's card offer still waiting for a pick.
	var run := await _run_on_map("OFFRLEAV")
	var id: int = run.reachable()[0]
	assert_bool(await _play_room(run, id, "combat")).is_true()
	main.local_host.handle(1, {"t": "concede"})
	var gold: int = main.local_host.series.campaign_gold
	# Act
	_leave_with("Save and leave")
	# Assert: the offer is dropped, the room done, the gold kept.
	var saved := CampaignRun.load_saved()
	assert_int(saved.just_done).is_equal(id)
	assert_int(saved.gold).is_equal(gold)
	assert_array(saved.deck).is_equal([1, 2, 3, 4, 5])


func test_leaving_a_rest_saves_it_with_what_was_bought() -> void:
	# Arrange: a rest at 30 HP with 500 gold; Heal bought.
	var run := await _run_on_map("RESTLEAV", 30, 500)
	var id := _first(run, "rest")
	assert_int(id).is_not_equal(-1)
	assert_bool(await _play_room(run, id, "rest")).is_true()
	main.local_host.handle(0, {"t": "reward_heal"})
	var hp: int = main.local_host.series.campaign_hp
	var gold: int = main.local_host.series.campaign_gold
	assert_int(hp).is_greater(30)
	# Act
	_leave_with("Save and leave")
	# Assert
	var saved := CampaignRun.load_saved()
	assert_int(saved.just_done).is_equal(id)
	assert_int(saved.hp).is_equal(hp)
	assert_int(saved.gold).is_equal(gold)
	assert_int(gold).is_equal(500 - int(run.cfg["rest_costs"]["heal"]))   # the rest site's price (10 Dec 2026 b)


## Owner, 10 Dec 2026: the opening draft's Your draft box shows larger cards, three to a row (a series draft keeps four).
func test_the_opening_drafts_your_draft_box_shows_three_larger_cards_to_a_row() -> void:
	# Arrange: the opening draft, one card picked.
	assert_bool(await _new_run_on_map("THREEROW")).is_true()
	assert_bool(await _click_draft_node()).is_true()
	main.local_host.handle(0, {"t": "draft_category", "category": "unit"})
	main.local_host.handle(0, {"t": "draft_pick", "index": 0})
	assert_bool(await _wait_until(func(): return main.screen.find_child("YourDraft", true, false) != null and not UiProbe.fading(main), 4.0)).is_true()
	await await_idle_frame()
	# Assert
	var grid := main.screen.find_child("YourDraft", true, false) as DeckCardGrid
	assert_int(grid.columns).is_equal(DraftView.CAMPAIGN_DRAFT_COLS)
	assert_int(DraftView.CAMPAIGN_DRAFT_COLS).is_equal(3)
	var four := DeckCardGrid.tile_size_for(SeriesPanel.INNER_W - 18.0, DeckCardGrid.COLS, grid.gap)
	assert_float(grid.tile_size.x).is_greater(four.x)
	# Three of them fill the box's width.
	assert_float(grid.tile_size.x * 3.0 + grid.gap * 2.0).is_less_equal(grid.size.x + 0.5)
	assert_float(grid.tile_size.x * 4.0 + grid.gap * 3.0).is_greater(grid.size.x)
