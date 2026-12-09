extends SceneTree
## Dev-only windowed evidence of the post-game gem screen (owner, 9 Dec 2026, batch 4; PostGameScreen) and the
## online series' gems (SeriesGems). Run NOT headless (through the focus-safe wrapper while the owner works):
##   godot --path legion -s res://src/dev/post_game_shots.gd -- <absolute output dir> [design|screen|mp|all] --post-game-shots
## (The trailing --post-game-shots matters: main.tscn, loaded for mp, treats a run whose arguments name "shots" as a
## scripted one: development saves, and the saved window mode is NOT applied, so it never goes full screen.)
## design: the victory screen at rest, for the side-by-side with the design PNG.
## screen: victory +50 and defeat +120 at rest, mid-claim (gems in flight, the count mid-way) and landed; Settings
##         from the cog; the victory at 1600x1000, 1920x1080, 1280x800, 2560x1080, 2560x1440 and 3440x1440 (in flight
##         at the wide ones); a best-of-1 defeat ("You VS Briar", no kicker) and the reduce-motion count.
## results: practice (versus bot) series won and lost, and hot-seat, ending on the series result (no gem screen).
## mp:     a LAN series in one process (host and guest NetSessions over ENet, the screen on the guest's seat): the
##         guest wins 2-0, sees the post-game screen (+200), claims, and the series result shows after it.
## Uses its own profile file (never the player's gems) and the development saves.

const PROFILE := "user://post_game_shots_profile.cfg"
const PORT := 24877

var out_dir := ""
var results: Array = []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://post_game_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	UIStyle.load_settings()
	UIStyle.reduce_motion = false
	create_timer(480.0).timeout.connect(func(): print("SHOTS TIMEOUT"); quit())   # never hang a shell
	run.call_deferred(String(args[1]) if args.size() > 1 and not String(args[1]).begins_with("--") else "all")


func _check(n: String, ok: bool, detail: Variant = "") -> void:
	results.append({"name": n, "pass": ok, "detail": str(detail)})
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", n, str(detail)])


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _until(cond: Callable, secs: float = 10.0) -> bool:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while not cond.call():
		await process_frame
		if Time.get_ticks_msec() > until:
			return false
	return true


func _shot(n: String) -> void:
	# A frame that is drawn (or, if macOS stops drawing the window, one drawn by hand), never a hang.
	var drawn := [false]
	var on_draw := func(): drawn[0] = true
	RenderingServer.frame_post_draw.connect(on_draw, CONNECT_ONE_SHOT)
	var until := Time.get_ticks_msec() + 700
	while not drawn[0] and Time.get_ticks_msec() < until:
		await process_frame
	if not drawn[0]:
		# macOS skips drawing a window that is fully covered (the focus-safe launcher gives focus back to the
		# owner's app): draw this frame explicitly.
		RenderingServer.frame_post_draw.disconnect(on_draw)
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _host() -> Control:
	if host != null:
		host.queue_free()
		await process_frame
	host = Control.new()
	host.name = "ShotHost"
	# Full rect of the root's visible rect: under the project's canvas_items / expand stretch that is the window
	# divided by min(w / 1600, h / 1000), as for the game's own screens.
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	return host


func _open(opts: Dictionary) -> PostGameScreen:
	var h := await _host()
	return PostGameScreen.open(h, opts)


## The window sizes checked (design review 1, B1).
const SIZES := [Vector2i(1600, 1000), Vector2i(1920, 1080), Vector2i(1280, 800), Vector2i(2560, 1080),
	Vector2i(2560, 1440), Vector2i(3440, 1440)]


func _set_window(px: Vector2i) -> void:
	DisplayServer.window_set_size(px)
	root.size = px
	# Keep the window's top-left on the screen (a large size may have pushed it off).
	var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	DisplayServer.window_set_position(scr.position)


## The victory at window size `px` (shot `n`), then in flight; checks that everything is inside the window.
func _sized(px: Vector2i, n: int) -> void:
	_set_window(px)
	await _wait(0.4)
	var tag := "%dx%d" % [px.x, px.y]
	# macOS may scale the window's backing pixels (a Retina or scaled display); the shape is what the layout sees.
	var got := root.get_texture().get_size()
	_check("window %s: the window takes the shape" % tag, absf(got.x / got.y - float(px.x) / float(px.y)) < 0.01, got)
	var pg := await _open({"won": true, "gems": 50, "kicker": "GAME 2 · BEST OF 3", "left": "You", "score": "1 — 1",
		"right": "The Ashen Court"})
	await _wait(1.6)
	await _shot("%02d_victory_%s" % [n, tag])
	var vis := root.get_visible_rect()
	var k := minf(vis.size.x / 1600.0, vis.size.y / 1000.0)
	var claim := pg.claim_button.get_global_rect()
	var pills := pg._count_row.get_global_rect()
	_check("window %s: Claim inside the window" % tag, vis.encloses(claim.grow(6.0)), "%s in %s" % [claim, vis])
	_check("window %s: pills 48 px from the right, 40 from the top" % tag,
		absf(vis.end.x - pills.end.x - 48.0 * k) < 2.0 and absf(pills.position.y - 40.0 * k) < 2.0, "%s in %s" % [pills, vis])
	if px.x >= 2560 or px == Vector2i(1920, 1080):
		pg.claim()
		await _wait(1.0)
		await _shot("%02d_victory_%s_in_flight" % [n, tag])
		pg.skip()
		await _wait(0.1)
		_check("window %s: a click lands the rest at once" % tag, pg.shown_total == GemBank.total(), "%d / %d" % [pg.shown_total, GemBank.total()])
	var wr: WeakRef = weakref(pg)
	if pg.state == PostGameScreen.State.READY:
		pg.queue_free()
	await _until(func(): return wr.get_ref() == null, 3.0)


## Window sizes (design review 1, B1): the stage fits min(w / 1600, h / 1000), centred; the pills keep to the
## window's top-right corner; Claim and its ornaments are inside the window. Run last: a window larger than the
## screen can leave macOS not drawing it afterwards.
func _sizes() -> void:
	var n := 9
	for px in SIZES:
		await _sized(px, n)
		n += 1
	_set_window(Vector2i(1600, 1000))


func run(only: String) -> void:
	if only in ["design", "all"]:
		await _design()
	if only in ["screen", "all"]:
		await _screens()
	if only in ["mp", "all"]:
		await _mp()
	if only in ["results", "all"]:
		await _results()
	if only in ["sizes", "screen", "all"]:
		await _sizes()
	var f := FileAccess.open(out_dir.path_join("checks_%s.json" % only), FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "  "))
	f.close()
	var fails := results.filter(func(r): return not r["pass"]).size()
	print("POST GAME SHOTS DONE: %d passed, %d failed" % [results.size() - fails, fails])
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	quit()


## The design's own state: VICTORY, game 2 of 3, 1 — 1 against The Ashen Court, +50, a balance of 316.
func _design() -> void:
	GemBank.set_total(316)
	var pg := await _open({"won": true, "gems": 50, "kicker": "GAME 2 · BEST OF 3", "left": "You", "score": "1 — 1",
		"right": "The Ashen Court"})
	await _wait(1.6)
	await _shot("01_victory")
	pg.queue_free()
	await process_frame


func _screens() -> void:
	# ---- victory +50: claim, mid-flight, landed, finished
	GemBank.set_total(316)
	var pg := await _open({"won": true, "gems": 50, "kicker": "GAME 2 · BEST OF 3", "left": "You", "score": "1 — 1",
		"right": "The Ashen Court"})
	var fin := [false]
	pg.finished.connect(func(): fin[0] = true)
	await _wait(1.6)
	var t0 := Time.get_ticks_msec()
	pg.claim_button.pressed.emit()
	_check("claim commits the gems at once", GemBank.total() == 366, GemBank.total())
	await _wait(0.9)
	await _shot("02_victory_claim_in_flight")
	_check("mid-claim: gems in flight and the count part-way", pg.flights.count() > 3 and pg.shown_total > 316 and pg.shown_total < 366,
		"flying=%d shown=%d" % [pg.flights.count(), pg.shown_total])
	await _wait(0.9)
	await _shot("03_victory_claim_late")
	await _until(func(): return pg.state == PostGameScreen.State.LANDED, 6.0)
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	# The screen's own clock (the two screenshots above stall the window for a few frames of wall time).
	_check("50 gems land in about 3 s", pg._clock > 2.9 and pg._clock < 3.1, "clock %.2f s (wall %.2f s)" % [pg._clock, took])
	_check("landed: the count shows the new total", pg.count_label.text == "366", pg.count_label.text)
	await _wait(0.2)
	await _shot("04_victory_landed")
	await _until(func(): return fin[0], 3.0)
	_check("finished is emitted after the beat", fin[0])
	var wr: WeakRef = weakref(pg)
	await _until(func(): return wr.get_ref() == null, 2.0)
	_check("the screen frees itself after finished", wr.get_ref() == null)
	_check("claimed once", GemBank.total() == 366, GemBank.total())
	# ---- defeat +120
	pg = await _open({"won": false, "gems": 120, "kicker": "GAME 3 · BEST OF 3", "left": "You", "score": "1 — 2",
		"right": "Briar"})
	await _wait(1.6)
	await _shot("05_defeat")
	pg.claim()
	await _wait(1.4)
	await _shot("06_defeat_claim_in_flight")
	await _until(func(): return pg.state == PostGameScreen.State.LANDED, 10.0)
	await _wait(0.2)
	await _shot("07_defeat_landed")
	_check("defeat pays its gems", GemBank.total() == 486, GemBank.total())
	# ---- Settings from the cog
	pg = await _open({"won": true, "gems": 100, "kicker": "GAME 1 · BEST OF 1", "left": "You", "score": "1 — 0", "right": "Briar"})
	await _wait(1.2)
	pg.cog.pressed.emit()
	await _wait(0.6)
	await _shot("08_settings_from_cog")
	_check("the cog opens Settings", pg.cog.section_open())
	pg.cog.section.close()
	await _wait(0.4)
	# Freed unclaimed: still paid, once.
	pg.queue_free()
	await process_frame
	await process_frame
	_check("an unclaimed screen pays when freed", GemBank.total() == 586, GemBank.total())
	# ---- reduce motion: no flight, the count runs up
	UIStyle.reduce_motion = true
	# A best-of-1 match (review M2): no kicker, "You VS Briar".
	pg = await _open({"won": false, "gems": 40, "kicker": "", "left": "You", "score": "vs", "right": "Briar"})
	await _wait(0.5)
	await _shot("16_bo1_defeat_reduce_motion")
	var before := GemBank.total()
	pg.claim()
	await _wait(0.3)
	await _shot("17_reduce_motion_count")
	_check("reduce motion: nothing flies", pg.flights.count() == 0)
	await _until(func(): return pg.state == PostGameScreen.State.LANDED, 3.0)
	_check("reduce motion: the count lands on the total", pg.shown_total == before + 40, pg.shown_total)
	var wr3: WeakRef = weakref(pg)
	await _until(func(): return wr3.get_ref() == null, 3.0)
	UIStyle.reduce_motion = false
	if host != null:
		host.queue_free()
		host = null


## Series results with no gem screen before them (design review 2, section 4): practice against the bot won and lost,
## and hot-seat. Each is a best-of-3 LocalHost series (both seats driven here), the screen on seat 0.
func _results() -> void:
	if not " ".join(OS.get_cmdline_user_args()).contains("shots"):
		_check("results: run with --post-game-shots (main.tscn would apply the saved window mode)", false)
		return
	var main: Node = load("res://main.tscn").instantiate()
	main.set("_auto_started", true)
	root.add_child(main)
	current_scene = main
	await _wait(0.5)
	for case in [["bot", 0, "23_practice_series_won", "Victory"], ["bot", 1, "24_practice_series_lost", "Defeat"],
			["local", 1, "25_hotseat_series_result", "Briar wins"]]:
		var lh := LocalHost.new()
		main.add_child(lh)
		var names := ["Aster", "Bot"] if case[0] == "bot" else ["Aster", "Briar"]
		lh.start({"seed": 5, "best_of": 3, "deck_mode": "starter", "mode": case[0], "names": names})
		var screen := GameScreen.new()
		main.add_child(screen)
		screen.attach(lh.seats[0])
		lh.handle(0, {"t": "pick_starter", "index": 0})
		lh.handle(1, {"t": "pick_starter", "index": 1})
		await _until(func(): return lh.series.stage == Series.STAGE_GAME)
		await _wait(0.8)
		for n in screen.get_children():
			if n is CoinFlip:
				n.queue_free()
		var w: int = case[1]
		lh.series.award_game(w, "shots")
		lh.broadcast()
		await _until(func(): return not screen.fx.game_end_hold, 15.0)
		for p in 2:
			lh.handle(p, {"t": "reward_finish"})
		lh.handle(lh.series.last_loser, {"t": "first_player", "who": 0})
		lh.handle(0, {"t": "start_duel"})
		lh.handle(1, {"t": "start_duel"})
		await _until(func(): return lh.series.stage == Series.STAGE_GAME and lh.series.game_no == 2, 6.0)
		await _wait(0.8)
		lh.series.award_game(w, "shots")
		lh.broadcast()
		await _until(func(): return lh.series.stage == Series.STAGE_OVER and not screen.fx.game_end_hold, 15.0)
		await _wait(1.2)
		_check("%s: no gem screen" % case[2], screen.overlays.post_game == null)
		var ov := screen.overlays.overlay
		var kick := ov.find_child("ResultKicker", true, false) as Label
		var title := ov.find_child("ResultTitle", true, false)
		var tt := ""
		if title is Label:
			tt = (title as Label).text
		elif title is SeriesTitle:
			tt = (title as SeriesTitle).text
		_check("%s: kicker SERIES · BEST OF 3" % case[2], kick != null and kick.text == "SERIES · BEST OF 3", kick.text if kick else "")
		_check("%s: the title says who won (%s)" % [case[2], case[3]], tt.to_lower() == String(case[3]).to_lower(), tt)
		await _shot(case[2])
		screen.queue_free()
		lh.queue_free()
		await _wait(0.3)
	main.queue_free()
	await _wait(0.3)


## A LAN series in one process; the screen is the guest's. The guest wins 2-0.
func _mp() -> void:
	if not " ".join(OS.get_cmdline_user_args()).contains("shots"):
		_check("mp: run with --post-game-shots (main.tscn would apply the saved window mode)", false)
		return
	GemBank.set_total(1200)
	var main: Node = load("res://main.tscn").instantiate()
	main.set("_auto_started", true)
	root.add_child(main)
	current_scene = main
	await _wait(0.5)
	var hn := NetSession.new()
	var cn := NetSession.new()
	var hr := Node.new()
	hr.name = "H"
	var cr := Node.new()
	cr.name = "C"
	root.add_child(hr)
	root.add_child(cr)
	hr.add_child(hn)
	cr.add_child(cn)
	hn.host_enet(PORT, {"seed": 11, "best_of": 3, "mode": "lan", "host_name": "Briar"})
	cn.join_enet("127.0.0.1", PORT)
	var screen := GameScreen.new()
	main.add_child(screen)
	screen.attach(cn.local_seat)
	await _until(func(): return hn.remote_peer != 0)
	hn.local_seat.send({"t": "pick_starter", "index": 1})
	cn.local_seat.send({"t": "pick_starter", "index": 0})
	await _until(func(): return hn.series.stage == Series.STAGE_GAME)
	await _wait(1.0)
	for n in screen.get_children():
		if n is CoinFlip:
			n.queue_free()
	# Game 1: the guest (seat 1) wins.
	hn.series.award_game(1, "shots")
	hn._broadcast()
	await _until(func(): return hn.series.stage == Series.STAGE_REWARDS, 5.0)
	await _until(func(): return not screen.fx.game_end_hold, 15.0)
	_check("mp: no post-game screen between games", screen.overlays.post_game == null)
	hn.local_seat.send({"t": "reward_finish"})
	cn.local_seat.send({"t": "reward_finish"})
	await _until(func(): return hn.series.stage == Series.STAGE_FIRST, 5.0)
	hn.local_seat.send({"t": "first_player", "who": 0})
	hn.local_seat.send({"t": "start_duel"})
	cn.local_seat.send({"t": "start_duel"})
	await _until(func(): return hn.series.stage == Series.STAGE_GAME and hn.series.game_no == 2, 6.0)
	await _wait(1.0)
	# Game 2: the guest wins the series 2-0.
	hn.series.award_game(1, "shots")
	hn._broadcast()
	await _until(func(): return screen.overlays.post_game != null and is_instance_valid(screen.overlays.post_game), 20.0)
	var pg := screen.overlays.post_game
	_check("mp: the guest's series end opens the post-game screen", pg != null)
	if pg == null:
		var v := screen.view
		print("guest view: stage=%s mode=%s you=%s forfeit=%s history=%d hold=%s payout=%s" % [v.get("stage"), v.get("mode"),
			v.get("you"), v.get("forfeit_by"), (v.get("history", []) as Array).size(), screen.fx.game_end_hold, SeriesGems.payout(v)])
		return
	_check("mp: 2-0 pays 200", pg.gems == 200 and pg.won, "gems=%d won=%s" % [pg.gems, pg.won])
	await _wait(1.6)
	await _shot("20_mp_series_won_post_game")
	pg.claim()
	await _wait(1.6)
	await _shot("21_mp_claim_in_flight")
	var wr4: WeakRef = weakref(pg)
	pg = null
	await _until(func(): return wr4.get_ref() == null, 12.0)
	await _wait(0.8)
	await _shot("22_mp_series_result_after")
	_check("mp: the series result shows after the post-game screen", screen.overlays.overlay.visible)
	var ov := screen.overlays.overlay
	var kick := ov.find_child("ResultKicker", true, false) as Label
	var row := ov.find_child("ScoreRow", true, false) as SeriesScoreLine
	var back := ov.find_child("BackToMenu", true, false) as GiltButton
	_check("mp result: no second VICTORY and no sentence", ov.find_child("ResultTitle", true, false) == null
		and ov.find_child("ResultSub", true, false) == null)
	_check("mp result: the head is SERIES · BEST OF 3", kick != null and kick.text == "SERIES · BEST OF 3", kick.text if kick else "")
	_check("mp result: the score as numbers only", row != null and not row.left_pips.visible and not row.right_pips.visible)
	_check("mp result: the button says Main menu", back != null and back.text == "Main menu", back.text if back else "")
	_check("mp: the guest was paid 200 once", GemBank.total() == 1400, GemBank.total())
	screen.overlays.render()
	screen.overlays.overlay_sig = 0
	screen.overlays.render()
	await _wait(0.3)
	_check("mp: a re-render does not open it again", screen.overlays.post_game == null or not is_instance_valid(screen.overlays.post_game))
	var hv := hn.series.view_for(0)
	var hp := SeriesGems.payout(hv)
	_check("mp: the host would be paid two losses (80)", int(hp.get("gems", 0)) == 80 and not bool(hp.get("won", true)), hp)
