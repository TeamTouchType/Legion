extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, third list (design/ui-feedback-2026-12-07c.md):
## - D1: Basic Units are hidden by default in the Collection and the deck builder; the Filters popup's Basic
##   toggle brings them back (beside every other category); Clear filters hides them again; the default is not
##   a filter in use. A pool browser (the Add a card reward) still lists its pool whole.
## - D2: the draft's locked-in wait shows how many cards the opponent has drafted, as gems (no count in words).
## - D5: the rewards' deck grid marks the picked copy with the card list's selection glow, not the CardWidget's
##   pulsing corner brackets.
## Expectations are counted from CardDB so card data changes do not break them.
## Story: design/ui-feedback-2026-12-07c.md D1 D2 D5.

const DIR := "user://test_saves_fb1207c_menus"
const DraftHelper := preload("res://tests/helpers/draft_helper.gd")
const BASIC := "basic_unit"


func before_test() -> void:
	UIStyle.reduce_motion = true
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)


func after_test() -> void:
	UIStyle.reduce_motion = false
	CardInspector.close_all()
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


static func _is_basic(id: Variant) -> bool:
	return String(CardDB.get_def(int(id))["category"]) == BASIC


## A browser of the collectible cards with the Basic Units hidden by default (as the deck builder's).
func _browser(pool: Array = []) -> CardBrowser:
	var b: CardBrowser = auto_free(CardBrowser.new(true))
	b.hide_basics = true
	b.pool = pool
	b.size = Vector2(900, 700)
	add_child(b)
	b.build()
	return b


func _basic_ids(defs: Array = CardDB.collectible()) -> Array:
	return defs.filter(func(d): return String(d["category"]) == BASIC).map(func(d): return int(d["id"]))


# ---------------------------------------------------------------- D1

func test_collection_opens_without_basic_units_expected_filters_at_rest() -> void:
	# Arrange
	var s: CardListScreen = auto_free(CardListScreen.new())
	# Act
	add_child(s)
	# Assert
	var want := CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"])) \
		and String(d["category"]) != BASIC).size()
	assert_int(s.browser.visible_count()).is_equal(want)
	for id in s.browser.visible_ids():
		assert_bool(_is_basic(id)).is_false()
	assert_int(s.browser.active_filter_count()).is_equal(0)


func test_deck_builder_catalogue_opens_without_basic_units_expected() -> void:
	# Arrange
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	# Act
	add_child(db)
	# Assert
	assert_bool(db.browser.visible_ids().is_empty()).is_false()
	for id in db.browser.visible_ids():
		assert_bool(_is_basic(id)).is_false()
	assert_int(db.browser.active_filter_count()).is_equal(0)


func test_basic_toggle_at_rest_greyed_expected_other_categories_in_full_colour() -> void:
	# Arrange / Act
	var b := _browser()
	b.filter_menu.sync()
	# Assert
	var basic := b.filter_menu.toggle_for("category", BASIC) as CardFilterMenu.FilterToggle
	var unit := b.filter_menu.toggle_for("category", "unit") as CardFilterMenu.FilterToggle
	assert_bool(basic.greyed()).is_true()
	assert_bool(unit.greyed()).is_false()
	assert_bool(unit.button_pressed).is_false()


func test_basic_toggle_lit_brings_basic_units_back_expected_beside_every_other_card() -> void:
	# Arrange
	var b := _browser()
	var all_count := CardDB.collectible().size()
	# Act
	b.filter_menu.toggle_for("category", BASIC).button_pressed = true
	# Assert
	assert_int(b.visible_count()).is_equal(all_count)
	for id in _basic_ids():
		assert_bool(b.is_shown(id)).is_true()
	assert_int(b.active_filter_count()).is_equal(1)
	assert_bool(b.filter_menu.toggle_for("category", BASIC).button_pressed).is_true()
	assert_bool((b.filter_menu.toggle_for("category", "spell") as CardFilterMenu.FilterToggle).greyed()).is_false()


func test_basic_toggle_unlit_again_hides_basic_units_expected() -> void:
	# Arrange
	var b := _browser()
	var t := b.filter_menu.toggle_for("category", BASIC)
	t.button_pressed = true
	# Act
	t.button_pressed = false
	# Assert
	for id in _basic_ids():
		assert_bool(b.is_shown(id)).is_false()
	assert_int(b.active_filter_count()).is_equal(0)


func test_clear_filters_after_basic_lit_hides_basic_units_expected() -> void:
	# Arrange
	var b := _browser()
	b.filter_menu.toggle_for("category", BASIC).button_pressed = true
	# Act
	b.clear_filters()
	# Assert
	for id in _basic_ids():
		assert_bool(b.is_shown(id)).is_false()
	assert_int(b.active_filter_count()).is_equal(0)


func test_category_lit_at_rest_narrows_expected_to_that_category_only() -> void:
	# Arrange
	var b := _browser()
	var spells := CardDB.collectible().filter(func(d): return String(d["category"]) == "spell").size()
	# Act
	b.filter_menu.toggle_for("category", "spell").button_pressed = true
	# Assert
	assert_int(b.visible_count()).is_equal(spells)
	assert_bool((b.filter_menu.toggle_for("category", "unit") as CardFilterMenu.FilterToggle).greyed()).is_true()


func test_pool_browser_with_hide_basics_lists_its_pool_whole_expected() -> void:
	# Arrange
	var basic: int = _basic_ids()[0]
	var other: int = int(CardDB.collectible().filter(func(d): return String(d["category"]) != BASIC)[0]["id"])
	# Act
	var b := _browser([basic, other])
	# Assert
	assert_bool(b.is_shown(basic)).is_true()
	assert_bool(b.is_shown(other)).is_true()


func test_collection_go_to_basic_unit_shows_it_expected() -> void:
	# Arrange
	var s: CardListScreen = auto_free(CardListScreen.new())
	add_child(s)
	var basic: int = _basic_ids(CardDB.all())[0]
	assert_bool(s.browser.is_shown(basic)).is_false()
	# Act
	await s.go_to_card(basic)
	# Assert
	assert_bool(s.browser.is_shown(basic)).is_true()


# ---------------------------------------------------------------- D2

func test_draft_wait_shows_opponents_drafted_cards_expected_as_gems() -> void:
	# Arrange: a draft with both seats driven by the test; seat 1 drafts three cards, seat 0 drafts all and locks in.
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["Ann", "Bea"]})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 3:
		host.handle(1, {"t": "draft_pick", "index": 0})
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	# Act
	host.handle(0, DraftHelper.default_basic_cmd())      # owner, 8 Dec 2026: the basic is chosen first
	host.handle(0, {"t": "draft_confirm"})
	for i in 4:
		await await_idle_frame()
	# Assert
	var plate := gs.overlays.overlay_box.find_child("WaitPlate", true, false) as WaitPlate
	assert_object(plate).is_not_null()
	var pips := plate.find_child("OpponentDraftPips", true, false) as GiltPips
	assert_object(pips).is_not_null()
	var od: Dictionary = gs.view["draft"]["opponent"]
	assert_int(int(od["step"])).is_equal(3)
	assert_int(pips.filled).is_equal(3)
	assert_int(pips.count).is_equal(int(od["total"]))
	# Show, don't tell: no "3 of N" written on the plate.
	for l in plate.find_children("*", "Label", true, false):
		assert_str((l as Label).text).not_contains("%d" % int(od["total"]))


func test_opponent_draft_pips_without_progress_expected_none() -> void:
	# Arrange / Act / Assert
	assert_object(DeckSelectView.opponent_draft_pips({})).is_null()
	assert_object(DeckSelectView.opponent_draft_pips({"draft": {"opponent": {"step": 0, "total": 0}}})).is_null()


# ---------------------------------------------------------------- D5

func test_reward_deck_cell_selected_glows_expected_no_corner_brackets() -> void:
	# Arrange
	var cell: GameRewardPanels.DeckCell = auto_free(GameRewardPanels.DeckCell.new())
	var cw := CardWidget.new()
	cw.setup(MatchView.def_view(int(CardDB.collectible()[0]["id"])), "hand")
	cell.add_child(cw)
	cell.card = cw
	# Act
	cell.selected = true
	# Assert: the card list's selection glow, not the CardWidget's selected brackets.
	assert_bool(cw.selected).is_false()
	var glow := cell.find_child("SelectGlow", true, false) as CardBrowser.SelGlow
	assert_object(glow).is_not_null()
	assert_bool(glow.selected).is_true()
	assert_bool(glow.visible).is_true()
	# Act
	cell.selected = false
	# Assert
	assert_bool(glow.visible).is_false()
