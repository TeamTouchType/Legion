extends GdUnitTestSuite
## Owner feedback of 6 Dec 2026 on the pre-series draft (design/ui-feedback-2026-12-06.md P1-P19), the pieces
## without a running series: the shared deck card grid (P5, also the deck builder's), the categories'
## "N remaining" (P3), the DRAFTED gems spread across the wallet (P4), the score left out of a player row (P6),
## Your Deck's groups and no tags (P17, P19), the wait's card fit (P18) and the series page's cog (P16).
## Story: design/ui-feedback-2026-12-06.md P3-P6, P16-P19.

const View := preload("res://src/ui/game/deck_select_view.gd")
## A Fusion (Razeon Storm) and a spell (Fog of War) from data/cards.json; UNIT (a main-deck unit, the Water
## Mage basic unit) is set in before().
const FUSION := 56
const SPELL := 81
var UNIT := -1


func before() -> void:
	CardDB.ensure_loaded()
	UNIT = Series.basic_for("Water", "Mage")


func _dr(complete: bool) -> Dictionary:
	return {"categories": ["unit", "spell", "extra"], "labels": {"unit": "Unit", "spell": "Spell", "extra": "Extra Deck"},
		"left": {"unit": 0, "spell": 0, "extra": 0} if complete else {"unit": 2, "spell": 1, "extra": 0},
		"category": "" if complete else "unit", "complete": complete, "total": 5, "step": 5 if complete else 2,
		"basic_copies": 3, "basic": Series.card_summary(Series.basic_for("Water", "Mage")),
		"picked": [Series.card_summary(UNIT), Series.card_summary(UNIT), Series.card_summary(FUSION)],
		"bonus_options": [82, 83], "bonus": -1}


# ---------------------------------------------------------------- P5: DeckCardGrid

func test_p5_grid_has_one_tile_per_copy_in_main_and_extra_groups() -> void:
	var g: DeckCardGrid = auto_free(DeckCardGrid.new())
	add_child(g)
	g.sync({UNIT: 2, FUSION: 1, SPELL: 1})
	assert_int(g.tiles().size()).is_equal(4)
	assert_int(g.tiles_of(UNIT).size()).is_equal(2)
	assert_int(g.total("main")).is_equal(3)
	assert_int(g.total("extra")).is_equal(1)
	assert_str((g.sections["main"]["value"] as Label).text).is_equal("3")
	assert_object(g.tiles_of(FUSION)[0].get_parent()).is_equal(g.sections["extra"]["list"])
	assert_str(g.header("main").title.text).is_equal("MAIN DECK")
	assert_str(g.header("extra").title.text).is_equal("EXTRA DECK")


func test_p5_grid_reuses_tiles_and_hides_an_empty_group() -> void:
	var g: DeckCardGrid = auto_free(DeckCardGrid.new())
	add_child(g)
	g.sync({UNIT: 2, FUSION: 1})
	var first: Control = g.tiles_of(UNIT)[0]
	g.sync({UNIT: 3})
	assert_object(g.tiles_of(UNIT)[0]).is_same(first)
	assert_int(g.tiles_of(UNIT).size()).is_equal(3)
	assert_bool((g.sections["extra"]["box"] as Control).visible).is_false()
	assert_array(g.tiles_of(FUSION)).is_empty()


func test_p5_hovered_tile_floats_its_rules_back_beside_the_anchor() -> void:
	var layer: Control = auto_free(Control.new())
	layer.size = Vector2(1600, 1000)
	add_child(layer)
	var anchor := Panel.new()
	anchor.position = Vector2(1200, 100)
	anchor.size = Vector2(340, 800)
	layer.add_child(anchor)
	var g := DeckCardGrid.new()
	g.size = Vector2(280, 400)
	anchor.add_child(g)
	g.attach_preview(layer, anchor)
	g.sync({UNIT: 1})
	await await_idle_frame()
	var t: DeckCardGrid.Tile = g.tiles()[0]
	assert_object(g.shown_preview()).is_null()
	t.mouse_entered.emit()
	var p := g.shown_preview()
	assert_object(p).is_not_null()
	assert_float(p.flip_t).is_equal(1.0)   # its rules back
	assert_float(p.position.x + DeckCardGrid.PREVIEW.x).is_less_equal(anchor.position.x)
	t.mouse_exited.emit()
	# Owner, 18 Dec 2026 (#6): it holds for PREVIEW_HOLD s after the pointer leaves.
	await get_tree().create_timer(DeckCardGrid.PREVIEW_HOLD + 0.15).timeout
	assert_object(g.shown_preview()).is_null()


func test_p5_a_non_clickable_grid_keeps_the_arrow_and_emits_right_clicks() -> void:
	var g: DeckCardGrid = auto_free(DeckCardGrid.new())
	g.clickable = false
	add_child(g)
	g.sync({SPELL: 1})
	var got := []
	g.tile_right_pressed.connect(func(t): got.append(t))
	var t: DeckCardGrid.Tile = g.tiles()[0]
	assert_int(t.mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)
	t.right_pressed.emit(t)
	assert_array(got).is_equal([t])


func test_p5_tile_size_fits_the_columns_to_the_width() -> void:
	var sz := DeckCardGrid.tile_size_for(271.0, 4, 5)
	assert_float(sz.x).is_equal(64.0)
	assert_float(sz.y).is_equal_approx(64.0 / GiltCardFace.ASPECT, 0.1)
	assert_vector(DeckCardGrid.tile_size_for(0.0, 4, 5)).is_equal(Vector2.ZERO)


func test_p5_draft_counts_hold_picks_basic_copies_and_bonus() -> void:
	var dr := _dr(true)
	dr["bonus"] = 82
	var c := View.draft_counts(dr)
	assert_int(int(c[UNIT])).is_equal(2 + 3)   # two drafted copies and the basic unit's three
	assert_int(int(c[FUSION])).is_equal(1)
	assert_int(int(c[82])).is_equal(1)


# ---------------------------------------------------------------- P3 / P4: the left list

func test_p3_rows_say_how_many_remain_and_a_done_row_has_its_tick() -> void:
	var v: DeckSelectView = View.new(null)
	var ft: DeckSelectView.CategoryList = auto_free(v.category_tabs(_dr(false)))
	add_child(ft)
	var unit := ft.tab("unit") as DeckSelectView.CategoryRow
	var extra := ft.tab("extra") as DeckSelectView.CategoryRow
	assert_str(unit.remaining_label.text).is_equal("2 remaining")
	assert_object(unit.find_child("DoneTick", true, false)).is_null()
	assert_bool(extra.remaining_label.visible).is_false()
	assert_object(extra.find_child("DoneTick", true, false)).is_not_null()
	# No gems on a category row any more.
	for k in ["unit", "spell", "extra"]:
		assert_bool((ft.tab(k).find_child("Cost", true, false) as Control).visible).is_false()


func test_p3_the_label_stays_clear_of_the_title() -> void:
	var v: DeckSelectView = View.new(null)
	var ft: DeckSelectView.CategoryList = auto_free(v.category_tabs(_dr(false)))
	ft.size = Vector2(330, 800)
	add_child(ft)
	await await_idle_frame()
	var row := ft.tab("unit") as DeckSelectView.CategoryRow
	var title := row.get_node("Title") as Label
	assert_float(title.position.x + title.size.x).is_less_equal(row.remaining_label.position.x)
	assert_float(row.remaining_label.position.x + row.remaining_label.size.x).is_less_equal(row.size.x)


func test_p4_drafted_gems_spread_across_the_wallet() -> void:
	var l: DeckSelectView.CategoryList = auto_free(DeckSelectView.CategoryList.new())
	l.size = Vector2(330, 800)
	l.set_progress(3, 12)
	add_child(l)
	await await_idle_frame()
	var p := l.find_child("DraftPips", true, false) as DeckSelectView.SpreadPips
	assert_object(p).is_not_null()
	var wallet := l.find_child("Wallet", true, false) as Control
	var body := (wallet as DeckSelectView.Wallet).body
	assert_float(p.size.x).is_equal_approx(body.size.x, 0.5)
	# First gem at the left edge, the last at the right edge.
	assert_float(p.step() * 11.0 + p.pip_px).is_equal_approx(p.size.x, 0.5)
	assert_float(p.step()).is_greater(p.pip_px + p.gap)


# ---------------------------------------------------------------- P6: score

func test_p6_a_player_row_can_leave_its_score_out() -> void:
	var r: SeriesPlayerRow = auto_free(SeriesPlayerRow.new("You", 0, true))
	assert_bool(r.score_label.visible).is_true()
	r.score_shown = false
	assert_bool(r.score_label.visible).is_false()


# ---------------------------------------------------------------- P17 / P19 / P10: Your Deck

func test_p19_your_deck_has_no_category_tags() -> void:
	var v: DeckSelectView = View.new(null)
	var pane: Control = auto_free(v.confirm_pane(_dr(true)))
	add_child(pane)
	assert_object(pane.find_child("DraftedCounts", true, false)).is_null()
	assert_array(pane.find_children("*", "GiltTag", true, false)).is_empty()
	assert_object(pane.find_child("ConfirmSelections", true, false)).is_not_null()


func test_p10_centre_view_opens_basic_and_bonus_only_once_complete() -> void:
	var v: DeckSelectView = View.new(null)
	assert_str(v.centre_view(_dr(false))).is_equal("offer")
	assert_str(v.centre_view(_dr(true))).is_equal("deck")   # no bonus offer by itself
	v._draft_view = "bonus"
	assert_str(v.centre_view(_dr(false))).is_equal("offer")
	assert_str(v.centre_view(_dr(true))).is_equal("bonus")
	var taken := _dr(true)
	taken["bonus"] = 82
	assert_str(v.centre_view(taken)).is_equal("deck")   # a bonus already taken: nothing to offer
	v._draft_view = "basic"   # owner, 9 Dec 2026: the basic unit picker is the complete view itself
	assert_str(v.centre_view(_dr(true))).is_equal("deck")


# ---------------------------------------------------------------- P18: the wait's fit

func test_p18_cards_fit_the_area_as_large_as_possible() -> void:
	# Arrange
	# E2 (owner, 7 Dec 2026): cards a bit taller, 2:3: the area is 6% taller to fit the same deck (it was 1400,
	# where the 2:3 cards now scroll at the readable width).
	var area := Vector2(1100, 1485)
	# Act
	var sz := GameSeriesOverlay.fit_card_size([11, 3], area, GiltCardFace.ASPECT, 240.0, 74.0)
	# Assert: between the readable least (G8, 7 Dec 2026) and the largest card
	assert_float(sz.x).is_less_equal(240.0)
	assert_float(sz.x).is_greater_equal(CardBrowser.READABLE_W)
	# It fits: rows of each group at that width stay within the height.
	var per_row := int(floorf((area.x + GameSeriesOverlay.FLOW_H_GAP) / (sz.x + GameSeriesOverlay.FLOW_H_GAP)))
	var rows := ceili(11.0 / per_row) + ceili(3.0 / per_row)
	var h := rows * (sz.x / GiltCardFace.ASPECT + GameSeriesOverlay.COPIES_GAP + GameSeriesOverlay.COPIES_H) \
		+ (rows - 2) * GameSeriesOverlay.FLOW_V_GAP + 74.0
	assert_float(h).is_less_equal(area.y)
	# A small deck gets the largest card.
	assert_float(GameSeriesOverlay.fit_card_size([3], area, GiltCardFace.ASPECT, 240.0).x).is_equal(240.0)


func test_g8_a_deck_that_does_not_fit_keeps_readable_cards() -> void:
	# G8 (owner, 7 Dec 2026): never under the Add a card reward's card width; the list scrolls instead.
	assert_float(GameSeriesOverlay.fit_card_size([400], Vector2(300, 200), GiltCardFace.ASPECT, 200.0).x).is_equal(CardBrowser.READABLE_W)
	assert_float(GameSeriesOverlay.fit_card_size([30], Vector2(744, 500), GiltCardFace.ASPECT, 120.0, 0.0, false).x).is_equal(CardBrowser.READABLE_W)


func test_p18_wait_group_sizes_split_main_and_extra() -> void:
	var groups := [{"id": UNIT}, {"id": SPELL}, {"id": FUSION}]
	var is_extra := func(g): return DeckStore.is_extra(int(g["id"]))
	assert_array(View.wait_group_sizes(groups, is_extra)).is_equal([2, 1])
	assert_array(View.wait_group_sizes([{"id": UNIT}], is_extra)).is_equal([1])


# ---------------------------------------------------------------- P16: the cog

func test_p16_series_page_has_a_cog_and_no_crumb_or_best_of() -> void:
	var page: SeriesPage = auto_free(SeriesPage.new())
	page.size = Vector2(1600, 1000)
	add_child(page)
	page.set_top("Draft")
	await await_idle_frame()
	assert_bool(page.cog.is_visible_in_tree()).is_true()
	# Owner, 10 Dec 2026, batch b #38: the menu button is a burger (it opens the in-game menu).
	assert_str(page.cog.icon_name).is_equal("menu")
	assert_bool(page.top_bar.back_button.is_visible_in_tree()).is_false()
	assert_object(page.find_child("BestOf", true, false)).is_null()
	var hit := [0]
	page.menu_pressed.connect(func(): hit[0] += 1)
	page.cog.pressed.emit()
	assert_int(hit[0]).is_equal(1)
	# The cog sits at the top bar's right end.
	assert_float(page.cog.get_global_rect().end.x).is_greater(1500.0)
	assert_float(page.cog.get_global_rect().end.y).is_less_equal(SeriesPage.TOP_H)
