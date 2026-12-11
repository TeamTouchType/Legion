extends SceneTree
## Dev-only windowed evidence of the card collection gating (owner, 10 Dec 2026, evening; design/card-collection.md,
## group P5): locked cards and buy chips in the Collection, the Card Details' Buy a copy, a purchase mid-flight, the
## deck builder's limits, the variant picker modal, each deck copy's variant, incomplete decks (Decks page, builder,
## the deck select tiles) and the profile's card icons. Run NOT headless:
##   godot --path legion -s res://src/dev/collection_gating_shots.gd -- <absolute output dir>
## Uses its own collection, deck and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_collection_gating_profile.cfg"
const COLLECTION := "user://dev_collection_gating_collection.json"
const OWLBEAR := 189

var out_dir := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://collection_gating"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	PlayerProfile.path_override = PROFILE
	_wipe()
	create_timer(240.0).timeout.connect(func(): quit())
	run.call_deferred()


func _wipe() -> void:
	for p in [PROFILE, COLLECTION, DeckStore.PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CardCollection.PATH = COLLECTION
	CardCollection.reset_cache()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _screen(c: Control) -> Control:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	host.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _wait(0.9)
	return c


## Collectible cards that are not free nor disabled, from the catalogue's start (Main Deck unless `extra`).
func _cards(n: int, extra: bool = false, skip: int = 0) -> Array:
	var out := []
	var seen := 0
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id) != extra:
			continue
		seen += 1
		if seen <= skip:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


func run() -> void:
	CardDB.ensure_loaded()
	GemBank.set_total(2480)
	# A collection: the first row mixed (owned, some twice, others locked), Owlbear with four variants.
	var main := _cards(24)
	for i in main.size():
		if i % 3 != 1:
			for k in (1 + i % 2):
				CardCollection.grant(int(main[i]))
	CardCollection.grant(int(main[0]), "holo")
	for f in ["common", "foil", "holo"]:
		CardCollection.grant(OWLBEAR, f)
	CardCollection.grant(OWLBEAR, "gilded", "alt", "super")
	# 1. The Collection: locked cards dimmed with their lock and price, owned ones ×N, one hovered with its chip out.
	var list: CardListScreen = await _screen(CardListScreen.new())
	var owned_id := int(main[0])
	list.browser.cell_widget(owned_id).ease_hover(true, CardBrowser.HOVER_K, CardBrowser.HOVER_RISE)
	await _wait(0.4)
	_check("locked card shows its lock", OwnershipUi.shows_locked(list.browser.cell_widget(int(main[1]))))
	_check("owned card reads ×N", list.browser.pips(int(main[2])).text == "×1", list.browser.pips(int(main[2])).text)
	var img := await _shot("collection_locked_grid_2026_12_11.png")
	_zoom(img, Rect2(30, 160, 820, 420), 1.6, "collection_locked_grid_zoom_2026_12_11.png")
	list.browser.cell_widget(owned_id).ease_hover(false)
	# 2. A locked card's details (owner, 11 Dec 2026: no Buy a copy in them any more).
	var locked_id := int(main[1])
	var ins := list.inspect_card(locked_id)
	await _wait(0.8)
	_check("details hold no Buy a copy", ins.find_children("BuyCopy", "", true, false).is_empty())
	await _shot("collection_locked_details_2026_12_11.png")
	ins.close()
	await _wait(0.5)
	# 3. Buying from the grid chip, mid-flight (gems flying, the count rolling, the lock popping).
	list.buy_card(locked_id)
	await _wait(0.22)
	await _shot("collection_locked_buy_mid_2026_12_11.png")
	await _wait(1.0)
	_check("bought: unlocked, ×1, gems spent", not OwnershipUi.shows_locked(list.browser.cell_widget(locked_id))
		and list.browser.pips(locked_id).text == "×1" and GemBank.total() == 2480 - CardCollection.buy_price(locked_id, 0))
	await _shot("collection_locked_buy_after_2026_12_11.png")
	# 4. Not enough gems: the chips' prices turn ember.
	GemBank.set_total(90)
	await _wait(0.3)
	list.queue_redraw()
	for id in list.browser._cells:
		var f := list.browser.own_foot(int(id))
		if f != null:
			f.price.queue_redraw()
	img = await _shot("collection_locked_poor_2026_12_11.png")
	_zoom(img, Rect2(30, 160, 820, 420), 1.6, "collection_locked_poor_zoom_2026_12_11.png")
	GemBank.set_total(2480)
	# 5. The deck builder: limits (2/2 with its chip out), locked cards, a refused add saying why.
	var db: DeckBuilder = await _screen(DeckBuilder.new())
	var two := int(main[3])   # owned twice
	db.add_card(two, 2)
	db.add_card(int(main[0]), 1, "holo")
	db.add_card(int(main[2]))
	db.show_preview(two)
	db.ui_add()
	await _wait(0.4)
	_check("2/2 in deck, no price", db.cell_count_text(two) == "2/2 in deck" and not db.browser.own_foot(two).price_shown(),
		db.cell_count_text(two))
	img = await _shot("deck_builder_limits_2026_12_11.png")
	_zoom(img, Rect2(20, 160, 980, 470), 1.4, "deck_builder_limits_zoom_2026_12_11.png")
	# 6. The variant picker: Owlbear's four variants.
	db.browser.clear_filters()
	db.show_preview(OWLBEAR)
	db.ui_add()
	await _wait(0.7)
	var p := db.variant_picker()
	_check("picker offers four variants", p != null and p.options.size() == 4, p.options.size() if p != null else 0)
	if p != null:
		p._set_focus(2)
	await _wait(0.3)
	await _shot("variant_picker_modal_2026_12_11.png")
	if p != null:
		p.choose(2)
	await _wait(0.6)
	db.show_preview(OWLBEAR)
	db.ui_add()
	await _wait(0.7)
	var p2 := db.variant_picker()
	_check("picked holo is no longer offered", p2 != null and not p2.options.any(func(o): return o["key"] == "holo"))
	await _shot("variant_picker_modal_after_pick_2026_12_11.png")
	if p2 != null:
		p2.choose(p2.options.size() - 1)   # the alt art
	await _wait(0.8)
	_check("deck holds the holo and the alt art Owlbears", db.variants.get(OWLBEAR, []) == ["holo", "alt_super"],
		db.variants.get(OWLBEAR, []))
	img = await _shot("deck_builder_variants_in_deck_2026_12_11.png")
	_zoom(img, Rect2(1010, 300, 560, 360), 2.0, "deck_builder_variants_in_deck_zoom_2026_12_11.png")
	# 7. An incomplete deck in the builder: copies past the owned ones locked, Buy missing.
	db.load_cards("Old flame", [int(main[1]), int(main[1]), int(main[1]), int(main[4]), int(main[4]), int(main[6])])
	await _wait(0.6)
	_check("builder strip shows", db.missing_strip().visible)
	await _shot("deck_incomplete_builder_2026_12_11.png")
	# 8. The Decks page: an incomplete deck's tile and preview.
	DeckStore.save_deck("Old flame", [int(main[1]), int(main[1]), int(main[1]), int(main[4]), int(main[4]), int(main[6]),
		int(main[7]), int(main[9])], "An older deck from before the collection.")
	DeckStore.save_deck("Embers", [int(main[0]), int(main[0]), int(main[2]), int(main[3]), int(main[3])], "Fire first.")
	DeckListScreen.focus_on_open("Old flame")
	var dl: DeckListScreen = await _screen(DeckListScreen.new())
	await _wait(1.2)
	_check("tile shows incomplete", dl.tile("Old flame") != null and dl.tile("Old flame").incomplete())
	await _shot("deck_incomplete_list_2026_12_11.png")
	# Buy missing.
	dl.buy_missing()
	await _wait(1.2)
	_check("buy missing completes it", not dl.tile("Old flame").incomplete())
	await _shot("deck_incomplete_list_after_buy_2026_12_11.png")
	# 9. The deck select tiles before a game: the incomplete deck veiled with its reason.
	DeckStore.save_deck("Locked out", [int(main[10]), int(main[10]), int(main[13])])
	var bg := ColorRect.new()
	bg.color = Color("0d0b0a")
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 20)
	tiles.position = Vector2(80, 200)
	bg.add_child(tiles)
	await _screen(bg)
	for d in DeckSelectView.custom_decks(DeckStore.list(), {}):
		var t := DeckSelectView.make_tile(d, {}, DeckStore.play_block_reason(d))
		tiles.add_child(t)
	await _wait(0.6)
	await _shot("deck_incomplete_select_2026_12_11.png")
	# 10. Profile card icons: three unlocked by mastery tier 2.
	var icon_ids := _cards(3, false, 30)
	for id in icon_ids:
		if CardCollection.owned_count(int(id)) == 0:
			CardCollection.grant(int(id))   # owner, 11 Dec 2026: only owned cards gain mastery
		CardCollection.record_plays({int(id): 3})
	PlayerProfile.save("", PlayerProfile.portrait_icon(int(icon_ids[1])))
	var menu_bg := ColorRect.new()
	menu_bg.color = Color("17120e")
	await _screen(menu_bg)
	var dlg := ProfileDialog.new()
	dlg.open(menu_bg)
	await _wait(0.8)
	_check("card icons section", dlg.card_icons != null and PlayerProfile.card_icon_choices().size() == 3)
	await _shot("profile_card_icons_2026_12_11.png")
	_wipe()
	PlayerProfile.path_override = ""
	var bad := checks.filter(func(x): return not x[1]).size()
	print("COLLECTION GATING SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
