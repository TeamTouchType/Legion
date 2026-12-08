extends GdUnitTestSuite
## Owner feedback of 8 Dec 2026 (later list), the parts testable without a screen.

const OLD_PREVIEW := Vector2(240, 360)


## "The popup card back on the deck list and draft list should be bigger": the floating rules card both lists
## show on hover (DeckCardGrid.PREVIEW, also the deck builder's ROW_PREVIEW) grows by a quarter, still 2:3.
func test_deck_and_draft_list_hover_card_is_bigger() -> void:
	# Arrange / Act
	var p := DeckCardGrid.PREVIEW
	# Assert
	assert_float(p.y).is_greater_equal(OLD_PREVIEW.y * 1.25)
	assert_float(p.x / p.y).is_equal_approx(2.0 / 3.0, 0.005)
	assert_object(DeckBuilder.ROW_PREVIEW).is_equal(p)


## "Decks tab should be on the left, cards on the right" (the Collection top bar).
func test_collection_top_bar_reads_decks_then_cards() -> void:
	# Arrange
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	# Act
	var bar := CollectionUi.frame(host, CollectionUi.TAB_DECKS)
	await await_idle_frame()
	# Assert
	assert_str(CollectionUi.tab_text(bar, 0)).is_equal("DECKS")
	assert_str(CollectionUi.tab_text(bar, 1)).is_equal("CARDS")
	assert_float((bar.tabs[CollectionUi.TAB_DECKS] as Control).global_position.x).is_less((bar.tabs[CollectionUi.TAB_COLLECTION] as Control).global_position.x)
	assert_bool(bar.tabs[CollectionUi.TAB_DECKS].active).is_true()


## Owner, 8 Dec 2026: "the card list on the deck builder screen should ... be scroll not pages", then: "instead of making
## the deck builder list five card wides, ... move it over to the left, keep the width it had before but make the right
## pane much wider and make the cards in the deck list a bit bigger".
const OLD_CARD_W := 216.0
const OLD_PANEL_W := 316.0


func test_deck_builder_list_keeps_its_width_at_the_left_scrolling_beside_a_wider_deck_panel() -> void:
	# Arrange
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	db.size = Vector2(1600, 1000)
	add_child(db)
	db.start_copy("Probe", [102, 102, 20, 88, 1, 1, 1])
	for i in 8:
		await await_idle_frame()
	# Act
	var b := db.browser
	var panel := db.find_child("DeckPanel", true, false) as Control
	# Assert: the list scrolls (no pager), four cards across at the old card size, from the page's left edge
	assert_int(b.paged_rows).is_equal(0)
	assert_object(b.pager).is_null()
	assert_int(b.columns()).is_equal(4)
	assert_float(b.card_size().x).is_equal_approx(OLD_CARD_W, 4.0)
	assert_float(b.cell_widget(int(b.visible_ids()[0])).get_global_rect().position.x).is_less(60.0)
	# The deck panel much wider; the deck's cards a bit bigger than in the old 316 px panel
	assert_float(panel.size.x).is_greater(OLD_PANEL_W * 1.6)
	var old_tile := DeckCardGrid.tile_size_for(OLD_PANEL_W - 40.0 - 18.0, DeckCardGrid.COLS, DeckCardGrid.GAP)
	var tile: Vector2 = db._grid.tile_size
	assert_float(tile.x).is_greater(old_tile.x * 1.2)
	assert_float(tile.x).is_less(old_tile.x * 1.6)
