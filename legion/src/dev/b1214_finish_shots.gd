extends SceneTree
## Dev-only evidence for owner feedback 14 Dec 2026, #5 ("gilded and foil effects should be a bit more obvious"):
## Common, Foil, Gilded and Holographic before (the 0.8.23 finish shader, read from a copy given on the command line)
## and after (the shipped shader), side by side, at the big, hand and board sizes, plus Foil and Gilded through their
## motion and under reduce motion. Real CardWidgets in offscreen SubViewports.
## Run NOT headless (shaders need a GPU):
##   godot --path legion -s res://src/dev/b1214_finish_shots.gd -- <absolute output dir> <absolute old shader path>

const BG := Color("0f0c0a")
const INK := Color("efe5d2")
const SUB := Color("a89a82")
const TAG := "_2026_12_14"
const LOOKS := [[{}, "Common"], [{"finish": "foil"}, "Foil"], [{"finish": "gilded"}, "Gilded"], [{"finish": "holo"}, "Holographic"]]

var out_dir := ""
var old_shader: Shader
var _befores: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = String(args[0]) if args.size() > 0 else "user://b1214_finishes"
	if args.size() > 1 and FileAccess.file_exists(String(args[1])):
		old_shader = Shader.new()
		old_shader.code = FileAccess.get_file_as_string(String(args[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(800, 500))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	create_timer(120.0).timeout.connect(func(): quit())
	_go.call_deferred()


func _go() -> void:
	CardDB.ensure_loaded()
	await _sheet("finishes_before_after_big", 72, [["big", Vector2(240, 360)]])
	await _sheet("finishes_before_after_hand", 72, [["hand", Vector2(152.8, 229.2)], ["board", Vector2(94.7, 142.05)]])
	await _sheet("finishes_before_after_hand_dark_art", 22, [["hand", Vector2(152.8, 229.2)], ["board", Vector2(94.7, 142.05)]])
	await _motion()
	await _still()
	CardCosmetics.set_fixed_time(-1.0)
	UIStyle.reduce_motion = false
	print("b1214 finish shots done")
	quit()


func _view(id: int, keys: Dictionary) -> Dictionary:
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


func _card(parent: Control, v: Dictionary, rect: Rect2, kind: String, before: bool) -> CardWidget:
	var w := CardWidget.new()
	w.auto_hover = false
	w.setup(v, kind)
	parent.add_child(w)
	w.custom_minimum_size = rect.size
	w.size = rect.size
	w.position = rect.position
	if before:
		_befores.append(w)
	return w


## Swaps a card's finish material onto the 0.8.23 shader (the art fit and per-card uniforms stay).
func _use_old(w: CardWidget) -> void:
	var cl := w.cosmetic_layers()
	if old_shader != null and cl != null and cl.finish_mat != null:
		cl.finish_mat.shader = old_shader


func _label(parent: Control, text: String, centre_x: float, y: float, px: int, col: Color, heading: bool = true) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Gilt.heading_font(2.0) if heading else Gilt.label_font(4.0))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(260, px * 1.5)
	l.position = Vector2(centre_x - 130, y)
	parent.add_child(l)


func _save(vp: SubViewport, name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out_dir.path_join(name + TAG + ".png"))
	print("saved ", name)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


## Two blocks, Before over After; in each, the four looks in columns at every size of `sizes` ([kind, size]).
func _sheet(name: String, id: int, sizes: Array) -> void:
	var col_w := 0.0
	var block_h := 0.0
	for s in sizes:
		col_w += (s[1] as Vector2).x + 24.0
		block_h = maxf(block_h, (s[1] as Vector2).y)
	col_w = maxf(col_w + 36.0, 230.0)
	var w := int(150.0 + col_w * 4.0 + 20.0)
	var h := int(60.0 + 2.0 * (block_h + 70.0) + 20.0)
	var st := _stage(Vector2i(w, h))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	for ci in LOOKS.size():
		_label(lay, String(LOOKS[ci][1]), 150.0 + col_w * (float(ci) + 0.5), 14.0, 20, INK)
	for bi in 2:
		var before := bi == 0
		var y := 60.0 + float(bi) * (block_h + 70.0)
		_label(lay, "BEFORE" if before else "AFTER", 70.0, y + block_h / 2.0 - 10.0, 13, Gilt.GOLD if not before else SUB, false)
		for ci in LOOKS.size():
			var x := 150.0 + col_w * float(ci) + 18.0
			for s in sizes:
				var sz: Vector2 = s[1]
				_card(lay, _view(id, LOOKS[ci][0]), Rect2(Vector2(x, y + (block_h - sz.y)), sz), String(s[0]), before)
				x += sz.x + 24.0
	await _wait(0.3)
	for b in _befores:
		_use_old(b)
	_befores.clear()
	CardCosmetics.set_fixed_time(1.05)
	await _wait(0.7)
	await _save(vp, name)
	vp.queue_free()
	CardCosmetics.set_fixed_time(-1.0)


## Foil and Gilded (after) at five moments of their motion, hand size.
func _motion() -> void:
	var st := _stage(Vector2i(1060, 580))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	var times := [0.3, 1.0, 1.7, 2.6, 3.4]
	var cards := []
	for ri in 2:
		var f := "foil" if ri == 0 else "gilded"
		_label(lay, f.capitalize(), 70.0, 20.0 + float(ri) * 280.0 + 105.0, 16, INK)
		for i in times.size():
			var c := _card(lay, _view(72, {"finish": f}), Rect2(150.0 + float(i) * 180.0, 20.0 + float(ri) * 280.0, 152.8, 229.2),
				"hand", false)
			cards.append([c, float(times[i])])
			_label(lay, "%.1f s" % float(times[i]), 150.0 + float(i) * 180.0 + 76.4, 20.0 + float(ri) * 280.0 + 234.0, 12, SUB, false)
	await _wait(0.4)
	# Each card at its own moment (its material's fixed time).
	for e in cards:
		var cl := (e[0] as CardWidget).cosmetic_layers()
		if cl != null and cl.finish_mat != null:
			cl.finish_mat.set_shader_parameter("fixed_time", float(e[1]))
	await _wait(0.3)
	await _save(vp, "finishes_motion_after")
	vp.queue_free()


## Under reduce motion every finish holds its still pose (after).
func _still() -> void:
	UIStyle.reduce_motion = true
	var st := _stage(Vector2i(820, 320))
	var vp: SubViewport = st[0]
	var lay: Control = st[1]
	for ci in LOOKS.size():
		_card(lay, _view(72, LOOKS[ci][0]), Rect2(40.0 + float(ci) * 195.0, 30.0, 152.8, 229.2), "hand", false)
		_label(lay, String(LOOKS[ci][1]), 40.0 + float(ci) * 195.0 + 76.4, 270.0, 14, INK)
	await _wait(0.6)
	await _save(vp, "finishes_reduce_motion_after")
	vp.queue_free()
	UIStyle.reduce_motion = false
