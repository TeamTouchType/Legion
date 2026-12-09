extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4, on the real GameScreen bound to a local host: every pile and deck viewer lists in the
## card list's index order (the side panel's pile list, the pile browser's Draw pile, the series View deck), and each
## reveals its cards one by one when it opens (CardReveal); the side panel's list does not replay on a row click.

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var me: int
var _reduce_was := false


func before_test() -> void:
	_reduce_was = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	me = m.active
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[me])
	await await_idle_frame()


func after_test() -> void:
	CardInspector.close_all()
	UIStyle.reduce_motion = _reduce_was


## The card list's first `n` collectible ids, in its order.
func _list_order(n: int) -> Array:
	var out: Array = []
	for d in CardDB.collectible():
		out.append(int(d["id"]))
		if out.size() == n:
			break
	return out


## Puts the card list's first `n` cards into my `zone`, last first (out of index order).
func _fill(zone: String, n: int) -> Array:
	var ids := _list_order(n)
	for i in range(ids.size() - 1, -1, -1):
		TB.card(m, me, int(ids[i]), zone)
	host.broadcast()
	await await_idle_frame()
	return ids


func _rank_sorted(ids: Array) -> bool:
	var rank := CardDB.catalogue_rank()
	for i in range(1, ids.size()):
		if int(rank.get(int(ids[i - 1]), 1 << 30)) > int(rank.get(int(ids[i]), 1 << 30)):
			return false
	return true


func test_side_panel_pile_list_is_in_index_order_and_reveals_its_rows() -> void:
	# Arrange
	var ids := await _fill("spent", 6)
	# Act: a left click on my Spent pile opens its list in the side panel.
	gs.selection.open_pile("spent")
	# Assert: index order; the rows are hidden for the reveal.
	var rows := gs.details.pile_rows()
	assert_int(rows.size()).is_equal(6)
	var shown: Array = rows.map(func(r): return int(m.cards[int(r.get_meta("uid"))]["id"]))
	assert_array(shown).is_equal(ids)
	assert_bool(CardReveal.is_playing(gs.details.pile_list)).is_true()
	for r in rows:
		assert_float((r as Control).modulate.a).is_equal(0.0)


func test_side_panel_row_click_does_not_replay_the_reveal() -> void:
	# Arrange: the Spent list open and settled.
	await _fill("spent", 4)
	gs.selection.open_pile("spent")
	CardReveal.cancel(gs.details.pile_list)
	var uid := int(gs.details.pile_rows()[1].get_meta("uid"))
	# Act: a row is selected (the list rebuilds with that row open).
	gs.details.show_pile("spent", uid)
	# Assert
	assert_bool(CardReveal.is_playing(gs.details.pile_list)).is_false()
	for r in gs.details.pile_rows():
		assert_float((r as Control).modulate.a).is_equal(1.0)


func test_draw_browser_lists_by_index_and_keeps_the_real_order() -> void:
	# Arrange
	var before: Array = m.players[me]["draw"].duplicate()
	# Act
	assert_bool(gs.inspect.open_pile("draw")).is_true()
	# Assert: index order on screen, the real order untouched, the deal running.
	var shown: Array = gs.inspect.browser.card_widgets().map(func(w): return int(w.view["id"]))
	assert_int(shown.size()).is_equal(before.size())
	assert_bool(_rank_sorted(shown)).is_true()
	assert_array(m.players[me]["draw"]).is_equal(before)
	assert_bool(CardReveal.is_playing(gs.inspect.browser)).is_true()


func test_every_browser_tab_lists_by_index() -> void:
	await _fill("spent", 5)
	await _fill("exhaust", 4)
	gs.inspect.open_pile("spent")
	for z in ["spent", "exhaust", "extra", "draw"]:
		gs.inspect.browser.show_zone(z)
		var shown: Array = gs.inspect.browser.card_widgets().map(func(w): return int(w.view["id"]))
		assert_bool(_rank_sorted(shown)).override_failure_message("tab %s not in index order: %s" % [z, shown]).is_true()


func test_series_view_deck_lists_by_index_and_reveals() -> void:
	# Arrange: a deck summary list out of index order.
	var ids := _list_order(5)
	var deck: Array = []
	for i in range(ids.size() - 1, -1, -1):
		var c := Series.card_summary(int(ids[i]))
		c["deck_index"] = deck.size()
		deck.append(c)
	# Act
	var modal := gs.overlays.show_deck_list(deck, "Your deck", "Deck · 5")
	# Assert
	var cards := modal.find_children("*", "CardWidget", true, false)
	assert_array(cards.map(func(w): return int(w.view["id"]))).is_equal(ids)
	assert_bool(CardReveal.is_playing(modal)).is_true()
	modal.close()
