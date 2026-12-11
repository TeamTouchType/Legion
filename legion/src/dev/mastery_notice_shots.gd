extends SceneTree
## Dev-only windowed evidence of the card-mastery notice (owner, 10 Dec 2026, evening; design/card-collection.md): two
## cards reached new tiers during "the game", the post-game gem screen opens and the first notice slides in at the top
## right (Silver border), then the queued second (the Summon animation placeholder, "coming soon"). Run NOT headless:
##   godot --path legion -s res://src/dev/mastery_notice_shots.gd -- <absolute output dir>
## Own collection and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_mastery_notice_profile.cfg"
const COLLECTION := "user://dev_mastery_notice_collection.json"
const OWLBEAR := 189
const ZADUS := 203

var out_dir := ""
var checks := []
var _win_no := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://mastery_notice"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	PlayerProfile.path_override = PROFILE
	_wipe()
	create_timer(120.0).timeout.connect(func(): quit())
	run.call_deferred()


func _wipe() -> void:
	for p in [PROFILE, COLLECTION]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CardCollection.PATH = COLLECTION
	CardCollection.reset_cache()
	MasteryWatch.reset()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	for i in 2:
		await process_frame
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


func _reach(id: int, t: int) -> void:
	var d: Dictionary = CardCollection.tiers()[t - 1]
	if CardCollection.owned_count(id) == 0:
		CardCollection.grant(id)   # owner, 11 Dec 2026: only owned cards gain mastery
	var m := CardCollection.mastery(id)
	CardCollection.record_plays({id: maxi(0, int(d["plays"]) - int(m["plays"]))})
	for i in maxi(0, int(d["wins"]) - int(m["wins"])):
		_win_no += 1
		CardCollection.record_win([id], "dev_mn_%d" % _win_no)


func run() -> void:
	GemBank.set_total(4200)
	_reach(OWLBEAR, 2)
	MasteryNotice.auto_show = true   # scripted runs count as automated (off by default)
	MasteryWatch.prime()   # as the app starts
	# "The game": Owlbear reaches tier 3 (Silver border), Zadus tier 5 (the Summon animation placeholder).
	_reach(OWLBEAR, 3)
	_reach(ZADUS, 5)
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var pg := PostGameScreen.open(host, {"won": true, "gems": 100, "kicker": "GAME 3 · BEST OF 3", "left": "You",
		"score": "2 — 1", "right": "The Ashen Court"})
	await _wait(1.0 + 0.3)
	var layer := MasteryNotice.active()
	_check("notice layer up with two queued", layer != null and layer.shown.size() + layer.queue.size() == 2)
	var img := await _shot("mastery_tier_notice_mid_2026_12_11.png")
	await _wait(0.6)
	img = await _shot("mastery_tier_notice_2026_12_11.png")
	_zoom(img, Rect2(1100, 70, 480, 150), 2.0, "mastery_tier_notice_zoom_2026_12_11.png")
	layer.advance()
	await _wait(1.1)
	_check("second notice showing", layer.shown.size() == 2 and int(layer.showing["id"]) == ZADUS)
	img = await _shot("mastery_tier_notice_queued_2026_12_11.png")
	_zoom(img, Rect2(1100, 70, 480, 150), 2.0, "mastery_tier_notice_queued_zoom_2026_12_11.png")
	_check("announced once", MasteryWatch.take().is_empty())
	pg.queue_free()
	_wipe()
	PlayerProfile.path_override = ""
	var bad := checks.filter(func(x): return not x[1]).size()
	print("MASTERY NOTICE SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()
