extends GdUnitTestSuite
## Owner feedback of 18 Dec 2026 (design/owner-feedback-2026-12-18.md): #2 the quieter reveal of an offer's cards, #6 the
## rules back of "Your draft" holds for a moment while the pointer moves between cards.

const A := 36
const B := 81

var layer: Control
var grid: DeckCardGrid


func before_test() -> void:
	layer = auto_free(Control.new())
	layer.size = Vector2(1600, 1000)
	add_child(layer)
	var anchor := Panel.new()
	anchor.position = Vector2(1200, 100)
	anchor.size = Vector2(340, 800)
	layer.add_child(anchor)
	grid = DeckCardGrid.new()
	grid.size = Vector2(280, 400)
	anchor.add_child(grid)
	grid.attach_preview(layer, anchor)
	grid.sync({A: 1, B: 1})
	await await_idle_frame()


func _tile(id: int) -> DeckCardGrid.Tile:
	return grid.tiles_of(id)[0]


func test_the_rules_back_stays_while_the_pointer_crosses_the_gap() -> void:
	_tile(A).mouse_entered.emit()
	_tile(A).mouse_exited.emit()
	assert_object(grid.shown_preview()).is_not_null()
	# The next card takes it over at once, and the first card's hold never hides it.
	_tile(B).mouse_entered.emit()
	assert_int(int(grid.shown_preview().view["id"])).is_equal(B)
	await get_tree().create_timer(DeckCardGrid.PREVIEW_HOLD + 0.15).timeout
	assert_object(grid.shown_preview()).is_not_null()
	assert_int(int(grid.shown_preview().view["id"])).is_equal(B)


func test_the_rules_back_goes_after_the_hold() -> void:
	assert_float(DeckCardGrid.PREVIEW_HOLD).is_equal(0.2)
	_tile(A).mouse_entered.emit()
	_tile(A).mouse_exited.emit()
	await get_tree().create_timer(DeckCardGrid.PREVIEW_HOLD + 0.15).timeout
	assert_object(grid.shown_preview()).is_null()


func test_a_removed_card_takes_its_rules_back_with_it() -> void:
	_tile(A).mouse_entered.emit()
	_tile(A).mouse_exited.emit()
	grid.sync({B: 1})
	assert_object(grid.shown_preview()).is_null()
	await get_tree().create_timer(DeckCardGrid.PREVIEW_HOLD + 0.15).timeout
	assert_object(grid.shown_preview()).is_null()


func test_an_offers_three_flips_play_well_under_a_single_flip() -> void:
	assert_float(SpoilsOffer.FLIP_DB).is_less_equal(-6.0)
