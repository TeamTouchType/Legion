extends GdUnitTestSuite
## Owner feedback of 18 Dec 2026 through the real Main scene: the map seen from the draft and from a fight's rewards
## (#3, #11, #12), the bar's icons in the same places on both (#4), and what Save and leave on the rewards gives.

## The waits of these flows (fades, presentations, timers) run this many times faster than in play; they all still run.
const SPEED := 4.0

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	Engine.time_scale = SPEED
	SeriesStore.DIR = "user://test_saves_campaign_1218_flow"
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


func _tools() -> Control:
	return main.screen.overlays.overlay.tools


func _peek() -> CampaignMapScreen:
	(_tools().find_child("ViewMapTool", false, false) as BaseButton).pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	return main.find_child("CampaignMapPeek", false, false) as CampaignMapScreen


func _release(node: MapRoom) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	node._gui_input(ev)


## A new run's opening draft, its page shown.
func _draft(code: String) -> bool:
	main.campaign_flow.start_new(code)
	if not await _wait_until(func(): return main.menu is CampaignMapScreen and not UiProbe.fading(main), 4.0):
		return false
	_release((main.menu as CampaignMapScreen).draft_node)
	return await _wait_until(func(): return main.screen != null and not UiProbe.fading(main) \
		and _tools().find_child("ViewMapTool", false, false) != null, 5.0)


## A won fight of a small run, its rewards shown; returns the room's id.
func _rewards(code: String) -> int:
	var run := CampaignRun.create(code)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	run.gold = 300
	main.campaign_flow.show_map(run)
	await await_idle_frame()
	var id: int = run.reachable()[0]
	main.campaign_flow.enter_room(run, id)
	await _wait_until(func(): return main.local_host != null and main.screen != null and not UiProbe.fading(main), 5.0)
	main.local_host.handle(1, {"t": "concede"})
	await _wait_until(func(): return _tools().find_child("ViewMapTool", false, false) != null, 14.0)
	return id


## Draft (or present) and map icon, deck, book and menu: the same places on the page and on its map.
func _assert_same_places(page: Array, map: CampaignMapScreen) -> void:
	var names := ["RewardsButton", "DeckButton", "AppendixButton", "MenuButton"]
	for i in names.size():
		var on_map := (map.find_child(names[i], true, false) as Control).get_global_rect()
		var on_page: Rect2 = page[i]
		assert_vector(on_map.get_center()).override_failure_message("%s: page %s, map %s" % [names[i], on_page, on_map]) \
			.is_equal_approx(on_page.get_center(), Vector2(0.6, 0.6))


func _page_rects() -> Array:
	var out := []
	for n in ["ViewMapTool", "ViewDeckTool", "AppendixTool"]:
		var c := _tools().find_child(n, false, false) as Control
		out.append(c.get_global_rect() if c != null else Rect2())
	out.append(main.screen.overlays.overlay.cog.get_global_rect())
	return out


func test_the_draft_bar_keeps_the_deck_and_the_icons_do_not_move_to_the_map_and_back() -> void:
	assert_bool(await _draft("SAMEPLCE")).is_true()
	await await_idle_frame()
	var names := _tools().get_children().map(func(c): return String(c.name))
	assert_array(names).is_equal(["ViewMapTool", "ViewDeckTool", "AppendixTool"])
	var page := _page_rects()
	_assert_same_places(page, await _peek())


func test_the_draft_decks_button_opens_the_cards_drafted_so_far_on_both_screens() -> void:
	assert_bool(await _draft("DECKDRAF")).is_true()
	main.local_host.handle(0, {"t": "draft_pick", "index": 0})
	await await_idle_frame()
	assert_int((main.local_host.series.draft[0]["picked"] as Array).size()).is_equal(1)
	(_tools().find_child("ViewDeckTool", false, false) as BaseButton).pressed.emit()
	await await_idle_frame()
	var m := main.screen.find_child("DeckModal", true, false) as GiltModal
	assert_object(m).is_not_null()
	assert_int(m.find_children("*", "CardWidget", true, false).size()).is_equal(1)
	m.close()
	var peek := await _peek()
	var m2 := peek.show_deck()
	assert_int(m2.find_children("*", "CardWidget", true, false).size()).is_equal(1)
	# The view never gives the real run a deck: it is still in its draft.
	assert_bool(main.campaign_flow.run.deck.is_empty()).is_true()
	assert_bool(main.campaign_flow.run.drafting()).is_true()


func test_the_draft_decks_button_with_no_pick_shows_the_empty_deck() -> void:
	assert_bool(await _draft("EMPTYDRF")).is_true()
	(_tools().find_child("ViewDeckTool", false, false) as BaseButton).pressed.emit()
	await await_idle_frame()
	assert_object(main.screen.find_child("EmptyState", true, false)).is_not_null()


func test_the_maps_draft_card_returns_to_the_same_draft_with_its_picks() -> void:
	assert_bool(await _draft("BACKDRAF")).is_true()
	main.local_host.handle(0, {"t": "draft_pick", "index": 0})
	var host: LocalHost = main.local_host
	var peek := await _peek()
	_release(peek.draft_node)
	await await_idle_frame()
	assert_bool(main.screen.visible).is_true()
	assert_object(main.local_host).is_same(host)
	assert_int((host.series.draft[0]["picked"] as Array).size()).is_equal(1)


func test_the_map_from_the_rewards_shows_the_room_with_the_present_and_leads_back() -> void:
	var id := await _rewards("PRESENTS")
	var page := _page_rects()
	var peek := await _peek()
	_assert_same_places(page, peek)
	var node: MapRoom = peek.rooms[id]
	assert_str(node.frame.mark).is_equal("gift")
	assert_bool(node.visited).is_false()
	_release(node)
	await await_idle_frame()
	assert_bool(main.screen.visible).is_true()
	assert_str(main.local_host.series.stage).is_equal(Series.STAGE_REWARDS)
	# Seen again after a purchase: still the present.
	main.local_host.handle(0, {"t": "reward_claim", "index": 0})
	await await_idle_frame()
	peek = await _peek()
	assert_str((peek.rooms[id] as MapRoom).frame.mark).is_equal("gift")


func test_finishing_the_rewards_opens_the_map_unburnt_then_burns_and_checks() -> void:
	var id := await _rewards("BURNLATE")
	Engine.time_scale = 1.0   # the room is seen before its burn starts
	main.local_host.handle(0, {"t": "leave_room"})
	assert_bool(await _wait_until(func(): return main.menu is CampaignMapScreen, 5.0)).is_true()
	var node: MapRoom = (main.menu as CampaignMapScreen).rooms[id]
	assert_str(node.frame.mark).is_equal("gift")
	assert_bool(node.visited).is_false()
	assert_bool(await _wait_until(func(): return node.frame.mark == "check", 6.0)).is_true()
	assert_bool(node.visited).is_true()
