extends GdUnitTestSuite
## J1 (owner, 22 Oct: "edit/delete icons are not round, they should be"); Gilt redesign 5 Dec 2026: the
## rename pencils (the deck builder's deck name, the Decks page's Selected Deck) are round icon buttons
## with a square box, so they draw a circle, and a taller row never stretches them into a pill.

const DECK := "J1 Round A"


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	DeckStore.save_deck(DECK, [1, 1, 2])


func after_test() -> void:
	DeckStore.delete_deck(DECK)


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	return host


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame


func test_builder_pencil_is_square_so_it_draws_round() -> void:
	# Arrange
	var db := DeckBuilder.new()
	_host().add_child(db)
	db.open_saved(DECK)
	# Act
	await _settle()
	# Assert
	var p: GiltRoundButton = db.find_child("RenamePencil", true, false)
	assert_object(p).is_not_null()
	assert_bool(p.square).is_false()
	assert_float(p.size.x).is_equal_approx(p.size.y, 0.5)


func test_deck_list_pencil_is_square_so_it_draws_round() -> void:
	# Arrange
	var dl := DeckListScreen.new()
	_host().add_child(dl)
	# Act
	await _settle()
	# Assert
	var p: GiltRoundButton = dl.panel.find_child("RenamePencil", true, false)
	assert_object(p).is_not_null()
	assert_bool(p.visible).is_true()
	assert_float(p.size.x).is_equal_approx(p.size.y, 0.5)


func test_icon_button_stays_square_in_a_taller_row() -> void:
	# Arrange
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(200, 60)
	add_child(row)
	auto_free(row)
	var b := GiltRoundButton.new("pencil", 30.0, 14.0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Act
	row.add_child(b)
	await get_tree().process_frame
	await get_tree().process_frame
	# Assert
	assert_vector(b.size).is_equal(Vector2(30, 30))
	assert_float(b.position.y).is_equal_approx((row.size.y - 30.0) / 2.0, 0.5)
