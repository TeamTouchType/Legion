extends GdUnitTestSuite
## The live match screen laid out for the owner's 7 Dec 2026 feedback (design/ui-feedback-2026-12-07.md): F6 /
## O32 the board fills the field room between the left column and the wider sidebar, every field card drawn
## at the board's scale; F12 a set card fills its Trap / Spell zone; F3 the opponent's hand tips sit along the
## top, centred on the board's centre line like my hand; O32 a hovered hand card grows (B16 of the second list:
## to FieldGeo.HAND_HOVER, 30% over the old hand size) and stays on screen; O33 the table art is centred on the field room.

const DIR := "user://test_saves_board_1207"
const SIZES := [Vector2(1600, 1000), Vector2(2240, 1000)]


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true   # instant motion: the tests read settled states


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


func _screen(sz: Vector2) -> Array:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 13, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 4:
		await await_idle_frame()
	return [gs, host]


func _set_trap(m: MatchEngine, p: int, slot: int) -> void:
	var trap := m._create_instance(192, p)
	m.cards[trap]["zone"] = "backrow"
	m.cards[trap]["slot"] = slot
	m.cards[trap]["ctl"] = p
	m.cards[trap]["set_turn"] = m.turn - 1
	m.players[p]["backrow"][slot] = trap


func test_every_zone_sits_in_the_field_room_clear_of_the_side_columns() -> void:
	for sz in SIZES:
		var gs: GameScreen = (await _screen(sz))[0]
		var room := gs.board.field_room()
		var side_x := gs.size.x - gs.sidebar_w
		assert_float(room.end.x).is_equal_approx(side_x, 0.5)
		for k in gs.board.slots:
			var r := (gs.board.slots[k]["zone_node"] as Control).get_global_rect()
			assert_float(r.position.x).is_greater_equal(FieldGeo.LEFT_COL_R + FieldGeo.FIELD_SIDE_MARGIN - 1.0)
			assert_float(r.end.x).is_less_equal(side_x - FieldGeo.FIELD_SIDE_MARGIN + 1.0)
		for side in 2:
			for z in gs.board.piles[side]:
				var pr := (gs.board.piles[side][z] as Control).get_global_rect()
				assert_vector(pr.size).is_equal_approx(FieldGeo.CARD * gs.board.board_scale(), Vector2(0.01, 0.01))


func test_the_sidebar_is_wider_than_the_design() -> void:
	var gs: GameScreen = (await _screen(SIZES[0]))[0]
	assert_float(gs.sidebar_w).is_equal(FieldGeo.SIDEBAR_W)
	assert_float(gs.sidebar.side_root.position.x).is_equal_approx(FieldGeo.SIDE_X, 0.5)


func test_field_cards_and_set_cards_are_drawn_at_the_board_scale() -> void:
	var pair := await _screen(SIZES[0])
	var gs: GameScreen = pair[0]
	var host: LocalHost = pair[1]
	var m: MatchEngine = host.series.game
	var me := gs.me()
	var uid := m._create_instance(1, me)
	m.cards[uid]["zone"] = "limbo"
	m.place_unit(uid, me, 1, "atk")
	_set_trap(m, me, 2)
	host.broadcast()
	for i in 3:
		await await_idle_frame()
	gs.skip_effects()
	var k := gs.board.board_scale()
	var unit: Dictionary = gs.board.slot_item(me, "unit", 1)
	var w: CardWidget = unit["widget"]
	assert_bool(w.visible).is_true()
	assert_vector(w.size).is_equal_approx(CardWidget.SIZES["board"] * k, Vector2(0.01, 0.01))
	# F12: the set card fills its zone (the zone is the card on its side).
	var trap: Dictionary = gs.board.slot_item(me, "backrow", 2)
	var tr := (trap["holder"] as Control).get_global_rect()
	var zr := (trap["zone_node"] as Control).get_global_rect()
	assert_float(tr.size.y).is_equal_approx(zr.size.y, 0.5)
	assert_float(absf(tr.get_center().x - zr.get_center().x)).is_less(0.6)


func test_opponent_hand_tips_sit_along_the_top_on_the_centre_line() -> void:
	for sz in SIZES:
		var gs: GameScreen = (await _screen(sz))[0]
		var fan := gs.board.opp_hand_box
		var r := fan.get_global_rect()
		assert_float(r.position.y).is_equal(0.0)
		assert_float(r.size.y).is_equal(FieldGeo.OPP_TIP)
		assert_float(r.position.x + fan.mid).is_equal_approx(gs.board.mid_x(), 0.5)
		assert_int(fan.count).is_equal(int(gs.pv(1 - gs.me())["counts"]["hand"]))
		# Draws fly to and from the tips.
		assert_float(gs.hand_anchor(1 - gs.me()).y).is_less(FieldGeo.OPP_TIP + 0.5)


func test_my_hand_is_centred_on_the_board_and_rests_small() -> void:
	var gs: GameScreen = (await _screen(SIZES[1]))[0]
	assert_bool(gs.hand.order.is_empty()).is_false()
	var first := (gs.hand.items[gs.hand.order[0]]["holder"] as Control).get_global_rect()
	var last := (gs.hand.items[gs.hand.order[-1]]["holder"] as Control).get_global_rect()
	assert_float((first.position.x + last.end.x) / 2.0).is_equal_approx(gs.board.mid_x(), 1.0)
	assert_vector(first.size).is_equal(FieldGeo.HAND_REST)
	assert_float(first.end.y).is_less_equal(gs.size.y + 30.0)


func test_a_hovered_hand_card_grows_to_the_hover_size_on_screen() -> void:
	var gs: GameScreen = (await _screen(SIZES[0]))[0]
	var n := gs.hand.order.size()
	for i in [0, n - 1]:
		gs.hover.debug_hover_hand(i)
		await get_tree().create_timer(0.2).timeout
		var tr := gs.hover.target_rect(gs.hover.hv)
		assert_vector(tr.size).is_equal_approx(FieldGeo.HAND_HOVER, Vector2(0.5, 0.5))   # B16: 30% over the old size
		assert_float(tr.end.y).is_less_equal(gs.size.y - FieldGeo.HAND_HOVER_BOTTOM + 0.5)
		var w: CardWidget = gs.hover.hv["w"]
		assert_vector(w.size).is_equal_approx(FieldGeo.HAND_HOVER, Vector2(0.5, 0.5))
		gs.hover.debug_clear()
		await await_idle_frame()


## D15 (owner 7 Dec 2026, third list) replaced O33's centring on the field room: the art covers everything left
## of the right-hand panels, its right edge on their edge.
func test_table_art_covers_the_room_left_of_the_panels() -> void:
	var gs: GameScreen = (await _screen(SIZES[1]))[0]
	var art := gs.board.table.get_child(0) as TextureRect
	var ar := art.get_global_rect()
	var free := GameBoardView.free_room(gs.size.x, gs.size.y)
	assert_float(ar.end.x).is_equal_approx(free.end.x, 1.0)
	assert_bool(ar.grow(1.0).encloses(free)).is_true()
	assert_bool(ar.grow(1.0).encloses(gs.board.field_room())).is_true()
