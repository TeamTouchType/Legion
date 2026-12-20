extends "res://tests/visual/screen_baseline.gd"
## The collection, campaign and end of series screens that screen_baseline does not show, at fixed frames of their
## animations too: the spin, the customise screen, the art viewer, the event page, offers, the post-game screen, the
## map's burn and flip, the graph, the piles, the unlock and the toasts. A PNG and a text list each, compared as
## screen_baseline's. `--fixed-fps 60` makes frame n of a run the same moment in every run:
##   GODOT_BG_HOME=<new empty dir> tools/godot_bg.sh --path legion --fixed-fps 60 -s res://tests/visual/screen_sheet.gd
##   -- <absolute output dir> [<part of a group's name>]

const UNIT := 7
const FUSION := 59
const CHAIN := 35
const DECK := [1, 1, 1, 7, 7, 38, 38, 47, 82, 40, 84, 46, 103, 59]

var only := ""
var page: Control


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## The picture now, with no wait: `n` names the screen and the moment.
func _snap(n: String) -> void:
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	var rows: PackedStringArray = []
	_list(root, rows)
	rows.sort()
	var f := FileAccess.open(out_dir.path_join(n + ".txt"), FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()


## Pictures of `n` at each frame number of `at`, counted from now.
func _film(n: String, at: Array) -> void:
	var f := 0
	for k in at:
		await _frames(int(k) - f)
		f = int(k)
		await _snap("%s_f%03d" % [n, f])


## A fresh full-window page to put a screen on.
func _fresh() -> Control:
	if page != null and is_instance_valid(page):
		page.queue_free()
	CardInspector.close_all()
	await _frames(3)
	seed(20261219)
	page = Control.new()
	page.name = "Page"
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(GiltBackdrop.new("page"))
	await _frames(1)
	return page


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _seed_for(id: int, finish: String, alt: bool) -> int:
	for s in 50000:
		var r := CardCollection.roll(id, _rng(s))
		if r["finish"] == finish and (r["art"] == "alt") == alt:
			return s
	return 0


func _views(ids: Array) -> Array:
	return ids.map(func(i): return MatchView.summary_view(Series.card_summary(int(i))))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	only = args[1] if args.size() > 1 else ""
	Sfx._muted = true
	PlayerProgress.persist = false
	root.size = Vector2i(1600, 1000)
	CardDB.ensure_loaded()
	MasteryNotice.auto_show = false
	GemBank.set_total(98359)
	await _frames(5)
	for calm in [false, true]:
		UIStyle.reduce_motion = calm
		var t := "calm_" if calm else ""
		for g in ["spin", "customise", "dialogs", "event", "spoils", "post_game", "inspect", "map", "builder", "decks", "rest"]:
			if only == "" or (t + g).contains(only):
				await call("_g_" + g, t)
				print("GROUP ", t, g)
	print("BASELINE DONE")
	quit(0)


func _g_spin(t: String) -> void:
	for look in [["common", false], ["foil", false], ["gilded", false], ["holo", false], ["gilded", true], ["holo", true]]:
		var p: Control = await _fresh()
		var id := FUSION if look[1] else UNIT
		var s := CardSpinScreen.open(p, id, _rng(_seed_for(id, look[0], look[1])))
		var n := "%sspin_%s%s" % [t, look[0], "_alt" if look[1] else ""]
		if t != "":
			await _film(n, [60])
			continue
		if look[0] == "holo":
			await _film(n, [10, 45, 56, 75, 200, 430, 490])
			while s.phase != CardSpinScreen.Phase.RESULT:
				await process_frame
			await _film(n + "_result", [4, 14, 40, 85, 110, 240])
			s._on_spin_again()
			await _film(n + "_again", [6, 14, 40])
			s.skip()
			await _film(n + "_skip", [6, 120])
			s.close()
			await _film(n + "_close", [6])
		else:
			s.skip()
			await _film(n, [8, 30, 60, 100, 200])
	GemBank.set_total(98359)


func _g_customise(t: String) -> void:
	for f in ["common", "foil", "holo"]:
		CardCollection.grant(FUSION, f)
	CardCollection.grant(FUSION, "gilded", "alt", "super")
	CardCollection.record_plays({FUSION: 30})
	for k in 6:
		CardCollection.record_win([FUSION], "sheet%d%s" % [k, t])
	for id in [FUSION, UNIT]:
		var p: Control = await _fresh()
		var s := CustomiseCardScreen.open(p, id)
		var n := "%scustomise_%d" % [t, id]
		await _film(n, [4, 12, 24, 45, 90])
		s.tiles["gilded"].wiggle()
		s.border_chips["elemental"].wiggle()
		s.tiles["common"].mouse_entered.emit()
		s.spin_button.mouse_entered.emit()
		await _film(n + "_hover", [4, 9, 30])
		s.preview_variant("common")
		for b in CardCollection.unlocked_borders(id):
			s.choose_border(String(b))
		await _film(n + "_border", [4, 14, 60])
		s.buy()
		await _film(n + "_buy", [4, 14, 60])
		s.close()
		await _film(n + "_close", [5])


func _g_dialogs(t: String) -> void:
	var p: Control = await _fresh()
	BuyCardDialog.open_for(p, UNIT, func(): pass, "Deck builder", true)
	await _film(t + "buy_dialog", [5, 40])
	p = await _fresh()
	GemShortDialog.ask(p)
	await _film(t + "gem_short", [5, 40])
	p = await _fresh()
	var keys := CardCollection.variant_order().slice(0, 4).map(func(k): return {"key": String(k), "owned": 3, "free": 2})
	VariantPicker.create(FUSION, keys).open(p)
	await _film(t + "variant_picker", [8, 20, 60])
	p = await _fresh()
	MasteryNotice.show_notices(p, [{"id": UNIT, "tier": 3, "reward": "border_silver", "label": "Silver border"}])
	await _film(t + "mastery_notice", [10, 30, 60, 120])
	p = await _fresh()
	DevCardReset.show_toast(p, {"id": UNIT, "copies": 3, "tier": 2, "plays": 12, "wins": 1})
	var u := DeckUndoToast.new()
	u.pointer_over = func() -> bool: return false
	p.add_child(u)
	u.show_removed(UNIT, "Tag Team - B")
	u.show_removed(UNIT, "Tag Team - B")
	await _film(t + "toasts", [4, 40, 190, 198, 310])
	p = await _fresh()
	var w := CardWidget.new().setup(_views([UNIT])[0], "big")
	p.add_child(w)
	w.position = Vector2(600, 250)
	OwnershipUi.set_locked(w, true)
	var price := OwnershipUi.PriceLabel.new()
	price.position = Vector2(300, 300)
	price.set_card(UNIT)
	p.add_child(price)
	var tag := OwnershipUi.PriceTag.new(UNIT)
	tag.position = Vector2(300, 340)
	tag.size = tag.custom_minimum_size
	p.add_child(tag)
	var x := 300.0
	for k in CardCollection.variant_order():
		var c := OwnershipUi.FinishChip.new(String(k), 32.0)
		c.position = Vector2(x, 400)
		p.add_child(c)
		x += 40.0
	x = 300.0
	for k in CardCollection.FINISHES:
		var sw := CustomiseParts.Swatch.new(String(k), 32.0)
		sw.position = Vector2(x, 450)
		sw.size = Vector2(32, 32)
		p.add_child(sw)
		x += 40.0
	await _film(t + "locked", [5])
	OwnershipUi.set_locked(w, false, true)
	await _film(t + "unlock", [6, 12, 20, 34, 60])
	p = await _fresh()
	var host := Control.new()
	host.size = Vector2(300, 60)
	host.position = Vector2(400, 300)
	p.add_child(host)
	var strip := MissingStrip.new()
	host.add_child(strip)
	strip.size = Vector2(300, 60)
	strip.show_problems([{"id": UNIT, "need": 2, "have": 0}])
	ArtViewer.open(p, _views([UNIT])[0])
	await _film(t + "art_viewer", [4, 30])


func _g_event(t: String) -> void:
	for k in 2:
		var p: Control = await _fresh()
		var r := _sample_run("WIDEAAAA")
		r.state = "won" if k == 0 else "lost"
		p.add_child(CampaignEventScreen.reward_unlocked(200) if k == 0 else CampaignEventScreen.run_over(r))
		await _film("%sevent_%d" % [t, k], [5, 12, 40])


func _g_spoils(t: String) -> void:
	var p: Control = await _fresh()
	var o := SpoilsOffer.new(_views([38, 47, 82]))
	p.add_child(o)
	o.position = Vector2(200, 200)
	o.size = Vector2(1200, 600)
	o.reveal(0.1)
	await _film(t + "spoils", [4, 10, 18, 30, 60])
	o.claim(1)
	o.fold_others(1, 0.24)
	await _film(t + "spoils_fold", [5, 30])
	p = await _fresh()
	var x := 100.0
	for k in ["unit", "spell", "trap", "power", "extra", "all"]:
		var b := CategoryBanner.new(k, k.capitalize())
		b.position = Vector2(x, 200)
		p.add_child(b)
		b.selected = k == "trap"
		if k == "power":
			b.mouse_entered.emit()
		x += 180.0
	x = 100.0
	for e in ["Upgraded Wolf Rider: Economy", "Removed Wolf Rider", "Duplicated Wolf Rider"]:
		var c := ChosenReward.new(e)
		c.position = Vector2(x, 700)
		p.add_child(c)
		c.pop_in(0.05)
		x += 120.0
	var row := SeriesPlayerRow.new("Ana", 2, true)
	row.position = Vector2(700, 700)
	row.size = Vector2(300, 80)
	row.set_status("Choosing a deck", "loader")
	p.add_child(row)
	await _film(t + "banners", [6, 12, 40])


func _g_post_game(t: String) -> void:
	var opts := {"won": true, "gems": 50, "kicker": "GAME 2 · BEST OF 3", "left": "You", "score": "1 — 1", "right": "The Ashen Court"}
	var p: Control = await _fresh()
	var s := PostGameScreen.open(p, opts)
	await _film(t + "post_won", [4, 15, 35, 50, 100])
	s.claim()
	await _film(t + "post_claim", [10, 40, 100, 150, 175, 190, 205, 220])
	GemBank.set_total(98359)
	opts["won"] = false
	p = await _fresh()
	s = PostGameScreen.open(p, opts)
	await _film(t + "post_lost", [100])
	s.claim()
	await _frames(20)
	s.skip()
	await _film(t + "post_skip", [4, 20, 40])
	GemBank.set_total(98359)


func _g_inspect(t: String) -> void:
	for id in [CHAIN, 59]:
		var p: Control = await _fresh()
		var g := TransformGraphView.open(p, id)
		if g == null:
			continue
		await _film("%sgraph_%d" % [t, id], [5, 40])
		g._set_hover(g.tagged_id())
		g.zoom_at(g.canvas().size / 2.0, 1.3)
		await _film("%sgraph_%d_hover" % [t, id], [5])
	var q: Control = await _fresh()
	var b := PileBrowser.open_piles(q, {"draw": _views(DECK), "spent": _views([7]), "exhaust": [], "extra": _views([59])}, "draw")
	await _film(t + "piles", [5, 20, 120])
	b.show_zone("exhaust")
	await _film(t + "piles_empty", [10])
	b.show_zone("extra")
	await _film(t + "piles_extra", [60])
	q = await _fresh()
	PileBrowser.open(q, "Spent", _views([38, 40, 47]))
	await _film(t + "pile_one", [90])
	q = await _fresh()
	CardInspector.open(q, _views([CHAIN])[0], Callable(), Rect2(200, 300, 120, 180), {"owned": true, "deck_name": "Dragons",
		"add": func(_i): return true, "can_add": func(_i): return true, "count": func(_i): return 1})
	await _film(t + "inspector", [5, 15, 60])


func _map(code: String, done: String, rooms_in: int) -> CampaignMapScreen:
	var p: Control = await _fresh()
	var r := _sample_run(code)
	# Walk: first the rooms before, then one of kind `done` when the map has it in reach.
	for k in rooms_in:
		var next: Array = r.reachable()
		var id := int(next[0])
		for n in next:
			if String(r.room(int(n))["kind"]) == done:
				id = int(n)
		r.visited.append(id)
		r.position = id
		r.just_done = id
		if String(r.room(id)["kind"]) == done:
			break
	var m_ := CampaignMapScreen.new(r)
	p.add_child(m_)
	return m_


func _g_map(t: String) -> void:
	var s: CampaignMapScreen = await _map("WOODMAP1", "combat", 1)
	await _film(t + "map_burn", [5, 45, 80, 110, 140, 200, 260])
	for id in s.rooms:
		if s.rooms[id].reachable:
			s.rooms[id].set_hover(true)
			break
	s.show_toast("Finish picking your rewards first!", int(s.run.reachable()[0]))
	await _film(t + "map_hover", [4, 30, 140, 160])
	s._open_menu(s.menu_cog)
	await _film(t + "map_menu", [30])
	s = await _map("WOODMAP1", "rest", 9)
	await _film(t + "map_flip", [32, 40, 48, 60, 120])
	s = await _map("PENNANT2", "unknown", 9)
	await _film(t + "map_flip_unknown", [40, 48, 120])
	s.show_deck()
	await _film(t + "map_deck", [60])
	s.rooms[int(s.run.map["boss"])].set_hover(true)


func _g_builder(t: String) -> void:
	CardCollection.grant(38, "foil")
	var p: Control = await _fresh()
	var b := DeckBuilder.new()
	p.add_child(b)
	b.load_cards("Dragons", DECK, "A deck with a few of each, to see the panel.")
	await _film(t + "builder", [30, 60])
	b._say("All 3 copies you own are in the deck.")
	await _film(t + "builder_say", [4, 60, 250, 262, 300])
	b.set_stats_shown(true)
	await _film(t + "builder_stats", [40])
	b.set_stats_shown(false)
	b._select(38)
	b.ui_remove()
	await _film(t + "builder_remove", [4, 10, 40])
	b.add_card(38)
	var menu := b.find_child("CardFilterMenu", true, false)
	if menu == null:
		menu = b.find_children("*", "CardFilterMenu", true, false)[0]
	menu.set_open(true)
	await _film(t + "filters", [5, 40])
	for k in [["type", "Fire"], ["race", "Dragon"], ["category", "spell"]]:
		var tg: BaseButton = menu.toggle_for(k[0], k[1])
		if tg != null:
			tg.button_pressed = true
	await _film(t + "filters_on", [40])
	menu.set_open(false)
	await _film(t + "filters_closed", [40])
	b.deck_name_edit.text = ""
	b.save()
	b.description_edit().begin_edit()
	await _film(t + "builder_edit", [30])


func _g_decks(t: String) -> void:
	DeckStore.save_deck("Dragons", DECK, "Fire from above.", 0, {})
	DeckStore.save_deck("Mages", [1, 1, 2, 2, 38, 84], "", 0, {})
	var p: Control = await _fresh()
	DeckListScreen.focus_on_open("Mages")
	var d := DeckListScreen.new()
	p.add_child(d)
	await _film(t + "decks", [10, 30, 60, 120])
	d.set_query("drag")
	await _film(t + "decks_search", [30])
	d.set_query("")
	d.set_tab("structure")
	await _film(t + "decks_structure", [40])
	d.set_tab("mine")
	d.ask_delete()
	await _film(t + "decks_delete", [40])


func _g_rest(t: String) -> void:
	if page != null and is_instance_valid(page):
		page.queue_free()
	main = load("res://main.tscn").instantiate()
	main._auto_started = true
	root.add_child(main)
	current_scene = main
	UIStyle.reduce_motion = t != ""
	await _frames(30)
	seed(20261219)
	var rr := _sample_run("RESTSITE")
	for room in rr.map["rooms"]:
		if String(room["kind"]) == "rest":
			rr.current = int(room["id"])
			break
	rr.hp = 30
	rr.gold = 130
	main.campaign_flow.run = rr
	main.clear_screens()
	main.campaign_flow.play_room(rr, rr.current, "rest")
	await _film(t + "rest_in", [20, 40, 60, 90, 180])
	var v: RestSiteView = main.find_child("RestSite", true, false)
	if v != null:
		for k in v.options:
			v.options[k]._set_hover(true)
			if v.options[k].state != "ready":
				v.options[k]._shake()
		await _film(t + "rest_hover", [4, 9, 40])
		v._choose("heal")
		await _film(t + "rest_heal", [6, 20, 40, 100])
		v = main.find_child("RestSite", true, false)
		v._choose("duplicate")
		await _film(t + "rest_pick", [8, 60])
	main.campaign_flow.run = null
	main.queue_free()
	await _frames(5)
