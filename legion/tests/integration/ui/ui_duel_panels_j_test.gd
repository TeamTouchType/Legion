extends GdUnitTestSuite
## Owner feedback 22 Oct 2026 (design/owner-feedback-2026-10-22.md), the duel's right-hand panels:
## J7 the turn panel's title, J5 the overlaid scroll cue, J3 pile rows that open on click only and
## J4 card details that follow clicks, not hovers.

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	UIStyle.reduce_motion = false
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()


func test_j7_turn_title_names_the_turn_only() -> void:
	# The player plates already mark whose turn it is; the name overlapped the clock.
	var title := gs.sidebar.turn_title.text
	assert_str(title).is_equal("Turn %d" % int(gs.mv["turn"]))
	assert_str(title).not_contains(String(gs.pv(int(gs.mv["active"]))["name"]))


## J5: long details (the forced overflow stands for a long card) with the cue at the top.
func _long_details() -> void:
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS, true)   # F7 (7 Dec 2026): the details are a tab of the side panel
	gs.details._set_empty(false)
	gs.details.details_view.custom_minimum_size = Vector2(0, 2400)
	await await_millis(400)


func test_j5_details_keep_their_size_when_the_scroll_cue_goes() -> void:
	# Arrange
	await _long_details()
	var sc: ScrollContainer = gs.details.details_scroll
	var cue: ScrollCue = gs.details.scroll_cue
	assert_bool(cue.visible).is_true()
	var rect_with_cue := _rect(sc)
	# Act: scrolled to the bottom, the cue fades out
	sc.scroll_vertical = 100000
	await await_millis(400)
	# Assert: the scroll area (and so its content) did not move or grow
	assert_bool(cue.visible).is_false()
	assert_vector(_rect(sc).position).is_equal(rect_with_cue.position)
	assert_vector(_rect(sc).size).is_equal(rect_with_cue.size)


func test_j5_scroll_cue_overlays_the_bottom_of_the_details() -> void:
	await _long_details()
	var sc: ScrollContainer = gs.details.details_scroll
	var cue: ScrollCue = gs.details.scroll_cue
	var r := _rect(cue)
	var area := _rect(sc)
	# Inside the scroll area, along its bottom edge, and clear of the scrollbar.
	assert_float(r.end.y).is_equal_approx(area.end.y, 0.5)
	assert_float(r.position.y).is_greater(area.position.y)
	assert_float(r.position.x).is_equal_approx(area.position.x, 0.5)
	var bar := sc.get_v_scroll_bar()
	assert_float(r.end.x).is_less_equal(_rect(bar).position.x + 0.5)


## Owner, 10 Dec 2026 (replaces J3's open-on-click): a click no longer expands a row; the hovered card is enough.
func test_draft_rows_do_not_expand_on_click() -> void:
	# Arrange: a read-only draft list row
	gs.piles.zone = GamePileList.DRAFT_ZONE
	var c: Dictionary = gs.pv(gs.me())["hand"][0]
	var row: Control = auto_free(gs.piles._row(c))
	add_child(row)
	# Act: hover, then click it twice
	row.mouse_entered.emit()
	_left_click(row)
	_left_click(row)
	# Assert: no expandable details at all
	assert_object(row.find_child("RowDetails", true, false)).is_null()
	assert_bool(row.find_children("*", "CardDetailsPanel", true, false).is_empty()).is_true()
	row.mouse_exited.emit()
	gs.piles.zone = ""


func test_j3_a_pile_row_closed_again_is_no_longer_the_selected_card() -> void:
	# Regression: closing a row with a second click left its card selected, so closing the pile
	# showed that card's details although nothing was selected any more.
	var watch := ErrorWatch.begin()
	var uid := TB.card(m, m.active, TB.WATER, "spent")
	host.broadcast()
	await await_idle_frame()
	gs.piles.open("spent")
	await await_idle_frame()
	_left_click(gs.piles.row_of(uid))
	await await_idle_frame()
	assert_int(gs.selected_uid).is_equal(uid)
	_left_click(gs.piles.row_of(uid))
	await await_idle_frame()
	gs.piles.close()
	assert_int(gs.selected_uid).is_equal(-1)
	assert_bool(gs.details.empty_art.visible).is_true()
	await await_idle_frame()
	assert_array(watch.end()).is_empty()   # the scroll to the closed row has run by now: no engine error


## P batch B4 (owner, 18 Nov) replaces J4's "hover leaves the details empty": with no card selected,
## the hovered card shows in the details panel, and the empty state returns when the hover ends.
func test_b4_hovering_a_card_with_nothing_selected_shows_it_until_the_hover_ends() -> void:
	# Arrange
	var uid: int = gs.hand.order[0]
	# Act
	gs.hover.debug_hover_hand(0)
	await await_millis(200)
	# Assert: the hover lifts the card and the panel shows it
	assert_bool(gs.hover.hv.is_empty()).is_false()
	assert_int(gs.details.details_uid()).is_equal(uid)
	assert_bool(gs.details.empty_art.visible).is_false()
	assert_str(gs.details.details_view.all_text()).contains(String(gs.details.find_card(uid)["name"]))
	# Act: the hover ends
	gs.hover.debug_clear()
	await await_idle_frame()
	# Assert
	assert_int(gs.details.details_uid()).is_equal(-1)
	assert_bool(gs.details.empty_art.visible).is_true()


func test_j4_clicking_a_card_shows_it_and_hovering_another_keeps_it() -> void:
	# Arrange
	var first: int = gs.hand.order[0]
	var w: CardWidget = gs.hand.items[first]["widget"]
	# Act: click it, then hover another card
	gs.selection.on_widget_pressed(w)
	await await_idle_frame()
	gs.hover.debug_hover_hand(gs.hand.order.size() - 1)
	await await_millis(200)
	# Assert
	assert_int(gs.details.details_uid()).is_equal(first)
	assert_bool(gs.details.empty_art.visible).is_false()
	assert_str(gs.details.details_view.all_text()).contains(String(gs.details.find_card(first)["name"]))
	gs.hover.debug_clear()
	assert_int(gs.details.details_uid()).is_equal(first)


func test_j4_clicking_the_selected_card_again_returns_to_the_empty_state() -> void:
	var first: int = gs.hand.order[0]
	var w: CardWidget = gs.hand.items[first]["widget"]
	gs.selection.on_widget_pressed(w)
	await await_idle_frame()
	gs.selection.on_widget_pressed(w)
	await await_idle_frame()
	assert_int(gs.details.details_uid()).is_equal(-1)
	assert_bool(gs.details.empty_art.visible).is_true()


func test_j4_the_empty_state_asks_for_a_click() -> void:
	assert_str(gs.details.empty_art.hint).contains("Click")
	assert_str(gs.details.empty_art.hint).not_contains("Hover")


static func _left_click(c: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	c.gui_input.emit(ev)


## The on-screen rect of `c` (the sidebar is scaled).
static func _rect(c: Control) -> Rect2:
	return c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
