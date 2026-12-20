class_name WaitPlate
extends GiltPanel
## Designed "waiting" state in the Gilt style: a framed panel with a slowly turning gold ring of marks, a
## Cinzel title, an italic line saying what it waits for and, when given, one status chip per seat (done
## chips green with a tick, pending ones breathing). Used for "deck locked in", "ready for the next game"
## and the lobby list's waiting tables.

var headline: Label
var _box: VBoxContainer


## Turning ring of marks around a gold diamond; static under reduced motion.
class Rune extends Control:
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not UIStyle.reduce_motion and is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 3.0
		draw_circle(c, r + 1.0, Color(0.043, 0.035, 0.031, 0.9), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 64, Color(Gilt.GOLD, 0.85), 1.5, true)
		draw_arc(c, r - 9.0, 0.0, TAU, 64, Color(Gilt.GOLD, 0.18), 1.0, true)
		for i in 12:
			var a := TAU * float(i) / 12.0 + _t * 0.9
			var bright := fposmod(float(i) / 12.0 - _t * 0.15, 1.0)
			var col := Color(Gilt.GOLD_L, 0.2 + 0.8 * bright)
			draw_line(c + Vector2(cos(a), sin(a)) * (r - 7.0), c + Vector2(cos(a), sin(a)) * (r - 2.5), col, 1.6, true)
		GiltDraw.diamond(self, c, 12.0)


## `chips`: Array of {text, done}; `show_rune` false hides the ring (a finished wait).
func _init(title: String = "", sub: String = "", chips: Array = [], show_rune: bool = true) -> void:
	super(Vector4(24, 22, 24, 22), true)
	name = "WaitPlate"
	fill = Color(0.043, 0.035, 0.031, 0.82)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	if show_rune:
		var rune := Rune.new()
		rune.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_box.add_child(rune)
	headline = Gilt.heading(title, 18, Gilt.IVORY, 2.5)
	headline.name = "Headline"
	headline.uppercase = true
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(headline)
	if sub != "":
		var s := Gilt.eyebrow(sub, 15, Gilt.MUTED, 0.5)
		s.name = "Sub"
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(s)
	if not chips.is_empty():
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("h_separation", 10)
		row.add_theme_constant_override("v_separation", 8)
		_box.add_child(row)
		for c in chips:
			row.add_child(_status_chip(String(c["text"]), bool(c.get("done", false))))


## The plate's content column (rune, headline, line, chips).
func content() -> VBoxContainer:
	return _box


func _status_chip(text: String, done: bool) -> Control:
	var col: Color = Gilt.GOOD if done else Gilt.MUTED
	var p := HBoxContainer.new()
	p.add_theme_constant_override("separation", 8)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := StatusDot.new(done)
	p.add_child(dot)
	var l := Gilt.eyebrow(text, 14, col, 1.0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(l)
	return p


## Tick (done) or breathing dot (pending).
class StatusDot extends Control:
	var done := false
	var _t := 0.0

	func _init(d: bool) -> void:
		done = d
		custom_minimum_size = Vector2(16, 16)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## At ready, not in _init: Godot turns _process on as a node becomes ready.
	func _ready() -> void:
		set_process(not done)

	func _process(delta: float) -> void:
		if not UIStyle.reduce_motion:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		if done:
			draw_circle(c, 7.0, Color(Gilt.GOOD.darkened(0.45), 1.0), true, -1.0, true)
			draw_arc(c, 7.0, 0.0, TAU, 24, Color(Gilt.GOOD, 0.9), 1.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-3.4, 0.2), c + Vector2(-1, 2.6), c + Vector2(3.6, -2.6)]), Color(0.92, 1.0, 0.93), 1.6, true)
		else:
			var k := 0.5 + 0.5 * sin(_t * 3.0)
			draw_circle(c, 7.0, Color(Gilt.GOLD, 0.10 + 0.14 * k), true, -1.0, true)
			draw_circle(c, 2.6 + k, Color(Gilt.GOLD_L, 0.9), true, -1.0, true)
