extends "res://tests/helpers/ui_suite.gd"
## Owner feedback of 6 Dec 2026, the collection area (design/ui-feedback-2026-12-06.md):
##   D1  the grid's footer is the "3 owned" / "2 in deck" text alone (no diamonds);
##   D5 / D8  cells grow to fill the width they are given (the Collection five per row; a paged grid
##       2 x 4 = 8 cards a page at any width, also fitting its height), at the Gilt card's aspect;
##   D6  a card is drawn until it has wholly left the scroll view (its face's canvas items span it);
##   D7  the deck builder's grid shows no selection glow;
##   C4 / C5  the Card Details card does not flip on hover; clicking it opens the art (no View Art button).

const SPAWN := 155


func before_test() -> void:
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	CardInspector.close_all()


# ---------------------------------------------------------------- pure sizing

func test_fit_card_size_fills_the_columns_at_the_card_aspect() -> void:
	var cs := CardGrid.fit_card_size(1520.0, 5)
	assert_float(cs.x).is_equal(floorf(1520.0 / 5.0) - CardBrowser.CELL_PAD * 2)
	assert_float(cs.y).is_equal(roundf(cs.x / GiltCardFace.ASPECT))


# ---------------------------------------------------------------- the deck builder's grid

func test_deck_builder_grid_shows_four_across_scrolling_and_no_selection_glow() -> void:
	var db := DeckBuilder.new()
	host_control(Vector2(1600, 1000)).add_child(db)
	await settle()
	var b := db.browser
	# Owner, 8 Dec 2026: four cards to a row in one scrolling list (it was pages of 4 x 2).
	var ids := b.visible_ids()
	var y0 := b.cell_widget(int(ids[0])).get_global_rect().position.y
	for i in 4:
		assert_float(b.cell_widget(int(ids[i])).get_global_rect().position.y).is_equal_approx(y0, 0.5)
	assert_float(b.cell_widget(int(ids[4])).get_global_rect().position.y).is_greater(y0 + 1.0)
	# D7: a click adds (and selects for + / -) but no glow marks it.
	var w := b.cell_widget(int(ids[0]))
	w.pressed.emit(w)
	assert_int(b.selected_id).is_equal(int(ids[0]))
	assert_bool(b.show_selection()).is_false()
	assert_bool(b.is_selected_cell(int(ids[0]))).is_false()
	assert_bool((b._cells[int(ids[0])]["glow"] as Control).visible).is_false()
	# D1: the footer is the text alone.
	assert_bool(b.pips(int(ids[0])).dots).is_false()


func test_a_pick_list_keeps_its_selection_glow() -> void:
	# The Add a card reward (a plain browser, no pips) still marks the picked card.
	var b: CardBrowser = auto_free(CardBrowser.new(true))
	b.pool = CardDB.collectible().slice(0, 6).map(func(d): return int(d["id"]))
	add_child(b)
	var id := int(b.visible_ids()[1])
	b.select(id)
	assert_bool(b.show_selection()).is_true()
	assert_bool(b.is_selected_cell(id)).is_true()


# ---------------------------------------------------------------- D6: culling

func test_card_face_items_span_the_card() -> void:
	var s := CardListScreen.new()
	host_control(Vector2(1600, 1000)).add_child(s)
	await settle()
	var w := s.browser.cell_widget(int(s.browser.visible_ids()[0]))
	var own := w.get_children(false)
	var internal := w.get_children(true).filter(func(c): return c is Control and not own.has(c))
	assert_int(internal.size()).is_greater_equal(1)
	for c in internal:
		assert_vector((c as Control).size).is_equal(w.size)


func test_a_half_scrolled_top_row_is_still_drawn() -> void:
	# Scroll the top row half out of the view (slowly or at once: the result is the same).
	var s := CardListScreen.new()
	host_control(Vector2(1600, 1000)).add_child(s)
	await settle()
	var b := s.browser
	var id := int(b.visible_ids()[0])
	var w := b.cell_widget(id)
	var area := b.scroll.get_global_rect()
	for y in [int(w.size.y * 0.25), int(w.size.y * 0.5), int(w.size.y * 0.9)]:
		b.scroll.scroll_vertical = y
		await settle(2)
		var card := w.get_global_rect()
		assert_float(card.position.y).is_less(area.position.y)   # its top has left the view
		assert_bool(card.intersects(area)).is_true()             # its lower part has not
		# Every canvas item of the card covers the visible part (the renderer culls by these rects).
		var own := w.get_children(false)
		for c in w.get_children(true):
			if c is Control and not own.has(c):
				assert_bool((c as Control).get_global_rect().intersects(area)).is_true()
	# Bottom edge: the first row below the view's foot is partly in view, its items too.
	b.scroll.scroll_vertical = 0
	await settle(2)
	for vid in b.visible_ids():
		var r := b.cell_widget(int(vid)).get_global_rect()
		if r.position.y < area.end.y and r.end.y > area.end.y:
			var face := b.cell_widget(int(vid)).get_children(true)[0] as Control
			assert_bool(face.get_global_rect().intersects(area)).is_true()
			break


# ---------------------------------------------------------------- C4 / C5: the Card Details card

func _details() -> CardInspector:
	return CardInspector.open(host_control(Vector2(1600, 1000)), MatchView.def_view(SPAWN), Callable(), Rect2(), {"owned": true})


func test_details_card_does_not_flip_on_hover() -> void:
	var ins := _details()
	var w := ins.card_widget()
	assert_bool(w.flip_on_hover).is_false()
	w.mouse_entered.emit()
	assert_float(w.flip_t).is_equal(0.0)
	assert_bool(ins.card_hovered()).is_true()   # the thin hover halo instead
	assert_bool(w.hovered).is_true()
	w.mouse_exited.emit()
	assert_bool(w.hovered).is_false()


func test_details_have_no_view_art_button_and_the_image_opens_the_art() -> void:
	var ins := _details()
	for gb in ins.find_children("*", "GiltButton", true, false):
		assert_str(String((gb as GiltButton).text).to_lower()).is_not_equal("view art")
	assert_object(ins.find_child("ViewArt", true, false)).is_null()
	var w := ins.card_widget()
	assert_bool(ins.has_art()).is_true()
	assert_int(w.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	w.pressed.emit(w)
	assert_object(ins.art_viewer).is_not_null()
	assert_int(ins.art_viewer.card_id).is_equal(SPAWN)
	assert_bool(ins.is_ancestor_of(ins.art_viewer)).is_true()
	# A second click keeps the one viewer.
	var first := ins.art_viewer
	w.pressed.emit(w)
	assert_object(ins.art_viewer).is_same(first)


func test_deck_builder_details_keep_add_to_deck_alone_in_the_footer() -> void:
	var db := DeckBuilder.new()
	host_control(Vector2(1600, 1000)).add_child(db)
	await settle()
	var ins := db.inspect_card(SPAWN)
	assert_object(ins.add_button()).is_not_null()
	# No View Art button (C5). Owner, 9 Dec 2026: a chain card (Spawn) also has Transformations at the right.
	# Owner, 11 Dec 2026: "Buy a copy and customisation buttons should not be in the right click inspect modal at all".
	var names: Array = ins.modal().footer.get_children().map(func(c): return String(c.name))
	assert_array(names).is_equal(["AddToDeck", "Transformations"])


## Filtering the Collection down to a few cards hides the scroll bar: the cards keep their size (fitted to
## the width less the bar's room), so the layout settles instead of growing the cards until the bar is
## needed again (a loop that hung the game while the cell sizes chased the bar).
func test_filtering_to_a_few_cards_keeps_the_card_size() -> void:
	# Arrange
	var s := CardListScreen.new()
	host_control(Vector2(1600, 1000)).add_child(s)
	await settle()
	var before := s.browser.card_size()
	# Act
	s.browser.set_filter("type", ["Fire"])
	s.browser.set_filter("race", ["Dragon"])
	await settle(6)
	# Assert
	assert_int(s.browser.visible_count()).is_less(5)
	assert_bool(s.browser.scroll.get_v_scroll_bar().visible).is_false()
	assert_vector(s.browser.card_size()).is_equal(before)
