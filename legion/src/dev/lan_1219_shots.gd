extends SceneTree
## Dev-only windowed evidence of combined Steam + LAN multiplayer (design/multiplayer-steam-and-lan.md): the real main
## scene with Steam off, real LAN hosts and guests over localhost in this process, and fake Steam friends. Beacons go to
## this computer only, on free ports. Run NOT headless:
##   tools/godot_bg.sh --path legion -s res://src/dev/lan_1219_shots.gd -- <absolute output dir ending in shots> --no-steam

const SUFFIX := "_2026_12_19"
const MAX_SECONDS := 90.0

var out_dir := ""
var main: Node
var fails := 0


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_resize(Vector2i(1600, 1000))
	SeriesStore.DIR = "user://dev_saves_lan_1219"
	PlayerProgress.persist = false
	PlayerProfile.path_override = "user://dev_profile_lan_1219.cfg"
	SteamBridge._ok = false
	LanBeacon.targets_override = ["127.0.0.1"]
	LanBeacon.ports = _free_ports(3)
	run.call_deferred()
	create_timer(MAX_SECONDS).timeout.connect(func():
		print("LAN SHOTS gave up after %d s" % int(MAX_SECONDS))
		quit(1))


func _free_ports(n: int) -> Array:
	var held := range(n).map(func(_i):
		var s := PacketPeerUDP.new()
		s.bind(0)
		return s)
	var out := held.map(func(s): return s.get_local_port())
	for s in held:
		s.close()
	return out


func _resize(sz: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(sz)
	root.size = sz


func _until(cond: Callable, secs: float = 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _check(what: String, ok: bool) -> void:
	fails += 0 if ok else 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func _shot(n: String) -> void:
	await create_timer(0.8).timeout
	RenderingServer.force_draw()   # a covered window is not drawn by itself, and frame_post_draw would never come
	root.get_texture().get_image().save_png(out_dir.path_join(n + SUFFIX + ".png"))
	print("SHOT ", n)


func _announce(session: int, over: Dictionary) -> LanAnnouncer:
	var g := {"session": "%016x" % session, "version": SteamBridge.build_version(), "port": 24999, "best_of": 3, "game": 0,
		"state": "hosting", "seat_open": true}
	g.merge(over, true)
	var a := LanAnnouncer.new()
	root.add_child(a)
	a.start(func() -> Dictionary: return g)
	return a


func _menu() -> MainMenu:
	return main.menu as MainMenu


func _session(token: String) -> NetSession:
	var holder := Node.new()
	root.add_child(holder)
	var n := NetSession.new()
	holder.add_child(n)
	n._token = token
	return n


func run() -> void:
	PlayerProfile.save("Aldric", "")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _until(func(): return main.menu is MainMenu)
	var mm := _menu()

	# The host page, Steam off: open on the local network alone.
	mm.open_page("host")
	_check("the lobby is open on LAN with Steam off", main.net != null and main.net.lan_session != "")
	await _shot("host_lan_only_steam_off")
	var lan_port: int = main.net.lan.port
	var guest := _session("lan-shots-guest-0001")
	guest.join_enet("127.0.0.1", lan_port)
	_check("a LAN guest takes the seat", await _until(func(): return main.net.remote_peer != 0))
	await _shot("host_lan_guest_seated")
	(mm.page_view.find_child("Lan", true, false) as GiltCheck).button_pressed = false
	await _shot("host_lan_off_steam_off")
	_check("the switch closes the game", main.net == null and LanTransport.port_free(lan_port))
	(mm.page_view.find_child("Lan", true, false) as GiltCheck).button_pressed = true
	lan_port = main.net.lan.port
	# The same page as a Steam host sees it (Steam itself cannot run here: the state it would give).
	var st: LobbyState = main.net.lobby_state()
	st["steam"] = true
	mm.set_lobby(st)
	await _shot("host_steam_and_lan")
	_resize(Vector2i(2400, 1000))
	await _shot("host_steam_and_lan_wide")
	_resize(Vector2i(1600, 1000))
	mm.open_page("online")
	_check("leaving the page closes the port", LanTransport.port_free(lan_port))
	guest.get_parent().queue_free()

	# Join Game: nothing, LAN only, both.
	mm.open_page("join")
	await _shot("join_empty")
	PlayerProfile.save("Wren", "")
	var host := _session("")
	host.host_game({"best_of": 5, "deck_mode": "starter"}, true, false, true)
	PlayerProfile.save("Aldric", "")
	host._announcer.start(func() -> Dictionary:
		var g := host.beacon_game()
		g["name"] = "Wren"
		return g)
	var others := [_announce(2, {"name": "Briar", "state": "in_series", "game": 2, "seat_open": false}),
		_announce(3, {"name": "Cleo", "version": "0.8.20"})]
	var panel := func() -> FriendsPanel: return _menu().page_view.find_child("FriendsPanel", true, false) as FriendsPanel
	_check("three LAN games are found", await _until(func(): return panel.call().rows.size() == 3))
	await _shot("join_lan_only_steam_off")
	SteamBridge.fake_friends = load("res://src/dev/menus_feedback_shots.gd").design_friends()
	panel.call().refresh()
	await _shot("join_steam_and_lan")
	_resize(Vector2i(2400, 1000))
	await _shot("join_steam_and_lan_wide")
	_resize(Vector2i(1600, 1000))
	var mine: Array = panel.call().rows.filter(func(r): return String(r.friend["name"]) == "Wren")
	mine[0].join_button.pressed.emit()
	_check("Join seats this player in the LAN host's lobby", await _until(func(): return host.remote_peer != 0 and main.net != null and main.net.in_lobby))
	await _shot("join_lan_guest_lobby")
	for p in LanBeacon.ports:
		_check("no beacon socket stays open after Join Game", LanTransport.port_free(p))
	for a in others:
		a.stop()
	host.close()
	_check("the guest is told when the host closes", await _until(func(): return _menu().page == "online"))
	print("LAN SHOTS DONE fails=%d" % fails)
	quit(1 if fails else 0)
