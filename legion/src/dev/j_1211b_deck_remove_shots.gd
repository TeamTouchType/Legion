extends SceneTree
## Dev-only windowed evidence of the deck builder's remove animation (owner, 11 Dec 2026, group J: "Removing a card
## from your deck should animate it fading and growing to the left similar to the add to deck animation"): the deck
## before, three frames of a removed holo copy leaving (time slowed so the frames are spread), the deck after, and a
## quick run of removals. Run NOT headless:
##   godot --path legion -s res://src/dev/j_1211b_deck_remove_shots.gd -- <absolute output dir>
## Uses its own collection, deck and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_j_remove_profile.cfg"
const COLLECTION := "user://dev_j_remove_collection.json"

var out_dir := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://j_remove"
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


func _cards(n: int) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id):
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


func run() -> void:
	CardDB.ensure_loaded()
	UIStyle.reduce_motion = false
	UIStyle.fast_anim = false
	GemBank.set_total(2480)
	var main := _cards(12)
	for id in main:
		CardCollection.grant(int(id))
		CardCollection.grant(int(id))
	CardCollection.grant(int(main[3]), "holo")
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	var db := DeckBuilder.new()
	host.add_child(db)
	db.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cards := []
	for i in main.size():
		cards.append(int(main[i]))
		if i % 2 == 0:
			cards.append(int(main[i]))
	db.load_cards("Embers", cards)
	db.add_card(int(main[3]), 1, "holo")
	await _wait(1.0)
	var id := int(main[3])
	var keys: Array = db.variants[id]
	var at := keys.find("holo")
	var tile: DeckCardGrid.Tile = db.deck_tiles_of(id)[at]
	_check("holo copy in the deck", tile.variant == "holo", keys)
	var before := db.deck_tiles().size()
	var img := await _shot("deck_remove_anim_before_2026_12_11b.png")
	_zoom(img, Rect2(820, 220, 780, 420), 1.4, "deck_remove_anim_before_zoom_2026_12_11b.png")
	# Remove the holo copy as a click does; slow time so three frames of its leave spread over the animation.
	Engine.time_scale = 0.12
	db._on_tile_clicked(id, tile)
	var g: CardWidget = db.leaving_cards()[0] if not db.leaving_cards().is_empty() else null
	_check("one card leaving", g != null)
	_check("count drops at once", db.deck_tiles().size() == before - 1, "%d -> %d" % [before, db.deck_tiles().size()])
	var step := DeckBuilder.FLY_TIME / 4.0   # game seconds (timers follow time_scale)
	for n in 3:
		await _wait(step)
		if g != null and is_instance_valid(g):
			print("LEAVE %d a=%.2f s=%.2f x=%.1f" % [n + 1, g.modulate.a, g.scale.x, g.position.x])
		img = await _shot("deck_remove_anim_mid%d_2026_12_11b.png" % (n + 1))
		_zoom(img, Rect2(820, 220, 780, 420), 1.4, "deck_remove_anim_mid%d_zoom_2026_12_11b.png" % (n + 1))
	Engine.time_scale = 1.0
	await _wait(0.6)
	_check("leaving card freed", g == null or not is_instance_valid(g))
	_check("no holo left in the deck", not (db.variants.get(id, []) as Array).has("holo"), db.variants.get(id, []))
	img = await _shot("deck_remove_anim_after_2026_12_11b.png")
	_zoom(img, Rect2(820, 220, 780, 420), 1.4, "deck_remove_anim_after_zoom_2026_12_11b.png")
	# A quick run: three removals in one frame, each leaving from its own place.
	Engine.time_scale = 0.12
	for k in 3:
		var ts := db.deck_tiles()
		var t: DeckCardGrid.Tile = ts[1 + k * 2]
		db._on_tile_clicked(t.card_id, t)
	await _wait(DeckBuilder.FLY_TIME * 0.35)
	_check("three leaving", db.leaving_cards().size() == 3, db.leaving_cards().size())
	img = await _shot("deck_remove_anim_quick_2026_12_11b.png")
	_zoom(img, Rect2(820, 220, 780, 420), 1.4, "deck_remove_anim_quick_zoom_2026_12_11b.png")
	Engine.time_scale = 1.0
	await _wait(0.6)
	_check("all freed", db.leaving_cards().is_empty() and db._fx_layer.get_children().filter(func(c): return c.has_meta("leaving")).is_empty())
	_check("deck count exact", db.count_text() == str(before - 4), db.count_text())
	_wipe()
	PlayerProfile.path_override = ""
	var bad := checks.filter(func(x): return not x[1]).size()
	print("J REMOVE SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
