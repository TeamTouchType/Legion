extends SceneTree
## Dev-only windowed evidence for the owner's ruling of 10 Dec 2026 (hot-seat removed, LAN switched off): the main
## menu's Play and Multiplayer pages with no hot-seat or LAN entry, and the Settings panel without its Privacy screen
## toggle. Run NOT headless (through the focus-safe wrapper):
##   godot --path legion -s res://src/dev/modes_cleanup_shots.gd -- <absolute output dir>
## Uses its own profile and saves (never the player's); Steam stays off.

const SAVES := "user://modes_cleanup_shots_saves"
const PROFILE := "user://modes_cleanup_shots_profile.cfg"

var out_dir := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://modes_cleanup"
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	PlayerProgress.persist = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(90.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await _frames(40)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _menu() -> void:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	host.theme = UIStyle.make_theme()
	root.add_child(host)
	mm = MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	await _frames(4)


func run() -> void:
	for p in ["play", "online"]:
		await _menu()
		mm.open_page(p)
		await _shot("menus_no_hotseat_lan_%s_2026_12_10" % p)
	await _menu()
	mm.pick("settings")
	await _shot("settings_no_privacy_2026_12_10")
	quit()
