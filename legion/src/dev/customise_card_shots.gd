extends SceneTree
## Dev-only windowed evidence of the Customise Card screen (owner, 10 Dec 2026, evening; design/card-collection.md):
## the Card Details' Customise button in the Collection, a fresh card (nothing owned, tier 0), an Extra Deck card with
## many variants (alt art too) and mastery tier 3 with the Silver border worn, the border chooser (zoomed) after Gold is
## equipped, a mastered card, a Spell's Elemental border, too few gems (SPIN and BUY disabled), and a purchase caught
## mid-animation. Run NOT headless:
##   godot --path legion -s res://src/dev/customise_card_shots.gd -- <absolute output dir>
## Uses its own collection and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_customise_card_profile.cfg"
const COLLECTION := "user://dev_customise_card_collection.json"
const OWLBEAR := 189
const ZADUS := 203
const FOG := 81

var out_dir := ""
var checks := []
var list: CardListScreen


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://customise_card"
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
	for p in [PROFILE, COLLECTION]:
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


func _plays(id: int, n: int) -> void:
	if CardCollection.owned_count(id) == 0:
		CardCollection.grant(id)   # owner, 11 Dec 2026: only owned cards gain mastery
	CardCollection.record_plays({id: n})


var _win_no := 0


func _wins(id: int, n: int) -> void:
	for i in n:
		_win_no += 1
		CardCollection.record_win([id], "dev_win_%d" % _win_no)


func _open(id: int) -> CustomiseCardScreen:
	if list.customise != null:
		list.customise.close()
		await _wait(0.4)
	var s := list.customise_card(id)
	await _wait(1.6)   # the rise, the staggers and the track fill
	return s


func run() -> void:
	GemBank.set_total(5036)
	list = CardListScreen.new()
	root.add_child(list)
	current_scene = list
	await _wait(1.0)
	# 1. The screen over the list (owner, 11 Dec 2026: a click on an owned card opens it; the Card Details hold no
	# Customise any more).
	list.customise_card(OWLBEAR)
	await _wait(0.2)
	_check("Customise opened the screen over the list", list.customise != null and CardInspector.open_count() == 0)
	await _wait(1.6)
	var s := list.customise
	# 2. Fresh card: nothing owned, tier 0.
	_check("fresh: all tiles locked", s.tiles.values().all(func(t): return not t.owned))
	_check("fresh: tier 0", s.tier_label.text == "Tier 0 of 6", s.tier_label.text)
	await _shot("customise_card_fresh_2026_12_11.png")
	# 3. Many variants (alt art too), tier 3, Silver worn.
	for f in ["common", "common", "gilded", "foil"]:
		CardCollection.grant(OWLBEAR, f)
	CardCollection.grant(OWLBEAR, "gilded", "alt", "super")
	_plays(OWLBEAR, 7)
	_wins(OWLBEAR, 1)
	CardCollection.set_border(OWLBEAR, "silver")
	s = await _open(OWLBEAR)
	_check("variants: preview is the alt super", s.preview_key == "alt_super", s.preview_key)
	_check("variants: tier 3", CardCollection.tier(OWLBEAR) == 3 and s.tier_label.text == "Tier 3 of 6")
	await _shot("customise_card_variants_2026_12_11.png")
	# A finish preview (Gilded original) through the tile.
	s._on_tile_pressed("gilded")
	await _wait(0.6)
	await _shot("customise_card_preview_gilded_2026_12_11.png")
	# 4. The border chooser: Gold unlocked and equipped.
	_plays(OWLBEAR, 3)
	_wins(OWLBEAR, 1)
	s = await _open(OWLBEAR)
	var ok := s.choose_border("gold")
	await _wait(0.12)
	var img := await _shot("customise_card_border_equip_2026_12_11.png")
	await _wait(0.8)
	img = await _shot("customise_card_border_chooser_2026_12_11.png")
	_check("border chooser equips gold", ok and CardCollection.border_of(OWLBEAR) == "gold")
	_check("locked border refused", not s.choose_border("elemental") and CardCollection.border_of(OWLBEAR) == "gold")
	_zoom(img, Rect2(40, 700, 520, 300), 2.0, "customise_card_border_chooser_zoom_2026_12_11.png")
	# 5. A mastered Main Deck unit wearing its Elemental border.
	CardCollection.grant(ZADUS, "holo")
	_plays(ZADUS, 25)
	_wins(ZADUS, 6)
	CardCollection.set_border(ZADUS, "elemental")
	s = await _open(ZADUS)
	_check("mastered: tier 6", s.tier_label.text == "Tier 6 of 6")
	await _shot("customise_card_mastered_2026_12_11.png")
	# 6. A Spell, too few gems.
	GemBank.set_total(120)
	CardCollection.grant(FOG, "foil")
	_plays(FOG, 2)
	s = await _open(FOG)
	_check("poor: spin and buy disabled", s.spin_button.disabled and s.buy_button.disabled,
		[s.spin_button.tooltip_text, s.buy_button.tooltip_text])
	await _shot("customise_card_insufficient_gems_2026_12_11.png")
	# 7. A purchase caught mid-animation (Owlbear, gems back).
	GemBank.set_total(5036)
	s = await _open(OWLBEAR)
	var before := CardCollection.owned_count(OWLBEAR)
	var cost := CardCollection.buy_price(OWLBEAR)   # the copy's own price (owner's table + the Unit step)
	var c := s.buy()
	await _wait(0.16)
	img = await _shot("customise_card_buy_mid_2026_12_11.png")
	_check("bought one copy", not c.is_empty() and CardCollection.owned_count(OWLBEAR) == before + 1 and GemBank.total() == 5036 - cost)
	_zoom(img, Rect2(590, 96, 962, 476), 1.5, "customise_card_buy_mid_zoom_2026_12_11.png")
	await _wait(1.0)
	await _shot("customise_card_buy_after_2026_12_11.png")
	# 8. Back to the list.
	s.close()
	await _wait(0.5)
	_check("back returns to the list", list.customise == null and list.browser.visible and list.header.visible)
	await _shot("customise_card_back_to_list_2026_12_11.png")
	_wipe()
	PlayerProfile.path_override = ""
	var bad := checks.filter(func(x): return not x[1]).size()
	print("CUSTOMISE CARD SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
