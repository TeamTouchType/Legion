class_name CardSpinFx
extends RefCounted
## The drawn pieces of the Treasure Spin (CardSpinScreen; owner, 10 Dec 2026, evening; designs card-spin.png,
## card-result-common.png, card-result-holographic.png): the finished card backs of the strip (Slot), the centre
## pointer (Pointer), the result title whose letters drop in one by one (TitleLetters), the result's light show
## (ResultFx: glow, halo, rays, rings, sparkles, the burst at the flip), the NEW and ALT ART ribbons (Ribbon) and the
## gem price under a button (price_tag). Presentation only: nothing here reads or writes the collection.
##
## Drama escalates by finish tier (TIERS): Common calm (a warm glow), Foil cool (a silver halo, fine rays, cold
## glints), Gilded warm (golden rays turning, a burst ring and sparks), Holographic the full show (a swirling rainbow
## halo, light rays, rainbow sparks, a screen flash). Under Reduce motion everything is drawn still at its end state.

## Finish -> drama tier (0 calm .. 3 full show).
const TIERS := {"common": 0, "foil": 1, "gilded": 2, "holo": 3}
## The design's holographic rainbow (title gradient, rims, sparks).
const RAINBOW := [Color("ff5a7a"), Color("ffb25a"), Color("f8f07a"), Color("6af0a0"), Color("5ad0ff"), Color("8a7aff"),
	Color("ff6ae0")]
## A card back's frame line by finish (holo is a turning rainbow).
const EDGE := {"common": Color("9a7a44"), "foil": Color("dde6f0"), "gilded": Color("f3c95a"), "holo": Color("c9a0ff")}
## A card back's outer glow by finish (alpha = strength; common has none).
const GLOW := {"common": Color(0, 0, 0, 0), "foil": Color(0.86, 0.91, 1.0, 0.38), "gilded": Color(0.96, 0.78, 0.35, 0.5),
	"holo": Color(0.85, 0.6, 1.0, 0.5)}
## The finish names the strip's pills and the legend show.
const LABELS := {"common": "Common", "foil": "Foil", "gilded": "Gilded", "holo": "Holographic"}
## Title fills by finish: [top, middle, bottom] (Common ivory, Foil silver, Gilded gold; Holographic is the rainbow).
const TITLE_GRAD := {
	"common": [Color("fbf6ea"), Color("e4d6ba"), Color("a89a82")],
	"foil": [Color("ffffff"), Color("d6e2ee"), Color("8f9cb0")],
	"gilded": [Color("fff4cf"), Color("f3d28a"), Color("b07a3a")],
	"holo": [Color("ffffff"), Color("f0e8ff"), Color("c9b8e8")],
}
## The title's soft glow by finish (CSS drop-shadow 0 0 17px).
const TITLE_GLOW := {"common": Color(0.83, 0.69, 0.42, 0.25), "foil": Color(0.75, 0.85, 1.0, 0.45),
	"gilded": Color(1.0, 0.78, 0.35, 0.55), "holo": Color(0.79, 0.65, 0.96, 0.6)}
## The card back art every strip card wears (the design's dark back with the gold star compass).
const BACK_ID := "runes"
## The base card size the slot's measures are given for (the strip's card).
const BASE_W := 150.0
const SHEEN_SHADER := "res://assets/shaders/canvas_ui_spin_sheen.gdshader"
const TITLE_SHADER := "res://assets/shaders/canvas_ui_spin_title.gdshader"

static var _rainbow: GradientTexture1D = null
static var _radials: Dictionary = {}


## The rainbow as a repeating 1D texture (cached), for the shaders.
static func rainbow_tex() -> GradientTexture1D:
	if _rainbow == null:
		var g := Gradient.new()
		var cols := PackedColorArray(RAINBOW)
		cols.append(RAINBOW[0])
		var offs := PackedFloat32Array()
		for i in cols.size():
			offs.append(float(i) / float(cols.size() - 1))
		g.colors = cols
		g.offsets = offs
		_rainbow = GradientTexture1D.new()
		_rainbow.gradient = g
		_rainbow.width = 256
	return _rainbow


## The rainbow's colour at `h` (0..1, wraps).
static func rainbow_at(h: float) -> Color:
	h = fposmod(h, 1.0) * float(RAINBOW.size())
	var i := int(floor(h)) % RAINBOW.size()
	return (RAINBOW[i] as Color).lerp(RAINBOW[(i + 1) % RAINBOW.size()], h - floor(h))


## A soft radial glow texture of colour `c` (cached by colour): full at the centre, gone at the edge.
static func radial(c: Color) -> GradientTexture2D:
	var key := c.to_html()
	if not _radials.has(key):
		_radials[key] = PostGameScreen.Grade.radial_texture([c, Color(c, c.a * 0.35), Color(c, 0.0)], [0.0, 0.45, 1.0])
	return _radials[key]


## The tier of `finish` (0..3).
static func tier_of(finish: String) -> int:
	return int(TIERS.get(finish, 0))


## The frame line colour of a back of `finish` at clock `t` (holo turns through the rainbow).
static func edge_color(finish: String, t: float) -> Color:
	if finish == "holo":
		return rainbow_at(t * 0.25).lerp(Color.WHITE, 0.25)
	return EDGE.get(finish, EDGE["common"])


## A four-point star sparkle of colour `col` centred at `c`, `px` across, at `alpha`, with a soft glow.
static func sparkle(ci: CanvasItem, c: Vector2, px: float, alpha: float, col: Color = Color(1.0, 0.945, 0.784)) -> void:
	if px < 1.0 or alpha <= 0.0:
		return
	var h := px / 2.0
	var w := px * 0.1
	ci.draw_circle(c, h * 0.55, Color(col, 0.16 * alpha), true, -1.0, true)
	ci.draw_circle(c, h * 0.3, Color(col, 0.22 * alpha), true, -1.0, true)
	var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(w, -w), c + Vector2(h, 0), c + Vector2(w, w),
		c + Vector2(0, h), c + Vector2(-w, w), c + Vector2(-h, 0), c + Vector2(-w, -w)])
	ci.draw_colored_polygon(pts, Color(col.lerp(Color.WHITE, 0.55), alpha))


## A gem price shown under a button (owner, 11 Dec 2026, #3: "the spin again button should have the gem value below it
## not in it"): the top bar's red gem and the number in Cinzel, centred, no box. sync_price_tag paints it.
static func price_tag(price: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Price"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gem := TextureRect.new()
	gem.name = "Gem"
	gem.texture = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
	gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem.custom_minimum_size = Vector2(20, 20)
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gem)
	var l := Gilt.heading(GemBank.text(price), 17, Gilt.IVORY, 2.0, false)
	l.name = "Amount"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


## Paints a price_tag: red (Gilt.BAD) when `short` (the price can't be paid), else ivory.
static func sync_price_tag(tag: Control, short: bool) -> void:
	if tag == null:
		return
	var l := tag.get_node_or_null("Amount") as Label
	if l != null:
		l.add_theme_color_override("font_color", Color(Gilt.BAD, 0.95) if short else Gilt.IVORY)
	var g := tag.get_node_or_null("Gem") as Control
	if g != null:
		g.modulate.a = 0.6 if short else 1.0


# ------------------------------------------------------------------------------------------------------------ slot

## One card back of the strip (or the back that lifts out of it): the dark back with the gold star compass inside a
## frame line of its finish, the finish's animated sheen over the art (canvas_ui_spin_sheen) and the finish pill.
## Drawn for any size (measures are the strip card's, BASE_W wide, scaled). `smear` px draws a motion trail.
class Slot extends Control:
	var finish := "common"
	## Motion trail length (px, to the right: the strip runs right to left).
	var smear := 0.0
	var show_pill := true
	## Extra light on the frame 0..1 (the landed card's flare).
	var flare := 0.0
	var clock := 0.0
	var seed := 0.0
	var sheen: Control
	var pill: Control
	var _mat: ShaderMaterial

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sheen = Control.new()
		sheen.name = "Sheen"
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mat = ShaderMaterial.new()
		_mat.shader = load(CardSpinFx.SHEEN_SHADER)
		_mat.set_shader_parameter("rainbow", CardSpinFx.rainbow_tex())
		sheen.material = _mat
		sheen.draw.connect(func(): sheen.draw_rect(Rect2(Vector2.ZERO, sheen.size), Color.WHITE))
		add_child(sheen)
		pill = Control.new()
		pill.name = "Pill"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.draw.connect(_draw_pill)
		add_child(pill)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY:
			_layout()

	func k() -> float:
		return size.x / CardSpinFx.BASE_W

	func set_finish(f: String) -> void:
		if f == finish and _mat.get_shader_parameter("finish") != null:
			return
		finish = f
		_mat.set_shader_parameter("finish", CardSpinFx.tier_of(f))
		queue_redraw()
		pill.queue_redraw()

	## Advances the shimmer to clock `t` (s).
	func set_clock(t: float) -> void:
		clock = t
		_mat.set_shader_parameter("phase", t)
		_mat.set_shader_parameter("seed", seed)
		if finish != "common":
			queue_redraw()
			pill.queue_redraw()

	## Sets the motion trail (px); the sheen and pill fade as the card blurs.
	func set_smear(px: float) -> void:
		smear = px
		var blur_k := clampf((smear - 4.0) / 60.0, 0.0, 1.0)
		sheen.modulate.a = 1.0 - 0.6 * blur_k
		pill.modulate.a = 1.0 - 0.75 * blur_k

	func set_strength(s: float) -> void:
		_mat.set_shader_parameter("strength", s)

	func inner() -> Rect2:
		return Rect2(Vector2.ZERO, size).grow(-5.0 * k())

	func _layout() -> void:
		var r := inner()
		sheen.position = r.position
		sheen.size = r.size
		_mat.set_shader_parameter("rect_size", r.size)
		pill.position = Vector2.ZERO
		pill.size = size
		_mat.set_shader_parameter("finish", CardSpinFx.tier_of(finish))

	func _draw() -> void:
		var kk := k()
		var r := Rect2(Vector2.ZERO, size)
		var rad := 6.0 * kk
		var glow: Color = CardSpinFx.GLOW.get(finish, Color(0, 0, 0, 0))
		var edge := CardSpinFx.edge_color(finish, clock)
		if finish == "holo":
			glow = Color(edge, 0.5)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.55), 10.0 * kk, 4.0 * kk, rad)
		if glow.a > 0.0 or flare > 0.0:
			GiltDraw.shadow(self, r, Color(glow, glow.a + 0.35 * flare) if glow.a > 0.0 else Color(Gilt.GOLD_L, 0.45 * flare),
				(14.0 + 8.0 * flare) * kk, 0.0, rad)
		var tex := CardBack.texture(CardSpinFx.BACK_ID)
		var art := inner()
		# Motion blur: at speed the card is drawn as overlapping translucent copies spread along the strip's travel
		# (a box blur), its pill and sheen fading with it.
		if smear > 4.0:
			var n := 5
			for j in n:
				var off := Vector2((float(j) / float(n - 1) - 0.5) * smear, 0.0)
				var a := 0.4
				GiltDraw.box(self, Rect2(r.position + off, r.size), Color(0.06, 0.047, 0.043, a), Color(edge, a * 0.9), rad,
					maxf(1.0, 1.5 * kk))
				if tex != null:
					draw_texture_rect_region(tex, Rect2(art.position + off, art.size), CardBack.cover_region(tex.get_size(), art.size),
						Color(1, 1, 1, a))
			return
		GiltDraw.box(self, r, Color("0f0c0b"), Color(edge, 0.95), rad, maxf(1.0, 1.5 * kk))
		if tex != null:
			draw_texture_rect_region(tex, art, CardBack.cover_region(tex.get_size(), art.size))
		draw_rect(art.grow(-maxf(1.0, kk)), Color(0, 0, 0, 0.35), false, maxf(1.0, kk), true)
		draw_rect(art, Color(Gilt.GOLD, 0.5), false, maxf(1.0, kk), true)

	## The finish pill (design: 96 x 22, #0D0B0Ae6, the finish's outline, a swatch dot and the italic label).
	func _draw_pill() -> void:
		if not show_pill:
			return
		var kk := k()
		var label := String(CardSpinFx.LABELS.get(finish, "Common")).to_upper()
		var f := Gilt.label_font(1.5)
		var px := maxi(6, roundi(10.0 * kk))
		var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var dot := 9.0 * kk
		var gap := 5.0 * kk
		var pw := maxf(96.0 * kk, dot + gap + tw + 26.0 * kk)
		var pr := Rect2((size.x - pw) / 2.0, size.y - 34.0 * kk, pw, 22.0 * kk)
		var edge := CardSpinFx.edge_color(finish, clock)
		GiltDraw.box(pill, pr, Color("0d0b0ae6"), Color(edge, 0.9 if finish != "common" else 0.55), 11.0 * kk)
		var x0 := pr.position.x + (pr.size.x - (dot + gap + tw)) / 2.0
		var cy := pr.get_center().y
		CardSpinFx.swatch(pill, Vector2(x0 + dot / 2.0, cy), dot, finish, clock)
		var base := cy + (f.get_ascent(px) - f.get_descent(px)) / 2.0
		pill.draw_string(f, Vector2(x0 + dot + gap, base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			Color(Gilt.IVORY, 0.95))


## A finish swatch (the legend's and the pills' dot): a rounded square `px` across centred at `c`.
static func swatch(ci: CanvasItem, c: Vector2, px: float, finish: String, t: float = 0.0) -> void:
	var r := Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px))
	match finish:
		"foil":
			GiltDraw.box(ci, r, Color("cfdbe8"), Color(1, 1, 1, 0.4), px * 0.3)
			ci.draw_line(r.position + Vector2(px * 0.25, px * 0.85), r.position + Vector2(px * 0.75, px * 0.15), Color(1, 1, 1, 0.8),
				maxf(1.0, px * 0.18), true)
		"gilded":
			GiltDraw.box(ci, r, Color("e8b45a"), Color(1, 0.95, 0.8, 0.5), px * 0.3)
			ci.draw_line(r.position + Vector2(px * 0.25, px * 0.85), r.position + Vector2(px * 0.75, px * 0.15), Color(1, 0.97, 0.85, 0.85),
				maxf(1.0, px * 0.18), true)
		"holo":
			var n := 6
			for i in n:
				var a := Rect2(r.position + Vector2(r.size.x * float(i) / n, 0.0), Vector2(r.size.x / n + 0.5, r.size.y))
				ci.draw_rect(a, rainbow_at(float(i) / n + t * 0.1))
			GiltDraw.box(ci, r, Color.TRANSPARENT, Color(1, 1, 1, 0.5), px * 0.3)
		_:
			GiltDraw.box(ci, r, Color("6e6353"), Color(1, 1, 1, 0.3), px * 0.3)


# --------------------------------------------------------------------------------------------------------- pointer

## The strip's centre: the highlighted slot (a gold frame with a soft glow) and the gold triangles above and below
## it (design). `flare` 0..1 brightens it when the strip lands. `wind` 0..1 is the wind-up's tension (owner, 11 Dec
## 2026, #3): the glow swells, the frame draws in tight, the triangles press against the card and a gold shimmer of
## motes climbs the frame's sides, faster as it tightens.
class Pointer extends Control:
	## The wind-up's motes: [side (-1 left, 1 right), x spread 0..1, phase, size].
	const MOTES := [[-1, 0.2, 0.0, 7.0], [1, 0.6, 0.11, 9.0], [-1, 0.75, 0.23, 6.0], [1, 0.1, 0.36, 7.0],
		[-1, 0.45, 0.47, 10.0], [1, 0.85, 0.58, 6.0], [-1, 0.95, 0.69, 8.0], [1, 0.35, 0.81, 9.0], [-1, 0.05, 0.9, 6.0],
		[1, 0.5, 0.96, 7.0]]
	## Most the frame draws in at full tension (px each side, across and along).
	const TIGHTEN := Vector2(7.0, 5.0)
	var slot := Rect2()
	var flare := 0.0
	var wind := 0.0
	var clock := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## The frame now (drawn in by the wind-up's tension).
	func frame() -> Rect2:
		return slot.grow_individual(-TIGHTEN.x * wind, -TIGHTEN.y * wind, -TIGHTEN.x * wind, -TIGHTEN.y * wind)

	func _draw() -> void:
		var r := frame()
		var glow := 0.35 + 0.45 * flare + 0.55 * wind
		GiltDraw.shadow(self, r, Color(Gilt.GOLD_L, 0.18 * glow + 0.06), 18.0 + 10.0 * flare + 14.0 * wind, 0.0, 8.0)
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD_L, 0.9), 8.0, 2.0 + wind)
		GiltDraw.box(self, r.grow(-3.0), Color.TRANSPARENT, Color(Gilt.GOLD, 0.22 + 0.3 * maxf(flare, wind)), 6.0, 1.0)
		var cx := r.get_center().x
		_tri(Vector2(cx, r.position.y - 6.0 + 3.0 * wind), 1.0, glow)
		_tri(Vector2(cx, r.end.y + 6.0 - 3.0 * wind), -1.0, glow)
		if wind > 0.0:
			_shimmer(r)

	## The wind-up's rising shimmer: motes climbing both sides of the frame, quicker and brighter with the tension.
	func _shimmer(r: Rect2) -> void:
		var climb := clock * (0.7 + 1.1 * wind)
		for m in MOTES:
			var side := float(m[0])
			var ph := fposmod(climb + float(m[2]), 1.0)
			var x := (r.position.x if side < 0.0 else r.end.x) + side * (4.0 + 16.0 * float(m[1]))
			var y := r.end.y + 12.0 - (r.size.y + 36.0) * ph
			var a := wind * sin(ph * PI)
			CardSpinFx.sparkle(self, Vector2(x, y), float(m[3]) * (0.9 + 0.8 * wind), a, Color("f6dc9a"))

	## A gold triangle pointing at the strip (`dir` 1 = down, from above; -1 = up, from below), tip at `tip`.
	func _tri(tip: Vector2, dir: float, glow: float) -> void:
		var w := 13.0
		var h := 16.0
		var base := tip - Vector2(0, h * dir)
		for g in 3:
			var gg := float(g + 1) * 2.5
			draw_colored_polygon(PackedVector2Array([tip + Vector2(0, gg * dir * 0.6), base + Vector2(-w - gg, -gg * dir * 0.4),
				base + Vector2(w + gg, -gg * dir * 0.4)]), Color(Gilt.GOLD_L, 0.07 * glow))
		var pts := PackedVector2Array([tip, base + Vector2(-w, 0), base + Vector2(w, 0)])
		var top := Color("f6e2a8")
		var bot := Color("b07a3a")
		draw_polygon(pts, PackedColorArray([bot if dir > 0.0 else top, top if dir > 0.0 else bot, top if dir > 0.0 else bot]))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(Gilt.GOLD_L, 0.8), 1.0, true)


# ---------------------------------------------------------------------------------------------------------- title

## The result's title, letter by letter: each letter drops in, settling from a little larger (play), under a soft
## glow and a drop shadow; the fill is canvas_ui_spin_title (a finish gradient, the flowing rainbow for Holographic,
## a travelling glint for Foil and Gilded). Centred in its width; the line sits at the top of the rect.
class TitleLetters extends Control:
	const STAGGER := 0.045
	const LETTER_S := 0.42
	const DROP_PX := 22.0
	var text := ""
	var px := 56
	var finish := "common"
	var holo := 0.0
	var glow_col := Color(0, 0, 0, 0)
	## Seconds since play() (letters animate in over STAGGER * n + LETTER_S); a big number = all settled.
	var t := 100.0
	var still := false
	var fill: Control
	var _font: Font
	var _mat: ShaderMaterial
	var _xs: Array = []
	var _w := 0.0
	var _track := 12.0

	func _init(p_px: int = 56, track: float = 12.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		px = p_px
		_track = track
		_font = Gilt.font("h", 600, 0.0)
		fill = Control.new()
		fill.name = "Fill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mat = ShaderMaterial.new()
		_mat.shader = load(CardSpinFx.TITLE_SHADER)
		_mat.set_shader_parameter("rainbow", CardSpinFx.rainbow_tex())
		fill.material = _mat
		fill.draw.connect(_draw_fill)
		add_child(fill)

	## Shows `p_text` in the look of `p_finish` (settled; play() animates it in).
	func set_word(p_text: String, p_finish: String) -> void:
		text = p_text
		finish = p_finish
		holo = 1.0 if p_finish == "holo" else 0.0
		glow_col = CardSpinFx.TITLE_GLOW.get(p_finish, CardSpinFx.TITLE_GLOW["common"])
		var g: Array = CardSpinFx.TITLE_GRAD.get(p_finish, CardSpinFx.TITLE_GRAD["common"])
		_mat.set_shader_parameter("c0", g[0])
		_mat.set_shader_parameter("c1", g[1])
		_mat.set_shader_parameter("c2", g[2])
		_mat.set_shader_parameter("mid", 0.5)
		_mat.set_shader_parameter("holo", holo)
		var glint := Color(1, 1, 1, 0.0)
		match p_finish:
			"foil":
				glint = Color(1, 1, 1, 0.9)
			"gilded":
				glint = Color(1.0, 0.98, 0.88, 0.85)
			"holo":
				glint = Color(1, 1, 1, 0.55)
		_mat.set_shader_parameter("glint", glint)
		_xs.clear()
		var x := 0.0
		for i in text.length():
			_xs.append(x)
			x += _font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + _track
		_w = x - _track
		var asc := _font.get_ascent(px)
		_mat.set_shader_parameter("top", asc * 0.12)
		_mat.set_shader_parameter("height", asc * 0.95)
		_mat.set_shader_parameter("width", maxf(1.0, _w))
		queue_redraw()
		fill.queue_redraw()

	## The width of the line's ink (the tracking after the last letter excluded).
	func line_width() -> float:
		return _w

	func line_height() -> float:
		return _font.get_height(px)

	func play() -> void:
		t = 0.0 if not still else 100.0
		set_process(true)

	func settled() -> bool:
		return t >= STAGGER * text.length() + LETTER_S

	func _ready() -> void:
		set_process(true)

	func _process(delta: float) -> void:
		t += delta
		if not still:
			_mat.set_shader_parameter("flow", t)
			var period := 3.2
			var sweep := fposmod(t - 0.6, period) / 1.1 * 1.6 - 0.3
			_mat.set_shader_parameter("sweep", sweep)
		else:
			_mat.set_shader_parameter("sweep", -1.0)
		queue_redraw()
		fill.queue_redraw()

	## Letter `i`'s state now: [alpha, y offset, scale].
	func _letter(i: int) -> Array:
		if still:
			return [1.0, 0.0, 1.0]
		var k := clampf((t - STAGGER * float(i)) / LETTER_S, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		return [clampf(k * 2.2, 0.0, 1.0), -DROP_PX * (1.0 - e), 1.0 + 0.35 * (1.0 - e)]

	func _origin() -> Vector2:
		return Vector2((size.x - _w) / 2.0, _font.get_ascent(px))

	func _draw() -> void:
		var o := _origin()
		for i in text.length():
			var st := _letter(i)
			if float(st[0]) <= 0.0:
				continue
			var p := o + Vector2(float(_xs[i]), float(st[1]))
			_xf(p, i, float(st[2]))
			var ch := text[i]
			var a := float(st[0])
			for r in [14, 9, 5]:
				draw_string_outline(_font, Vector2.ZERO, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, r * 2, Color(glow_col, glow_col.a * 0.22 * a))
			draw_string(_font, Vector2(0, 4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.75 * a))
			draw_string_outline(_font, Vector2(0, 4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.3 * a))
		draw_set_transform(Vector2.ZERO)

	func _draw_fill() -> void:
		var o := _origin()
		for i in text.length():
			var st := _letter(i)
			if float(st[0]) <= 0.0:
				continue
			var p := o + Vector2(float(_xs[i]), float(st[1]))
			if is_equal_approx(float(st[2]), 1.0) and is_zero_approx(float(st[1])):
				fill.draw_set_transform(Vector2.ZERO)
				fill.draw_string(_font, p, text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, float(st[0])))
			else:
				_xf_on(fill, p, i, float(st[2]))
				fill.draw_string(_font, Vector2.ZERO, text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, float(st[0])))
		fill.draw_set_transform(Vector2.ZERO)

	func _xf(p: Vector2, i: int, s: float) -> void:
		_xf_on(self, p, i, s)

	## Places letter `i` at baseline point `p`, scaled `s` about its own centre.
	func _xf_on(ci: CanvasItem, p: Vector2, i: int, s: float) -> void:
		var w := _font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var c := p + Vector2(w / 2.0, -_font.get_ascent(px) * 0.35)
		ci.draw_set_transform(c - (c - p) * s, 0.0, Vector2(s, s))


# --------------------------------------------------------------------------------------------------------- ribbon

## A ribbon badge: the red NEW tab on a first variant (design: a tilted crimson pill, "NEW" in small caps) or the alt
## art's rarity sash (RARE / SUPER RARE / ULTRA RARE, a wider band in the rarity's colours; Ultra's rim turns through
## the rainbow).
class Ribbon extends Control:
	var title := "NEW"
	var px := 13
	var track := 3.0
	var fill := Color("b3262c")
	var edge := Color("ff8a7a")
	var rainbow := false
	var clock := 0.0

	func _init(p_title: String = "NEW", p_px: int = 13, p_track: float = 3.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		title = p_title
		px = p_px
		track = p_track

	func _process(delta: float) -> void:
		if rainbow and visible and not UIStyle.reduce_motion:
			clock += delta
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := minf(size.y / 2.0, 14.0)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 8.0, 3.0, rad)
		var e := CardSpinFx.rainbow_at(clock * 0.2) if rainbow else edge
		GiltDraw.shadow(self, r, Color(e, 0.35), 10.0, 0.0, rad)
		GiltDraw.box(self, r, fill, Color.TRANSPARENT, rad)
		# A lighter top half (the design's glossy tab).
		GiltDraw.box(self, Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, r.size.y * 0.45)), Color(1, 1, 1, 0.1),
			Color.TRANSPARENT, rad * 0.8)
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(e, 0.9), rad, 1.5)
		var f := Gilt.font("h", 700, track)
		var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := (size.x - tw + track) / 2.0
		var ty := size.y / 2.0 + (f.get_ascent(px) - f.get_descent(px)) / 2.0
		draw_string(f, Vector2(x, ty + 1.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.6))
		draw_string(f, Vector2(x, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("fff4e8"))


# ------------------------------------------------------------------------------------------------------ result fx

## The light show behind and around the result card, drawn every frame from its own clock (t = 0 at the flip):
## the glow, the halo hugging the card, the rays, the burst ring and flash, the burst of sparks, and sparkles.
## `tier` 0..3 escalates it; `alt` adds the alt art beat's second burst at `alt_at`.
class ResultFx extends Control:
	const STAGE := Vector2(1600, 1000)
	## Sparkles around the card: [x, y, size] on the 1600 x 1000 stage (design Sparkle).
	const SPARKS := [[560, 260, 22], [700, 200, 14], [1048, 300, 24], [480, 440, 12], [1120, 450, 14], [570, 620, 18],
		[1030, 600, 16], [920, 690, 10], [650, 690, 10], [1000, 210, 12], [460, 320, 10], [1150, 560, 10], [760, 180, 10],
		[860, 720, 12]]
	var card := Rect2(649, 232, 302, 453)
	var tier := 0
	var alt := false
	var alt_at := 1.3
	var t := -1.0
	var still := false
	var flash := 0.0
	## Burst particles: [angle, speed, size, hue, spin].
	var _parts: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = STAGE
		var rng := RandomNumberGenerator.new()
		rng.seed = 1210
		for i in 36:
			_parts.append([rng.randf() * TAU, rng.randf_range(260.0, 720.0), rng.randf_range(4.0, 10.0), rng.randf(), rng.randf_range(-6.0, 6.0)])

	## Starts the show (the flip): t = 0. Under `still` it is drawn settled.
	func start(p_tier: int, p_alt: bool, p_still: bool) -> void:
		tier = p_tier
		alt = p_alt
		still = p_still
		t = 6.0 if still else 0.0
		flash = 0.0 if still else [0.0, 0.18, 0.3, 0.55][clampi(tier, 0, 3)]
		set_process(not still)
		queue_redraw()

	## Raises the show to `p_tier` (the alt art beat) and flashes again.
	func escalate(p_tier: int) -> void:
		tier = maxi(tier, p_tier)
		if not still:
			flash = maxf(flash, 0.45)
		queue_redraw()

	func _process(delta: float) -> void:
		t += delta
		flash = maxf(0.0, flash - delta / 0.45)
		queue_redraw()

	static func _out(k: float) -> float:
		return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)

	func _ph(at: float, dur: float) -> float:
		return clampf((t - at) / maxf(0.001, dur), 0.0, 1.0)

	func _draw() -> void:
		if t < 0.0:
			return
		var c := card.get_center()
		var appear := 1.0 if still else _out(_ph(0.0, 0.7))
		var turn := 0.0 if still else t * TAU / 120.0
		match tier:
			0:
				_glow(c, Vector2(760, 640), Color(0.83, 0.69, 0.42, 0.13) * Color(1, 1, 1, appear))
			1:
				_glow(c, Vector2(980, 820), Color(0.72, 0.82, 1.0, 0.2 * appear))
				_rays(c, 28, deg_to_rad(0.5), turn, Color(0.86, 0.92, 1.0), 0.12 * appear, 900.0)
			2:
				_glow(c, Vector2(1200, 960), Color(1.0, 0.55, 0.25, 0.22 * appear))
				_glow(c, Vector2(700, 640), Color(0.96, 0.78, 0.4, 0.3 * appear))
				_rays(c, 36, deg_to_rad(1.4), turn, Color("f3dda4"), 0.15 * appear, 1100.0)
				_rays(c, 72, deg_to_rad(0.45), -turn * 0.6 + 0.04, Color("f3dda4"), 0.18 * appear, 1100.0)
			_:
				_holo_halo(c, appear)
				_rays(c, 44, deg_to_rad(0.35), turn, Color(1, 1, 1), 0.24 * appear, 1200.0)
				_rays(c, 22, deg_to_rad(1.6), -turn * 0.7, Color(1, 0.95, 1.0), 0.06 * appear, 1200.0)
		# The halo hugging the card (design box-shadow: Holographic pink left, cyan right).
		_card_halo(appear)
		# The burst ring at the flip (and again at the alt art beat).
		if tier >= 1:
			_ring(c, _ph(0.0, 0.8), tier)
		if alt:
			_ring(c, _ph(alt_at, 0.9), 3 if tier >= 3 else tier + 1)
		# Burst of sparks.
		if tier >= 2 and not still:
			_burst(c, t, tier)
		if alt and not still:
			_burst(c, t - alt_at, 3 if tier >= 3 else 2)
		# Sparkles twinkling around the card.
		var n: int = [0, 7, 11, 14][clampi(tier, 0, 3)]
		if alt:
			n = mini(SPARKS.size(), n + 3)
		for i in n:
			var sp: Array = SPARKS[i]
			var sk := 1.0 if still else _out(_ph(0.25 + 0.05 * i, 0.4))
			var tw := 1.0 if still else 0.5 + 0.5 * sin(t * TAU / (1.5 + 0.2 * (i % 5)) + float(i) * 1.7)
			var col := Color(1.0, 0.945, 0.784)
			match tier:
				1:
					col = Color(0.85, 0.93, 1.0) if i % 2 == 0 else Color(1, 1, 1)
				3:
					col = CardSpinFx.rainbow_at(float(i) / 7.0 + (0.0 if still else t * 0.05))
			CardSpinFx.sparkle(self, Vector2(float(sp[0]), float(sp[1])), float(sp[2]) * (0.75 + 0.4 * tw) * sk, sk * (0.45 + 0.55 * tw), col)
		if flash > 0.0:
			draw_rect(Rect2(Vector2(-400, -400), STAGE + Vector2(800, 800)), Color(1, 0.98, 0.95, flash * 0.5))

	func _glow(c: Vector2, sz: Vector2, col: Color) -> void:
		if col.a <= 0.0:
			return
		draw_texture_rect(CardSpinFx.radial(Color(col, 1.0)), Rect2(c - sz / 2.0, sz), false, Color(1, 1, 1, col.a))

	## The holographic halo: four coloured glows orbiting the card slowly (a swirling rainbow), over a violet base.
	func _holo_halo(c: Vector2, appear: float) -> void:
		_glow(c, Vector2(1500, 1100), Color(0.55, 0.4, 0.85, 0.22 * appear))
		var cols := [Color("ff6ae0"), Color("5ad0ff"), Color("ffb25a"), Color("6af0a0")]
		for i in cols.size():
			var a := (0.0 if still else t * 0.35) + TAU * float(i) / cols.size() + PI
			var p := c + Vector2(cos(a) * 250.0, sin(a) * 150.0)
			_glow(p, Vector2(820, 720), Color(cols[i], 0.3 * appear))

	func _card_halo(appear: float) -> void:
		var r := card
		match tier:
			0:
				GiltDraw.shadow(self, r, Color(0, 0, 0, 0.7 * appear), 30.0, 16.0, 10.0)
			1:
				GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6 * appear), 30.0, 16.0, 10.0)
				GiltDraw.shadow(self, r, Color(0.82, 0.9, 1.0, 0.35 * appear), 26.0, 0.0, 10.0)
			2:
				GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6 * appear), 30.0, 16.0, 10.0)
				GiltDraw.shadow(self, r, Color(1.0, 0.8, 0.4, 0.45 * appear), 30.0, 0.0, 10.0)
			_:
				var sh := 0.0 if still else sin(t * 1.3) * 4.0
				GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6 * appear), 30.0, 16.0, 10.0)
				GiltDraw.shadow(self, Rect2(r.position + Vector2(-8 + sh, 0), r.size), Color(1.0, 0.42, 0.88, 0.4 * appear), 30.0, 0.0, 10.0)
				GiltDraw.shadow(self, Rect2(r.position + Vector2(8 - sh, 0), r.size), Color(0.35, 0.82, 1.0, 0.4 * appear), 30.0, 0.0, 10.0)

	func _rays(c: Vector2, n: int, w: float, turn: float, col: Color, alpha: float, reach: float) -> void:
		if alpha <= 0.0:
			return
		var inner := 120.0
		for i in n:
			var a := turn + TAU * float(i) / float(n)
			var d0 := Vector2(cos(a - w / 2.0), sin(a - w / 2.0))
			var d1 := Vector2(cos(a + w / 2.0), sin(a + w / 2.0))
			var dm := Vector2(cos(a), sin(a))
			draw_polygon(PackedVector2Array([c + dm * inner, c + d0 * reach, c + d1 * reach]),
				PackedColorArray([Color(col, alpha), Color(col, 0.0), Color(col, 0.0)]))

	func _ring(c: Vector2, k: float, p_tier: int) -> void:
		if k <= 0.0 or k >= 1.0 or still:
			return
		var e := _out(k)
		var r := 140.0 + 420.0 * e
		var a := (1.0 - k) * 0.8
		var col := Color(0.86, 0.92, 1.0) if p_tier == 1 else (Color("f3dda4") if p_tier == 2 else CardSpinFx.rainbow_at(t * 0.3))
		for i in 4:
			draw_arc(c, r, 0.0, TAU, 128, Color(col, 0.08 * a), 3.0 + 6.0 * i, true)
		draw_arc(c, r, 0.0, TAU, 128, Color(col, a), 2.0, true)

	func _burst(c: Vector2, tt: float, p_tier: int) -> void:
		if tt <= 0.0 or tt > 1.4:
			return
		var k := tt / 1.4
		var n := 22 if p_tier == 2 else _parts.size()
		for i in n:
			var p: Array = _parts[i]
			var dist := float(p[1]) * _out(minf(1.0, tt / 0.9))
			var pos := c + Vector2(cos(float(p[0])), sin(float(p[0])) * 0.8) * dist + Vector2(0, 60.0 * k * k)
			var col := Color("f6d68a") if p_tier == 2 else CardSpinFx.rainbow_at(float(p[3]))
			var a := 1.0 - k
			var s := float(p[2]) * (1.0 - 0.4 * k)
			CardSpinFx.sparkle(self, pos, s * 1.8, a, col)
