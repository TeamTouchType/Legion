extends GdUnitTestSuite
## The live match screen for the owner's second list of 7 Dec 2026 (design/ui-feedback-2026-12-07b.md), B16: a
## hovered hand card grows to FieldGeo.HAND_HOVER and the other hand cards slide away from it; they close up again
## when the hover ends; a card selected with its action row open keeps the hand spread; the grown card stays whole
## inside the hand's room.

const DIR := "user://test_saves_cards_board_1207b"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = false   # the real eases (spread, rise, return); the tests wait them out


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


func _screen() -> GameScreen:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 13, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 4:
		await await_idle_frame()
	return gs


func _xs(gs: GameScreen) -> Array:
	return gs.hand.order.map(func(u): return (gs.hand.items[u]["holder"] as Control).position.x)


func test_hovering_a_hand_card_spreads_the_others_and_ending_it_closes_them() -> void:
	# Arrange
	var gs := await _screen()
	var n := gs.hand.order.size()
	assert_int(n).is_greater_equal(3)
	var rest := _xs(gs)
	var h := n / 2
	# Act
	gs.hover.debug_hover_hand(h)
	await get_tree().create_timer(0.6).timeout
	var spread := _xs(gs)
	# Assert: the hovered card stays; the others moved away from it.
	assert_int(gs.hand.lifted_uid()).is_equal(int(gs.hand.order[h]))
	assert_float(float(spread[h])).is_equal_approx(float(rest[h]), 0.5)
	for i in n:
		if i < h:
			assert_float(float(spread[i])).is_less(float(rest[i]) - 1.0)
		elif i > h:
			assert_float(float(spread[i])).is_greater(float(rest[i]) + 1.0)
	var w: CardWidget = gs.hover.hv["w"]
	assert_vector(w.size).is_equal_approx(FieldGeo.HAND_HOVER, Vector2(0.5, 0.5))
	# Act: the hover ends.
	gs.hover.debug_clear()
	await get_tree().create_timer(0.6).timeout
	# Assert: back together, at rest size.
	assert_int(gs.hand.lifted_uid()).is_equal(-1)
	var back := _xs(gs)
	for i in n:
		assert_float(float(back[i])).is_equal_approx(float(rest[i]), 0.5)


func test_a_selected_hand_card_keeps_the_hand_spread_until_deselected() -> void:
	# Arrange
	var gs := await _screen()
	var rest := _xs(gs)
	var uid: int = gs.hand.order[0]
	# Act
	gs.selection.select(uid)
	await get_tree().create_timer(0.6).timeout
	# Assert
	assert_int(gs.hand.lifted_uid()).is_equal(uid)
	assert_float(float(_xs(gs)[1])).is_greater(float(rest[1]) + 1.0)
	# Act: deselect.
	gs.selection.deselect()
	await get_tree().create_timer(0.6).timeout
	assert_int(gs.hand.lifted_uid()).is_equal(-1)
	assert_float(float(_xs(gs)[1])).is_equal_approx(float(rest[1]), 0.5)


func test_a_lifted_end_card_stays_inside_the_hand_room() -> void:
	var gs := await _screen()
	var room := gs.hand.room_x()
	for i in [0, gs.hand.order.size() - 1]:
		gs.hover.debug_hover_hand(i)
		await get_tree().create_timer(0.6).timeout
		var tr := gs.hover.target_rect(gs.hover.hv)
		assert_float(tr.position.x).is_greater_equal(room.x - 0.5)
		assert_float(tr.end.x).is_less_equal(room.y + 0.5)
		assert_float(tr.end.y).is_less_equal(gs.size.y - FieldGeo.HAND_HOVER_BOTTOM + 0.5)
		gs.hover.debug_clear()
		await await_idle_frame()


func test_lift_shift_keeps_a_card_at_the_room_edge_whole() -> void:
	var gs := await _screen()
	var room := gs.hand.room_x()
	var half := FieldGeo.HAND_HOVER.x / 2.0
	# A card resting against the right edge shifts left until its grown box fits; a middle card does not move.
	var x_right := room.y - FieldGeo.HAND_REST.x
	var c := x_right + FieldGeo.HAND_REST.x / 2.0 + gs.hand.lift_shift(x_right)
	assert_float(c + half).is_less_equal(room.y - GameHoverController.HAND_EDGE_GAP + 0.01)
	assert_float(gs.hand.lift_shift((room.x + room.y) / 2.0)).is_equal(0.0)
