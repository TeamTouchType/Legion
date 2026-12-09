extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "sometimes there's a bug when the right panel content overflows the container"
## (Boom, Councillor of The Order). A card's name must never make the details pane wider than its panel: the name
## shrinks, splits or wraps instead, and the art, tags and stat boxes keep to the panel's width.

const LONG := [99, 223, 62, 224, 197]   # the longest names in the card database, Boom's office included
const PANE_W := 300.0
## The pane first lays out wider (the sidebar settling, before a scroll bar appears), then narrows to PANE_W.
const WIDE_W := 520.0


func _pane(gilt: bool) -> Array:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size = Vector2(WIDE_W, 900)
	add_child(scroll)
	auto_free(scroll)
	var p := CardDetailsPanel.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.gilt = gilt
	p.art_crop = true
	scroll.add_child(p)
	return [scroll, p]


func test_long_names_never_widen_the_gilt_pane() -> void:
	for id in LONG + [175]:   # 175: Boom, Councillor of The Order (the owner's screenshot)
		var r := _pane(true)
		var p: CardDetailsPanel = r[1]
		p.show_card(Series.card_summary(int(id)))
		for i in 3:
			await get_tree().process_frame
		(r[0] as Control).size = Vector2(PANE_W, 900)
		for i in 3:
			await get_tree().process_frame
		assert_float(p.get_combined_minimum_size().x).override_failure_message("card %d" % int(id)).is_less_equal(PANE_W)
		assert_float(p.size.x).override_failure_message("card %d" % int(id)).is_less_equal(PANE_W)


func test_long_names_never_widen_the_classic_pane() -> void:
	for id in LONG:
		var r := _pane(false)
		var p: CardDetailsPanel = r[1]
		p.show_card(Series.card_summary(int(id)))
		for i in 3:
			await get_tree().process_frame
		(r[0] as Control).size = Vector2(PANE_W, 900)
		for i in 3:
			await get_tree().process_frame
		assert_float(p.get_combined_minimum_size().x).override_failure_message("card %d" % int(id)).is_less_equal(PANE_W)
