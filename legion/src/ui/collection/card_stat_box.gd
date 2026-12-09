class_name CardStatBox
extends Control
## The ATK / DEF box of the collection panels and the card details (card-list.png, card-details.png): a
## dark well with a faint gold line; the italic label ("ATK") over a dim note ("Base 36", "Base 0 · +6 when
## Protected") on the left and the value in Cinzel on the right. Like GiltStatBox, but the value may be "?"
## (a stat that varies) and the note carries the card's conditional notes. A value above its base reads in
## green, below in red (the game's buffed / debuffed colours). `big` is the card details size.
## Owner G7 (7 Dec 2026): with `show_base` off the box shows no base line (the label alone, centred against
## the value): outside a live game a card's stats are its base, so "Base 14" beside 14 says nothing new.

var label := "ATK"
var value: Variant = 0
var base: Variant = 0
var note := ""
var big := false
## Draw the "Base N" line under the label (CardInfo: only for a live card whose stat differs from its base).
var show_base := true
## Owner D6 (7 Dec 2026), the Cost box: a glyph drawn before the value (the cost gem of the card's cost kind),
## the value's colour at its base (transparent: ivory), and a value below its base reads green (a cheaper cost).
var glyph: Texture2D
var tint := Color(0, 0, 0, 0)
var lower_is_better := false
## Owner, 8 Dec 2026: the value is drawn inside the glyph (the cost number in its gem, as on the card), in `tint`
## (the card's ink, which already marks a cheaper or dearer cost), instead of beside it.
var value_in_glyph := false
## A changed value drawn inside the glyph sits on a dark outline (GiltCardFace.COST_OUTLINE; off on Arcane's stone).
var outline_changed := true
## Size (px) of the Base line (owner, 9 Dec 2026: a bit bigger; 12 / 13 before).
const NOTE_PX := 14
const NOTE_PX_BIG := 15


func _init(p_label: String = "ATK", p_big: bool = false) -> void:
	label = p_label
	big = p_big
	custom_minimum_size = Vector2(120, 72 if big else 56)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets the value, its base (null = varies) and the note after the base.
func set_values(v: Variant, b: Variant, p_note: String = "") -> void:
	value = v
	base = b
	note = p_note
	queue_redraw()


## The note line: "Base 36" (or "Base ?"), then " · " and the note; "" while the base line is hidden.
func note_text() -> String:
	if not show_base:
		return ""
	var n := "Base %s" % ("?" if base == null else str(base))
	if note != "":
		n += "  ·  " + note
	return n


## The value as shown ("?" when it varies).
func value_text() -> String:
	return "?" if value == null else str(value)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), Color(0.788, 0.631, 0.369, 0.2), 3.0)
	var pad := 18.0 if big else 14.0
	var lf := Gilt.label_font(3.0)
	var lpx := 14 if big else 13
	var nf := Gilt.label_font(0.5)
	var npx := NOTE_PX_BIG if big else NOTE_PX
	var gap := 2.0 if big else 1.0
	var lh := lf.get_height(lpx) + ((gap + nf.get_height(npx)) if show_base else 0.0)
	var y0 := (size.y - lh) / 2.0
	draw_string(lf, Vector2(pad, y0 + lf.get_ascent(lpx)), label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, lpx, Gilt.GOLD)
	var vpx := 32 if big else 24
	var hf := Gilt.heading_font(2.0, 700)
	if value_in_glyph and glyph != null:
		_draw_value_in_glyph(lf, lpx, nf, npx, gap, lh, y0, pad)
		return
	var s := value_text()
	var w := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, vpx).x
	var gs := roundf(vpx * 1.05)
	var gw := (gs + 6.0) if glyph != null else 0.0
	if show_base:
		draw_string(nf, Vector2(pad, y0 + lf.get_height(lpx) + gap + nf.get_ascent(npx)), note_text(), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - pad * 2.0 - w - gw - 10.0, npx, Gilt.DIM)
	var col := Gilt.IVORY if tint.a <= 0.0 else tint
	if value != null and base != null and float(value) != float(base):
		col = Color("8fe0a0") if (float(value) > float(base)) != lower_is_better else Color("f08a7a")
	var vy := (size.y - (hf.get_ascent(vpx) + hf.get_descent(vpx))) / 2.0 + hf.get_ascent(vpx)
	GiltDraw.text(self, hf, Vector2(size.x - pad - w + 1.0, vy), s, vpx, col, 0.0)
	if glyph != null:
		var gr := Rect2(Vector2(size.x - pad - w - 6.0 - gs, (size.y - gs) / 2.0), Vector2(gs, gs))
		GiltDraw.tex_fit(self, glyph, gr)


## The glyph's rect when the value sits inside it (value_in_glyph): a square at the right, centred vertically.
func glyph_rect() -> Rect2:
	var pad := 18.0 if big else 14.0
	var gs := 52.0 if big else 40.0
	return Rect2(Vector2(size.x - pad - gs, (size.y - gs) / 2.0), Vector2(gs, gs))


func _draw_value_in_glyph(lf: Font, lpx: int, nf: Font, npx: int, gap: float, _lh: float, y0: float, pad: float) -> void:
	var gr := glyph_rect()
	if show_base:
		draw_string(nf, Vector2(pad, y0 + lf.get_height(lpx) + gap + nf.get_ascent(npx)), note_text(), HORIZONTAL_ALIGNMENT_LEFT,
			gr.position.x - pad - 10.0, npx, Gilt.DIM)
	GiltDraw.tex_fit(self, glyph, gr)
	var hf := Gilt.heading_font(0.0, 700)
	var s := value_text()
	var vpx := roundi(gr.size.y * (0.46 if s.length() < 2 else 0.36))
	var w := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, vpx).x
	var c := gr.get_center() - Vector2(0, 1.0)
	var y := c.y - (hf.get_ascent(vpx) + hf.get_descent(vpx)) / 2.0 + hf.get_ascent(vpx)
	var p := Vector2(c.x - w / 2.0, y)
	if changed() and outline_changed:   # a changed cost's bright green / red on a dark outline, as on the card (9 Dec 2026)
		draw_string_outline(hf, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, vpx, maxi(2, roundi(vpx * GiltCardFace.COST_OUTLINE_K)),
			GiltCardFace.COST_OUTLINE)
	draw_string(hf, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, vpx, tint if tint.a > 0.0 else GiltCardFace.COST_INK)


## True when the value differs from its base (a buffed stat, a changed cost).
func changed() -> bool:
	return value != null and base != null and float(value) != float(base)
