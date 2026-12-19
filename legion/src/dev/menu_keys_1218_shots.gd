extends SceneTree
## Dev-only windowed evidence for the owner's feedback of 18 Dec 2026: #1 (the main menu's burger, closed and open) and
## #9 (the settings' Keys rows at rest, hovered, listening and with custom keys; from the main menu and in a match), in a
## 1600x1000 and a 2560x1080 window. Run NOT headless, through the focus-safe wrapper:
##   godot --path legion -s res://src/dev/menu_keys_1218_shots.gd -- <absolute output dir>
## Uses its own saves, profile, statistics, collection and key settings files (never the player's); Steam stays off.

const SAVES := "user://menu_keys_1218_shots_saves"
const PROFILE := "user://menu_keys_1218_shots_profile.cfg"
const KEYS := "user://menu_keys_1218_shots_keys.cfg"
const COLLECTION := "user://menu_keys_1218_shots_collection.json"
const STATS := "user://menu_keys_1218_shots_stats.json"
const TAG := "_2026_12_18"
const SIZES := [Vector2i(1600, 1000), Vector2i(2560, 1080)]

var out_dir := ""
var win := ""
var host: Control
var _at := Vector2.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://menu_keys_1218"
	DirAccess.make_dir_recursive_absolute(out_dir)
	KeyBinds.settings_path_override = KEYS
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerStats.PATH = STATS
	CardCollection.PATH = COLLECTION
	PlayerProgress.persist = false
	_wipe()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # keep drawing while covered
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(120.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _wipe() -> void:
	for f in [PROFILE, KEYS, COLLECTION, STATS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	DirAccess.make_dir_recursive_absolute(SAVES)
	for f in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(f))
	PlayerProfile.reset_cache()
	CardCollection.reset_cache()
	KeyBinds.reset_cache()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await _frames(45)
	await _move(_at)   # the real pointer, outside the window, can take the hover away
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join("%s_%s%s.png" % [n, win, TAG]))
	print("SHOT %s_%s %s" % [n, win, img.get_size()])


func _move(p: Vector2) -> void:
	_at = p
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await _frames(2)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e, true)
	await _frames(2)


func _host() -> void:
	if host != null:
		host.queue_free()
		await _frames(3)
	host = Control.new()
	host.theme = UIStyle.make_theme()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _frames(1)


## The Keys rows in `form`: at rest, hovered (the x badge), listening, then with custom keys (Cancel gets Q, Accept F5).
func _rows(form: SettingsForm, where: String) -> void:
	KeyBinds.reset()
	form._redraw_caps()
	await _move(Vector2(4, 600))
	await _shot(where + "_keys_rest")
	var cap: KeyCap = form.controls["key_accept_1"]
	await _move(cap.get_global_rect().get_center())
	await _shot(where + "_keys_hover")
	(form.controls["key_cancel_1"] as KeyCap).listen()
	await _move(Vector2(4, 600))
	await _shot(where + "_keys_capturing")
	await _key(KEY_Q)
	(form.controls["key_accept_0"] as KeyCap).listen()
	await _key(KEY_F5)
	await _shot(where + "_keys_custom")
	print("KEYS ", KeyBinds.keys(KeyBinds.CANCEL).map(KeyBinds.key_name), KeyBinds.keys(KeyBinds.ACCEPT).map(KeyBinds.key_name))
	KeyBinds.reset()


func run() -> void:
	for s: Vector2i in SIZES:
		win = "%dx%d" % [s.x, s.y]
		DisplayServer.window_set_size(s)
		root.size = s
		await _frames(5)
		# #1: the front page.
		await _host()
		var mm := MainMenu.new(SessionOptions.new())
		host.add_child(mm)
		await _frames(4)
		await _move(Vector2(4, 600))
		await _shot("main_menu_burger_closed")
		mm.toggle_cog_menu(mm.cog)
		await _shot("main_menu_burger_open")
		mm.cog_menu.rows[0].pressed.emit()
		await _frames(4)
		# #9: Settings from the main menu.
		await _rows(mm.find_child("SettingsForm", true, false) as SettingsForm, "main_menu_settings")
		# #9: Settings in a match.
		await _host()
		var lh := LocalHost.new()
		host.add_child(lh)
		lh.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bo"]})
		lh.handle(0, {"t": "pick_starter", "index": 0})
		lh.handle(1, {"t": "pick_starter", "index": 1})
		var gs := GameScreen.new()
		host.add_child(gs)
		gs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await gs.attach(lh.seats[lh.series.game.active])
		gs.skip_effects()
		await _frames(5)
		gs.menu.toggle()
		await _frames(2)
		(gs.menu.items["settings"] as BaseButton).pressed.emit()
		await _frames(4)
		await _rows(gs.menu.settings_form, "in_game_settings")
	_wipe()
	print("menu keys shots done")
	quit()
