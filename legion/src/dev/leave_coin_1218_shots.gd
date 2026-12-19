extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 18 Dec 2026 (design/owner-feedback-2026-12-18.md): #7 what a
## player sees when the other one leaves an online series during the rewards (a real host and guest over ENet in one
## process, the real GameScreen), #8 the coin flip's result without its caption, #10 a Trap prompt with its set Trap
## selected by a click on the field. Run through the focus-safe wrapper:
##   godot_bg.sh --path legion -s res://src/dev/leave_coin_1218_shots.gd -- <absolute output dir> --leave-shots

const PORT := 24873
const FORCEFIELD := 46

var out_dir := ""
var main: Node
var host: NetSession
var client: NetSession
var screen: GameScreen
var roots: Array = []


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(120.0).timeout.connect(func(): print("CHECK FAIL watchdog"); quit(99))
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _until(cond: Callable, secs: float = 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			print("CHECK FAIL timeout")
			return false
		await process_frame
	return true


func _shot(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(n + "_2026_12_18.png"))
	print("SHOT ", n)


func _open(stage: String, seat: String, port: int) -> void:
	for r in roots:
		r.queue_free()
	roots = []
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
	await _wait(0.3)
	host = NetSession.new()
	client = NetSession.new()
	for s in [host, client]:
		var r := Node.new()
		root.add_child(r)
		r.add_child(s)
		roots.append(r)
	host.host_enet(port, {"seed": 11, "best_of": 3, "host_name": "Host"})
	client.join_enet("127.0.0.1", port)
	await _until(func(): return host.remote_peer != 0)
	host.local_seat.send({"t": "pick_starter", "index": 1})
	client.local_seat.send({"t": "pick_starter", "index": 0})
	await _until(func(): return host.series.stage == Series.STAGE_GAME)
	if stage == "rewards":
		client.local_seat.send({"t": "concede"})
		await _until(func(): return host.series.stage == Series.STAGE_REWARDS)
	await _wait(0.3)
	screen = GameScreen.new()
	main.add_child(screen)
	screen.attach(host.local_seat if seat == "host" else client.local_seat)
	await _wait(0.5)


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	main._auto_started = true
	root.add_child(main)
	await _wait(0.6)
	# #7: the guest saves and leaves; the host watches.
	await _open("rewards", "host", PORT)
	client.local_seat.send({"t": "suspend"})
	await _until(func(): return host.opponent_suspended)
	client._reconnect_timer.stop()
	client.host_gone = true
	client.api.multiplayer_peer.close()
	await _until(func(): return host.remote_peer == 0)
	await _wait(2.5)
	await _shot("leave_guest_saved_host_sees")
	# The host saves and leaves; the guest watches.
	await _open("rewards", "client", PORT + 1)
	host.local_seat.send({"t": "suspend"})
	await _until(func(): return client.host_suspended)
	host.api.multiplayer_peer.close()
	await _until(func(): return client.host_gone)
	await _wait(1.0)
	await _shot("leave_host_saved_guest_sees")
	# A dropped connection: the series waits.
	await _open("rewards", "host", PORT + 2)
	client._reconnect_timer.stop()
	client.host_gone = true
	client.api.multiplayer_peer.close()
	await _until(func(): return host.remote_peer == 0)
	await _wait(1.5)
	await _shot("leave_guest_dropped_host_sees")
	# #8: the coin's result.
	GameScreen._coin_shown.clear()
	await _open("game", "host", PORT + 3)
	var coin: CoinFlip = null
	await _until(func(): return screen.get_children().any(func(n): return n is CoinFlip))
	for n in screen.get_children():
		if n is CoinFlip:
			coin = n
	await _until(func(): return not is_instance_valid(coin) or coin.result_a > 0.98, 12.0)
	await _wait(0.4)
	await _shot("coin_flip_result")
	await _until(func(): return not is_instance_valid(coin) or not screen.coin_playing(), 12.0)
	screen.skip_effects()
	await _wait(0.5)
	# #10: a Trap window on the host's screen, its set Trap clicked on the field.
	var m: MatchEngine = host.series.game
	var me := 1
	m.active = me
	m.turn = maxi(m.turn, 2)
	m.phase = "battle"
	m.pending = {}
	var atk := _unit(m, me, 0, "atk")
	_unit(m, me, 4, "def")
	_unit(m, me, 5, "def")
	var tr := m._create_instance(FORCEFIELD, 0)
	for k in [["zone", "backrow"], ["slot", 1], ["ctl", 0], ["set_turn", m.turn - 1]]:
		m.cards[tr][k[0]] = k[1]
	m.players[0]["backrow"][1] = tr
	host._broadcast()
	await _wait(0.5)
	print("ATTACK ", m.submit(me, {"t": "attack", "uid": atk, "mode": "direct"}))
	host._broadcast()
	await _wait(2.5)
	screen.skip_effects()
	await _wait(0.6)
	var w := screen.fx_slot_item(0, "backrow", 1)["widget"] as CardWidget
	screen.selection.on_widget_pressed(w)
	await _wait(0.5)
	print("CHECK prompt waits: ", String(m.pending.get("kind", "")), " selected ", screen.selected_uid == tr)
	await _shot("trap_prompt_field_click_selects")
	quit(0)


func _unit(m: MatchEngine, p: int, slot: int, stance: String) -> int:
	var uid := m._create_instance(74, p)
	m.cards[uid]["zone"] = "limbo"
	m.place_unit(uid, p, slot, stance)
	m.cards[uid]["summoned_turn"] = m.turn - 1
	return uid
