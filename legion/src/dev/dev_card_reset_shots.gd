extends SceneTree
## Dev-only windowed evidence of the dev card reset (owner, 11 Dec 2026, group K: backtick + click in the card list or
## deck builder wipes a card in the dev build; DevCardReset). The card list scrolled to an owned, mastered card (two
## copies, tier 3, Silver border, a deck using its holo copy), then a backtick click: the card locks again and the dev
## toast says what went. Run NOT headless:
##   godot --path legion -s res://src/dev/dev_card_reset_shots.gd -- <absolute output dir>
## Uses its own collection, profile and deck files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_card_reset_profile.cfg"
const COLLECTION := "user://dev_card_reset_collection.json"
const OWLBEAR := 189

var out_dir := ""
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://dev_card_reset"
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
	create_timer(120.0).timeout.connect(func(): quit())
	run.call_deferred()


func _wipe() -> void:
	for p in [PROFILE, COLLECTION]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CardCollection.PATH = COLLECTION
	CardCollection.reset_cache()
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)   # TEST_PATH under a -s driver
	f.store_string("[]")
	f.close()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	for i in 2:
		await process_frame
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


func run() -> void:
	GemBank.set_total(4200)
	CardCollection.grant(OWLBEAR)
	CardCollection.grant(OWLBEAR, "holo")
	var t3: Dictionary = CardCollection.tiers()[2]
	CardCollection.record_plays({OWLBEAR: int(t3["plays"]) + 3})
	for i in int(t3["wins"]) + 1:
		CardCollection.record_win([OWLBEAR], "dev_reset_%d" % i)
	CardCollection.set_border(OWLBEAR, "silver")
	DeckStore.save_deck("Owlbears", [OWLBEAR, OWLBEAR], null, 0, {str(OWLBEAR): ["holo", "common"]})
	var list := CardListScreen.new()
	root.add_child(list)
	current_scene = list
	await _wait(1.0)
	await list.go_to_card(OWLBEAR)
	await _wait(0.8)
	_check("before: owned, tier 3", CardCollection.owned_count(OWLBEAR) == 2 and CardCollection.tier(OWLBEAR) == 3)
	await _shot("dev_card_reset_before_2026_12_11b.png")
	# The click with backtick held (DevMode: this editor run is the dev build).
	DevCardReset.held_override = 1
	var w := list.browser.cell_widget(OWLBEAR)
	w.pressed.emit(w)
	DevCardReset.held_override = -1
	await _wait(0.6)
	var toast := list.find_child(DevCardReset.Toast.NODE_NAME, true, false) as DevCardReset.Toast
	if toast == null:
		toast = root.find_child(DevCardReset.Toast.NODE_NAME, true, false) as DevCardReset.Toast
	_check("reset: no copies, tier 0, standard", CardCollection.owned_count(OWLBEAR) == 0 and CardCollection.tier(OWLBEAR) == 0
		and CardCollection.border_of(OWLBEAR) == "standard")
	_check("no Customise opened", list.customise == null)
	_check("the card is locked again", OwnershipUi.is_locked(OWLBEAR))
	_check("toast shown", toast != null and toast.visible, toast.detail_label.text if toast != null else "")
	var img := await _shot("dev_card_reset_2026_12_11b.png")
	if toast != null:
		_zoom(img, toast.get_global_rect().grow(24), 2.0, "dev_card_reset_toast_zoom_2026_12_11b.png")
	# The deck builder: a copy just taken out (its undo toast up), then a backtick click on a catalogue card.
	list.queue_free()
	for id in [OWLBEAR, 81]:
		CardCollection.grant(id)
		CardCollection.grant(id)
	var db := DeckBuilder.new()
	root.add_child(db)
	current_scene = db
	await _wait(1.0)
	db.add_card(OWLBEAR, 2)
	await _wait(0.3)
	db._on_tile_clicked(OWLBEAR, db.deck_tiles_of(OWLBEAR)[0])
	await _wait(0.3)
	var before := db.counts.duplicate()
	DevCardReset.held_override = 1
	var cw := db.browser.cell_widget(81)
	cw.pressed.emit(cw)
	DevCardReset.held_override = -1
	await _wait(0.6)
	_check("deck builder: deck unchanged", db.counts == before, str(db.counts))
	_check("deck builder: card reset", CardCollection.owned_count(81) == 0)
	await _shot("dev_card_reset_deck_builder_2026_12_11b.png")
	var ok := checks.all(func(c): return c[1])
	print("SUMMARY %d checks, %s" % [checks.size(), "ALL PASS" if ok else "FAILURES"])
	quit()
