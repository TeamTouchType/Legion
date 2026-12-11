extends SceneTree
## Dev-only windowed evidence of the Treasure Spin and its result screens (owner, 10 Dec 2026, evening;
## design/card-collection.md, group P4): over the Customise Card screen, a spin mid-run (fast), slowing and landed, then
## the result of each outcome (Common, Foil, Gilded, Holographic, and an alt art copy). 11 Dec 2026 (#3): the wind-up
## (mid pull-back), the longer slow-down, the result's buttons (DONE left, SPIN AGAIN right with its price under it).
## Files end in SUFFIX. Run NOT headless:
##   godot --path legion -s res://src/dev/card_spin_shots.gd -- <absolute output dir> [only]
## Uses the test save files (DeckStore's test switch); prints CHECK lines and a summary.

const UNIT := 72        # Wukong, Monk of Agility
const EXTRA := 56       # Razeon Storm (Fusion: may roll alt art)
const SUFFIX := "_2026_12_11b"

var out_dir := ""
var only := ""
var host: Control
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://card_spin_shots"
	only = String(args[1]) if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(240.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


## A seed whose spin of card `id` rolls `finish` (and alt art when `alt`).
func _seed_for(id: int, finish: String, alt: bool) -> int:
	for s in 20000:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var r := CardCollection.roll(id, rng)
		if r["finish"] == finish and (r["art"] == "alt") == alt:
			return s
	return 0


func _rng(s: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	return rng


func run() -> void:
	CardDB.ensure_loaded()
	GemBank.set_total(99999)
	# A fresh (test) collection, so a first copy of each variant shows its NEW tab.
	if CardCollection.PATH == CardCollection.TEST_PATH and FileAccess.file_exists(CardCollection.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CardCollection.PATH))
	CardCollection.reset_cache()
	host = Control.new()
	host.name = "Host"
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	await _frames(4)
	var cust := CustomiseCardScreen.open(host, UNIT)
	await _wait(1.6)
	for f in ["common", "foil", "gilded", "holo"]:
		if only == "" or only == f:
			await _result(UNIT, f, false, "card_result_%s%s.png" % [f, SUFFIX])
	if only == "" or only == "spin":
		await _spin_shots()
	if only == "" or only == "alt":
		cust.queue_free()
		await _frames(2)
		cust = CustomiseCardScreen.open(host, EXTRA)
		await _wait(1.6)
		await _result(EXTRA, "holo", true, "card_result_alt%s.png" % SUFFIX)
		await _result(EXTRA, "common", true, "card_result_alt_rare%s.png" % SUFFIX)
	if only == "" or only == "poor":
		await _poor()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("CARD SPIN SHOTS DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


func _spin_shots() -> void:
	var s := CardSpinScreen.open(host, UNIT, _rng(_seed_for(UNIT, "holo", false)))
	_check("the spin opens in the wind-up", s != null and s.phase == CardSpinScreen.Phase.WINDUP)
	await _until(func(): return s._wind_t >= 0.62, 2.0)
	await _shot("card_spin_windup%s.png" % SUFFIX)
	_check("the wind-up draws the strip back", s._x < CardSpinScreen.START_INDEX * CardSpinScreen.PITCH - 40.0, s._x)
	_check("the wind-up cue has started", s._wind_cue)
	await _until(func(): return s.phase == CardSpinScreen.Phase.SPIN, 2.0)
	await _wait(0.45)
	await _shot("card_spin_fast%s.png" % SUFFIX)
	await _until(func(): return s._t >= 4.6, 6.0)
	await _shot("card_spin_slowing%s.png" % SUFFIX)
	await _until(func(): return s.phase == CardSpinScreen.Phase.LANDED, 5.0)
	await _wait(0.12)
	await _shot("card_spin_landed%s.png" % SUFFIX)
	_check("lands on the decided finish", s.strip[s.land] == "holo" and s.copy["finish"] == "holo", s.strip[s.land])
	_check("one tick per card crossing the pointer", s.ticks == s.land - CardSpinScreen.START_INDEX, "%d ticks, %d cards" % [s.ticks, s.land - CardSpinScreen.START_INDEX])
	await _until(func(): return s.phase == CardSpinScreen.Phase.RESULT, 3.0)
	await _wait(2.6)
	await _shot("card_spin_result_buttons%s.png" % SUFFIX)
	var done := s.done_button.get_global_rect()
	var again := s.spin_again.get_global_rect()
	_check("DONE / CLAIM left of SPIN AGAIN", done.end.x <= again.position.x, [done, again])
	_check("the price hangs under SPIN AGAIN", s.spin_price.get_global_rect().position.y >= again.end.y)
	# Skip from the wind-up: straight to the result.
	s._on_spin_again()
	await _until(func(): return s.phase == CardSpinScreen.Phase.WINDUP, 2.0)
	await _wait(0.2)
	s.skip()
	_check("SKIP from the wind-up shows the result", s.phase == CardSpinScreen.Phase.RESULT)
	await _wait(1.0)
	s.close()
	await _wait(0.5)


func _result(id: int, finish: String, alt: bool, file: String) -> void:
	var s := CardSpinScreen.open(host, id, _rng(_seed_for(id, finish, alt)))
	_check("spin %s%s opens" % [finish, " alt" if alt else ""], s != null)
	if s == null:
		return
	await _wait(0.6)
	s.skip()
	await _wait(3.4 if alt else 2.4)
	await _shot(file)
	_check("%s result shows %s" % [file, s.title.text], s.title.text == ("ALT ART" if alt else String(CardSpinFx.LABELS[finish]).to_upper()))
	s.close()
	await _wait(0.5)


## Not enough gems for another spin: SPIN AGAIN is disabled with its reason.
func _poor() -> void:
	GemBank.set_total(int(CardCollection.prices()["spin"]))
	var s := CardSpinScreen.open(host, UNIT, _rng(_seed_for(UNIT, "foil", false)))
	await _wait(0.4)
	s.skip()
	await _wait(2.2)
	_check("SPIN AGAIN disabled without the gems", s.spin_again.disabled and s.spin_again.tooltip_text != "")
	await _shot("card_spin_result_no_gems%s.png" % SUFFIX)
	s.close()
	await _wait(0.4)
	GemBank.set_total(99999)


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.02)
		t += 0.02
	return cond.call()
