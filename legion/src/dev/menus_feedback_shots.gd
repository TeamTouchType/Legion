extends SceneTree
## Dev-only windowed evidence of the main menu and play screens after the owner's feedback of 6 Dec 2026
## (design/ui-feedback-2026-12-06.md, M1-M9, C4), for design reviews against
## ~/Pictures/legion/screens/png/{main-menu,play,online,host-game,join-game}.png. Run NOT headless:
##   godot --path legion -s res://src/dev/menus_feedback_shots.gd -- <absolute output dir> [only] [nosteam]
## Writes one 1600x1000 PNG per screen and state. Uses its own saves / statistics files (never the
## player's) and fake Steam friends (SteamBridge.fake_friends). Steam is picked up when the client runs
## (the foot then says who is logged in); "nosteam" keeps it off (the Steam-off notice).
## The lobby states of the Host Game screen (owner, 6 Dec 2026: 33-39) are shown with faked lobby states
## (the shape NetSession.lobby_state() gives; a friend "Mira") so no real lobby or presence is touched.

const SAVES := "user://menus_feedback_shots_saves"
const STATS := "user://menus_feedback_shots_stats.json"

var out_dir := ""
var only := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://menus_feedback"
	only = args[1] if args.size() > 1 and args[1] != "all" else ""
	if not ("nosteam" in args):
		SteamBridge.init(true)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String) -> void:
	await _wait(0.5)
	await _frames(3)
	await RenderingServer.frame_post_draw
	if only == "" or n.begins_with(only):
		root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
		print("SHOT ", n)


## Moves the (virtual) mouse to `c`'s centre so it shows its real hover state.
func _hover(c: Control) -> void:
	var e := InputEventMouseMotion.new()
	e.position = c.get_global_rect().get_center()
	e.global_position = e.position
	root.push_input(e)
	await _frames(2)


func _unhover() -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(1590, 990)
	e.global_position = e.position
	root.push_input(e)
	await _frames(2)


func _menu() -> void:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	mm = MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	await _frames(4)


func _clear_saves() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(fn))


func _save_series() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Fergus", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	s.scores = [2, 1]
	s.game_no = 3
	SeriesStore.save(s)


## A bot record of 8 - 14 (play.png's "Record 8 – 14").
func _stats() -> void:
	PlayerStats.PATH = STATS
	PlayerStats.clear()
	for i in 22:
		PlayerStats.record_duel({"mode": "bot", "won": i < 8, "turns": 9, "ms": 400000, "tms": 150000, "tn": 5,
			"deck": "Embers of Drakmoor", "cards": {}, "plays": {}, "summons": 4, "spells": 2, "damage": 80, "best_hit": 30})


## join-game.png's friends: Mira hosting a Best of 3, Old Tom in game 2 of a series, Sable building a
## deck, Ren online; ten more offline (3 of 14).
static func design_friends() -> Array:
	var out: Array = [
		{"id": 101, "name": "Mira", "state": "hosting", "best_of": 3, "lobby_id": 90001, "avatar": CardArt.texture_for({"id": 146})},
		{"id": 102, "name": "Old Tom", "state": "in_series", "game": 2, "best_of": 5, "avatar": CardArt.texture_for({"id": 64})},
		{"id": 103, "name": "Sable", "state": "deck_building", "avatar": CardArt.texture_for({"id": 200})},
		{"id": 104, "name": "Ren", "state": "online", "avatar": CardArt.texture_for({"id": 33})},
	]
	for i in 10:
		out.append({"id": 200 + i, "name": "Friend %d" % i, "state": "offline"})
	return out


## A lobby state as NetSession.lobby_state() gives it, for the host (`role` "host") or the guest.
static func lobby_state(role: String, joined: bool, ready: bool, best_of: int = 3, deck_mode: String = "starter") -> LobbyState:
	return LobbyState.from_dict({"role": role, "in_lobby": true, "best_of": best_of, "deck_mode": deck_mode,
		"host_name": "Mira" if role == "guest" else PlayerProfile.display_name(),
		"guest_name": "Mira" if role == "host" else PlayerProfile.display_name(), "guest_joined": joined,
		"guest_ready": joined and ready, "can_start": role == "host" and joined and ready, "connected": true,
		"closed": false, "spectator": false, "host_avatar": CardArt.texture_for({"id": 146}) if role == "guest" else null,
		"guest_avatar": CardArt.texture_for({"id": 146}) if role == "host" else null})


## The Host Game screen's lobby (owner, 6 Dec 2026): the host waiting for a friend, the friend joined, the
## friend ready; the guest's view connecting, joined (not ready) and ready; the Steam-off host screen.
func _lobby_shots() -> void:
	mm.set_lobby(lobby_state("host", false, false))
	await _shot("35_host_waiting_for_friend")
	mm.set_lobby(lobby_state("host", true, false))
	await _shot("36_host_friend_joined")
	mm.set_lobby(lobby_state("host", true, true))
	var start := mm.page_view.find_child("Start", true, false) as Control
	await _hover(start)
	await _shot("39_host_guest_ready")
	await _unhover()
	if not SteamBridge.available():
		mm.set_lobby(LobbyState.from_dict({"role": "host", "steam": false}))
		await _shot("33_host_steam_off")
	# The guest's side: the same screen, read-only, Ready up.
	await _menu()
	mm.pick("@play")
	mm.pick("@online")
	mm.open_guest_lobby()
	var connecting := lobby_state("guest", false, false)
	connecting["connected"] = false
	connecting["host_avatar"] = null
	mm.set_lobby(connecting)
	await _shot("34_guest_connecting")
	mm.set_lobby(lobby_state("guest", true, false, 5, "draft"))
	await _shot("37_guest_host_screen")
	mm.set_lobby(lobby_state("guest", true, true, 5, "draft"))
	await _shot("38_guest_ready")
	mm.step_back()
	mm.pick("@host")


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	SeriesStore.DIR = SAVES
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	_stats()
	SteamBridge.fake_friends = design_friends()
	_clear_saves()
	# The top level without and with a saved series, the cog menu.
	await _menu()
	await _shot("01_main_menu")
	_save_series()
	await _menu()
	await _shot("02_main_menu_saved")
	mm.toggle_cog_menu()
	await _hover(mm.cog_menu.rows[2])
	await _shot("03_cog_menu")
	await _unhover()
	mm.cog_menu.chosen.emit("settings")
	mm.cog_menu.close()
	await _shot("04_settings")
	mm.step_back()
	mm.pick("stats")
	await _shot("05_statistics")
	mm.step_back()
	# Play.
	mm.pick("@play")
	await _wait(0.6)
	await _shot("10_play")
	await _hover(mm.banners["online"])
	await _shot("11_play_online_hover")
	await _hover(mm.banners["tutorial"])
	await _shot("12_play_tutorial_hover")
	await _unhover()
	# Online.
	mm.pick("@online")
	await _wait(0.6)
	await _hover(mm.banners["host"])
	await _shot("20_online_host_hover")
	await _unhover()
	await _shot("21_online")
	# Host Game.
	mm.pick("@host")
	await _shot("30_host_game")
	var seat := mm.page_view.find_child("OpenSeat", true, false) as Control
	await _hover(seat)
	await _shot("31_host_game_open_seat_hover")
	await _unhover()
	var dm := mm.page_view.find_child("DeckMode", true, false) as DeckModePicker
	dm.buttons[1].pressed.emit()
	await _shot("32_host_game_draft")
	dm.buttons[0].pressed.emit()
	await _lobby_shots()
	# Join Game.
	mm.step_back()
	mm.pick("@join")
	await _shot("40_join_game")
	var join := mm.page_view.find_child("Join", true, false) as Control
	if join != null:
		await _hover(join)
		await _shot("41_join_game_join_hover")
		await _unhover()
	SteamBridge.fake_friends = [{"id": 1, "name": "Away", "state": "offline"}]
	mm.step_back()
	mm.pick("@join")
	await _shot("42_join_game_empty")
	SteamBridge.fake_friends = design_friends()
	# Versus Bot and the lessons.
	mm.pick("@play")
	mm.pick("@bot")
	await _shot("50_versus_bot")
	mm.step_back()
	mm.pick("@tutorial")
	await _shot("60_tutorial")
	SteamBridge.fake_friends = []
	print("DONE")
	quit()
