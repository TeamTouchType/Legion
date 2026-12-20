extends GdUnitTestSuite
## Owner, 11 Dec 2026. On the real GameScreen bound to a LocalHost:
## #27 "If you hover a card in your hand and then quickly hover a card on the field, the hand cards don't return to their
## resting state": a hover that jumps straight from a hand card to a field card leaves the hand at rest.
## #18 / #26 were taken back the same day ("selected cards in the hand should remain large with the buttons available to
## be clicked"): a selected hand card stays lifted with its action row while another card is hovered, and a fast exit
## to the field leaves it so.

const FastWait := preload("res://tests/helpers/fast_wait.gd")

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	UIStyle.reduce_motion = false
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	gs.skip_effects()
	await await_idle_frame()


func after_test() -> void:
	UIStyle.reduce_motion = false


## Two playable Basic units in my hand (so each has an action row); returns their uids.
func _two_playable() -> Array:
	var a := TB.card(m, m.active, TB.WATER)
	var b := TB.card(m, m.active, TB.FIRE)
	m.players[m.active]["ap"] = 9
	host.broadcast()
	await await_idle_frame()
	return [a, b]


func _w(uid: int) -> CardWidget:
	return gs.hand.items[uid]["widget"]


func _settle() -> void:
	await FastWait.settle(0.6)


func test_a_selected_card_stays_large_with_its_row_while_another_card_is_hovered() -> void:
	# Arrange: card A selected (lifted, its row open).
	var ids: Array = await _two_playable()
	var a: int = ids[0]
	var b: int = ids[1]
	gs.selection.select(a)
	await _settle()
	assert_float(_w(a).lift_k).is_greater(1.2)
	assert_object(gs.action_row.stack).is_not_null()
	# Act: the pointer moves on to card B.
	gs.hover.debug_hover_hand(gs.hand.order.find(b))
	await _settle()
	# Assert: both large; A still selected with its row where it was; the hand spread round B.
	assert_float(_w(b).lift_k).is_greater(1.2)
	assert_float(_w(a).lift_k).is_greater(1.2)
	assert_int(gs.selected_uid).is_equal(a)
	assert_object(gs.action_row.stack).is_not_null()
	var lifted := gs.hover.target_rect(gs.selection.item_for_uid(a))
	assert_float(lifted.position.y - gs.action_row.stack_rect().end.y).is_between(0.0, 12.0)   # still on A
	var rr := gs.action_row.stack_rect()   # over A (kept on the play field at its edge)
	assert_bool(rr.position.x <= lifted.get_center().x and rr.end.x >= lifted.get_center().x).is_true()
	assert_int(gs.hand.lifted_uid()).is_equal(b)
	# Act: the hover ends: A stays large, the hand spread round it again.
	gs.hover.debug_clear()
	await _settle()
	assert_float(_w(a).lift_k).is_greater(1.2)
	assert_float(_w(b).lift_k).is_equal_approx(1.0, 0.01)
	assert_int(gs.hand.lifted_uid()).is_equal(a)
	assert_object(gs.action_row.stack).is_not_null()


# ---------------------------------------------------------------- owner, 11 Dec 2026 (#27): a fast exit to the field

## A unit of mine on the field (slot 1) and a full hand; returns the unit's uid.
func _field_unit() -> int:
	var u := TB.unit(m, m.active, TB.WATER, 1)
	host.broadcast()
	await await_idle_frame()
	return u


## [x, rotation] of every hand card's holder, in hand order.
func _hand_pose() -> Array:
	return gs.hand.order.map(func(u): return [(gs.hand.items[u]["holder"] as Control).position.x, (gs.hand.items[u]["holder"] as Control).rotation])


func _assert_hand_at_rest(rest: Array) -> void:
	assert_int(gs.hand.lifted_uid()).is_equal(-1)
	assert_int(gs.hand.spread_uid).is_equal(-1)
	var now := _hand_pose()
	for i in gs.hand.order.size():
		var w := _w(int(gs.hand.order[i]))
		assert_float(w.lift_k).override_failure_message("card %d still grown" % i).is_equal_approx(1.0, 0.01)
		assert_float(float(now[i][0])).override_failure_message("card %d still spread" % i).is_equal_approx(float(rest[i][0]), 0.5)
		assert_float(float(now[i][1])).override_failure_message("card %d still upright" % i).is_equal_approx(float(rest[i][1]), 0.01)


func test_hovering_a_field_card_straight_from_a_hand_card_settles_the_hand() -> void:
	# Arrange: the hand at rest, then a hand card hovered (the hand spreads round it).
	await _field_unit()
	await _settle()
	var rest := _hand_pose()
	gs.hover.debug_hover_hand(gs.hand.order.size() / 2)
	await _settle()
	assert_int(gs.hand.lifted_uid()).is_not_equal(-1)
	# Act: in one step the hover jumps onto my field card (no moment with nothing hovered).
	gs.hover.debug_hover_slot(gs.me(), "unit", 1)
	await _settle()
	# Assert: the field card is hovered; the hand closed up, every card at rest.
	assert_str(String(gs.hover.hv.get("kind", ""))).is_not_equal("hand")
	_assert_hand_at_rest(rest)


## Holds the pointer at `at` for `secs`: the hover follows it every frame (the screen's own per-frame update reads the
## real pointer, so it is held off with `forced`).
func _point(at: Vector2, secs: float) -> void:
	var t := 0.0
	while t < secs:
		gs.hover.forced = true
		gs.hover.update(at)
		await get_tree().process_frame
		t += get_process_delta_time()


func test_a_pointer_jump_from_a_hand_card_to_a_field_card_settles_the_hand() -> void:
	# Arrange: the pointer on a hand card (its uncovered left part).
	await _field_unit()
	await _settle()
	var rest := _hand_pose()
	var h := gs.hand.order.size() / 2
	var hr := (gs.hand.items[gs.hand.order[h]]["holder"] as Control).get_global_rect()
	await _point(hr.position + Vector2(hr.size.x * 0.2, hr.size.y * 0.5), 0.5)
	assert_int(gs.hand.lifted_uid()).is_not_equal(-1)
	# Act: on the very next frame the pointer is over my field card.
	var field: Control = gs.board.slot_item(gs.me(), "unit", 1)["holder"]
	await _point(field.get_global_rect().get_center(), 0.7)
	# Assert
	assert_str(String(gs.hover.hv.get("kind", ""))).is_not_equal("hand")
	_assert_hand_at_rest(rest)


func test_a_fast_exit_to_the_field_keeps_the_selected_card_large_and_drops_the_hovered_one() -> void:
	# Arrange: A selected (the hand spread round it), then B hovered.
	await _field_unit()
	var ids: Array = await _two_playable()
	var a: int = ids[0]
	var b: int = ids[1]
	gs.selection.select(a)
	await _settle()
	var with_sel := _hand_pose()
	gs.hover.debug_hover_hand(gs.hand.order.find(b))
	await _settle()
	# Act: straight onto my field card.
	gs.hover.debug_hover_slot(gs.me(), "unit", 1)
	await _settle()
	# Assert: "rest" with a selection: A large with its row, B back down, the hand spread round A as before.
	assert_float(_w(a).lift_k).is_greater(1.2)
	assert_float(_w(b).lift_k).is_equal_approx(1.0, 0.01)
	assert_int(gs.hand.lifted_uid()).is_equal(a)
	assert_int(gs.hand.spread_uid).is_equal(a)
	assert_object(gs.action_row.stack).is_not_null()
	var now := _hand_pose()
	for i in gs.hand.order.size():
		assert_float(float(now[i][0])).override_failure_message("card %d" % i).is_equal_approx(float(with_sel[i][0]), 0.5)
