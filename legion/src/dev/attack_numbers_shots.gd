extends SceneTree
## Dev-only windowed evidence (owner, 10 Dec 2026): a direct attack is over once the attacker is back in its
## zone, so a second direct attack plays while the first damage number still floats, and the two numbers
## stack. Run NOT headless (from legion/):
##   godot --path . -s res://src/dev/attack_numbers_shots.gd -- --out=<abs dir> [--calm]
## Writes stack_NN.png frames from the moment both numbers are on screen, and prints the timings.

var out_dir := ""
var calm := false
var main: Node
var host: LocalHost
var m: MatchEngine


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.split("=", true, 1)[1]
		elif a == "--calm":
			calm = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("%s%s.png" % [name, "_calm" if calm else ""]))


func _labels(gs: GameScreen, text: String) -> Array:
	return gs.fx_layer.get_children().filter(func(n): return n is Label and (n as Label).text == text and not n.is_queued_for_deletion())


func _run() -> void:
	await _wait(0.3)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait(0.5)
	main._auto_started = true
	main._privacy = false
	main._sessions.start_local({"seed": 9, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	await _wait(0.5)
	host = main.local_host
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _wait(0.4)
	m = host.series.game
	main.screen._coin_shown[String(main.screen.view.get("save_id", "local"))] = true
	for n in main.screen.get_children():
		if n is CoinFlip:
			n.queue_free()
	UIStyle.reduce_motion = calm
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	TB.to_battle(m)
	print("NUMS phase ", m.phase, " turn ", m.turn, " pending ", m.pending.get("kind", ""))
	var a := m.active
	var o := 1 - a
	for uid in m.players[o]["units"]:
		if int(uid) >= 0:
			TB.kill(m, int(uid))
	var a1 := TB.unit(m, a, 1, 0, "atk", 5, 30)
	var a2 := TB.unit(m, a, 110, 1, "atk", 7, 30)
	host.broadcast()
	main._shown_seat = a
	main.screen.attach(host.seats[a])
	await _wait(1.2)
	var gs: GameScreen = main.screen
	gs.skip_effects()
	await _wait(0.5)
	var t0 := Time.get_ticks_msec()
	print("NUMS attack1 '", TB.attack(m, a1, -1), "'")
	host.broadcast()
	print("NUMS attack2 '", TB.attack(m, a2, -1), "'")
	host.broadcast()
	var shown_at := -1
	var both_at := -1
	var gone_at := -1
	var frame := 0
	while Time.get_ticks_msec() - t0 < 4000:
		await process_frame
		var ms := Time.get_ticks_msec() - t0
		if shown_at < 0 and gs.fx.views.is_empty():
			shown_at = ms
		var n5 := _labels(gs, "-5").size()
		var n7 := _labels(gs, "-7").size()
		if both_at < 0 and n5 > 0 and n7 > 0:
			both_at = ms
		if both_at >= 0 and frame < 8 and n5 > 0 and n7 > 0 and not ("--nosnap" in OS.get_cmdline_user_args()):
			await _snap("stack_%02d" % frame)
			frame += 1
			await _wait(0.06)
		if gone_at < 0 and both_at >= 0 and n5 == 0:
			gone_at = ms
	print("NUMS second view shown at %d ms, both numbers at %d ms, first number gone at %d ms" % [shown_at, both_at, gone_at])
	print("NUMS -7 gone: %s" % str(_labels(gs, "-7").is_empty()))
	print("NUMS at end: -5 x%d, -7 x%d, elapsed %d ms" % [_labels(gs, "-5").size(), _labels(gs, "-7").size(), Time.get_ticks_msec() - t0])
	print("NUMS DONE")
	quit()
