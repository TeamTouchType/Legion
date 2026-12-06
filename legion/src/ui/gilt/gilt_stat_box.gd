class_name GiltStatBox
extends Control
## ATK / DEF box (giltlib sideDetails / card details): a dark well with a thin gold line; the italic label
## ("ATK") and a dim "Base 24" note on the left, the value in Cinzel on the right. A value above its base
## shows in green, below in red (the game's buffed / debuffed stat colours).

var label := "ATK"
var value := 0
var base := 0
var note := ""
var value_px := 22
var big := false
## Shown instead of the number when set (a stat that varies: "?").
var value_text := ""


func _init(p_label: String = "ATK", p_value: int = 0, p_base: int = 0, p_big: bool = false) -> void:
	label = p_label
	value = p_value
	base = p_base
	big = p_big
	value_px = 34 if big else 22
	custom_minimum_size = Vector2(120, 72 if big else 52)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(v: int, b: int, p_note: String = "") -> void:
	value = v
	base = b
	note = p_note
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	GiltDraw.box(self, r, Gilt.INK_SOFT, Gilt.LINE_SOFT if not big else Gilt.LINE, 3.0)
	var pad := 18.0 if big else 12.0
	var lf := Gilt.label_font(2.5)
	var lpx := 14 if big else 12
	var nf := Gilt.label_font(0.5)
	var npx := 13 if big else 11
	var lh := lf.get_height(lpx) + nf.get_height(npx)
	var y0 := (size.y - lh) / 2.0
	draw_string(lf, Vector2(pad, y0 + lf.get_ascent(lpx)), label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, lpx, Gilt.GOLD)
	var n := "Base %d" % base
	if note != "":
		n += "   ·   " + note
	draw_string(nf, Vector2(pad, y0 + lf.get_height(lpx) + nf.get_ascent(npx)), n, HORIZONTAL_ALIGNMENT_LEFT, -1, npx, Gilt.DIM)
	var hf := Gilt.heading_font(1.0, 700)
	var col := Gilt.IVORY
	if value > base:
		col = Color("8fe0a0")
	elif value < base:
		col = Color("f08a7a")
	var s := value_text if value_text != "" else str(value)
	if value_text != "":
		col = Gilt.IVORY
	var w := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, value_px).x
	var vy := (size.y - (hf.get_ascent(value_px) + hf.get_descent(value_px))) / 2.0 + hf.get_ascent(value_px)
	GiltDraw.text(self, hf, Vector2(size.x - pad - w, vy), s, value_px, col, 0.0)
