extends SceneTree
## Dev-only evidence for the card finishes and borders (P2, owner 10 Dec 2026; design finishes-borders). Renders the
## design's sheet with real CardWidgets in offscreen SubViewports (any size, independent of the window) and saves:
##   card_finishes_gallery   - Common, Foil, Gilded, Holographic, Alt Art Rare / Super / Ultra (design row 1)
##   card_borders_gallery    - Standard, Bronze, Silver, Gold, then the ten Elemental wreaths
##   card_holo_swirl_t0/t1/t2 - one Holographic card at three moments (the swirl moving)
##   card_gilded_sweep_1..3  - one Gilded card as the shine sweeps across
##   card_cosmetics_small    - the same looks at hand / grid / board / thumbnail sizes
##   card_cosmetics_still    - the finishes under reduce motion (frozen pose)
##   (--only=stress: frame time of 160 hand-size cards in a 2400 x 1600 offscreen view, plain vs every card
##   Holographic with an Elemental border; printed, no image)
## Run NOT headless (shaders need a GPU):
##   godot --path legion -s res://src/dev/card_cosmetics_gallery_shots.gd -- <absolute output dir> [--only=<name>]

const BG := Color("0f0c0a")
const INK := Color("efe5d2")
const SUB := Color("a89a82")
const DATE_TAG := "_2026_12_11"

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://card_cosmetics"
	for a in args:
		if String(a).begins_with("--only="):
			only = String(a).split("=")[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(800, 500))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	create_timer(120.0).timeout.connect(func(): quit())
	_go.call_deferred()


func _want(name: String) -> bool:
	return only == "" or name.begins_with(only)


func _go() -> void:
	CardDB.ensure_loaded()
	if _want("card_finishes_gallery"):
		await _finishes()
	if _want("card_borders_gallery"):
		await _borders()
	if _want("card_holo_swirl"):
		await _holo_frames()
	if _want("card_gilded_sweep"):
		await _gilded_frames()
	if _want("card_cosmetics_small"):
		await _small()
	if _want("card_cosmetics_still"):
		await _still()
	if only == "stress":
		await _stress()
	CardCosmetics.set_fixed_time(-1.0)
	UIStyle.reduce_motion = false
	print("gallery done")
	quit()


# ---------------------------------------------------------------- helpers

func _view(id: int, keys: Dictionary = {}) -> Dictionary:
	var v: Dictionary = CardDB.get_def(id).duplicate(true)
	v["statuses"] = {}
	v.merge(keys, true)
	return v


func _stage(size: Vector2i) -> Array:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(size)
	vp.add_child(bg)
	var layer := Control.new()
	layer.size = Vector2(size)
	vp.add_child(layer)
	return [vp, layer]


func _card(parent: Control, v: Dictionary, rect: Rect2, kind: String = "big") -> CardWidget:
	var w := CardWidget.new()
	w.auto_hover = false
	w.setup(v, kind)
	parent.add_child(w)
	w.custom_minimum_size = rect.size
	w.size = rect.size
	w.position = rect.position
	return w


func _label(parent: Control, text: String, centre_x: float, y: float, px: int, col: Color, heading: bool = true) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Gilt.heading_font(2.0) if heading else Gilt.body_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(320, px * 1.5)
	l.position = Vector2(centre_x - 160, y)
	parent.add_child(l)


func _title(parent: Control, text: String, sub: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Gilt.heading_font(4.0))
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", INK)
	l.position = Vector2(48, 30)
	parent.add_child(l)
	var s := Label.new()
	s.text = sub
	s.add_theme_font_override("font", Gilt.label_font(5.0))
	s.add_theme_font_size_override("font_size", 13)
	s.add_theme_color_override("font_color", Gilt.GOLD)
	s.position = Vector2(50, 16)
	parent.add_child(s)


func _save(vp: SubViewport, name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(out_dir.path_join(name + DATE_TAG + ".png"))
	print("saved ", name)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


# ---------------------------------------------------------------- sheets

func _finishes() -> void:
	var st := _stage(Vector2i(2040, 650))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	_title(lay, "Finishes", "CARD COSMETICS")
	var rows := [
		[72, {}, "Common", "50%"], [72, {"finish": "foil"}, "Foil", "30%"], [72, {"finish": "gilded"}, "Gilded", "15%"],
		[72, {"finish": "holo"}, "Holographic", "5%"],
		[189, {"finish": "common", "alt_art": true, "alt_rarity": "rare"}, "Alt Art · Rare", "Alt"],
		[189, {"finish": "gilded", "alt_art": true, "alt_rarity": "super"}, "Alt Art · Super", "Alt"],
		[189, {"finish": "holo", "alt_art": true, "alt_rarity": "ultra"}, "Alt Art · Ultra", "Alt"]]
	var cw := 252.0
	var gap := braces_gap(rows.size(), cw, 2040.0, 48.0)
	for i in rows.size():
		var r: Array = rows[i]
		var x := 48.0 + float(i) * (cw + gap)
		_card(lay, _view(int(r[0]), r[1]), Rect2(x, 110, cw, cw * 1.5))
		_label(lay, String(r[3]), x + cw / 2.0, 110 + cw * 1.5 + 22, 13, SUB, false)
		_label(lay, String(r[2]), x + cw / 2.0, 110 + cw * 1.5 + 44, 20, INK)
	CardCosmetics.set_fixed_time(1.05)
	await _wait(0.6)
	await _save(vp, "card_finishes_gallery")
	vp.queue_free()
	CardCosmetics.set_fixed_time(-1.0)


func braces_gap(n: int, w: float, total: float, margin: float) -> float:
	return (total - margin * 2.0 - float(n) * w) / float(n - 1)


func _borders() -> void:
	var st := _stage(Vector2i(2040, 1820))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	_title(lay, "Borders", "CARD COSMETICS")
	var metals := [["", "Standard", "Default"], ["bronze", "Bronze", "Tier 1"], ["silver", "Silver", "Tier 3"], ["gold", "Gold", "Tier 4"]]
	var cw := 240.0
	for i in metals.size():
		var x := 80.0 + float(i) * (cw + 70.0)
		var keys := {} if metals[i][0] == "" else {"border": metals[i][0]}
		_card(lay, _view(72, keys), Rect2(x, 120, cw, cw * 1.5))
		_label(lay, String(metals[i][2]), x + cw / 2.0, 120 + cw * 1.5 + 24, 13, SUB, false)
		_label(lay, String(metals[i][1]), x + cw / 2.0, 120 + cw * 1.5 + 46, 20, INK)
	# Elementals: the design's cards per Type, then Spell / Trap / Power.
	var els := [[197, "Water"], [203, "Fire"], [8, "Earth"], [75, "Lightning"], [23, "Light"], [22, "Dark"], [97, "Physical"],
		[81, "Spell"], [50, "Trap"], [90, "Power"]]
	var ew := 220.0
	for i in els.size():
		var row := i / 5
		var col := i % 5
		var x := 150.0 + float(col) * (ew + 168.0)
		var y := 700.0 + float(row) * 560.0
		_card(lay, _view(int(els[i][0]), {"border": "elemental"}), Rect2(x, y, ew, ew * 1.5))
		_label(lay, "Tier 6", x + ew / 2.0, y + ew * 1.5 + 54, 13, SUB, false)
		_label(lay, String(els[i][1]), x + ew / 2.0, y + ew * 1.5 + 76, 20, INK)
	CardCosmetics.set_fixed_time(1.3)
	await _wait(0.8)
	await _save(vp, "card_borders_gallery")
	vp.queue_free()
	CardCosmetics.set_fixed_time(-1.0)


func _holo_frames() -> void:
	var st := _stage(Vector2i(420, 600))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	_card(lay, _view(72, {"finish": "holo"}), Rect2(30, 30, 360, 540))
	for i in 3:
		CardCosmetics.set_fixed_time(4.0 + float(i) * 2.5)
		await _wait(0.3)
		await _save(vp, "card_holo_swirl_t%d" % i)
	vp.queue_free()
	CardCosmetics.set_fixed_time(-1.0)


func _gilded_frames() -> void:
	var st := _stage(Vector2i(420, 600))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	_card(lay, _view(72, {"finish": "gilded"}), Rect2(30, 30, 360, 540))
	for i in 3:
		CardCosmetics.set_fixed_time(0.55 + float(i) * 0.4)
		await _wait(0.3)
		await _save(vp, "card_gilded_sweep_%d" % (i + 1))
	vp.queue_free()
	CardCosmetics.set_fixed_time(-1.0)


func _small() -> void:
	# The same six looks at the sizes the game draws them: the hand card, the grid card (collection, deck builder),
	# the field token (compact face) and a thumbnail (held still, no glints).
	var looks := [{"finish": "foil"}, {"finish": "gilded", "border": "gold"}, {"finish": "holo"}, {"border": "silver"},
		{"border": "elemental"}, {"finish": "holo", "border": "elemental"}]
	var ids := [72, 72, 189, 23, 203, 197]
	var rows := [["hand", Vector2(152.8, 229.2)], ["mini", Vector2(110, 165)], ["board", Vector2(94.7, 142.05)], ["mini", Vector2(56, 84)]]
	var st := _stage(Vector2i(1400, 880))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	var y := 50.0
	for ri in rows.size():
		var sz: Vector2 = rows[ri][1]
		for i in looks.size():
			var x := 90.0 + float(i) * 210.0 + (152.8 - sz.x) / 2.0
			_card(lay, _view(ids[i], looks[i]), Rect2(Vector2(x, y), sz), String(rows[ri][0]))
		y += sz.y + 48.0
	CardCosmetics.set_fixed_time(1.05)
	await _wait(0.6)
	await _save(vp, "card_cosmetics_small")
	vp.queue_free()
	CardCosmetics.set_fixed_time(-1.0)


func _still() -> void:
	UIStyle.reduce_motion = true
	var st := _stage(Vector2i(1100, 480))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	var looks := [{"finish": "foil"}, {"finish": "gilded"}, {"finish": "holo"}, {"border": "gold"}, {"border": "elemental"}]
	for i in looks.size():
		_card(lay, _view(72 if i < 4 else 203, looks[i]), Rect2(50 + i * 210, 60, 170, 255))
	await _wait(0.5)
	await _save(vp, "card_cosmetics_still")
	vp.queue_free()
	UIStyle.reduce_motion = false


func _stress() -> void:
	Engine.max_fps = 0
	for cfg in [{}, {"finish": "holo", "border": "elemental"}, {"finish": "gilded", "border": "gold"}]:
		var st := _stage(Vector2i(2400, 1600))
		var vp: SubViewport = st[0]
		var lay: Control = st[1]
		var ids := [72, 189, 23, 203, 197, 22, 75, 8]
		for i in 160:
			_card(lay, _view(ids[i % ids.size()], cfg), Rect2(40 + (i % 16) * 146, 40 + (i / 16) * 150, 140, 210), "hand")
		await _wait(0.8)
		var t0 := Time.get_ticks_usec()
		for f in 300:
			await process_frame
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 300.0
		print("STRESS %s: %.2f ms/frame, %d draw calls" % [JSON.stringify(cfg), ms,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		vp.queue_free()
		await _wait(0.3)
	Engine.max_fps = 60
