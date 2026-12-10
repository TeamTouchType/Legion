extends SceneTree
## Dev-only windowed evidence for the owner's feedback of 10 Dec 2026 (menus / lobby / rewards):
##   - the pennants of the Play, Single player and Multiplayer pages (no footer line; the owner's lines under the art);
##   - the Host Game lobby with each player's own deck choice (host and guest views; faked lobby states);
##   - the rewards page's Duplicate picker and the View deck modal after duplicating an upgraded card.
## Run NOT headless:
##   godot --path legion -s res://src/dev/menus_1210_shots.gd -- <absolute output dir>
## Uses its own profile, saves and statistics files (never the player's); Steam stays off.

const SAVES := "user://menus_1210_shots_saves"
const PROFILE := "user://menus_1210_shots_profile.cfg"

var out_dir := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://menus_1210"
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	PlayerProgress.persist = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(150.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await _frames(36)
	await _frames(3)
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


static func _lobby(role: String, joined: bool, ready: bool, modes: Array) -> Dictionary:
	return {"role": role, "in_lobby": true, "best_of": 3, "deck_mode": modes[0], "deck_modes": modes,
		"host_name": "Mira" if role == "guest" else PlayerProfile.display_name(),
		"guest_name": "Mira" if role == "host" else PlayerProfile.display_name(), "guest_joined": joined,
		"guest_ready": joined and ready, "can_start": role == "host" and joined and ready, "connected": true,
		"closed": false, "spectator": false, "host_avatar": MainMenu.card_art(146) if role == "guest" else null,
		"guest_avatar": MainMenu.card_art(146) if role == "host" else null}


func run() -> void:
	# The pennant pages.
	await _menu()
	await _shot("menu_main_2026_12_10")
	for p in ["play", "solo", "online"]:
		await _menu()
		mm.open_page(p)
		await _shot("menu_pennants_%s_2026_12_10" % p)
	# The lobby: the host brings a deck, the guest (Mira) drafts.
	await _menu()
	mm.open_page("host")
	await _frames(2)
	mm.set_lobby(_lobby("host", true, true, ["starter", "draft"]))
	await _shot("lobby_own_deck_choice_host_2026_12_10")
	# The guest's view: Mira hosts with a deck, this player picks Draft for themselves.
	await _menu()
	mm._options.series["deck_mode"] = "draft"
	mm.open_guest_lobby()
	await _frames(2)
	mm.set_lobby(_lobby("guest", true, false, ["starter", "draft"]))
	await _shot("lobby_own_deck_choice_guest_2026_12_10")
	host.queue_free()
	host = null
	await _frames(2)
	await _rewards()
	quit()


## A hot-seat series at the rewards stage: its first Unit copy holds Vitality and is duplicated; the Duplicate picker
## and the View deck modal show both copies stamped.
func _rewards() -> void:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	var at := -1
	for i in s.decks[0].size():
		if String(CardDB.get_def(int(s.decks[0][i]))["category"]) == "unit":
			at = i
			break
	s.deck_upgrades[0][at] = ["vitality"]
	s.submit(0, {"t": "reward_duplicate", "deck_index": at})
	var lh := LocalHost.new()
	root.add_child(lh)
	lh.start({"resume": s})
	var gs := GameScreen.new()
	gs.theme = UIStyle.make_theme()
	gs.size = Vector2(1600, 1000)
	root.add_child(gs)
	await gs.attach(lh.seats[0])
	await _frames(6)
	gs.overlays.rewards.choose_mode("duplicate")
	await _frames(4)
	await _shot("rewards_duplicate_upgrade_2026_12_10")
	gs.overlays._show_deck()
	await _frames(150)
	await _shot("rewards_duplicate_upgrade_deck_2026_12_10")
