extends GdUnitTestSuite
## The board layout of the owner's 7 Dec 2026 feedback (design/ui-feedback-2026-12-07.md): F2 piles and Power
## zones are exactly a card; F12 the Trap / Spell zone is the card on its side; F6 the right panel is a little
## wider and the field moves left; O32 the board scales to fill the field room between thin margins and the
## resting hand is smaller than the hovered one (today's size); O33 the table art covers its room (since D15 the
## room left of the right-hand panels); F3 the opponent's hand tips fan about the board's centre line along the top edge.

## E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (764:1080 before).
const CARD_ASPECT := 2.0 / 3.0
## Logical window sizes (the window stretches from 1600 x 1000 with "expand").
const SIZES := [Vector2(1600, 1000), Vector2(2240, 1000), Vector2(1600, 1200), Vector2(1778, 1000)]


func after_test() -> void:
	UIStyle.reduce_motion = false


func test_piles_and_power_zones_are_exactly_a_card() -> void:
	for z in ["draw", "extra", "spent", "exhaust"]:
		for mine in [true, false]:
			var r := FieldGeo.pile_rect(mine, z)
			assert_vector(r.size).is_equal(FieldGeo.CARD)
	var pw := FieldGeo.power_rect(true, Vector2i(1, 1))
	assert_vector(pw.size).is_equal(FieldGeo.CARD)
	assert_float(FieldGeo.CARD.x / FieldGeo.CARD.y).is_equal_approx(CARD_ASPECT, 0.002)


func test_trap_zone_is_the_card_on_its_side() -> void:
	var r := FieldGeo.trap_rect(true, 1)
	# F12: as tall as a card is wide (it was 76 px, far thinner than the card).
	assert_float(r.size.y).is_equal_approx(FieldGeo.CARD.x, 0.01)
	assert_float(r.size.y / r.size.x).is_equal_approx(CARD_ASPECT, 0.003)
	assert_vector(FieldGeo.SET_CARD).is_equal(Vector2(FieldGeo.CARD.y, FieldGeo.CARD.x))


func test_zones_never_overlap_at_scale_one() -> void:
	var rects := []
	for mine in [true, false]:
		for s in 6:
			rects.append(FieldGeo.unit_rect(mine, s))
		for s in 3:
			rects.append(FieldGeo.trap_rect(mine, s))
		for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			rects.append(FieldGeo.power_rect(mine, c))
		for z in ["draw", "extra", "spent", "exhaust"]:
			rects.append(FieldGeo.pile_rect(mine, z))
	for i in rects.size():
		assert_bool(FieldGeo.board_rect().grow(0.01).encloses(rects[i])).is_true()
		for j in range(i + 1, rects.size()):
			assert_bool((rects[i] as Rect2).intersects(rects[j])).override_failure_message("%s overlaps %s" % [rects[i], rects[j]]).is_false()


func test_right_panel_is_wider_and_field_moves_left() -> void:
	# F6: the sidebar panels were 312 px from x 1268; the field's centre line was at x 780.
	assert_float(FieldGeo.SIDE_PANEL_W).is_greater(312.0)
	assert_float(FieldGeo.SIDE_X).is_less(1268.0)
	var mid := FieldGeo.board_origin(1600, 1000).x + FieldGeo.MID * FieldGeo.board_scale(1600, 1000)
	assert_float(mid).is_less(780.0)


func test_board_fills_the_field_room_with_thin_margins() -> void:
	for sz in SIZES:
		var w: float = sz.x
		var h: float = sz.y
		var k := FieldGeo.board_scale(w, h)
		var o := FieldGeo.board_origin(w, h)
		var board := Rect2(o, Vector2(FieldGeo.BOARD_W, FieldGeo.BOARD_H) * k)
		var room := FieldGeo.field_room(w, h)
		# Inside the room, clear of the left column and the sidebar by at least the thin margin.
		assert_float(board.position.x - room.position.x).is_greater_equal(FieldGeo.FIELD_SIDE_MARGIN - 1.0)
		assert_float(room.end.x - board.end.x).is_greater_equal(FieldGeo.FIELD_SIDE_MARGIN - 1.0)
		# Above my resting hand and under the opponent's hand tips.
		assert_float(board.position.y).is_greater_equal(FieldGeo.OPP_TIP)
		assert_float(board.end.y).is_less_equal(FieldGeo.hand_top(h) + 0.5)
		# Uses the room fully: one of the two directions is tight (within 2 px of the margins).
		var br := FieldGeo.board_room(w, h)
		var tight := absf(board.size.x - br.size.x) < 2.0 or absf(board.size.y - br.size.y) < 2.0
		assert_bool(tight).override_failure_message("board %s in room %s at %s" % [board, br, sz]).is_true()
		# Centred in the room.
		assert_float(board.get_center().x).is_equal_approx(room.get_center().x, 1.0)


func test_board_grows_on_the_base_window() -> void:
	# O32: the reclaimed hand room goes to the board (it was drawn at scale 1). E2 (owner, 7 Dec 2026, 2:3): the
	# taller board is height-bound and scales under 1, but its cards still stand taller than the old 133.9 px
	# token drawn at scale 1.
	assert_float(FieldGeo.board_scale(1600, 1000) * FieldGeo.CARD.y).is_greater(133.9)
	assert_float(FieldGeo.board_scale(1600, 1200)).is_greater(FieldGeo.board_scale(1600, 1000))


func test_resting_hand_is_smaller_and_grows_past_the_old_size() -> void:
	# O32: rest small. B16 (second list of 7 Dec): hovered = 30% over the old hand card (152.8 x 216).
	assert_float(FieldGeo.HAND_REST.x).is_less(FieldGeo.HAND_CARD.x)
	assert_float(FieldGeo.HAND_REST.x / FieldGeo.HAND_REST.y).is_equal_approx(CARD_ASPECT, 0.003)
	assert_vector(FieldGeo.HAND_CARD).is_equal(Vector2(152.8, 229.2))   # E2 (2:3; 216 tall before)
	assert_vector(FieldGeo.HAND_HOVER).is_equal_approx(FieldGeo.HAND_CARD * 1.3, Vector2(0.01, 0.01))
	assert_vector(FieldGeo.HAND_REST * GameHoverController.HAND_SCALE).is_equal_approx(FieldGeo.HAND_HOVER, Vector2(0.5, 0.5))
	# The middle card's rise keeps the grown card on screen.
	var centre := FieldGeo.HAND_TOP + FieldGeo.HAND_REST.y / 2.0 + GameHoverController.HAND_LIFT
	assert_float(centre + FieldGeo.HAND_HOVER.y / 2.0).is_less_equal(1000.0 - FieldGeo.HAND_HOVER_BOTTOM + 0.01)
	assert_float(centre - FieldGeo.HAND_HOVER.y / 2.0).is_greater(0.0)


func test_table_art_covers_the_free_room_right_aligned_to_the_panels() -> void:
	# D15 (owner 7 Dec, third list) replaced O33's centring on the field room: the art covers the room left of
	# the right-hand panels with its right edge on their edge (ui_feedback_2026_12_07c_board_test).
	var tex := Vector2(2967, 2156)
	for sz in SIZES:
		var room := GameBoardView.free_room(sz.x, sz.y)
		var ar := GameBoardView.art_rect(room, tex)
		assert_bool(ar.grow(0.01).encloses(room)).is_true()
		assert_float(ar.end.x).is_equal_approx(room.end.x, 0.01)
		assert_float(ar.get_center().y).is_equal_approx(room.get_center().y, 0.01)
		assert_float(ar.size.x / ar.size.y).is_equal_approx(tex.x / tex.y, 0.001)
	# O33 regression: on the base window the art still does not run past the screen's top and bottom (it was
	# scaled to cover the whole 1600 x 1000 window, 1162 px tall).
	var base := GameBoardView.art_rect(GameBoardView.free_room(1600, 1000), tex)
	assert_float(base.size.y).is_equal_approx(1000.0, 0.01)
	assert_float(base.position.y).is_equal_approx(0.0, 0.01)


func test_vignette_centres_on_the_board() -> void:
	var focus := Rect2(331, 38, 876, 790)
	var uv := FieldShade.vignette_uv(focus, Vector2(1600, 1000))
	assert_vector(uv["centre"]).is_equal_approx(focus.get_center() / Vector2(1600, 1000), Vector2(0.0001, 0.0001))


func test_opponent_hand_fans_about_the_centre_line_showing_only_tips() -> void:
	UIStyle.reduce_motion = false
	var n := 6
	var step := OppHandFan.fan_step(n, 950.0)
	var first := OppHandFan.card_place(0, n, step, 400.0)
	var last := OppHandFan.card_place(n - 1, n, step, 400.0)
	# Symmetric about the centre line, mirrored turns.
	assert_float(((first["c"] as Vector2).x + (last["c"] as Vector2).x) / 2.0).is_equal_approx(400.0, 0.01)
	assert_float(float(first["rot"])).is_equal_approx(-float(last["rot"]), 0.0001)
	# Only the tips: no card shows more than OPP_TIP px, the end cards a little less (the arc).
	for i in n:
		var y: float = (OppHandFan.card_place(i, n, step, 400.0)["c"] as Vector2).y
		assert_float(y).is_less_equal(FieldGeo.OPP_TIP)
		assert_float(y).is_greater(0.0)
	assert_float((first["c"] as Vector2).y).is_less((OppHandFan.card_place(3, n, step, 400.0)["c"] as Vector2).y)


func test_opponent_hand_squeezes_to_fit() -> void:
	var step := OppHandFan.fan_step(10, 400.0)
	assert_float(OppHandFan.fan_width(10, step)).is_less_equal(400.0 - 2.0 * OppHandFan.END_PAD + 0.01)
	assert_float(OppHandFan.fan_step(3, 950.0)).is_equal(FieldGeo.OPP_SPREAD)
