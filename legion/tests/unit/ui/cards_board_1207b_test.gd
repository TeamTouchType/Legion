extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list (design/ui-feedback-2026-12-07b.md), cards / board items: B16 the hand
## spreads round a bigger hovered card and closes up slower; B19 a set card's back lies on its side along the Trap /
## Spell zone (both players); B25 the unpayable cost gem's lighter grey (card_feedback_1207_test); B28 a selection
## shows only the pulsing corners; B29 a card growing under the pointer changes no border (the can-act blue stays).


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return 1


func _widget(v: Dictionary, kind: String = "hand", rot: bool = false) -> CardWidget:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(v, kind, "", rot)
	return w


func _xs(n: int, step: float, x0: float = 400.0) -> Array:
	var out := []
	for i in n:
		out.append(x0 + float(i) * step)
	return out


# ---------------------------------------------------------------- B16

func test_hover_size_is_thirty_percent_over_the_old_hover_size() -> void:
	assert_vector(FieldGeo.HAND_HOVER).is_equal_approx(FieldGeo.HAND_CARD * 1.3, Vector2(0.01, 0.01))
	assert_float(GameHoverController.HAND_SCALE).is_equal_approx(FieldGeo.HAND_HOVER.x / FieldGeo.HAND_REST.x, 0.0001)
	# The resting size stays the small one.
	assert_vector(FieldGeo.HAND_REST).is_equal(Vector2(110, 165))   # E2 (owner, 7 Dec 2026, 2:3; 155.5 before)


func test_the_return_is_slower_than_the_rise() -> void:
	assert_float(GameHoverController.HAND_OUT).is_greater(GameHoverController.HAND_IN * 1.5)
	assert_float(GameHandView.SPREAD_OUT).is_greater(GameHandView.SPREAD_IN * 1.5)


func test_no_lifted_card_leaves_the_hand_as_it_is() -> void:
	var xs := _xs(5, 92.0)
	assert_array(GameHandView.spread_x(xs, -1, 110.0, 0.0, 2000.0)).is_equal(xs)
	assert_array(GameHandView.spread_x([400.0], 0, 110.0, 0.0, 2000.0)).is_equal([400.0])


func test_the_other_cards_slide_away_from_the_lifted_one() -> void:
	var xs := _xs(7, 92.0)
	var h := 3
	var out := GameHandView.spread_x(xs, h, 110.0, 0.0, 2000.0)
	# The lifted card keeps its place; the left ones move left, the right ones right.
	assert_float(float(out[h])).is_equal(float(xs[h]))
	for i in 7:
		if i < h:
			assert_float(float(out[i])).is_less(float(xs[i]))
		elif i > h:
			assert_float(float(out[i])).is_greater(float(xs[i]))
	# The neighbours clear at least the lifted card's growth (half of it on each side).
	var half_growth := (FieldGeo.HAND_HOVER.x - FieldGeo.HAND_REST.x) / 2.0
	assert_float(float(out[h + 1]) - float(xs[h + 1])).is_greater_equal(half_growth)
	assert_float(float(xs[h - 1]) - float(out[h - 1])).is_greater_equal(half_growth)
	# Like held cards: the nearest slides the most, the far ones a little less.
	assert_float(float(out[h + 1]) - float(xs[h + 1])).is_greater(float(out[6]) - float(xs[6]))
	# Order kept.
	for i in 6:
		assert_float(float(out[i + 1])).is_greater(float(out[i]))


func test_a_side_out_of_room_is_pressed_together_not_stacked() -> void:
	var xs := _xs(9, 50.0, 300.0)
	var lo := 290.0
	var hi := 300.0 + 8.0 * 50.0 + 110.0 + 10.0
	var out := GameHandView.spread_x(xs, 5, 110.0, lo, hi)
	assert_float(float(out[0])).is_greater_equal(lo - 0.01)
	assert_float(float(out[8]) + 110.0).is_less_equal(hi + 0.01)
	for i in 8:
		assert_float(float(out[i + 1]) - float(out[i])).is_greater(1.0)
	# The direct neighbours still get their full slide.
	var free := GameHandView.spread_x(xs, 5, 110.0, -INF, INF)
	assert_float(float(out[4])).is_equal_approx(float(free[4]), 0.01)
	assert_float(float(out[6])).is_equal_approx(float(free[6]), 0.01)


func test_an_end_card_kept_on_screen_pushes_its_side_further() -> void:
	var xs := _xs(6, 92.0)
	var plain := GameHandView.spread_x(xs, 5, 110.0, -INF, INF)
	var shifted := GameHandView.spread_x(xs, 5, 110.0, -INF, INF, -30.0)
	assert_float(float(plain[4]) - float(shifted[4])).is_equal_approx(30.0, 0.01)


# ---------------------------------------------------------------- B28 / B29

func test_a_selected_card_shows_only_its_corner_brackets() -> void:
	var w := _widget(MatchView.def_view(_find("Basic Mage")))
	w.set_marks(false, true)
	var mk := CardOverlays.marks(w, false)
	assert_bool(mk["brackets"]).is_true()
	assert_bool(mk["hover_halo"]).is_false()
	# Hovered and selected: still no halo (the selection is the corners alone).
	assert_bool(CardOverlays.marks(w, true)["hover_halo"]).is_false()
	# The mark itself (CardWidget and the pile stack) draws the corners, no halo.
	var c: Control = auto_free(Control.new())
	var before := CardOverlays.halo_draws
	var drawn := [0]
	c.draw.connect(func():
		CardOverlays.selected_mark(c, Rect2(0, 0, 110, 155.5), 6.0, 1.0)
		drawn[0] += 1)
	add_child(c)
	for i in 3:
		await get_tree().process_frame
	assert_int(drawn[0]).is_greater(0)
	assert_int(CardOverlays.halo_draws).is_equal(before)


func test_a_card_growing_under_the_pointer_changes_no_border() -> void:
	var w := _widget(MatchView.def_view(_find("Basic Mage")))
	w.lift_k = GameHoverController.HAND_SCALE
	assert_bool(CardOverlays.marks(w, true)["hover_halo"]).is_false()
	w.lift_k = GameHoverController.FIELD_SCALE
	assert_bool(CardOverlays.marks(w, true)["hover_halo"]).is_false()
	# A hovered card that does not grow (a static offer tile) keeps the gold halo as its hover cue.
	w.lift_k = 1.0
	assert_bool(CardOverlays.marks(w, true)["hover_halo"]).is_true()


func test_the_can_act_outline_stays_while_hovered_or_selected() -> void:
	var w := _widget(MatchView.def_view(_find("Basic Mage")))
	w.set_ready(true)
	w.lift_k = GameHoverController.HAND_SCALE
	assert_bool(CardOverlays.marks(w, true)["ready"]).is_true()
	w.set_marks(false, true)
	assert_bool(CardOverlays.marks(w, true)["ready"]).is_true()


# ---------------------------------------------------------------- B19

func test_set_cards_of_both_players_draw_as_the_back_on_its_side() -> void:
	var own := MatchView.def_view(_find("Mithral Dome"))
	own["zone"] = "backrow"
	own["face_up"] = false
	assert_bool(_widget(own, "trap", true).is_set_back()).is_true()
	var hidden := {"hidden": true, "zone": "backrow", "slot": 0, "ctl": 1}
	assert_bool(_widget(hidden, "trap", true).is_set_back()).is_true()
	# Not a set card: a face-up card in the zone, a hidden card elsewhere.
	var up := own.duplicate()
	up["face_up"] = true
	assert_bool(_widget(up, "trap", true).is_set_back()).is_false()
	assert_bool(_widget({"hidden": true, "zone": "hand"}, "hand").is_set_back()).is_false()


func test_the_set_back_is_turned_ninety_degrees_in_a_landscape_zone() -> void:
	var r := Rect2(10, 20, 150, 106)          # a landscape set card
	var ts := Vector2(512, 768)               # a portrait back
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var uv := GiltCardFace.set_back_uvs(pts, r, ts)
	# Turned clockwise: the back's top edge runs down the card's right side (top-right corner = the back's
	# top-left), the back's left edge along the card's top.
	assert_float(uv[1].x).is_less(uv[2].x)
	assert_float(uv[1].y).is_less(uv[0].y)
	assert_float(absf(uv[1].x - uv[0].x)).is_less(0.001)
	assert_float(absf(uv[1].y - uv[2].y)).is_less(0.001)
	# The portrait back is shown whole along its length (not cropped to a landscape strip).
	assert_float(absf(uv[0].y - uv[1].y)).is_greater(0.9)
	# A portrait rect keeps the back upright.
	var pr := Rect2(0, 0, 106, 150)
	var ppts := PackedVector2Array([pr.position, Vector2(pr.end.x, 0), pr.end, Vector2(0, pr.end.y)])
	var puv := GiltCardFace.set_back_uvs(ppts, pr, ts)
	assert_float(puv[0].x).is_less(puv[1].x)
	assert_float(puv[0].y).is_less(puv[3].y)
	assert_bool(GiltCardFace.set_card_turned(r)).is_true()
	assert_bool(GiltCardFace.set_card_turned(pr)).is_false()
