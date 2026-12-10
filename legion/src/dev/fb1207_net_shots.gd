extends SceneTree
## Dev-only windowed evidence of the net area's items of the owner's feedback of 7 Dec 2026
## (design/ui-feedback-2026-12-07.md: G1, G6). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_net_shots.gd -- <absolute output dir>
## Writes 1600x1000 PNGs:
##   G1  01_stats_record_with_stored_bot_rows: a record saved before G1 (bot duels and a bot series beside
##       online, LAN and (older builds) hot-seat ones): the Statistics dialog counts only the games against people and
##       shows no bot record; 02_stats_only_bot_rows: a record of bot games only shows the empty state.
##   G6  03_join_game_host_back_in_menus: Join Game while the friend is back in the menus after the
##       series; 04_join_game_host_hosting_again: the same list after the friend opened a new lobby,
##       picked up by the friends poll (SteamBridge.poll_friends) without reopening the page.
## Uses its own statistics file and fake Steam friends (SteamBridge.fake_friends); Steam stays off.

const STATS := "user://fb1207_net_shots_stats.json"
const NEW_LOBBY := 109775241000000002

var out_dir := ""
var host: Control
var mm: MainMenu
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_net"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", n])


func _shot(n: String) -> void:
	await _wait(0.5)
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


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


func _move_away() -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(1590, 990)
	e.global_position = e.position
	root.push_input(e)
	await _frames(2)


## A record saved before G1: bot rows next to online, LAN and (older builds) hot-seat ones.
func _seed_record(with_people: bool) -> void:
	var d := PlayerStats.empty()
	var ids := CardDB.all().map(func(c): return int(c["id"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var t := 1765000000
	for i in 40:
		var mode: String = ["bot", "steam", "bot", "lan", "steam", "local"][i % 6]
		if not with_people and mode != "bot":
			continue
		var cards := {}
		for j in 12:
			var id: int = ids[rng.randi_range(20, 80)]
			cards[str(id)] = int(cards.get(str(id), 0)) + 1
		d["duels"].append({"id": "%016x" % (0xd000 + i), "t": t + i * 900, "s": i, "mode": mode,
			"won": null if mode == "local" else rng.randf() < (0.8 if mode == "bot" else 0.55),
			"turns": rng.randi_range(4, 19), "ms": rng.randi_range(240000, 900000), "tms": rng.randi_range(60000, 300000),
			"tn": rng.randi_range(2, 9), "deck": ["Ashen Host", "Deck 3 - Spirit Bomb", "Draft deck"][i % 3],
			"cards": cards, "plays": {str(ids[33]): rng.randi_range(1, 4)}, "summons": rng.randi_range(2, 7),
			"spells": rng.randi_range(0, 4), "damage": rng.randi_range(20, 60), "best_hit": rng.randi_range(4, 23) + (40 if mode == "bot" else 0)})
	for i in 8:
		var mode: String = ["bot", "steam"][i % 2]
		if with_people or mode == "bot":
			d["series"].append({"id": "%016x" % (0xe000 + i), "t": t + i * 3600, "s": 100 + i, "mode": mode, "won": i % 3 != 0, "score": [2, 1]})
	PlayerStats.replace(d)


func _stats_dialog() -> StatsDialog:
	var dlg := StatsDialog.open(host)
	await _wait(1.6)   # the values count up on open
	return dlg


func _labels(c: Node) -> Array:
	return c.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	PlayerStats.PATH = STATS
	PlayerStats.forget()
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	SteamBridge.reset_session_state()
	# G1: a mixed stored record.
	_seed_record(true)
	await _menu()
	await _move_away()
	var dlg := await _stats_dialog()
	var texts := _labels(dlg)
	_check("the stored bot rows are kept", PlayerStats.load_data()["duels"].filter(func(x): return x["mode"] == "bot").size() > 0)
	_check("no bot record or bot detail on the dialog", texts.filter(func(s): return String(s).to_lower().contains("bot")).is_empty())
	_check("the duel count is the games against people", texts.has(str(PlayerStats.counted(PlayerStats.load_data()["duels"]).size())))
	await _shot("01_stats_record_with_stored_bot_rows")
	dlg.close()
	await _frames(4)
	# G1: bot games only.
	_seed_record(false)
	dlg = await _stats_dialog()
	_check("a record of bot games only is empty", _labels(dlg).any(func(s): return String(s).begins_with("Finish a duel")))
	await _shot("02_stats_only_bot_rows")
	dlg.close()
	await _frames(4)
	# G6: Join Game while the friend is back in the menus, then hosting again.
	var all: Array = load("res://src/dev/menus_feedback_shots.gd").design_friends()
	var friends := all.filter(func(f): return String(f.get("state", "")) != "hosting")
	var mira: Dictionary = all.filter(func(f): return String(f.get("state", "")) == "hosting")[0].duplicate()
	mira["state"] = "online"   # back in the menus after the series
	mira["lobby_id"] = 0
	SteamBridge.fake_friends = friends + [mira]
	await _menu()
	mm.open_page("join")
	await _wait(0.6)
	await _move_away()
	var panel: FriendsPanel = mm.find_children("*", "FriendsPanel", true, false)[0]
	SteamBridge.poll_friends()   # the snapshot the poll compares with
	_check("no JOIN while the friend is in the menus", panel.rows.filter(func(r): return r.hosting).is_empty())
	await _shot("03_join_game_host_back_in_menus")
	var again := mira.duplicate()
	again.merge({"state": "hosting", "best_of": 3, "lobby_id": NEW_LOBBY}, true)
	SteamBridge.fake_friends = friends + [again]
	_check("the poll sees the new lobby", SteamBridge.poll_friends())
	await _wait(0.3)
	var hosting: Array = panel.rows.filter(func(r): return r.hosting)
	_check("the friend's row is lit with JOIN for the new lobby", hosting.size() == 1 and int(hosting[0].friend["lobby_id"]) == NEW_LOBBY)
	await _shot("04_join_game_host_hosting_again")
	SteamBridge.fake_friends = []
	SteamBridge.reset_session_state()
	PlayerStats.clear()
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)
