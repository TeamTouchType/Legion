extends SceneTree
## Dev-only windowed evidence of the owner's 11 Dec 2026 items #2 and #5 (design/owner-feedback-2026-12-11.md):
## the card list's plain gem prices under locked cards, the "Buy this card" dialog (affordable and short of gems), a
## purchase mid-flight, a click on an owned card opening its Customise Card screen, the Card Details without Buy a copy
## or Customise, the deck builder's locked click and "Buy another copy", and the Basic Units locked. Run NOT headless:
##   godot --path legion -s res://src/dev/collection_1211b_shots.gd -- <absolute output dir>
## Uses its own collection, deck and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_collection_1211b_profile.cfg"
const COLLECTION := "user://dev_collection_1211b_collection.json"

var out_dir := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://collection_1211b"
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


## Collectible Main Deck cards that are not Basic Units nor disabled, from the catalogue's start.
func _cards(n: int) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardDB.is_disabled(id) or DeckStore.is_extra(id) or String(d["category"]) == CardBrowser.BASIC_CATEGORY:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


func _dialog(n: Node) -> BuyCardDialog:
	for c in n.find_children("BuyCardDialog", "BuyCardDialog", true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


func run() -> void:
	CardDB.ensure_loaded()
	GemBank.set_total(2480)
	# The first rows mixed: owned (some twice) and locked.
	var main := _cards(18)
	for i in main.size():
		if i % 3 != 1:
			for k in (1 + i % 2):
				CardCollection.grant(int(main[i]))
	CardCollection.grant(int(main[0]), "holo")
	# 1. The card list: locked cards with their plain price, owned ones ×N, no hover chip.
	var list: CardListScreen = await _screen(CardListScreen.new())
	var owned_id := int(main[0])
	var locked_id := int(main[1])
	list.browser.cell_widget(owned_id).ease_hover(true, CardBrowser.HOVER_K, CardBrowser.HOVER_RISE)
	await _wait(0.5)
	_check("locked card shows its price, plain", list.browser.own_foot(locked_id).price_shown()
		and list.browser.own_foot(locked_id).find_children("*", "BaseButton", true, false).is_empty())
	_check("hovered owned card shows no price", not list.browser.own_foot(owned_id).price_shown())
	var img := await _shot("card_list_price_labels_2026_12_11b.png")
	_zoom(img, Rect2(30, 150, 1100, 470), 1.4, "card_list_price_labels_zoom_2026_12_11b.png")
	list.browser.cell_widget(owned_id).ease_hover(false)
	# 2. A click on a locked card: "Buy this card".
	var w := list.browser.cell_widget(locked_id)
	w.pressed.emit(w)
	await _wait(0.7)
	var d := _dialog(list)
	_check("buy dialog opened", d != null and d.modal.title_label.text == BuyCardDialog.TITLE)
	_check("Buy enabled, Cancel focused", d != null and not d.buy_button.disabled and d.focus_button() == d.cancel_button)
	await _shot("buy_this_card_modal_2026_12_11b.png")
	# 3. Buy: the gems fly to the card, the count rolls down, the lock pops off.
	d.buy_button.pressed.emit()
	await _wait(0.24)
	await _shot("card_list_buy_mid_2026_12_11b.png")
	await _wait(1.0)
	_check("bought: unlocked, ×1", not OwnershipUi.shows_locked(w) and list.browser.pips(locked_id).text == "×1")
	await _shot("card_list_buy_after_2026_12_11b.png")
	# 4. Short of gems: the grid's prices and the dialog's turn ember, Buy disabled.
	GemBank.set_total(90)
	await _wait(0.3)
	var poor_id := int(main[4])
	BuyCardDialog.open_for(list, poor_id, func(): pass, "Collection")   # group I: the card list no longer confirms (one-click unlock)
	await _wait(0.7)
	d = _dialog(list)
	_check("short: Buy disabled with the reason", d != null and d.buy_button.disabled and d.buy_button.tooltip_text != "")
	await _shot("buy_this_card_short_2026_12_11b.png")
	d.close()
	await _wait(0.4)
	img = await _shot("card_list_prices_short_2026_12_11b.png")
	_zoom(img, Rect2(30, 150, 1100, 470), 1.4, "card_list_prices_short_zoom_2026_12_11b.png")
	GemBank.set_total(2480)
	# 5. The Card Details of a locked card: no Buy a copy, no Customise.
	var ins := list.inspect_card(int(main[7]))
	await _wait(0.8)
	_check("details hold no Buy a copy / Customise", ins.find_children("BuyCopy", "", true, false).is_empty()
		and ins.find_children("Customise", "", true, false).is_empty())
	await _shot("inspect_no_buy_customise_2026_12_11b.png")
	ins.close()
	await _wait(0.5)
	# 6. A click on an owned card: its Customise Card screen.
	var ow := list.browser.cell_widget(owned_id)
	ow.pressed.emit(ow)
	await _wait(1.8)
	_check("customise opened", list.customise != null and list.customise.card_id == owned_id)
	await _shot("card_list_click_customise_2026_12_11b.png")
	list.customise.close()
	await _wait(0.6)
	# 7. Basic Units: locked like every other card (Basic lit).
	list.browser.set_filter("category", [CardBrowser.BASIC_CATEGORY])
	await _wait(0.6)
	var basic := int(list.browser.visible_ids()[0])
	_check("basic locked with its price", OwnershipUi.shows_locked(list.browser.cell_widget(basic))
		and list.browser.own_foot(basic).price_shown())
	await _shot("card_list_basics_locked_2026_12_11b.png")
	# 8. The deck builder: locked cards with their price; a click asks to buy.
	var db: DeckBuilder = await _screen(DeckBuilder.new())
	var two := int(main[3])   # owned twice
	db.add_card(two, 2)
	db.add_card(int(main[2]))
	await _wait(0.5)
	img = await _shot("deck_builder_price_labels_2026_12_11b.png")
	_zoom(img, Rect2(20, 150, 1000, 470), 1.4, "deck_builder_price_labels_zoom_2026_12_11b.png")
	var lw := db.cell_widget(int(main[7]))
	lw.pressed.emit(lw)
	await _wait(0.7)
	d = _dialog(db)
	_check("builder: locked click asks to buy", d != null and d.modal.title_label.text == BuyCardDialog.TITLE)
	await _shot("deck_builder_buy_modal_2026_12_11b.png")
	d.close()
	await _wait(0.4)
	# Every owned copy in: "Buy another copy".
	var tw := db.cell_widget(two)
	tw.pressed.emit(tw)
	await _wait(0.7)
	d = _dialog(db)
	_check("builder: full card asks to buy another", d != null and d.modal.title_label.text == BuyCardDialog.TITLE_MORE)
	await _shot("deck_builder_buy_another_2026_12_11b.png")
	d.close()
	await _wait(0.4)
	# The builder's Card Details: Add to deck only.
	var ins2 := db.inspect_card(two)
	await _wait(0.8)
	_check("builder details: no Buy a copy / Customise", ins2.find_children("BuyCopy", "", true, false).is_empty()
		and ins2.find_children("Customise", "", true, false).is_empty())
	await _shot("deck_builder_inspect_2026_12_11b.png")
	_wipe()
	PlayerProfile.path_override = ""
	var bad := checks.filter(func(x): return not x[1]).size()
	print("COLLECTION 1211B SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
