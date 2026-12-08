extends GdUnitTestSuite
## Gilt field piles (owner 5 Dec 2026; fieldlib `pileZ`; owner 7 Dec 2026, design/ui-feedback-2026-12-07.md):
## F2 the pile is exactly a card, so a back fills it; O1 every pile with cards (Spent and Exhaust too) is a
## stack of backs as thick as its count; O14 the count shows only while the pointer is over the pile.

## A pile the size the board draws at scale 1: exactly a card (FieldGeo.CARD).
const PILE_SIZE := FieldGeo.CARD


func _pile(n: int, zone: String = "draw") -> PileStack:
	UIStyle.reduce_motion = true
	var ps: PileStack = auto_free(PileStack.new())
	ps.zone = zone
	ps.size = PILE_SIZE
	ps.set_pile(n, false)
	return ps


func after_test() -> void:
	UIStyle.reduce_motion = false


func test_a_single_card_back_fills_the_pile_zone_exactly() -> void:
	# Arrange / Act
	var ps := _pile(1)
	# Assert (F2): the zone has the card's aspect and the back is the zone.
	# E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (764:1080 before).
	assert_float(PILE_SIZE.x / PILE_SIZE.y).is_equal_approx(2.0 / 3.0, 0.002)
	assert_that(ps.top_rect()).is_equal(Rect2(Vector2.ZERO, PILE_SIZE))


func test_count_well_sits_on_the_top_card_centre() -> void:
	var ps := _pile(12)
	var g := ps.medal_geometry()
	assert_vector(g["c"]).is_equal_approx(ps.top_rect().get_center(), Vector2(0.01, 0.01))
	assert_float(g["r"]).is_equal_approx(20.0, 0.01)


func test_empty_pile_count_keeps_full_size() -> void:
	var empty := _pile(0)
	var full := _pile(30)
	assert_float(empty.medal_geometry()["r"]).is_equal_approx(full.medal_geometry()["r"], 0.001)
	assert_that(empty.top_rect()).is_equal(empty.zone_rect())


func test_name_plate_sits_at_the_top_card_foot_under_the_count() -> void:
	var ps := _pile(5)
	var pr := ps.plate_rect()
	var g := ps.medal_geometry()
	var top := ps.top_rect()
	assert_float(pr.end.y).is_equal_approx(top.end.y - PileStack.PLATE_FOOT, 0.01)
	assert_bool(top.encloses(pr)).is_true()
	assert_bool(pr.position.y > (g["c"] as Vector2).y + float(g["r"])).is_true()


func test_every_pile_with_cards_stacks_backs_spent_and_exhaust_too() -> void:
	# O1 regression: Spent and Exhaust drew no backs at all, however many cards they held.
	for z in ["draw", "extra", "spent", "exhaust"]:
		var ps := _pile(20, z)
		assert_int(ps._layers()).override_failure_message("%s draws no stack" % z).is_greater(0)
		assert_float(ps.top_rect().position.y).override_failure_message("%s does not rise" % z).is_less(0.0)
	assert_int(_pile(0, "spent")._layers()).is_equal(0)


func test_stack_grows_with_the_count_up_to_the_row_gap() -> void:
	# O1 regression: the stack was capped at three backs 1.5 px apart, so any pile read as one card.
	assert_float(PileStack.stack_height(1)).is_equal(0.0)
	assert_float(PileStack.stack_height(5)).is_less(PileStack.stack_height(15))
	assert_float(PileStack.stack_height(15)).is_less(PileStack.stack_height(25))
	assert_float(PileStack.stack_height(200)).is_equal(PileStack.STACK_MAX)
	assert_float(PileStack.STACK_MAX).is_less_equal(FieldGeo.ROW_GAP)
	assert_int(_pile(25)._layers()).is_greater(_pile(4)._layers())


func test_count_is_hidden_at_rest_and_shows_on_hover() -> void:
	# Arrange (O14)
	var ps := _pile(9)
	assert_float(ps.count_a).is_equal(0.0)
	# Act
	ps.set_hovered(true)
	# Assert
	assert_float(ps.count_a).is_equal(1.0)
	ps.set_hovered(false)
	assert_float(ps.count_a).is_equal(0.0)


func test_a_count_change_does_not_show_the_count() -> void:
	var ps := _pile(9)
	ps.set_pile(10, false)
	assert_float(ps.count_a).is_equal(0.0)
	assert_int(ps.displayed_count()).is_equal(10)
