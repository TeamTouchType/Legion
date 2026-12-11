extends SceneTree
## Dev-only windowed evidence of the boot splashes (owner feedback 11 Dec 2026, group L), through the real Main scene:
## the Legion splash (shimmer crossing, then holding), the Team Touch Type splash mid key press (each key), its wordmark
## in, the reduced-motion press, and the menu fading in after them. The splash clock is stepped by hand (processing
## off), so every shot lands on its moment. Run NOT headless:
##   godot --path legion -s res://src/dev/splash_1211_shots.gd -- <absolute output dir>
## Prints CHECK lines and a summary; development save folder only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://splash_1211"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(120.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


## Steps splash `s`'s clock to page time `at` in 1/60 s steps (so every key press on the way fires).
func _to(s: SplashScreens, at: float) -> void:
	var p := s.page
	while s.t < at - 0.0001 and not s.done and s.page == p:
		s.advance(minf(1.0 / 60.0, at - s.t))


func _splash() -> SplashScreens:
	main._show_splashes()
	var s: SplashScreens = main._splash
	s.set_process(false)
	return s


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	_check("a scripted run boots straight to the menu", main.menu is MainMenu and main._splash == null)
	var s := _splash()
	_check("the splashes open on Legion", s.page == 0 and main.menu == null)
	_to(s, SplashScreens.SHIMMER_AT + SplashScreens.SHIMMER_DUR * 0.42)
	var img := await _shot("splash_legion_shimmer_2026_12_11b.png")
	_zoom(img, Rect2(330, 330, 940, 260), 1.6, "splash_legion_shimmer_zoom_2026_12_11b.png")
	_to(s, 2.6)
	await _shot("splash_legion_2026_12_11b.png")
	_to(s, SplashScreens.legion_length(false) + 0.01)
	_check("Legion gives way to Team Touch Type", s.page == 1)
	_to(s, SplashScreens.press_at(0) + SplashScreens.KEY_DOWN)
	await _shot("splash_ttt_press_key1_2026_12_11b.png")
	_to(s, SplashScreens.press_at(1) + SplashScreens.KEY_DOWN)
	img = await _shot("splash_ttt_press_key2_2026_12_11b.png")
	_zoom(img, Rect2(450, 330, 700, 260), 1.6, "splash_ttt_press_key2_zoom_2026_12_11b.png")
	_to(s, SplashScreens.press_at(2) + SplashScreens.KEY_DOWN)
	await _shot("splash_ttt_press_key3_2026_12_11b.png")
	_check("three presses in order", s.presses.map(func(p): return p[0]) == [0, 1, 2], s.presses)
	_to(s, SplashScreens.WORD_IN_AT + SplashScreens.WORD_IN * 0.5)
	await _shot("splash_ttt_wordmark_in_2026_12_11b.png")
	_to(s, 2.4)
	await _shot("splash_ttt_2026_12_11b.png")
	# Skip from here: the fade to black, then the menu fading in.
	s.skip()
	var guard := 0
	while not s.done and guard < 200:
		s.advance(1.0 / 60.0)
		guard += 1
	_check("skipping the last splash ends on the menu", main.menu is MainMenu and main._splash == null, main.menu)
	for i in 16:
		s.advance(1.0 / 60.0)
	await _shot("splash_menu_reveal_2026_12_11b.png")
	while is_instance_valid(s) and s.revealing:
		s.advance(1.0 / 60.0)
		await process_frame
	await _frames(20)
	await _shot("splash_menu_after_2026_12_11b.png")
	# Reduce motion: the second key's press shows as a dim, the keys stay put.
	UIStyle.reduce_motion = true
	s = _splash()
	s.skip()
	_to(s, SplashScreens.press_at(1) + SplashScreens.KEY_DOWN)
	var rest: Vector2 = (SplashScreens.KEY_BOXES[1].position - SplashScreens.LOGO_BOX.position) * SplashScreens.K
	_check("reduced motion: no key travel", s.caps[1].position.is_equal_approx(rest), [s.caps[1].position, rest])
	await _shot("splash_ttt_reduced_press_2026_12_11b.png")
	UIStyle.reduce_motion = false
	var bad := checks.filter(func(c): return not c[1]).size()
	print("SPLASH 1211 DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
