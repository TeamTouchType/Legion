extends GdUnitTestSuite
## Esc over the deck builder, pressed as a player does (through the window): it closes what is open on the page first, also
## while the search field has the keyboard, and only then leaves.

var _rm := false


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	CollectionFx.begin()


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	UIStyle.reduce_motion = _rm


func _press_esc() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = down
		get_viewport().push_input(e)


func _builder() -> DeckBuilder:
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	db.size = Vector2(1600, 1000)
	add_child(db)
	await get_tree().process_frame
	return db


func _unit() -> int:
	for d in CardDB.collectible():
		if d["category"] == "unit" and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


func test_esc_closes_the_variant_picker_while_the_search_has_the_keyboard() -> void:
	var id := _unit()
	CollectionFx.own([id], 1, "common")
	CollectionFx.own([id], 1, "gilded")
	var db := await _builder()
	db.browser.search.grab_focus()
	db.show_preview(id)
	db.ui_add()
	await get_tree().process_frame
	assert_object(db.variant_picker()).is_not_null()
	_press_esc()
	await get_tree().process_frame
	assert_object(db.variant_picker()).is_null()
	assert_bool(db.is_leaving()).is_false()


func test_esc_closes_the_buy_question_then_the_next_one_asks_about_the_unsaved_deck() -> void:
	var id := _unit()
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var db := await _builder()
	db.browser.search.grab_focus()
	db.show_preview(id)
	db.ui_add()
	db.ui_add()
	await get_tree().process_frame
	assert_bool(db.buy_dialog_open()).is_true()
	_press_esc()
	await get_tree().process_frame
	assert_bool(db.buy_dialog_open()).is_false()
	assert_bool(db.is_leaving()).is_false()
	_press_esc()
	await get_tree().process_frame
	assert_bool(is_instance_valid(db._overlay) and not db._overlay.is_queued_for_deletion()).is_true()
	assert_bool(db.is_leaving()).is_false()
