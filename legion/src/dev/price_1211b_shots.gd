extends SceneTree
## Dev-only windowed evidence of group I's owner items of 11 Dec 2026 (design/owner-feedback-2026-12-11.md): the price
## table and the Unit step (the deck builder's "Buy another copy" modal, centred buttons; the Customise Card screen's
## BUY A COPY after owning 2), the Decks page's preview with only Buy missing, a locked card flipped to a clear back,
## and a one-click unlock in the card list. Run NOT headless (through the focus-safe wrapper):
##   godot --path legion -s res://src/dev/price_1211b_shots.gd -- <absolute output dir>
## Uses its own collection, deck and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_price_1211b_profile.cfg"
const COLLECTION := "user://dev_price_1211b_collection.json"
const SPARKY := 74     # a 0 AP Unit: 150, then 200, 250...
const TAG_F := 9       # a 2 AP Unit: 200
const SPELL := 80      # a 0 AP Spell: 150 flat

var out_dir := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://price_1211b"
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


func _dialog(n: Node) -> BuyCardDialog:
	for c in n.find_children("BuyCardDialog", "BuyCardDialog", true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


func run() -> void:
	CardDB.ensure_loaded()
	GemBank.set_total(2480)
	# 1. The deck builder's "Buy another copy" for a Unit owned once: 150 + 50 = 200; the pair centred under the card.
	CardCollection.grant(SPARKY)
	var db: DeckBuilder = await _screen(DeckBuilder.new())
	db.show_preview(SPARKY)
	db.ui_add()
	await _wait(0.6)
	db.show_preview(SPARKY)
	db.ui_add()
	await _wait(0.8)
	var d := _dialog(db)
	_check("buy another: 200 for a 0 AP Unit owned once", d != null and d.price_tag.price == 200,
		d.price_tag.price if d != null else -1)
	if d != null:
		var card := d.card_widget.get_global_rect()
		var pair := d.buy_button.get_global_rect().merge(d.cancel_button.get_global_rect())
		_check("buttons share one width", absf(d.buy_button.size.x - d.cancel_button.size.x) < 0.5,
			[d.buy_button.size.x, d.cancel_button.size.x])
		_check("pair centred under the card", absf(pair.get_center().x - card.get_center().x) <= 2.0,
			[pair.get_center().x, card.get_center().x])
		_check("price centred under the card", absf(d.price_tag.get_global_rect().get_center().x - card.get_center().x) <= 2.0)
	var img := await _shot("buy_modal_unit_owned_one_2026_12_11b.png")
	if d != null:
		_zoom(img, d.modal.panel.get_global_rect().grow(16.0), 1.3, "buy_modal_centred_price_2026_12_11b.png")
	# Buy: 200 spent; the next copy asks 250.
	var before := GemBank.total()
	d.buy_button.pressed.emit()
	await _wait(1.2)
	_check("Buy charged the shown 200", before - GemBank.total() == 200, before - GemBank.total())
	db.show_preview(SPARKY)
	db.ui_add()
	await _wait(0.6)
	db.ui_add()
	await _wait(0.8)
	d = _dialog(db)
	_check("the next ask is 250", d != null and d.price_tag.price == 250, d.price_tag.price if d != null else -1)
	await _shot("buy_modal_after_a_buy_2026_12_11b.png")
	if d != null:
		d.close()
	await _wait(0.4)
	# 2. Customise Card for a Unit owned twice: BUY A COPY asks 150 + 2 × 50 = 250, then 300 after a purchase.
	_wipe()
	GemBank.set_total(2480)
	CardCollection.grant(SPARKY)
	CardCollection.grant(SPARKY)
	var cs := CustomiseCardScreen.new(SPARKY)
	await _screen(cs)
	await _wait(0.6)
	_check("customise BUY A COPY: 250 with 2 owned", cs.buy_button.price == 250, cs.buy_button.price)
	img = await _shot("customise_buy_price_owned_two_2026_12_11b.png")
	_zoom(img, cs.buy_button.get_global_rect().grow(60.0), 1.6, "customise_buy_price_owned_two_zoom_2026_12_11b.png")
	cs.buy()
	await _wait(0.12)
	await _shot("customise_buy_price_pop_2026_12_11b.png")
	await _wait(1.2)
	_check("customise BUY A COPY: 300 after the buy", cs.buy_button.price == 300, cs.buy_button.price)
	img = await _shot("customise_buy_price_after_buy_2026_12_11b.png")
	_zoom(img, cs.buy_button.get_global_rect().grow(60.0), 1.6, "customise_buy_price_after_buy_zoom_2026_12_11b.png")
	# 3. The Decks page: an incomplete deck lists what it lacks, with only Buy missing (the rising total).
	_wipe()
	GemBank.set_total(2480)
	CardCollection.grant(TAG_F)
	DeckStore.save_deck("Gem sink", [SPARKY, SPARKY, SPARKY, TAG_F, TAG_F, SPELL, SPELL])
	var dl: DeckListScreen = await _screen(DeckListScreen.new())
	await _wait(0.6)
	var m := dl.panel.missing
	# Sparky 150 + 200 + 250, Tag Team - F's second copy 250, two Spells 150 each.
	_check("Buy missing total", m.total_price() == 150 + 200 + 250 + 250 + 300, m.total_price())
	_check("no buy per card in the preview", m.list.find_children("*", "BaseButton", true, false).is_empty())
	img = await _shot("deck_list_buy_missing_only_2026_12_11b.png")
	_zoom(img, m.get_global_rect().grow(24.0), 1.5, "deck_list_buy_missing_only_zoom_2026_12_11b.png")
	before = GemBank.total()
	var want := m.total_price()
	dl.buy_missing()
	await _wait(1.0)
	_check("Buy missing charged the total", before - GemBank.total() == want, before - GemBank.total())
	# 4. The card list: a locked card flipped to its rules back shows clear; mid-turn the seal narrows with the face.
	_wipe()
	GemBank.set_total(2480)
	var list: CardListScreen = await _screen(CardListScreen.new())
	var ids := list.browser.visible_ids()
	var lid := int(ids[1])
	var w := list.browser.cell_widget(lid)
	w.flip_t = 0.3
	w.ease_hover(true, CardBrowser.HOVER_K, CardBrowser.HOVER_RISE)
	await _wait(0.4)
	w.flip_t = 0.3
	var r := w.get_global_rect().grow(70.0)
	img = await _shot("locked_card_mid_flip_2026_12_11b.png")
	_zoom(img, r, 1.6, "locked_card_mid_flip_zoom_2026_12_11b.png")
	w.flip_t = 1.0
	await _wait(0.2)
	_check("flipped back: no lock, no dim", not (w.get_node("LockBadge") as Control).visible and w.modulate.is_equal_approx(Color.WHITE))
	img = await _shot("locked_card_flipped_clear_2026_12_11b.png")
	_zoom(img, r, 1.6, "locked_card_flipped_clear_zoom_2026_12_11b.png")
	w.flip_t = 0.0
	w.ease_hover(false)
	await _wait(0.4)
	_check("front again: locked", OwnershipUi.shows_locked(w) and w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT))
	# 5. One click unlocks: the gems fly, the count rolls down, the lock pops off; no modal.
	var uid := int(ids[2])
	var uw := list.browser.cell_widget(uid)
	img = await _shot("one_click_unlock_before_2026_12_11b.png")
	list.click_card(uid)
	await _wait(0.24)
	_check("no modal", _dialog(list) == null)
	await _shot("one_click_unlock_mid_2026_12_11b.png")
	await _wait(1.0)
	_check("unlocked in one click", not OwnershipUi.shows_locked(uw) and CardCollection.owned_count(uid) == 1)
	await _shot("one_click_unlock_2026_12_11b.png")
	# Short of gems: no modal, deny, the card and the gem count shake, the price is ember.
	GemBank.set_total(40)
	await _wait(0.3)
	var pid := int(ids[4])
	list.click_card(pid)
	await _wait(0.05)
	await _shot("one_click_unlock_short_2026_12_11b.png")
	_check("short: nothing bought, no modal", CardCollection.owned_count(pid) == 0 and _dialog(list) == null)
	_wipe()
	PlayerProfile.path_override = ""
	var fails := checks.filter(func(c): return not c[1]).size()
	print("SUMMARY %d checks, %d failed" % [checks.size(), fails])
	quit()
