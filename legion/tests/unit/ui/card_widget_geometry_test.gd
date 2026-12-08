extends GdUnitTestSuite
## CardWidget geometry contract (F02-03; Gilt card 5 Dec 2026; E2 7 Dec 2026): every face is 2:3 (turned when
## rotated), preview/ready/order
## state never mutates the redacted view, and the drawn card rect letterboxes inside any widget rect.


func _unit_view() -> Dictionary:
	return {"uid": 1, "id": 1, "name": "Test", "category": "unit", "cost_kind": "ap", "cost": 2, "printed_cost": 2,
		"zone": "unit", "slot": 0, "face_up": true, "statuses": {}, "runes": 0, "text": "x", "support": "full",
		"art": {}, "race": "Mage", "type": "Water", "printed_atk": 8, "printed_def": 8, "atk": 8, "def": 8,
		"stance": "atk", "protected": false, "attacked": false}


const K := GiltCardFace.ASPECT   # 2 / 3 (E2, owner 7 Dec 2026: cards a bit taller; 764 / 1080 before)


func test_all_sizes_keep_the_gilt_card_aspect() -> void:
	for k in CardWidget.SIZES:
		var s: Vector2 = CardWidget.SIZES[k]
		# Sizes are rounded to a tenth of a pixel: allow a small error on the long side.
		assert_float(absf(s.x - s.y * K)).override_failure_message("kind %s is not 2:3" % k).is_less(0.15)


func test_required_sizes_match_the_design() -> void:
	# field.png's widths; E2 (owner, 7 Dec 2026): 2:3, field tokens 94.7 x 142.05 (133.9 before) in card-tall
	# zones; hand cards 152.8 x 229.2 (216 before).
	assert_vector(CardWidget.SIZES["board"]).is_equal(Vector2(94.7, 142.05))
	assert_vector(CardWidget.SIZES["hand"]).is_equal(Vector2(152.8, 229.2))
	assert_vector(CardWidget.SIZES["trap"]).is_equal(Vector2(94.7, 142.05))
	assert_vector(CardWidget.SIZES["power"]).is_equal(Vector2(94.7, 142.05))


func test_setup_sets_size_and_rotation_swaps_it() -> void:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_unit_view(), "board")
	assert_vector(w.size).is_equal(Vector2(94.7, 142.05))
	assert_vector(w.custom_minimum_size).is_equal(Vector2(94.7, 142.05))
	var r: CardWidget = auto_free(CardWidget.new())
	r.setup(_unit_view(), "board", "", true)
	assert_bool(r.rotated).is_true()
	assert_vector(r.size).is_equal(Vector2(142.05, 94.7))
	assert_vector(r.pivot_offset).is_equal_approx(Vector2(71.025, 47.35), Vector2(0.001, 0.001))


func test_setup_is_backwards_compatible() -> void:
	var w: CardWidget = auto_free(CardWidget.new().setup({}, "trap", "Trap"))
	assert_str(w.empty_text).is_equal("Trap")
	assert_bool(w.rotated).is_false()


func test_card_rect_keeps_aspect_inside_a_square() -> void:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_unit_view(), "board")
	# E2 (2:3): the unit zone square is the card's height, 142.05 (it was 134).
	w.size = Vector2(FieldGeo.UNIT, FieldGeo.UNIT)
	var cr := w.card_rect()
	assert_float(cr.size.x).is_equal_approx(cr.size.y * K, 0.001)
	assert_float(cr.size.y).is_equal_approx(FieldGeo.UNIT, 0.001)
	assert_vector(cr.get_center()).is_equal_approx(Vector2.ONE * FieldGeo.UNIT / 2.0, Vector2(0.01, 0.01))


func test_card_rect_rotated_inside_a_square_and_a_wide_rect() -> void:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_unit_view(), "board", "", true)
	w.size = Vector2(FieldGeo.UNIT, FieldGeo.UNIT)
	var cr := w.card_rect()
	assert_float(cr.size.y).is_equal_approx(cr.size.x * K, 0.001)
	assert_float(cr.size.x).is_equal_approx(FieldGeo.UNIT, 0.001)
	var wide: CardWidget = auto_free(CardWidget.new())   # no minimum size, so it can be 300x60
	wide.rotated = true
	wide.size = Vector2(300, 60)
	cr = wide.card_rect()
	assert_float(cr.size.y).is_equal_approx(cr.size.x * K, 0.001)
	assert_float(cr.size.y).is_equal_approx(60.0, 0.001)
	assert_float(cr.position.x).is_equal_approx((300.0 - cr.size.x) / 2.0, 0.001)


func test_card_rect_fills_exact_size() -> void:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_unit_view(), "hand")
	assert_vector(w.card_rect().size).is_equal(Vector2(152.8, 229.2))
	assert_vector(w.card_rect().position).is_equal(Vector2.ZERO)


func test_preview_does_not_mutate_view() -> void:
	var v := _unit_view()
	var before := v.duplicate(true)
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(v, "board")
	w.set_preview("atk", 14, 6)
	assert_bool(w.has_preview()).is_true()
	assert_dict(w.view).is_equal(before)
	w.clear_preview()
	assert_bool(w.has_preview()).is_false()
	assert_dict(w.view).is_equal(before)
	w.set_preview("bogus", 1, 0)
	assert_bool(w.has_preview()).is_false()


func test_ready_and_order_are_independent_of_marks() -> void:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_unit_view(), "board")
	w.set_ready(true)
	w.set_marks(true, true)
	assert_bool(w.is_ready_on()).is_true()
	assert_bool(w.selected).is_true()
	w.order_no = 3
	assert_int(w.order_no).is_equal(3)
	w.set_ready(false)
	assert_bool(w.is_ready_on()).is_false()


func test_type_badge_minimum_size() -> void:
	var b: TypeIcons.TypeBadge = auto_free(TypeIcons.TypeBadge.new("Fire"))
	assert_vector(b.custom_minimum_size).is_equal(Vector2(22, 22))
	assert_str(b.type_name).is_equal("Fire")


func test_split_name_breaks_before_trailing_parenthetical() -> void:
	var parts := CardWidget.split_name("Basic Mage (Water)")
	assert_array(Array(parts)).is_equal(["Basic Mage", "(Water)"])
	assert_int(CardWidget.split_name("Dragon").size()).is_equal(1)


## The internal canvas items a card draws on (the face and the state overlay) and the rect each covers in the
## widget's space.
func _inner_rects(w: CardWidget) -> Array:
	var out := []
	for c in w.get_children(true):
		if c is Control and (c.name == "Face" or c.name == "Overlay"):
			out.append((c as Control).get_rect())
	return out


## D6 (6 Dec 2026, cards vanishing while scrolling): Godot culls a Control by its own rect, so the internal face
## and overlay Controls must cover the whole card; zero-size Controls at the top-left were culled as soon as the
## card's top-left corner scrolled out of a clipped list, though most of the card was still in view.
func test_face_and_overlay_cover_the_whole_card_so_they_are_not_culled_early() -> void:
	# Arrange
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.setup(_unit_view(), "hand")
	await get_tree().process_frame
	# Act
	var rects := _inner_rects(w)
	# Assert: both items, each the widget's own rect.
	assert_int(rects.size()).is_equal(2)
	for r in rects:
		assert_vector((r as Rect2).position).is_equal(Vector2.ZERO)
		assert_vector((r as Rect2).size).is_equal(w.size)


func test_face_and_overlay_follow_the_card_when_lifted_and_rotated() -> void:
	# Arrange
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.setup(_unit_view(), "board")
	# Act: a defence card (turned) lifted by the hover.
	w.set_rotated(true)
	w.lift_k = 1.2
	await get_tree().process_frame
	# Assert
	for r in _inner_rects(w):
		assert_vector((r as Rect2).size).is_equal(w.size)
		assert_bool((r as Rect2).encloses(w.card_rect())).is_true()
