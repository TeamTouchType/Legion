extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 9 Dec 2026 (batch 4) on the in-game Settings and Appendix
## modals: centred in the window (not over the board left of the sidebar), a top-right round close button like every
## regular modal, no Close button at the bottom of Settings. Through the real Main scene, once per window size (all
## sizes in one launch, the window resized between passes): Settings and the Appendix opened in a bot duel, then the
## menu and Settings opened from the draft page's cog; each plate is closed with a real click on its close button.
## Run NOT headless:
##   godot --path legion -s res://src/dev/ingame_modals_1209_shots.gd -- <absolute output dir> [label] [WxH ...] --modal-shots
## (an argument with "shots" in it keeps Main from applying the saved display mode over the window size). Without
## sizes it runs SIZES. Prints CHECK lines (the plate's centre against the window's) and quits with the failures.

## Window sizes checked by default: the design size, 16:10 small and large, 16:9 and two ultrawides.
const SIZES := [Vector2i(1600, 1000), Vector2i(1920, 1080), Vector2i(1280, 800), Vector2i(2560, 1440),
	Vector2i(2560, 1080), Vector2i(3440, 1440)]
## Seconds a pass may take before the run gives up.
const PASS_SECS := 90.0
## The player's settings files, restored byte for byte when the run ends (nothing the run touches is kept).
const KEEP := ["user://audio_settings.cfg", "user://music_settings.cfg", "user://ui_settings.cfg"]

var out_dir := ""
var label := "after"
var sizes: Array = []
var sz := Vector2i(1600, 1000)
var main: Node
var fails := 0
var _kept := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://ingame_modals_1209"
	for a in args.slice(1):
		var s := String(a)
		if s.begins_with("--"):
			continue
		if s.contains("x") and s.split("x").size() == 2 and s.split("x")[0].is_valid_int():
			var p := s.split("x")
			sizes.append(Vector2i(int(p[0]), int(p[1])))
		else:
			label = s
	if sizes.is_empty():
		sizes = SIZES.duplicate()
	DirAccess.make_dir_recursive_absolute(out_dir)
	for f in KEEP:
		_kept[f] = FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else null
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(PASS_SECS * sizes.size() + 30.0).timeout.connect(func(): print("CHECK FAIL watchdog"); _done(99))
	run.call_deferred()


## Frames and waits keep the full frame rate: the run is launched unfocused, and Main caps a background window.
func _frames(n: int) -> void:
	for i in n:
		Engine.max_fps = 60
		await process_frame


func _wait(sec: float) -> void:
	Engine.max_fps = 60
	await create_timer(sec).timeout


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var name := "%s_%s_%dx%d.png" % [label, file, sz.x, sz.y]
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name))
	print("SHOT ", name, " ", img.get_size())


func _check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		fails += 1
	print("CHECK %s  [%dx%d] %s  %s" % ["PASS" if ok else "FAIL", sz.x, sz.y, what, str(detail)])


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return cond.call()


## Checks that plate `p` is centred in the window (within 1 px each way) and fully on screen.
func _centred(what: String, p: Control) -> void:
	var vr := root.get_visible_rect()
	var r := p.get_global_rect()
	var d := r.get_center() - vr.get_center()
	_check("%s centred in the window" % what, absf(d.x) <= 1.0 and absf(d.y) <= 1.0,
		"plate %s, window %s, off-centre %s" % [r, vr.size, d])
	_check("%s inside the window" % what, vr.encloses(r), "plate %s, window %s" % [r, vr.size])


## Checks plate `p` has a round close button at its top right and no other Close button.
func _close_top_right(what: String, p: Control) -> void:
	var btns := p.find_children("*", "BaseButton", true, false).filter(func(b): return (b as Control).is_visible_in_tree())
	var close: Control = null
	for b in btns:
		if b is GiltRoundButton:
			close = b
	_check("%s has a round close button" % what, close != null, btns.map(func(b): return (b as Node).name))
	if close != null:
		var r := p.get_global_rect()
		var c := close.get_global_rect()
		_check("%s close button at the top right" % what, c.end.x > r.end.x - 80.0 and c.position.y < r.position.y + 80.0,
			"plate %s, close %s" % [r, c])
	var bottom := btns.filter(func(b): return b != close and (b as Node).name == "Close")
	_check("%s has no other Close button" % what, bottom.is_empty(), bottom.map(func(b): return (b as Node).get_path()))
	# Design review round 2 (N1): title-only head, no kicker; (m10) Settings has the centred Defaults footer.
	_check("%s head has no kicker" % what, p.find_child("Eyebrow", true, false) == null)
	if what.ends_with("settings"):
		var d := p.find_child("Defaults", true, false) as Control
		_check("%s has Defaults centred at the bottom" % what, d != null and d.is_visible_in_tree()
			and absf(d.get_global_rect().get_center().x - p.get_global_rect().get_center().x) <= 1.0,
			d.get_global_rect() if d != null else "-")


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	for s in sizes:
		sz = s
		await _pass()
	print("INGAME MODALS DONE sizes=%d fails=%d" % [sizes.size(), fails])
	_done(fails)


## Puts the player's settings files back as they were before the run, then quits with `code`.
func _done(code: int) -> void:
	for f in _kept:
		if _kept[f] == null:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		else:
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_buffer(_kept[f])
			fa.close()
	quit(code)


## One window size: the duel's Settings and Appendix, then the draft's menu and Settings.
func _pass() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(sz)
	await _wait(0.5)
	print("WINDOW ", DisplayServer.window_get_size(), " VIEWPORT ", root.get_visible_rect().size)
	_check("the window took the size", DisplayServer.window_get_size() == sz, DisplayServer.window_get_size())
	# ---- a bot duel (a new host: the previous pass's draft host is also at the deck stage)
	var prev: int = main.local_host.get_instance_id() if is_instance_valid(main.local_host) else 0
	main._go(func(): main._start_bot({"seed": 77, "best_of": 1, "deck_mode": "starter"}))
	await _until(func(): return is_instance_valid(main.local_host) and main.local_host.get_instance_id() != prev and main.local_host.series.stage == Series.STAGE_DECKS, 8.0)
	main.local_host.handle(0, {"t": "pick_starter", "index": 0})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(4.5)   # past the coin flip
	var gs: GameScreen = main.screen
	_check("the duel is being played", main.local_host.series.stage == Series.STAGE_GAME and not gs.overlays.overlay.visible)
	var bare := await _frame_image()
	gs.menu.toggle()
	await _wait(0.5)
	gs.menu.item("settings").pressed.emit()
	await _wait(0.8)
	await _shot("01_game_settings")
	_scrim_probe(gs, bare, await _frame_image(), gs.menu.settings_veil.color, "settings")
	_centred("game settings", gs.menu.settings_popup)
	_close_top_right("game settings", gs.menu.settings_popup)
	await _close_by_button(gs.menu.settings_popup)
	_check("game settings: the close button closes it", not gs.menu.settings_popup.visible)
	gs.appendix.open_box()
	await _wait(0.8)
	await _shot("02_game_appendix")
	_scrim_probe(gs, bare, await _frame_image(), gs.appendix.veil.color, "appendix")
	_centred("game appendix", gs.appendix.panel)
	_close_top_right("game appendix", gs.appendix.panel)
	await _close_by_button(gs.appendix.panel)
	_check("game appendix: the close button closes it", not gs.appendix.is_open())
	# ---- a series draft (the deck page with its own top bar and cog)
	var old := gs.get_instance_id()
	var duel_host: int = main.local_host.get_instance_id()
	main._go(func(): main._start_bot({"seed": 33, "best_of": 3, "deck_mode": "draft"}))
	await _until(func(): return is_instance_valid(main.screen) and main.screen.get_instance_id() != old and is_instance_valid(main.local_host) and main.local_host.get_instance_id() != duel_host and main.local_host.series.stage == Series.STAGE_DECKS, 8.0)
	await _wait(2.0)
	gs = main.screen
	_check("the draft page is shown", gs.overlays.page_title("decks") == "Draft" and gs.overlays.overlay.visible)
	gs.overlays.open_menu()
	await _wait(0.5)
	await _shot("03_draft_menu")
	gs.menu.item("settings").pressed.emit()
	await _wait(0.8)
	await _shot("04_draft_settings")
	_centred("draft settings", gs.menu.settings_popup)
	_close_top_right("draft settings", gs.menu.settings_popup)
	await _close_by_button(gs.menu.settings_popup)
	_check("draft settings: the close button closes it", not gs.menu.settings_popup.visible)
	# The draft page's book (beside its cog) opens the appendix, with a real click.
	var book := gs.overlays.overlay.tools.find_child("AppendixTool", false, false) as Control
	_check("draft page: the appendix book is on the top bar", book != null and book.is_visible_in_tree())
	if book != null:
		await _click_at(book)
		await _wait(0.8)
		await _shot("05_draft_appendix")
		_check("draft page: the book opens the appendix", gs.appendix.is_open())
		_centred("draft appendix", gs.appendix.panel)
		_close_top_right("draft appendix", gs.appendix.panel)
		await _close_by_button(gs.appendix.panel)
		_check("draft appendix: the close button closes it", not gs.appendix.is_open())


## A copy of the frame now (window pixels).
func _frame_image() -> Image:
	await _frames(2)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Design review M15: how the scrim dimmed the HUD parts behind it. For each region, the frame without the modal
## (`bare`) blended with the scrim colour `veil` (bare * (1 - a) + veil * a) is what the modal's frame (`dim`) should
## show if the scrim covers it like everything else; prints the mean difference (0-255) and checks it is small.
func _scrim_probe(gs: GameScreen, bare: Image, dim: Image, veil: Color, what: String) -> void:
	var regions := {}
	for i in gs.board.plates.size():
		var pl: PlayerPlate = gs.board.plates[i]
		regions["plate %d (%s)" % [i, gs.pv(i)["name"]]] = pl.get_global_rect()
		regions["AP gems %d" % i] = pl.ap_gems.get_global_rect()
	var dc: DuelControls = gs.board.controls
	if dc != null:
		regions["Trap prompts row"] = dc.prompts_btn.get_global_rect()
		regions["Sacrifice row"] = dc.sacrifice_btn.get_global_rect()
	var xf := root.get_final_transform()
	for k in regions:
		var r: Rect2 = regions[k]
		var a := Rect2i(xf * r.position, xf.basis_xform(r.size)).intersection(Rect2i(Vector2i.ZERO, dim.get_size()))
		var err := 0.0
		var lum0 := 0.0
		var lum1 := 0.0
		var n := 0
		for y in range(a.position.y, a.end.y, 2):
			for x in range(a.position.x, a.end.x, 2):
				var c0 := bare.get_pixel(x, y)
				var c1 := dim.get_pixel(x, y)
				var want := c0.lerp(Color(veil.r, veil.g, veil.b), veil.a)
				err += ((c1.r - want.r) + (c1.g - want.g) + (c1.b - want.b)) / 3.0
				lum0 += c0.get_luminance()
				lum1 += c1.get_luminance()
				n += 1
		if n == 0:
			continue
		err = err / n * 255.0
		print("SCRIM %s %s: bare lum %.3f, under scrim %.3f, ratio %.2f, off the scrim's blend by %+.1f/255" % [
			what, k, lum0 / n, lum1 / n, lum1 / maxf(0.0001, lum0), err])
		_check("%s scrim dims %s like the rest" % [what, k], absf(err) <= 6.0, "%+.1f/255" % err)


## A real click (motion, press, release) on button `b`'s centre; never blind: when the pointer is not over `b` (the
## run is unfocused and the real pointer may be over the window), it fails a check and presses `b` through its signal.
func _click_at(b: Control) -> void:
	var at := root.get_final_transform() * b.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv)
	await _frames(2)
	var hov := root.gui_get_hovered_control()
	_check("the pointer is over %s" % b.name, hov == b, hov.get_path() if hov != null else "-")
	if hov != b:
		(b as BaseButton).pressed.emit()
		return
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		root.push_input(ev)
		await _frames(2)


## Clicks the plate's round close button (motion, press, release at its centre) and waits for the closing motion.
func _close_by_button(p: Control) -> void:
	var close: Control = null
	for b in p.find_children("*", "BaseButton", true, false):
		if b is GiltRoundButton and (b as Control).is_visible_in_tree():
			close = b
	if close == null:
		return
	# push_input takes window pixels: the canvas point through the window's stretch transform.
	var at := root.get_final_transform() * close.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv)
	await _frames(2)
	var hov := root.gui_get_hovered_control()
	_check("the pointer is over the close button", hov == close, hov.get_path() if hov != null else "-")
	if hov != close:
		# Never click blind (a stray click can change a setting): close it through the button instead.
		(close as BaseButton).pressed.emit()
		await _wait(0.6)
		return
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		root.push_input(ev)
		await _frames(2)
	await _wait(0.6)
