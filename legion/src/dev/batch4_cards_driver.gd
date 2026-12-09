extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/batch4_cards_shots.gd (owner, 9 Dec 2026, batch 4: card lists and icons).
## The 7 Dec staged match (fb1207d_match_driver, seen from seat 0) with a big Spent pile put in out of index order.
## The driver only reads the audio settings (Sfx muted in memory); it never writes user settings. Steps (`only`
## picks some, comma-separated):
##  "browser":  the pile browser on Spent mid-reveal and settled (index order), its Draw tab settled, and the same
##              browser under reduce motion (no animation).
##  "side":     the side panel's Spent list (a left click on the pile) mid-reveal and settled.
##  "deck":     the series View deck modal mid-reveal and settled.
##  "inspect":  the Card Details modal of a God unit (the new God race icon on the card and its Race tag, the bigger
##              ID), of a Power and of an Arcane (the new Power icon in the Category tag; Arcane's).
##  "filters":  the Collection's Filters popup (category icons) and the list filtered to Power + Arcane.
##  "campaign": the campaign map's View deck mid-reveal and settled (the shared DeckView layout).
## "inspect" also shows The Illusionist (typeless: no Type socket).

const GOD_UNIT := 203   # Zadus (God)

var spent_ids: Array = []


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	UIStyle.reduce_motion = false
	await _frames(5)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._clear_screens()
	await _frames(2)
	main._sessions._start_local_host({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"],
		"mode": "bot", "bot_deck_pick": false})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage()
	_stage_spent()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if _want("browser"):
		await _browser_step()
	if _want("side"):
		await _side_step()
	if _want("deck"):
		await _deck_step()
	if _want("inspect"):
		await _inspect_step()
	if _want("filters"):
		await _filters_step()
	if _want("campaign"):
		await _campaign_step()
	print("BATCH4 done")
	get_tree().quit()


## True when step `step` runs (`only` empty, or a comma-separated list naming it).
func _want(step: String) -> bool:
	return only == "" or step in only.split(",")


## Twenty more cards in my Spent pile, put in against index order (a mix of kinds).
func _stage_spent() -> void:
	var picks: Array = []
	var defs := CardDB.collectible()
	var step := maxi(1, defs.size() / 20)
	for i in range(0, defs.size(), step):
		picks.append(int(defs[i]["id"]))
		if picks.size() == 20:
			break
	picks.reverse()
	for id in picks:
		_new(a, id, "spent")
	spent_ids = picks


func _ids_of(ws: Array) -> Array:
	return ws.map(func(w): return int((w as CardWidget).view.get("id", -1)))


func _sorted_by_index(ids: Array) -> bool:
	var rank := CardDB.catalogue_rank()
	for i in range(1, ids.size()):
		if int(rank.get(int(ids[i - 1]), 1 << 30)) > int(rank.get(int(ids[i]), 1 << 30)):
			return false
	return true


func _browser_step() -> void:
	gs.inspect.open_pile("spent")
	await _wait(0.2)
	await _save("b4_01_pile_browser_mid_reveal")
	await _wait(1.4)
	var br: PileBrowser = gs.inspect.browser
	print("B4 spent ids ", _ids_of(br.card_widgets()), " index order ", _sorted_by_index(_ids_of(br.card_widgets())))
	await _save("b4_02_pile_browser_settled_index_order")
	br.show_zone("draw")
	await _wait(1.4)
	print("B4 draw ids ", _ids_of(br.card_widgets()), " index order ", _sorted_by_index(_ids_of(br.card_widgets())))
	await _save("b4_03_pile_browser_draw_settled_index_order")
	gs.inspect.close_all()
	await _wait(0.4)
	UIStyle.reduce_motion = true
	gs.inspect.open_pile("spent")
	await _frames(3)
	await _save("b4_04_pile_browser_reduce_motion_at_once")
	gs.inspect.close_all()
	UIStyle.reduce_motion = false
	await _wait(0.4)


func _side_step() -> void:
	gs.selection.open_pile("spent")
	await _wait(0.12)
	await _save("b4_05_side_pile_list_mid_reveal")
	await _wait(1.0)
	var ids: Array = gs.details.pile_rows().map(func(r): return int(m.cards[int(r.get_meta("uid"))]["id"]))
	print("B4 side ids ", ids, " index order ", _sorted_by_index(ids))
	await _save("b4_06_side_pile_list_settled_index_order")
	gs.details.close_pile()
	await _wait(0.4)


func _deck_step() -> void:
	var deck: Array = []
	for id in spent_ids:
		var c := Series.card_summary(int(id))
		c["deck_index"] = deck.size()
		deck.append(c)
	var modal := gs.overlays.show_deck_list(deck, "Your deck", "Deck · %d" % deck.size())
	await _wait(0.2)
	await _save("b4_07_series_view_deck_mid_reveal")
	await _wait(1.4)
	print("B4 series deck ids ", _ids_of(modal.find_children("*", "CardWidget", true, false)))
	await _save("b4_08_series_view_deck_settled")
	modal.close()
	await _wait(0.5)


func _first_of(cat: String) -> int:
	for d in CardDB.collectible():
		if String(d["category"]) == cat:
			return int(d["id"])
	return -1


func _inspect_step() -> void:
	var god := _put(a, GOD_UNIT, 2, "atk")
	host.broadcast()
	await _wait(0.8)
	gs.skip_effects()
	var w := _w_slot(a, "unit", int(m.cards[god]["slot"]))
	gs.inspect.inspect_widget(w)
	await _wait(1.0)
	await _save("b4_09_inspect_god_race_icon_and_id")
	var ins: CardInspector = gs.find_children("*", "CardInspector", true, false)[0]
	var idl := ins.id_label()
	print("B4 id label '%s' px %d" % [idl.text, idl.get_theme_font_size("font_size")])
	await _zoom("b4_09z_inspect_id_zoom", _srect(idl, 18).grow_side(SIDE_RIGHT, 120), 3)
	var infos := ins.find_children("*", "CardInfo", true, false)
	if not infos.is_empty():
		await _zoom("b4_09y_inspect_god_tags_zoom", _srect(infos[0] as Control, 10), 2)
	var cards := ins.find_children("*", "CardWidget", true, false)
	if not cards.is_empty():
		await _zoom("b4_09x_inspect_god_card_zoom", _srect(cards[0] as Control, 6), 2)
	CardInspector.close_all()
	await _wait(0.5)
	# m16: The Illusionist (a typeless Spirit) has no empty Type socket at its top right.
	CardInspector.open(gs, MatchView.def_view(177))
	await _wait(1.0)
	await _save("b4_16_inspect_illusionist_no_type_socket")
	var ill: CardInspector = gs.find_children("*", "CardInspector", true, false)[0]
	var ill_cards := ill.find_children("*", "CardWidget", true, false)
	if not ill_cards.is_empty():
		await _zoom("b4_16z_illusionist_card_zoom", _srect(ill_cards[0] as Control, 6), 2)
	CardInspector.close_all()
	await _wait(0.5)
	for cat in ["power", "arcane"]:
		var id := _first_of(cat)
		CardInspector.open(gs, MatchView.def_view(id))
		await _wait(1.0)
		await _save("b4_10_inspect_%s_category_icon" % cat)
		var ins2: CardInspector = gs.find_children("*", "CardInspector", true, false)[0]
		var inf := ins2.find_children("*", "CardInfo", true, false)
		if not inf.is_empty():
			await _zoom("b4_10z_inspect_%s_tags_zoom" % cat, _srect(inf[0] as Control, 10), 2)
		CardInspector.close_all()
		await _wait(0.5)


## A full-window layer over the match for a screen shown outside it (the match stays: no _clear_screens here).
func _overlay_layer() -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 90
	main.add_child(layer)
	var host_ctl := Control.new()
	host_ctl.size = get_viewport().get_visible_rect().size
	host_ctl.theme = UIStyle.make_theme()
	layer.add_child(host_ctl)
	return host_ctl


func _filters_step() -> void:
	var host_ctl := _overlay_layer()
	var cl := CardListScreen.new()
	cl.size = host_ctl.size
	host_ctl.add_child(cl)
	await _wait(1.5)
	var br: CardBrowser = cl.find_children("*", "CardBrowser", true, false)[0]
	br.set_filters_open(true)
	await _wait(0.8)
	await _save("b4_11_collection_filters_category_icons")
	br.set_filters_open(false)
	await _wait(0.4)
	br.set_filter("category", ["power", "arcane"])
	await _wait(0.8)
	await _save("b4_12_collection_power_arcane")
	br.set_filters_open(true)
	await _wait(0.8)
	await _save("b4_13_collection_power_arcane_filters_open")
	# The category icon row alone (unit, basic, spell, trap, power, fusion, arcane, spirit), enlarged.
	var row := Rect2()
	var found: Array = []
	for v in ["unit", "basic_unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]:
		var t := br.filter_menu.toggle_for("category", v)
		if t != null and t.is_visible_in_tree():
			found.append(v)
			row = _srect(t) if row.size == Vector2.ZERO else row.merge(_srect(t))
	print("B4 category row toggles ", found)
	if row.size != Vector2.ZERO:
		await _zoom("b4_13z_filters_category_icon_row_zoom", row.grow(8), 4)
	br.set_filters_open(false)
	await _wait(0.3)
	host_ctl.get_parent().queue_free()
	await _frames(3)


func _campaign_step() -> void:
	var theme_host := _overlay_layer()
	var r := CampaignRun.create("LEGN2026")
	r.deck = spent_ids.duplicate()
	r.upgrades = []
	for i in r.deck.size():
		r.upgrades.append(["atk"] if i % 7 == 3 else [])
	r.state = "map"
	var s := CampaignMapScreen.new(r)
	theme_host.add_child(s)
	await _wait(1.2)
	var modal := s.show_deck()
	await _wait(0.2)
	await _save("b4_14_campaign_view_deck_mid_reveal")
	await _wait(1.4)
	print("B4 campaign deck ids ", _ids_of(modal.find_children("*", "CardWidget", true, false)))
	await _save("b4_15_campaign_view_deck_settled_index_order")
	modal.close()
	await _wait(0.4)
	theme_host.get_parent().queue_free()

