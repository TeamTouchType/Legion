extends GdUnitTestSuite
## Owner feedback, 7 Dec 2026 (note E2): "Make cards a bit taller everywhere." The Gilt card face goes from the
## design master 764 x 1080 (0.707) to exactly 2:3 (764 x 1146, 6% taller at the same width), the shape of the
## gilt border art (985 x 1479) and of the card art (1000 x 1500), so neither is squashed nor cropped.

const TWO_THIRDS := 2.0 / 3.0
## Sizes are kept to a tenth of a pixel: the aspect may be off by this much.
const TOL := 0.002


func _unit_view() -> Dictionary:
	return {"uid": 1, "id": 1, "name": "Test", "category": "unit", "cost_kind": "ap", "cost": 2, "printed_cost": 2,
		"zone": "unit", "slot": 0, "face_up": true, "statuses": {}, "runes": 0, "text": "x", "support": "full",
		"art": {}, "race": "Mage", "type": "Water", "printed_atk": 8, "printed_def": 8, "atk": 8, "def": 8,
		"stance": "atk", "protected": false, "attacked": false}


func test_card_face_is_exactly_two_by_three() -> void:
	assert_float(GiltCardFace.ASPECT).is_equal_approx(TWO_THIRDS, 0.0001)
	assert_float(GiltCardFace.W).is_equal(764.0)
	assert_float(GiltCardFace.H).is_equal(1146.0)


func test_every_card_widget_size_is_two_by_three() -> void:
	for k in CardWidget.SIZES:
		var s: Vector2 = CardWidget.SIZES[k]
		assert_float(s.x / s.y).override_failure_message("kind %s is %s" % [k, s]).is_equal_approx(TWO_THIRDS, TOL)


func test_hand_card_is_taller_at_the_same_width_and_fills_its_widget() -> void:
	# Arrange
	var w: CardWidget = auto_free(CardWidget.new())
	# Act
	w.setup(_unit_view(), "hand")
	# Assert: the old hand card was 152.8 x 216; the width stays, the face fills the widget (no letterbox).
	assert_float(w.size.x).is_equal_approx(152.8, 0.001)
	assert_float(w.size.y).is_greater(216.0)
	assert_vector(w.card_rect().size).is_equal_approx(w.size, Vector2(0.01, 0.01))
	assert_float(FieldGeo.HAND_REST.x / FieldGeo.HAND_REST.y).is_equal_approx(TWO_THIRDS, TOL)
	assert_float(FieldGeo.HAND_CARD.x / FieldGeo.HAND_CARD.y).is_equal_approx(TWO_THIRDS, TOL)


func test_field_slot_holds_a_two_by_three_card_that_fills_it() -> void:
	# Arrange: a pile zone is exactly a card (F2); a unit zone is the card's height square.
	var pile := FieldGeo.pile_rect(true, "draw")
	var unit := FieldGeo.unit_rect(true, 0)
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_unit_view(), "board")
	# Act
	w.size = pile.size
	# Assert
	assert_float(pile.size.x / pile.size.y).is_equal_approx(TWO_THIRDS, TOL)
	assert_vector(w.card_rect().size).is_equal_approx(pile.size, Vector2(0.01, 0.01))
	assert_float(unit.size.y).is_equal_approx(FieldGeo.CARD.y, 0.1)
	assert_float(FieldGeo.trap_rect(true, 0).size.y / FieldGeo.CARD.y).is_equal_approx(TWO_THIRDS, TOL)


func test_field_cards_are_no_shorter_on_screen_than_before() -> void:
	# The old token was 94.7 x 133.9 at the old board scale; the board is height-bound, so the taller card must
	# not come out shorter on screen in the base and full-HD windows.
	for sz in [Vector2(1600, 1000), Vector2(1920, 1080)]:
		var old_h := 133.9 * _old_board_scale(sz.x, sz.y)
		var new_h := FieldGeo.CARD.y * FieldGeo.board_scale(sz.x, sz.y)
		assert_float(new_h).override_failure_message("%s: %.1f < %.1f" % [sz, new_h, old_h]).is_greater_equal(old_h - 0.01)


## The board scale of the 764:1080 board (852.8 x 769.4, the resting hand 155.5 tall) in a `w` x `h` window.
func _old_board_scale(w: float, h: float) -> float:
	var room_w := maxf(1.0, w - FieldGeo.SIDEBAR_W - FieldGeo.LEFT_COL_R) - 2.0 * FieldGeo.FIELD_SIDE_MARGIN
	var top := FieldGeo.OPP_TIP + FieldGeo.FIELD_TIP_MARGIN
	var bottom := h - FieldGeo.HAND_BOTTOM - 155.5 - FieldGeo.FIELD_HAND_MARGIN
	return maxf(FieldGeo.SCALE_MIN, minf(room_w / 852.8, (bottom - top) / 769.4))


func test_collection_grid_cell_is_two_by_three() -> void:
	# The Collection's grid (CardBrowser.fit_card_size, whole pixels) and the reward / builder grid card.
	var cs := CardBrowser.fit_card_size(Vector2(1520, 0), 6, 0, 50.0)
	assert_float(absf(cs.y - cs.x * 1.5)).is_less_equal(0.5)
	assert_float(float(CardBrowser.CARD_W) / float(CardBrowser.CARD_H)).is_equal_approx(TWO_THIRDS, TOL)
	assert_float(DeckCardGrid.PREVIEW.x / DeckCardGrid.PREVIEW.y).is_equal_approx(TWO_THIRDS, TOL)
