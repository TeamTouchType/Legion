extends GdUnitTestSuite
## Gilt field piles (owner 5 Dec 2026; fieldlib `pileZ`): the count sits in a round 40 px well at the
## zone's place (29, 40) on the 98 x 134 zone, full or empty; the name sits on a plate at the zone's foot
## (80 x 20 at 9, 106); the Draw and Extra piles show up to three card backs, Spent and Exhaust none.

## A pile the size the board draws (a side zone: GameBoardView.POWER_W x UNIT_SIZE).
const PILE_SIZE := Vector2(98, 134)


func _pile(n: int, zone: String = "draw") -> PileStack:
	UIStyle.reduce_motion = true
	var ps: PileStack = auto_free(PileStack.new())
	ps.zone = zone
	ps.size = PILE_SIZE
	ps.set_pile(n, false)
	return ps


func after_test() -> void:
	UIStyle.reduce_motion = false


func test_count_well_sits_at_the_design_place() -> void:
	var g := _pile(12).medal_geometry()
	assert_vector(g["c"]).is_equal_approx(Vector2(49, 60), Vector2(0.01, 0.01))
	assert_float(g["r"]).is_equal_approx(20.0, 0.01)


func test_empty_pile_count_keeps_full_size_and_place() -> void:
	var empty := _pile(0)
	var full := _pile(30)
	assert_float(empty.medal_geometry()["r"]).is_equal_approx(full.medal_geometry()["r"], 0.001)
	assert_vector(empty.medal_geometry()["c"]).is_equal_approx(full.medal_geometry()["c"], Vector2(0.001, 0.001))


func test_name_plate_sits_at_the_zone_foot_under_the_count() -> void:
	var ps := _pile(5)
	var pr := ps.plate_rect()
	var g := ps.medal_geometry()
	assert_that(pr).is_equal(Rect2(9, 106, 80, 20))
	assert_bool(pr.position.y > (g["c"] as Vector2).y + float(g["r"])).is_true()


func test_only_draw_and_extra_stack_card_backs() -> void:
	assert_int(_pile(12, "draw")._layers()).is_equal(3)
	assert_int(_pile(1, "extra")._layers()).is_equal(1)
	assert_int(_pile(12, "spent")._layers()).is_equal(0)
	assert_int(_pile(0, "draw")._layers()).is_equal(0)
