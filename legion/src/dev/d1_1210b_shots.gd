extends SceneTree
## Dev-only windowed evidence for the owner's feedback of 10 Dec 2026 (b), group D1:
##   - #18 the lobby with nothing preselected (host and guest views; faked lobby states) and Versus Bot's panel;
##   - #19 Versus Bot with "Choose the bot's deck" on: the no-gems warning; #28 "Start duel";
##   - #35 the gem shop (at rest and a pack hovered) and its success screen mid-animation and settled.
## Run NOT headless:
##   godot --path legion -s res://src/dev/d1_1210b_shots.gd -- <absolute output dir>
## Uses its own profile (gems), saves and prefs (never the player's); Steam stays off.

const SAVES := "user://d1_1210b_shots_saves"
const PROFILE := "user://d1_1210b_shots_profile.cfg"

var out_dir := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://d1_1210b"
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	PlayerProgress.persist = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(150.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _now(n: String) -> void:
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _shot(n: String) -> void:
	await _frames(39)
	_now(n)


func _host() -> Control:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	host.theme = UIStyle.make_theme()
	root.add_child(host)
	return host


func _menu(opts: SessionOptions = null) -> void:
	await _host()
	mm = MainMenu.new(opts if opts != null else SessionOptions.new())
	host.add_child(mm)
	await _frames(4)


static func _lobby(role: String, joined: bool, ready: bool, modes: Array) -> Dictionary:
	return {"role": role, "in_lobby": true, "best_of": 3, "deck_mode": modes[0], "deck_modes": modes,
		"host_name": "Mira" if role == "guest" else PlayerProfile.display_name(),
		"guest_name": "Mira" if role == "host" else PlayerProfile.display_name(), "guest_joined": joined,
		"guest_ready": joined and ready, "can_start": false, "connected": true,
		"closed": false, "spectator": false, "host_avatar": MainMenu.card_art(146) if role == "guest" else null,
		"guest_avatar": MainMenu.card_art(146) if role == "host" else null}


func run() -> void:
	GemBank.add(36)
	# #18: the host's lobby, a friend joined, nobody has chosen yet.
	await _menu()
	mm.open_page("host")
	await _frames(2)
	mm.set_lobby(_lobby("host", true, false, ["", ""]))
	await _shot("lobby_no_preselect_host_2026_12_10b")
	# #18: the guest's view: Mira (the host) brings a deck; this player has not chosen.
	await _menu()
	mm.open_guest_lobby()
	await _frames(2)
	mm.set_lobby(_lobby("guest", true, false, ["starter", ""]))
	await _shot("lobby_no_preselect_guest_2026_12_10b")
	# #18 / #28: Versus Bot opens with nothing chosen.
	var opts := SessionOptions.new()
	opts.choose_bot_deck = false   # in memory only: the driver never writes the player's prefs
	await _menu(opts)
	mm.open_page("bot")
	await _shot("versus_bot_no_preselect_2026_12_10b")
	# #19: Custom decks with "Choose the bot's deck" on: the warning.
	var opts2 := SessionOptions.new()
	opts2.choose_bot_deck = true
	await _menu(opts2)
	mm.open_page("bot")
	await _frames(2)
	mm._rows_decks.buttons[0].pressed.emit()
	await _shot("versus_bot_no_gems_warning_2026_12_10b")
	# #35: the gem shop, at rest and with the 10,000 pack hovered.
	await _host()
	var shop := GemShopScreen.new()
	host.add_child(shop)
	await _frames(70)
	_now("gem_shop_2026_12_10b")
	shop.cards[2]._hover(true)
	await _shot("gem_shop_hover_2026_12_10b")
	shop.cards[2]._hover(false)
	await _frames(20)
	# The success screen: mid-burst, mid-count, then settled.
	shop.buy(1)
	await _frames(28)
	_now("gem_purchase_mid_2026_12_10b")
	await _frames(32)
	_now("gem_purchase_count_2026_12_10b")
	await _frames(110)
	_now("gem_purchase_settled_2026_12_10b")
	quit()
