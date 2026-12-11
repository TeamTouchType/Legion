extends GdUnitTestSuite
## DS2 (owner, 7 Dec 2026: "leaving the deck screen asks about unsaved changes even when nothing changed")
## and DS1 (the builder's title and description behave like the Decks page's: an edit button, confirm and
## cancel). Cause of DS2: `dirty` was a sticky flag set by every edit (a card added then removed, a name or
## description typed then put back) and set outright for a structure deck's copy, so leaving asked although
## the deck was as loaded. Now unsaved = the working deck differs from the deck as loaded or saved.
## Uses the test deck file only.


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	# Card collection: decks hold only owned copies (Basic Units too since the owner's 11 Dec 2026).
	CollectionFx.begin()
	CollectionFx.own_every(3)


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _first_main() -> int:
	for d in CardDB.all():
		if not CardDB.is_extra_category(d["category"]) and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


func _builder_on(deck: String, cards: Array, desc: String = "") -> DeckBuilder:
	DeckStore.save_deck(deck, cards, desc)
	var db := DeckBuilder.new()
	add_child(db)
	auto_free(db)
	assert_bool(db.open_saved(deck)).is_true()
	return db


## Back from the builder: true when it left at once, false when it asked first (the question is closed).
func _leaves_without_asking(db: DeckBuilder) -> bool:
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	db._on_back()
	var asked := db._modal_open()
	if asked:
		db._overlay.queue_free()
	return closed[0] == 1 and not asked


func test_untouched_saved_deck_leaves_without_asking() -> void:
	var id := _first_main()
	var db := _builder_on("Calm", [id, id, id], "Notes")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(db.dirty).is_false()
	assert_bool(_leaves_without_asking(db)).is_true()


## The regression: an edit undone is no change.
func test_card_added_then_removed_leaves_without_asking() -> void:
	var id := _first_main()
	var db := _builder_on("Undo", [id, id])
	db.add_card(id)
	assert_bool(db.dirty).is_true()
	assert_bool(db.remove_card(id)).is_true()
	assert_bool(db.dirty).is_false()
	assert_bool(_leaves_without_asking(db)).is_true()


func test_name_and_description_typed_back_leave_without_asking() -> void:
	var id := _first_main()
	var db := _builder_on("Typed", [id], "Plan")
	db.title_edit().begin_edit()
	db.deck_name_edit.text = "Typed again"
	db.deck_name_edit.text_changed.emit(db.deck_name_edit.text)
	assert_bool(db.dirty).is_true()
	db.deck_name_edit.text = "Typed"
	db.title_edit().confirm()
	db.description_edit().begin_edit()
	db.description_box().text = "Plan B"
	db.description_box().text_changed.emit()
	assert_bool(db.dirty).is_true()
	db.description_edit().cancel()
	assert_bool(db.dirty).is_false()
	assert_bool(_leaves_without_asking(db)).is_true()


## A structure deck's copy that was not touched has nothing to lose (the structure deck is still there).
func test_untouched_copy_leaves_without_asking_but_can_be_saved() -> void:
	var db := DeckBuilder.new()
	add_child(db)
	auto_free(db)
	var id := _first_main()
	db.start_copy("Starter (copy)", [id, id])
	assert_bool(db.save_button().disabled).is_false()
	assert_bool(_leaves_without_asking(db)).is_true()


## A real change still asks, and a name or description still being typed counts.
func test_real_changes_still_ask() -> void:
	var id := _first_main()
	var db := _builder_on("Real", [id, id])
	db.add_card(id)
	assert_bool(_leaves_without_asking(db)).is_false()
	db.remove_card(id)
	db.description_edit().begin_edit()
	db.description_box().text = "Half typed"
	db.description_box().text_changed.emit()
	assert_bool(_leaves_without_asking(db)).is_false()


## Saving takes the working deck as the new saved state.
func test_after_save_nothing_is_unsaved() -> void:
	var id := _first_main()
	var db := _builder_on("Saved", [id])
	db.add_card(id)
	assert_bool(db.save()).is_true()
	assert_bool(db.dirty).is_false()
	assert_bool(db.save_button().disabled).is_true()
	assert_bool(_leaves_without_asking(db)).is_true()


## DS1: the builder's title: edit button, confirm and cancel while editing; cancel restores the name.
func test_title_edits_in_place_with_confirm_and_cancel() -> void:
	var id := _first_main()
	var db := _builder_on("Titled", [id])
	var ed := db.title_edit()
	assert_str(ed.label.text).is_equal("Titled")
	assert_bool(ed.edit_button().visible).is_true()
	assert_bool(ed.confirm_button().visible).is_false()
	ed.edit_button().pressed.emit()
	assert_bool(ed.is_editing()).is_true()
	assert_bool(ed.confirm_button().visible).is_true()
	assert_bool(ed.cancel_button().visible).is_true()
	assert_bool(ed.edit_button().visible).is_false()
	db.deck_name_edit.text = "Retitled"
	ed.cancel_button().pressed.emit()
	assert_str(db.deck_name_edit.text).is_equal("Titled")
	assert_str(ed.label.text).is_equal("Titled")
	ed.begin_edit()
	db.deck_name_edit.text = "Retitled"
	ed.confirm_button().pressed.emit()
	assert_str(ed.label.text).is_equal("Retitled")
	assert_bool(db.dirty).is_true()   # the working deck's name: Save Deck stores it
	assert_bool(db.save_button().disabled).is_false()


## DS1: the description: "Description" at rest when empty; Save Deck applies a description still being typed.
func test_description_placeholder_and_save_applies_open_edit() -> void:
	var id := _first_main()
	var db := _builder_on("Described", [id])
	var ed := db.description_edit()
	assert_str(ed.label.text).is_equal("Description")
	ed.begin_edit()
	db.description_box().text = "Burn, then fuse."
	db.description_box().text_changed.emit()
	assert_bool(db.save()).is_true()
	assert_bool(ed.is_editing()).is_false()
	assert_str(ed.label.text).is_equal("Burn, then fuse.")
	assert_str(DeckStore.description_of("Described")).is_equal("Burn, then fuse.")


## Esc cancels an open editor before it means Back.
func test_escape_cancels_an_open_editor_first() -> void:
	var id := _first_main()
	var db := _builder_on("Esc", [id])
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	db.title_edit().begin_edit()
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	db._input(e)
	assert_bool(db.title_edit().is_editing()).is_false()
	assert_int(closed[0]).is_equal(0)
	db.description_edit().begin_edit()
	db._input(e)
	assert_bool(db.description_edit().is_editing()).is_false()
	assert_int(closed[0]).is_equal(0)
