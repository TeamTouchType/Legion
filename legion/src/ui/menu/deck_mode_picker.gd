class_name DeckModePicker
extends HBoxContainer
## The Decks choice of the series set-up panels (owner design host-game.png, 6 Dec 2026): two picture
## tiles side by side, 14 px apart. Custom Decks shows a stack of cards (a deck box seen from above, the
## top card's back up); Draft shows three card backs in a row. The chosen tile is warm gold with a soft
## glow, a 1.5 px pale-gold edge and the round gold check badge in its corner; the other is a dark well
## with a thin gold line. Each tile has its name in Cinzel and an italic line under it.
##
## Owner, 10 Dec 2026, batch b (#18): the lobby and Versus Bot preselect nothing (`-1`): until a tile is picked both
## are dark wells whose gold edge breathes slowly (`pending`; still under Reduce motion), and the panel's start button
## waits for the choice.
##
##   var dm := DeckModePicker.new(0)          # 0 Custom decks, 1 Draft, -1 none chosen yet
##   dm.chosen.connect(func(i): ...)

## Emitted when the player picks tile `index` (not when set from code).
signal chosen(index: int)

const TILE_H := 206.0
## The card back the illustrations show (the design's: Obsidian Runes).
const BACK_PATH := "res://assets/art/card_backs/back_runes.webp"
const MODES := [["Custom decks", "Bring one of your saved decks", "stack"], ["Draft", "Build a deck pick by pick", "draft"]]

## The two tiles (Custom decks, Draft).
var buttons: Array[Tile] = []
## The chosen tile (-1: none yet).
var selected := 0


func _init(p_selected: int = 0) -> void:
	name = "DeckMode"
	add_theme_constant_override("separation", 14)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in MODES.size():
		var t := Tile.new(String(MODES[i][0]), String(MODES[i][1]), String(MODES[i][2]))
		t.name = "Tile%d" % i
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(func():
			select(i)
			chosen.emit(i))
		add_child(t)
		buttons.append(t)
	select(p_selected)


## Marks tile `i` chosen without emitting `chosen` (-1: none; both tiles breathe until one is picked).
func select(i: int) -> void:
	selected = clampi(i, -1, buttons.size() - 1)
	for k in buttons.size():
		buttons[k].chosen = k == selected
		buttons[k].pending = selected == -1


## The picker's index of deck mode `mode` ("starter" 0, "draft" 1, anything else -1: not chosen).
static func index_of(mode: String) -> int:
	return ["starter", "draft"].find(mode)


## The deck mode of picker index `i` ("" for -1).
static func mode_of(i: int) -> String:
	return ["starter", "draft"][i] if i >= 0 and i < 2 else ""


static var _back: Texture2D


static func back_texture() -> Texture2D:
	if _back == null and ResourceLoader.exists(BACK_PATH):
		_back = load(BACK_PATH)
	return _back


## One picture tile.
class Tile extends BaseButton:
	var title := ""
	var sub := ""
	var art := "stack"
	var chosen := false:
		set(v):
			chosen = v
			queue_redraw()
	## Nothing is chosen yet: the edge breathes (PENDING_S a cycle) to ask for a pick.
	var pending := false:
		set(v):
			pending = v
			set_process(v and not UIStyle.reduce_motion)
			queue_redraw()
	const PENDING_S := 2.4
	var _k := 0.0
	var _tw: Tween

	func _init(p_title: String, p_sub: String, p_art: String) -> void:
		title = p_title
		sub = p_sub
		art = p_art
		custom_minimum_size = Vector2(240, DeckModePicker.TILE_H)
		set_process(false)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(Sfx.BUTTON_META, "click_secondary")
		mouse_entered.connect(func(): _anim(1.0))
		mouse_exited.connect(func(): _anim(1.0 if has_focus() else 0.0))
		focus_entered.connect(func(): _anim(1.0))
		focus_exited.connect(func(): _anim(1.0 if is_hovered() else 0.0))

	func _process(_dt: float) -> void:
		queue_redraw()

	## The pending breath 0..1 (a constant 0.5 under Reduce motion).
	func _breath() -> float:
		if UIStyle.reduce_motion:
			return 0.5
		return 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 * TAU / PENDING_S)

	func _anim(to: float) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(v): _k = v; queue_redraw(), _k, to, UIStyle.dur(0.12))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var k := _k
		if chosen:
			GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.25), 16.0, 0.0, 4.0)
			GiltDraw.box(self, r, Color("2a1f12"), Color.TRANSPARENT, 4.0)
			_radial(r, 0.2)
		else:
			GiltDraw.box(self, r, Gilt.INK, Color.TRANSPARENT, 4.0)
			_radial(r, 0.06 + 0.08 * k)
		# The column sits on the bottom (justify-end, 18 px padding): illustration, 10, name, 10, line.
		var iy := size.y - 18.0 - _sub_h() - 10.0 - _label_h() - 10.0 - 118.0
		var ill := Rect2(Vector2(roundf((size.x - 220.0) / 2.0), roundf(iy)), Vector2(220, 118))
		if art == "stack":
			DeckModePicker.draw_stack(self, ill.position)
		else:
			DeckModePicker.draw_draft(self, ill.position)
		var hf := Gilt.heading_font(3.0)
		var lf := Gilt.label_font(0.5)
		var ly := ill.end.y + 10.0
		var tcol := (Gilt.GOLD_L if chosen else Gilt.PARCH.lerp(Gilt.GOLD_L, k * 0.6))
		GiltDraw.text(self, hf, Vector2(1.5, ly + hf.get_ascent(15)), title.to_upper(), 15, tcol, 0.0,
			HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var sy := ly + _label_h() + 10.0
		draw_string(lf, Vector2(0, sy + lf.get_ascent(14)), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14,
			Gilt.PARCH if chosen else Gilt.DIM.lerp(Gilt.MUTED, k))
		var edge := Color(Gilt.GOLD_HI) if chosen else Gilt.LINE.lerp(Color(Gilt.GOLD, 0.7), k)
		if pending and not chosen and not disabled:
			edge = Gilt.LINE.lerp(Color(Gilt.GOLD, 0.75), maxf(k, 0.2 + 0.5 * _breath()))
		GiltDraw.box(self, r, Color.TRANSPARENT, edge, 4.0, 1.5 if chosen else 1.0)
		if chosen:
			_badge(Vector2(25, 25))

	func _label_h() -> float:
		return Gilt.heading_font(3.0).get_height(15)

	func _sub_h() -> float:
		return Gilt.label_font(0.5).get_height(14)

	## radial-gradient(ellipse 50% 50% at 50% 38%, gold a0 -> gold 2 %).
	func _radial(r: Rect2, a0: float) -> void:
		var c := Vector2(r.size.x * 0.5, r.size.y * 0.38)
		var n := 40
		var pts := PackedVector2Array([c])
		var cols := PackedColorArray([Color(Gilt.GOLD, a0)])
		for i in n + 1:
			var a := TAU * float(i) / float(n)
			pts.append(c + Vector2(cos(a) * r.size.x * 0.5, sin(a) * r.size.y * 0.5))
			cols.append(Color(Gilt.GOLD, 0.0))
		for i in n:
			draw_polygon(PackedVector2Array([pts[0], pts[i + 1], pts[i + 2]]), PackedColorArray([cols[0], cols[i + 1], cols[i + 2]]))

	## The round gold check badge (22 px, gradient, dark check).
	func _badge(c: Vector2) -> void:
		var n := 40
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in n:
			var a := TAU * float(i) / float(n)
			var p := c + Vector2(cos(a), sin(a)) * 11.0
			pts.append(p)
			var t := (p.y - (c.y - 11.0)) / 22.0
			cols.append(Gilt.GOLD_GRAD[0].lerp(Gilt.GOLD_GRAD[1], t / 0.55) if t < 0.55 else Gilt.GOLD_GRAD[1].lerp(Gilt.GOLD_GRAD[2], (t - 0.55) / 0.45))
		draw_polygon(pts, cols)
		draw_arc(c, 10.5, 0.0, TAU, 48, Color("2a1c0c"), 1.0, true)
		var ic := Gilt.icon("check")
		if ic != null:
			draw_texture_rect(ic, Rect2(c - Vector2(6.5, 6.5), Vector2(13, 13)), false, Color("2b1a04"))


## The deck seen from above (host-game.png "Illustration", 220 x 118 at `o`): a soft shadow, the stack's
## sides with five gold page lines, the top card's back on the parallelogram face, a pale-gold edge and
## an inner trim.
static func draw_stack(ci: CanvasItem, o: Vector2) -> void:
	_ellipse(ci, Rect2(o + Vector2(37, 66), Vector2(146, 46)), Color(0, 0, 0, 0.7))
	var b := o + Vector2(43, 14)
	var side := PackedVector2Array([b + Vector2(0, 38.9), b + Vector2(50.2, 71.8), b + Vector2(134, 33.1),
		b + Vector2(134, 51.1), b + Vector2(50.2, 89.8), b + Vector2(0, 56.9)])
	var dark := Color("1a130c")
	var light := Color("3a2c1c")
	ci.draw_polygon(side, PackedColorArray([light, light.lerp(dark, 0.7), light, light.lerp(dark, 0.4), dark, light.lerp(dark, 0.5)]))
	var ring := PackedVector2Array(side)
	ring.append(side[0])
	ci.draw_polyline(ring, Color(0.788, 0.631, 0.369, 0.5), 1.0, true)
	for i in 5:
		var dy := 3.0 + 3.0 * float(i)
		ci.draw_polyline(PackedVector2Array([b + Vector2(0.4, 38.9 + dy), b + Vector2(50.2, 71.8 + dy), b + Vector2(133.6, 33.1 + dy)]),
			Color(0.902, 0.784, 0.525, 0.35), 0.8, true)
	var top := PackedVector2Array([b + Vector2(0, 38.9), b + Vector2(50.2, 71.8), b + Vector2(134, 33.1), b + Vector2(83.8, 0.2)])
	ci.draw_colored_polygon(top, Color("0f0c0b"))
	var t := back_texture()
	if t != null:
		# The card lies with its short side along the near-left edge (portrait back on the face).
		ci.draw_colored_polygon(top, Color.WHITE, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), t)
	ci.draw_polygon(top, PackedColorArray([Color(1, 1, 1, 0.08), Color(0, 0, 0, 0.1), Color(0, 0, 0, 0.2), Color(1, 1, 1, 0.04)]))
	var tr := PackedVector2Array(top)
	tr.append(top[0])
	ci.draw_polyline(tr, Gilt.GOLD_L, 1.0, true)
	var trim := PackedVector2Array([b + Vector2(8 + 0.0, 4 + 34.7), b + Vector2(8 + 44.2, 4 + 63.6), b + Vector2(8 + 118, 4 + 28.9), b + Vector2(8 + 73.8, 4 + 0.0)])
	trim.append(trim[0])
	ci.draw_polyline(trim, Color(0.953, 0.867, 0.643, 0.4), 0.8, true)


## Three card backs in a row (host-game.png Draft "Illustration", 220 x 118 at `o`).
static func draw_draft(ci: CanvasItem, o: Vector2) -> void:
	_ellipse(ci, Rect2(o + Vector2(10, 88), Vector2(200, 24)), Color(0, 0, 0, 0.65))
	var t := back_texture()
	for x in [14.0, 82.0, 150.0]:
		var r := Rect2(o + Vector2(x, 12), Vector2(56, 84))
		GiltDraw.shadow(ci, Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.7), 10.0, 0.0, 4.0)
		GiltDraw.box(ci, r, Color("0f0c0b"), Color.TRANSPARENT, 4.0)
		if t != null:
			GiltDraw.tex_cover(ci, t, r.grow(-0.5))
		GiltDraw.box(ci, r.grow(-3.0), Color.TRANSPARENT, Color(0.953, 0.867, 0.643, 0.333), 2.0, 0.7)
		GiltDraw.box(ci, r, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.8), 4.0)


## A soft dark ellipse (radial gradient to transparent) in `r`.
static func _ellipse(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var n := 32
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		ci.draw_polygon(PackedVector2Array([c, c + Vector2(cos(a0) * r.size.x / 2.0, sin(a0) * r.size.y / 2.0),
			c + Vector2(cos(a1) * r.size.x / 2.0, sin(a1) * r.size.y / 2.0)]), PackedColorArray([col, Color(col, 0.0), Color(col, 0.0)]))
