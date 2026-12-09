extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: the shared one-by-one card reveal (CardReveal: its timings, the cap for a long list,
## reduce motion, cancel, the cards out of sight) and the shared listing order of every pile and deck viewer
## (CardOrder: the card list's index order, never cost or pile order).

const OptionsModal := preload("res://src/ui/game/prompt_options_modal.gd")

var _reduce_was := false


func before_test() -> void:
	CardDB.ensure_loaded()
	_reduce_was = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _reduce_was


## Collectible card ids in the card list's own order (CardBrowser "index": CardDB.collectible()).
func _list_order(n: int) -> Array:
	var out: Array = []
	for d in CardDB.collectible():
		out.append(int(d["id"]))
		if out.size() == n:
			break
	return out


## A host with `n` card widgets in a grid, in a ScrollContainer `clip_h` px tall (the rest of the cards below it).
func _grid_host(n: int, clip_h: float = 2000.0) -> Array:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1200, 900)
	add_child(host)
	var sc := ScrollContainer.new()
	sc.size = Vector2(1200, clip_h)
	host.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 5
	sc.add_child(grid)
	var ids := _list_order(n)
	var ws: Array = []
	for i in n:
		var w := CardWidget.new().setup(MatchView.def_view(int(ids[i % ids.size()])), "big")
		grid.add_child(w)
		ws.append(w)
	return [host, ws]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ------------------------------------------------------------------ timings

func test_step_is_the_deal_step_for_a_short_list() -> void:
	assert_float(CardReveal.step_for(1)).is_equal(0.0)
	assert_float(CardReveal.step_for(2)).is_equal_approx(CardReveal.STEP, 0.0001)
	assert_float(CardReveal.step_for(12)).is_equal_approx(CardReveal.STEP, 0.0001)


func test_a_long_list_never_spreads_past_the_cap() -> void:
	for n in [16, 40, 60, 120]:
		var last := CardReveal.delay_for(n - 1, n)
		assert_float(last).is_less_equal(CardReveal.MAX_SPREAD + 0.0001)
		assert_float(CardReveal.step_for(n)).is_less_equal(CardReveal.STEP)


func test_delays_rise_one_step_per_card() -> void:
	var n := 10
	for i in n:
		assert_float(CardReveal.delay_for(i, n)).is_equal_approx(CardReveal.STEP * i, 0.0001)


func test_forty_cards_land_within_a_second() -> void:
	# Arrange / act: the whole reveal of a 40-card deck, from the first card's start to the last card's landing.
	var total := CardReveal.total_for(40)
	# Assert
	assert_float(total).is_less_equal(CardReveal.MAX_SPREAD + CardReveal.card_time() + 0.0001)
	assert_float(total).is_less(1.0)
	assert_float(CardReveal.total_for(0)).is_equal(0.0)


# ------------------------------------------------------------------ play / cancel / reduce motion

func test_play_hides_the_cards_then_shows_every_one_in_place() -> void:
	# Arrange
	var made := _grid_host(8)
	var host: Control = made[0]
	var ws: Array = made[1]
	await _frames(2)
	var rest: Array = ws.map(func(w): return (w as Control).position)
	# Act
	var started := CardReveal.play(host, ws, Vector2.INF, false)
	# Assert: hidden at once, then all shown, full size, back in their slots.
	assert_bool(started).is_true()
	assert_bool(CardReveal.is_playing(host)).is_true()
	for w in ws:
		assert_float((w as Control).modulate.a).is_equal(0.0)
	await _frames(3)
	var tw := CardReveal.tween_of(host)
	assert_object(tw).is_not_null()
	await tw.finished
	await _frames(2)
	assert_bool(CardReveal.is_playing(host)).is_false()
	for i in ws.size():
		var w: CardWidget = ws[i]
		assert_float(w.modulate.a).is_equal(1.0)
		assert_vector(w.scale).is_equal(Vector2.ONE)
		assert_vector(w.fx_offset).is_equal_approx(Vector2.ZERO, Vector2(0.01, 0.01))
		assert_vector(w.position).is_equal_approx(rest[i], Vector2(0.5, 0.5))


func test_reduce_motion_shows_the_list_at_once() -> void:
	# Arrange
	UIStyle.reduce_motion = true
	var made := _grid_host(6)
	var ws: Array = made[1]
	# Act
	var started := CardReveal.play(made[0], ws)
	# Assert: nothing hidden, nothing running.
	assert_bool(started).is_false()
	assert_bool(CardReveal.is_playing(made[0])).is_false()
	for w in ws:
		assert_float((w as Control).modulate.a).is_equal(1.0)


func test_cancel_settles_every_card_at_once() -> void:
	# Arrange
	var made := _grid_host(6)
	var host: Control = made[0]
	var ws: Array = made[1]
	await _frames(2)
	CardReveal.play(host, ws, Vector2.INF, false)
	await _frames(3)
	# Act
	CardReveal.cancel(host)
	# Assert
	assert_bool(CardReveal.is_playing(host)).is_false()
	for w in ws:
		assert_float((w as Control).modulate.a).is_equal(1.0)
		assert_vector((w as Control).scale).is_equal(Vector2.ONE)
		assert_vector((w as CardWidget).fx_offset).is_equal(Vector2.ZERO)


func test_cancel_before_the_start_keeps_the_reveal_from_starting() -> void:
	var made := _grid_host(4)
	var host: Control = made[0]
	CardReveal.play(host, made[1], Vector2.INF, false)
	CardReveal.cancel(host)
	await _frames(4)
	assert_object(CardReveal.tween_of(host)).is_null()
	for w in made[1]:
		assert_float((w as Control).modulate.a).is_equal(1.0)


func test_cards_scrolled_out_of_sight_show_at_once() -> void:
	# Arrange: 20 cards, 5 to a row, in a scroll area that shows only the first row or so.
	var made := _grid_host(20, 300.0)
	var host: Control = made[0]
	var ws: Array = made[1]
	await _frames(2)
	# Act
	CardReveal.play(host, ws, Vector2.INF, false)
	await _frames(2)
	await _frames(1)
	# Assert: the last row (far below the clip) is already shown; the reveal runs for the cards in sight.
	assert_object(CardReveal.tween_of(host)).is_not_null()
	for i in range(15, 20):
		assert_float((ws[i] as Control).modulate.a).is_equal(1.0)
		assert_float((ws[i] as Control).scale.x).is_equal(1.0)
	CardReveal.cancel(host)


func test_a_new_play_replaces_the_running_one() -> void:
	var made := _grid_host(5)
	var host: Control = made[0]
	await _frames(2)
	CardReveal.play(host, made[1], Vector2.INF, false)
	await _frames(3)
	var first := CardReveal.tween_of(host)
	CardReveal.play(host, made[1], Vector2.INF, false)
	assert_bool(first.is_valid()).is_false()
	assert_bool(CardReveal.is_playing(host)).is_true()
	CardReveal.cancel(host)


# ------------------------------------------------------------------ order

func test_views_sort_in_the_card_list_index_order() -> void:
	# Arrange: the card list's first 12 cards, reversed.
	var ids := _list_order(12)
	var views: Array = []
	for i in range(ids.size() - 1, -1, -1):
		views.append(MatchView.def_view(int(ids[i])))
	# Act
	var out := CardOrder.views(views)
	# Assert
	assert_array(out.map(func(v): return int(v["id"]))).is_equal(ids)


func test_views_put_a_card_plainer_copies_first_and_unknown_cards_last() -> void:
	var ids := _list_order(2)
	var stamped := MatchView.def_view(int(ids[0]))
	stamped["upgrades"] = [{"key": "atk", "used": false}]
	stamped["uid"] = 7
	var plain := MatchView.def_view(int(ids[0]))
	plain["uid"] = 8
	var odd := {"name": "no id"}
	var out := CardOrder.views([odd, MatchView.def_view(int(ids[1])), stamped, plain])
	assert_int(int(out[0]["uid"])).is_equal(8)
	assert_int(int(out[1]["uid"])).is_equal(7)
	assert_int(int(out[2]["id"])).is_equal(int(ids[1]))
	assert_str(String(out[3]["name"])).is_equal("no id")


func test_positions_order_parallel_arrays_by_index() -> void:
	var ids := _list_order(3)
	var deck := [ids[2], ids[0], ids[1], ids[0]]
	var ups := [[], ["atk"], [], []]
	assert_array(CardOrder.positions(deck, ups)).is_equal([3, 1, 2, 0])
	assert_array(CardOrder.positions(deck)).is_equal([1, 3, 2, 0])


func test_every_pile_sorts_by_index_not_by_cost() -> void:
	# Arrange: two cards whose index order is the reverse of their cost order.
	var defs := CardDB.collectible()
	var a := {}
	var b := {}
	for i in defs.size():
		for j in range(i + 1, defs.size()):
			if defs[i].get("cost") != null and defs[j].get("cost") != null and int(defs[i]["cost"]) > int(defs[j]["cost"]):
				a = defs[i]
				b = defs[j]
				break
		if not a.is_empty():
			break
	assert_bool(a.is_empty()).is_false()
	var views := [MatchView.def_view(int(b["id"])), MatchView.def_view(int(a["id"]))]
	# Act / assert: Draw (once listed by cost) and every other pile list a before b.
	for zone in PileBrowser.ZONES:
		var out := PileBrowser.sorted(zone, views)
		assert_int(int(out[0]["id"])).is_equal(int(a["id"]))
		assert_int(int(out[1]["id"])).is_equal(int(b["id"]))


# ------------------------------------------------------------------ the pile browser

func test_pile_browser_lists_by_index_and_deals_its_cards() -> void:
	# Arrange
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var ids := _list_order(9)
	var piles := {"draw": [], "spent": [], "exhaust": [], "extra": []}
	for i in range(ids.size() - 1, -1, -1):
		var v := MatchView.def_view(int(ids[i]))
		v["uid"] = 100 + i
		piles["spent"].append(v)
	# Act
	var pb := PileBrowser.open_piles(host, piles, "spent")
	# Assert: index order, every card hidden for the deal.
	assert_array(pb.card_widgets().map(func(w): return int(w.view["id"]))).is_equal(ids)
	assert_bool(CardReveal.is_playing(pb)).is_true()
	for w in pb.card_widgets():
		assert_float((w as Control).modulate.a).is_equal(0.0)
	pb.close()


func test_pile_browser_rebuilt_mid_deal_keeps_dealing() -> void:
	# Arrange: a browser still dealing its cards.
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var ids := _list_order(6)
	var spent: Array = []
	for i in 5:
		var v := MatchView.def_view(int(ids[i]))
		v["uid"] = 200 + i
		spent.append(v)
	var pb := PileBrowser.open_piles(host, {"draw": [], "spent": spent, "exhaust": [], "extra": []}, "spent")
	await _frames(3)
	# Act: a new view lands mid-deal with one more card spent.
	var more := spent.duplicate()
	var extra := MatchView.def_view(int(ids[5]))
	extra["uid"] = 299
	more.append(extra)
	pb.set_piles({"draw": [], "spent": more, "exhaust": [], "extra": []})
	# Assert: the new grid is dealt too (not shown all at once).
	assert_int(pb.card_widgets().size()).is_equal(6)
	assert_bool(CardReveal.is_playing(pb)).is_true()
	for w in pb.card_widgets():
		assert_float((w as Control).modulate.a).is_equal(0.0)
	pb.close()


func test_pile_browser_under_reduce_motion_shows_the_cards_at_once() -> void:
	UIStyle.reduce_motion = true
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var pb := PileBrowser.open(host, "Spent", [MatchView.def_view(int(_list_order(1)[0]))])
	assert_bool(CardReveal.is_playing(pb)).is_false()
	assert_float((pb.card_widgets()[0] as Control).modulate.a).is_equal(1.0)
	pb.close()


# ------------------------------------------------------------------ the options modal and the campaign deck

func test_options_modal_reveals_its_cards() -> void:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var opts: Array = []
	var ids := _list_order(4)
	for i in ids.size():
		opts.append({"i": i, "card": MatchView.def_view(int(ids[i]))})
	var m: Control = OptionsModal.open(host, "Choose a card", opts, false)
	assert_bool(CardReveal.is_playing(m)).is_true()
	m.close()
	assert_bool(CardReveal.is_playing(m)).is_false()


func test_campaign_view_deck_lists_by_index_and_reveals() -> void:
	# Arrange: a run whose deck is out of index order, one copy stamped.
	SeriesStore.DIR = "user://test_saves_batch4_cards"
	CampaignRun.delete_save()
	var r := CampaignRun.create("LEGN2026")
	var ids := _list_order(4)
	r.deck = [ids[3], ids[0], ids[2], ids[0], ids[1]]
	r.upgrades = [[], ["atk"], [], [], []]
	r.state = "map"
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.size = CampaignMapScreen.STAGE
	add_child(s)
	# Act
	var m := s.show_deck()
	# Assert: index order (the plain copy before the stamped one), revealed.
	var cards := m.find_children("*", "CardWidget", true, false)
	assert_array(cards.map(func(w): return int(w.view["id"]))).is_equal([ids[0], ids[0], ids[1], ids[2], ids[3]])
	assert_int(((cards[0] as CardWidget).view.get("upgrades", []) as Array).size()).is_equal(0)
	assert_int(((cards[1] as CardWidget).view.get("upgrades", []) as Array).size()).is_equal(1)
	assert_bool(CardReveal.is_playing(m)).is_true()
	CardReveal.cancel(m)
	CampaignRun.delete_save()


func test_pile_browser_with_every_kind_keeps_its_width_and_centre() -> void:
	# Arrange: a Spent pile of every kind (its legend is wider than the panel beside the tabs).
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var spent: Array = []
	var seen := {}
	for d in CardDB.collectible():
		var cat := String(d["category"])
		if int(seen.get(cat, 0)) < 2:
			seen[cat] = int(seen.get(cat, 0)) + 1
			spent.append(MatchView.def_view(int(d["id"])))
	var pb := PileBrowser.open_piles(host, {"draw": [spent[0]], "spent": spent, "exhaust": [], "extra": []}, "spent")
	await _frames(3)
	# Assert: the legend drops under the tabs; the panel keeps the design width, centred, on every tab.
	assert_bool(pb.legend_below()).is_true()
	for z in ["spent", "draw"]:
		pb.show_zone(z)
		await _frames(3)
		assert_float(pb._panel.size.x).is_equal_approx(PileBrowser.PANEL.x, 0.5)
		assert_float(pb._panel.position.x * 2.0 + pb._panel.size.x).is_equal_approx(host.size.x, 1.5)
	assert_bool(pb.legend_below()).is_false()
	pb.close()


# ------------------------------------------------------------------ design review 1 (M13, m16)

func test_a_typeless_unit_draws_no_type_socket() -> void:
	# The Illusionist (177) has no Type: no empty socket. A typed unit keeps its socket.
	var illusionist := MatchView.def_view(177)
	assert_str(String(illusionist.get("type", ""))).is_empty()
	assert_bool(GiltCardFace.shows_type_ring(illusionist)).is_false()
	assert_bool(GiltCardFace.shows_type_ring(MatchView.def_view(1))).is_true()
	assert_bool(GiltCardFace.shows_type_ring({"name": "x"})).is_false()


func test_campaign_and_series_deck_views_share_one_layout() -> void:
	# Arrange
	SeriesStore.DIR = "user://test_saves_batch4_cards"
	CampaignRun.delete_save()
	var r := CampaignRun.create("LEGN2026")
	var ids := _list_order(14)
	r.deck = ids.duplicate()
	r.state = "map"
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.size = CampaignMapScreen.STAGE
	add_child(s)
	# Act
	var m := s.show_deck()
	CardReveal.cancel(m)
	# Assert: the shared sections (a "Main deck" header with its count) and the shared card size, which fills the
	# list's width (no dead band at the right).
	var main_box := m.find_child("MainDeck", true, false)
	assert_object(main_box).is_not_null()
	var val := main_box.find_child("Value", true, false) as Label
	assert_str(val.text).is_equal(str(ids.size()))
	var want := DeckView.card_size(m.panel_size.x)
	var cards := m.find_children("*", "CardWidget", true, false)
	assert_vector((cards[0] as Control).custom_minimum_size).is_equal(want)
	var list_w := m.panel_size.x - GameSeriesOverlay.DECK_MODAL_CHROME
	var per := int(floorf((list_w + GameSeriesOverlay.FLOW_H_GAP) / (want.x + GameSeriesOverlay.FLOW_H_GAP)))
	assert_float(list_w - (per * want.x + (per - 1) * GameSeriesOverlay.FLOW_H_GAP)).is_less(float(per))
	CampaignRun.delete_save()
