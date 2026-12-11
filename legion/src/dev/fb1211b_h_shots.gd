extends SceneTree
## Dev-only windowed evidence for the owner's feedback of 11 Dec 2026, group H:
##   - #33 no finish dot drawn on a card: the Customise Card screen with Foil, Gilded and Holographic copies (previewing
##     the Holographic), and the deck builder with a Foil, a Gilded and a Holographic copy in the deck;
##   - #34 Versus Bot with "Choose the bot's deck" on: the warning names gems and card progress.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1211b_h_shots.gd -- <absolute output dir>
## Uses its own collection and profile files (never the player's; DeckStore is on its test path under -s).

const PROFILE := "user://dev_fb1211b_h_profile.cfg"
const COLLECTION := "user://dev_fb1211b_h_collection.json"
const OWLBEAR := 189

var out_dir := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1211b_h"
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
	create_timer(180.0).timeout.connect(func(): quit())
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


func _screen(c: Control) -> Control:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	host.theme = UIStyle.make_theme()
	root.add_child(host)
	host.add_child(c)
	if c.has_method("set_anchors_and_offsets_preset"):
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _wait(0.9)
	return c


func _no_chip(n: Node) -> bool:
	return n.find_child("FinishChip", true, false) == null


func run() -> void:
	GemBank.set_total(5036)
	for f in ["common", "foil", "gilded", "holo"]:
		CardCollection.grant(OWLBEAR, f)
	# #33 (1): the Customise Card screen, previewing the Holographic copy.
	var list: CardListScreen = await _screen(CardListScreen.new())
	list.customise_card(OWLBEAR)
	await _wait(1.8)
	var s := list.customise
	s._on_tile_pressed("holo")
	await _wait(0.8)
	_check("customise: previewing holo", s.preview_key == "holo", s.preview_key)
	_check("customise: no finish dot on any card", _no_chip(s))
	var img := await _shot("finish_no_card_dot_2026_12_11b.png")
	_zoom(img, Rect2(600, 220, 600, 260), 2.0, "finish_no_card_dot_tiles_zoom_2026_12_11b.png")
	s.close()
	await _wait(0.4)
	# #33 (2): the deck builder, a Foil, a Gilded and a Holographic copy in the deck.
	var db: DeckBuilder = await _screen(DeckBuilder.new())
	db.add_card(OWLBEAR, 1, "foil")
	db.add_card(OWLBEAR, 1, "gilded")
	db.add_card(OWLBEAR, 1, "holo")
	await _wait(0.8)
	var tiles := db.deck_tiles_of(OWLBEAR)
	_check("deck: three variant copies", tiles.map(func(t): return t.variant) == ["foil", "gilded", "holo"],
		tiles.map(func(t): return t.variant))
	_check("deck: no finish dot on the deck cards", tiles.all(func(t): return _no_chip(t)))
	img = await _shot("finish_no_card_dot_deck_builder_2026_12_11b.png")
	if not tiles.is_empty():
		var r: Rect2 = (tiles[0] as Control).get_global_rect().merge((tiles[tiles.size() - 1] as Control).get_global_rect())
		_zoom(img, r.grow(16.0), 2.5, "finish_no_card_dot_deck_builder_zoom_2026_12_11b.png")
	# #34: Versus Bot with "Choose the bot's deck" on.
	var opts := SessionOptions.new()
	opts.choose_bot_deck = true   # in memory only: the driver never writes the player's prefs
	var mm: MainMenu = MainMenu.new(opts)
	await _screen(mm)
	mm.open_page("bot")
	await _frames(2)
	mm._rows_decks.buttons[0].pressed.emit()
	await _wait(0.8)
	var warn := mm.find_child("NoGemsWarning", true, false) as Control
	_check("bot: warning shown", warn != null and warn.is_visible_in_tree())
	_check("bot: warning names card progress", warn != null and
		(warn.find_child("Text", true, false) as Label).text == SeriesGems.NO_GEMS_WARNING)
	img = await _shot("bot_chosen_deck_tooltip_2026_12_11b.png")
	if warn != null:
		var row := mm.find_child("BotDeckRow", true, false) as Control
		_zoom(img, row.get_global_rect().grow(14.0), 2.0, "bot_chosen_deck_tooltip_zoom_2026_12_11b.png")
	_wipe()
	PlayerProfile.path_override = ""
	var bad := checks.filter(func(x): return not x[1]).size()
	print("FB1211B H SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
