extends GdUnitTestSuite
## Owner, 11 Dec 2026: "if you click a card to add to deck sometimes the one you're hovering over slides over when the
## choice modal pops up". A card hovered while the picker's cards rise in took each risen position as its resting place,
## the hover lift's sideways nudge included, and crept left every frame (about 200 px by the end).

const OPTS := [{"key": "common", "owned": 3, "free": 3}, {"key": "foil", "owned": 2, "free": 2},
	{"key": "gilded", "owned": 1, "free": 1}, {"key": "holo", "owned": 1, "free": 1}]

var _host: Control
var _was_reduce := false


func before_test() -> void:
	_was_reduce = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	_host = auto_free(Control.new())
	_host.size = Vector2(1600, 1000)
	add_child(_host)


func after_test() -> void:
	UIStyle.reduce_motion = _was_reduce


func test_a_card_hovered_as_the_picker_opens_stays_in_its_slot() -> void:
	# Arrange: the picker opens with the pointer already on its third card
	var p := VariantPicker.create(20, OPTS)
	p.open(_host)
	await get_tree().process_frame
	var t: VariantPicker.Option = p.tiles[2]
	t.focused = true
	# Act: the rise and the hover lift run to the end (both are time based: a fast headless frame is short)
	var until := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	# Assert: only the lift's own small nudge (it grows 4% about its centre), no slide
	assert_float(absf(t.card.position.x)).is_less(VariantPicker.card_size_for(OPTS.size()).x * 0.05)
	assert_float(t.card.fx_offset.length()).is_equal_approx(0.0, 0.01)
