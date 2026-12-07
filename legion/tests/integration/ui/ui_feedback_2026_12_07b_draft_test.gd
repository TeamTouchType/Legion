extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list (design/ui-feedback-2026-12-07b.md), the draft area, through real
## local series on the match screen:
## - B30: the View deck modal (the rewards' View deck and the deck choice's View full list) takes almost the
##   whole window; its cards stay at least the readable width, under the Main / Extra deck headers, and as many
##   share a row as the width allows. It follows a window resize.
## - B31: a Draft a card banner that cannot be drafted takes no hover glow.
## Story: design/ui-feedback-2026-12-07b.md B30 B31.

const DIR := "user://test_saves_fb1207b_draft"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


func _new_series() -> Series:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	return s


## A hot-seat series at the rewards stage after game 1 (seat 1 won).
func _series_at_rewards() -> Series:
	var s := _new_series()
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	return s


func _host(s: Series) -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"resume": s})
	return host


func _screen(host: LocalHost, sz: Vector2 = Vector2(1600, 1000)) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	return gs


func _settle() -> void:
	for i in 4:
		await await_idle_frame()


## The open deck modal's panel, cards and Main deck flow.
func _modal(gs: GameScreen) -> GiltModal:
	return gs.overlays.pile_box as GiltModal


## Asserts the modal fills `gs` but its margins and its Main deck rows hold as many readable cards as fit.
func _assert_fills(gs: GameScreen) -> void:
	var m := _modal(gs)
	assert_object(m).is_not_null()
	var want := gs.size - GameSeriesOverlay.DECK_MODAL_MARGIN * 2.0
	assert_vector(m.panel.size).is_equal_approx(want.floor(), Vector2(1, 1))
	assert_vector(m.panel.get_global_rect().get_center()).is_equal_approx(gs.get_global_rect().get_center(), Vector2(1.5, 1.5))
	var flow := m.find_child("MainDeck", true, false).find_child("Cards", true, false) as HFlowContainer
	var cards := flow.find_children("*", "CardWidget", true, false)
	assert_bool(cards.size() > 0).is_true()
	var w := (cards[0] as Control).size.x
	assert_float(w).is_greater_equal(CardBrowser.READABLE_W)
	var y0 := (flow.get_child(0) as Control).position.y
	var per := 0
	for cell in flow.get_children():
		if is_equal_approx((cell as Control).position.y, y0):
			per += 1
	var gap := GameSeriesOverlay.FLOW_H_GAP
	if cards.size() > per:
		# A full first row: one more readable card would not fit beside it.
		assert_float(per * w + (per - 1) * gap).is_less_equal(flow.size.x + 0.5)
		assert_float((per + 1) * CardBrowser.READABLE_W + per * gap).is_greater(flow.size.x)


# ---------------------------------------------------------------- B30

func test_b30_rewards_view_deck_fills_the_window_with_readable_cards_in_main_and_extra() -> void:
	# Arrange
	var gs := await _screen(_host(_series_at_rewards()))
	var deck: Array = gs.view["deck"]
	# Act
	gs.overlays._show_deck()
	await _settle()
	# Assert
	_assert_fills(gs)
	var m := _modal(gs)
	assert_int(m.find_children("*", "CardWidget", true, false).size()).is_equal(deck.size())
	assert_object(m.find_child("MainDeck", true, false)).is_not_null()
	assert_object(m.find_child("DeckGrid", true, false) as ScrollContainer).is_not_null()


func test_b30_deck_choice_full_list_uses_the_same_full_window_modal() -> void:
	# Arrange: the deck choice (before any pick).
	var gs := await _screen(_host(_new_series()))
	var buttons := gs.overlays.overlay_box.find_children("ViewFullList", "BaseButton", true, false)
	assert_bool(buttons.is_empty()).is_false()
	# Act: View full list.
	(buttons[0] as BaseButton).pressed.emit()
	await _settle()
	# Assert
	_assert_fills(gs)


func test_b30_a_wider_window_puts_more_cards_in_a_row_and_the_open_modal_follows_a_resize() -> void:
	# Arrange
	var gs := await _screen(_host(_series_at_rewards()))
	gs.overlays._show_deck()
	await _settle()
	var flow := _modal(gs).find_child("Cards", true, false) as HFlowContainer
	var per_at := func() -> int:
		var y0 := (flow.get_child(0) as Control).position.y
		return flow.get_children().filter(func(c): return is_equal_approx((c as Control).position.y, y0)).size()
	var narrow: int = per_at.call()
	# Act: the window widens (aspect "expand": a wider window is a wider frame).
	gs.size = Vector2(2200, 1000)
	await _settle()
	# Assert
	_assert_fills(gs)
	assert_int(per_at.call()).is_greater(narrow)


func test_b30_a_resize_after_the_modal_closed_leaves_it_alone() -> void:
	# Arrange: open then close the deck modal (freed).
	var gs := await _screen(_host(_series_at_rewards()))
	gs.overlays._show_deck()
	await _settle()
	_modal(gs).close()
	await await_millis(300)
	await _settle()
	assert_bool(is_instance_valid(gs.overlays.pile_box)).is_false()
	# Act: the window resizes (place_modals runs with the freed modal still referenced).
	gs.size = Vector2(1800, 1000)
	await _settle()
	# Assert: the host still fills the window, nothing reopened.
	assert_vector(gs.overlays.pile_popup.size).is_equal(gs.size)
	assert_bool(gs.overlays.pile_popup.visible).is_false()


func test_b30_modal_card_is_never_under_the_readable_width_and_fills_its_row() -> void:
	var least := CardBrowser.READABLE_W
	var gap := float(GameSeriesOverlay.FLOW_H_GAP)
	for list_w in [180.0, 220.0, 1000.0, 1456.0, 1700.0, 2400.0]:
		var c := GameSeriesOverlay.deck_modal_card(list_w)
		assert_float(c.x).is_greater_equal(least)
		assert_float(c.y).is_equal(floorf(c.x / GiltCardFace.ASPECT))
		var per := maxi(1, int(floorf((list_w + gap) / (least + gap))))
		if list_w >= least:
			# The row is full: per cards fit, and the widened card leaves less than a gap's slack per card.
			assert_float(per * c.x + (per - 1) * gap).is_less_equal(list_w)
			assert_float(list_w - (per * c.x + (per - 1) * gap)).is_less(float(per))


func test_b30_modal_size_is_the_window_less_its_margins() -> void:
	var sz := GameSeriesOverlay.deck_modal_size(Vector2(1600, 1000))
	assert_vector(sz).is_equal(Vector2(1600, 1000) - GameSeriesOverlay.DECK_MODAL_MARGIN * 2.0)
	# Never narrower than one readable card in its frame.
	var tiny := GameSeriesOverlay.deck_modal_size(Vector2(100, 100))
	assert_float(tiny.x).is_greater_equal(CardBrowser.READABLE_W + GameSeriesOverlay.DECK_MODAL_CHROME)


# ---------------------------------------------------------------- B31

func test_b31_only_banners_that_can_be_drafted_take_the_hover_glow() -> void:
	# Arrange: the rewards page's Draft a card banners (enabled exactly when the draft can be taken).
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	var banners := gs.overlays.overlay_box.find_children("Type_*", "CategoryBanner", true, false)
	assert_bool(banners.is_empty()).is_false()
	var can := gs.overlays.rewards.available("draft", gs.view.get("rewards", {}), gs.overlays.rewards._deck())
	# Act
	for b in banners:
		(b as CategoryBanner).mouse_entered.emit()
	# Assert: the draftable banners glow in their colour; an undraftable one would stay clear.
	for b in banners:
		var cb := b as CategoryBanner
		assert_bool(cb.enabled).is_equal(can)
		if can:
			assert_float(cb.glow_color().a).is_greater(0.0)
		else:
			assert_float(cb.glow_color().a).is_equal(0.0)
