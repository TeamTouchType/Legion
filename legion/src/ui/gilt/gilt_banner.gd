class_name GiltBanner
extends BaseButton
## A hanging cloth banner that is a menu choice (owner designs play.png and online.png, 6 Dec 2026):
## a gold rod with diamond finials, a dark cloth ending in a point (with a gold diamond on the tip),
## tinted from the top in the choice's colour, a thin gold edge and an inner line 7 px inside. On the
## cloth, centred: an italic eyebrow ("LEARN"), the Cinzel title ("TUTORIAL"), the framed art with a
## round icon medallion, the description and, near the point, a footer with live data ("3 friends
## online").
##
## At rest the banner hangs a little dimmed (REST_ALPHA, 90 %) with a dark drop shadow. Hovered or focused (owner B9, 7 Dec
## 2026) it unfurls a little further: the gold rod holds still while the cloth, and everything on it,
## lengthens UNFURL px downward (eased); it is lit fully, its tint grows brighter, it gets the brighter
## gold edge and glows in its tint (keyboard focus shows the same). Clicking it emits `pressed`.
##
##   var b := GiltBanner.new("Learn", "Tutorial", art, "graduation-cap", "Learn the field...",
##       "Recommended first", Color("7bd08f"))

## Design geometry (play.png 308 x 676; online.png 358 x 676 with a 274 px square art).
const H := 676.0
const CLOTH_INSET := 14.0      # cloth left/right of the rod ends
const CLOTH_TOP := 16.0        # cloth top at rest (the rod sits at 10)
const ROD_Y := 10.0
const ROD_H := 7.0
const CLOTH_LEN := 646.0       # cloth length at rest (top to the point)
const POINT := 46.0            # depth of the cloth's point below its straight sides
const INNER := 7.0             # inner line inset
const CONTENT_TOP := 46.0
const CONTENT_PAD := 24.0
const GAP := 18.0
const FOOT_Y := 582.0
## How much further the cloth unrolls from the rod when hot (B9; drawn below the control's rect).
const UNFURL := 18.0
## Hot ease in / out (s).
const UNFURL_IN := 0.26
const UNFURL_OUT := 0.3
## At rest the banner is lit to this share (owner, 7 Dec 2026: brighter at rest, up from 0.78).
const REST_ALPHA := 0.9
const MEDAL := 48.0
const ICON := 22.0
const DESC_PX := 16
const DESC_LEAD := 22.0

const CLOTH := Color("14100d")
const EDGE := Color(0.788, 0.631, 0.369, 0.7)        # #c9a15e b3
const EDGE_HI := Color("f3dda4")
const INNER_LINE := Color(0.788, 0.631, 0.369, 0.22)
const ART_EDGE := Color(0.831, 0.686, 0.416, 0.8)    # #D4AF6Acc
const ART_TRIM := Color(0.953, 0.867, 0.643, 0.333)  # #F3DDA455
const MEDAL_FILL := Color(0.051, 0.043, 0.039, 0.9)  # #0D0B0Ae6
## The tint wash from the cloth's top (alpha at rest / hot) and at its low end (B9: brighter when hot; owner,
## 7 Dec 2026: brighter at rest too, up from 0.188 / 0.031).
const TINT_TOP := Vector2(0.27, 0.41)
const TINT_LOW := Vector2(0.05, 0.07)
## The hot glow's strength (B9: brighter).
const GLOW := 0.4
## Share of the art's width left out at its sides and top (see art_region).
const ART_CUT := 0.012

var eyebrow := ""
var title := ""
var art: Texture2D
var icon_name := ""
var description := "":
	set(v):
		description = v
		queue_redraw()
## The live line near the point ("3 friends online", "Record 8 – 14").
var footer := "":
	set(v):
		footer = v
		queue_redraw()
var tint := Gilt.GOLD
var art_size := Vector2(224, 258)
## Where the art is cut from when it covers its frame (GiltDraw.tex_cover's focus). Owner, 9 Dec 2026, batch 4
## ("make sure the top of the image is aligned with the top of the space"): the art is scaled to cover the
## frame and its top edge meets the frame's top; any surplus is cut from the bottom (and evenly from the sides).
var art_focus := Vector2(0.5, 0.0)
## Hover / focus state 0..1 (animated): the unfurl, the light and the glow.
var lift := 0.0
var _tw: Tween
var _hot := false


func _init(p_eyebrow: String = "", p_title: String = "", p_art: Texture2D = null, p_icon: String = "",
		p_desc: String = "", p_footer: String = "", p_tint: Color = Gilt.GOLD, p_width: float = 308.0,
		p_art_size: Vector2 = Vector2(224, 258)) -> void:
	eyebrow = p_eyebrow
	title = p_title
	art = p_art
	icon_name = p_icon
	description = p_desc
	footer = p_footer
	tint = p_tint
	art_size = p_art_size
	custom_minimum_size = Vector2(p_width, H)
	size = custom_minimum_size
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	self_modulate.a = REST_ALPHA
	mouse_entered.connect(func(): set_hot(true))
	mouse_exited.connect(func(): set_hot(has_focus()))
	focus_entered.connect(func(): set_hot(true))
	focus_exited.connect(func(): set_hot(is_hovered()))


## Unfurls and lights the banner (hover, keyboard focus, or a screenshot run).
func set_hot(on: bool) -> void:
	if on == _hot:
		return
	_hot = on
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var to := 1.0 if on else 0.0
	if UIStyle.reduce_motion or not is_inside_tree():
		_set_lift(to)
		return
	_tw = create_tween()
	_tw.tween_method(_set_lift, lift, to, UIStyle.dur(UNFURL_IN if on else UNFURL_OUT)).set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT if on else Tween.EASE_IN_OUT)


## True while hot (hovered or focused).
func is_hot() -> bool:
	return _hot


func _set_lift(k: float) -> void:
	lift = k
	self_modulate.a = lerpf(REST_ALPHA, 1.0, k)
	queue_redraw()


## The cloth outline (pentagon) for a cloth of width `w` whose top-left is `o`; inset `d` px.
static func cloth_points(o: Vector2, w: float, h: float, d: float = 0.0) -> PackedVector2Array:
	var point := POINT * (w - 2.0 * d) / w
	var side := h - POINT - d * 0.5
	return PackedVector2Array([o + Vector2(d, d), o + Vector2(w - d, d), o + Vector2(w - d, side),
		o + Vector2(w / 2.0, side + point), o + Vector2(d, side)])


func _cloth_w() -> float:
	return size.x - 2.0 * CLOTH_INSET


## The cloth's length now (646 at rest, UNFURL more when hot).
func cloth_length() -> float:
	return CLOTH_LEN + UNFURL * lift


func _draw() -> void:
	var k := lift
	var down := UNFURL * k
	var w := _cloth_w()
	var ch := cloth_length()
	var o := Vector2(CLOTH_INSET, CLOTH_TOP)
	var pts := cloth_points(o, w, ch)
	_shadow(pts, k)
	# Cloth: dark fill, the leather grain, the tint from the top.
	draw_colored_polygon(pts, CLOTH)
	_grain(pts, o, Vector2(w, ch))
	var top := Color(tint, lerpf(TINT_TOP.x, TINT_TOP.y, k))
	var low := Color(tint, lerpf(TINT_LOW.x, TINT_LOW.y, k))
	var cols := PackedColorArray()
	for p in pts:
		var t := clampf((p.y - o.y) / (ch * 0.7), 0.0, 1.0)
		cols.append(top.lerp(low, t))
	draw_polygon(pts, cols)
	# Edge and inner line.
	var ring := PackedVector2Array(pts)
	ring.append(pts[0])
	draw_polyline(ring, EDGE.lerp(EDGE_HI, k), lerpf(1.2, 2.0, k), true)
	var inner := cloth_points(o, w, ch, INNER)
	inner.append(inner[0])
	draw_polyline(inner, INNER_LINE, 1.0, true)
	_rod(ROD_Y)
	_content(o.y + down + CONTENT_TOP - CLOTH_TOP - 3.0, k)
	var fy := FOOT_Y + down
	var lf := Gilt.label_font(1.5)
	draw_string(lf, Vector2(CLOTH_INSET, fy + lf.get_ascent(13)), footer, HORIZONTAL_ALIGNMENT_CENTER, w, 13,
		Gilt.DIM.lerp(Gilt.GOLD_L, k))
	GiltDraw.diamond(self, Vector2(size.x / 2.0, o.y + ch), 18.0)


## The drop shadow at rest (0 18px 15px #000000cc) turning into the tint glow (0 0 17px tint 33 %).
func _shadow(pts: PackedVector2Array, k: float) -> void:
	var dark := Color(0, 0, 0, 0.8 * (1.0 - k))
	var glow := Color(tint, GLOW * k)
	var steps := 8
	for i in range(steps, 0, -1):
		var grow := float(i) * 2.0
		var a := 1.0 / float(steps) * 0.55
		if dark.a > 0.0:
			for poly in Geometry2D.offset_polygon(_moved(pts, Vector2(0, 18.0 * (1.0 - k))), grow - 4.0):
				draw_colored_polygon(poly, Color(dark, dark.a * a))
		if glow.a > 0.0:
			for poly in Geometry2D.offset_polygon(pts, grow):
				draw_colored_polygon(poly, Color(glow, glow.a * a * 1.4))


static func _moved(pts: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + d)
	return out


## The greyscale leather blended into the cloth at low strength (the design's luminosity texture).
func _grain(pts: PackedVector2Array, o: Vector2, sz: Vector2) -> void:
	var t := Gilt.leather()
	if t == null:
		return
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - o) / maxf(sz.x, sz.y) * 0.9)
	draw_colored_polygon(pts, Color(0.75, 0.66, 0.55, 0.16), uvs, t)


static var _rod_tex: GradientTexture2D


static func _rod_grad() -> GradientTexture2D:
	if _rod_tex == null:
		_rod_tex = Gilt.vgrad([Color("f6e2a8"), Color("a87b3e")])
	return _rod_tex


## The gold rod with its diamond finials.
func _rod(y: float) -> void:
	var r := Rect2(0, y, size.x, ROD_H)
	GiltDraw.shadow(self, Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.67), 6.0, 0.0, 3.5)
	draw_texture_rect(_rod_grad(), r.grow(-0.4), false)
	GiltDraw.box(self, r, Color.TRANSPARENT, Color("2a1c0c"), 3.5, 1.0)
	GiltDraw.diamond(self, Vector2(0, y + ROD_H / 2.0), 12.0)
	GiltDraw.diamond(self, Vector2(size.x, y + ROD_H / 2.0), 12.0)


func _content(y0: float, k: float) -> void:
	var w := _cloth_w() - 2.0 * CONTENT_PAD
	var x0 := CLOTH_INSET + CONTENT_PAD
	var y := y0
	var lf := Gilt.label_font(4.0)
	var hf := Gilt.heading_font(3.0)
	var eb := eyebrow.to_upper()
	draw_string(lf, Vector2(x0 + 2.0, y + lf.get_ascent(12)), eb, HORIZONTAL_ALIGNMENT_CENTER, w, 12, Gilt.GOLD.lerp(Gilt.GOLD_L, k))
	y += lf.get_height(12) + GAP
	GiltDraw.text(self, hf, Vector2(x0 + 1.5, y + hf.get_ascent(24)), title.to_upper(), 24, Gilt.IVORY.lerp(Gilt.GOLD_L, k), 0.85,
		HORIZONTAL_ALIGNMENT_CENTER, w)
	y += hf.get_height(24) + GAP - 1.0
	var ar := Rect2(Vector2((size.x - art_size.x) / 2.0, y), art_size)
	_art(ar, k)
	y += art_size.y + GAP
	var bf := Gilt.body_font()
	for line in balanced_lines(description, bf, DESC_PX, w):
		var by := y + (DESC_LEAD - bf.get_height(DESC_PX)) / 2.0 + bf.get_ascent(DESC_PX)
		draw_string(bf, Vector2(x0, by), line, HORIZONTAL_ALIGNMENT_CENTER, w, DESC_PX, Gilt.PARCH)
		y += DESC_LEAD


## The framed art: shadow, cover-cropped picture (top-aligned, `art_focus`), bottom darkening, inner shadow, gold edge, inner trim
## and the icon medallion near the bottom.
func _art(r: Rect2, k: float) -> void:
	GiltDraw.shadow(self, Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.7), 16.0, 0.0, 3.0)
	GiltDraw.box(self, r, Color("0f0c0b"), Color.TRANSPARENT, 3.0)
	if art != null:
		draw_texture_rect_region(art, r.grow(-1.0), GiltBanner.art_region(Vector2(art.get_size()), r.grow(-1.0).size, art_focus))
	# linear-gradient(180deg, transparent 55%, #0B0908b3 100%)
	var g0 := Color(0.043, 0.035, 0.031, 0.0)
	var g1 := Color(0.043, 0.035, 0.031, 0.7)
	var ym := r.position.y + r.size.y * 0.55
	draw_polygon(PackedVector2Array([Vector2(r.position.x, ym), Vector2(r.end.x, ym), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([g0, g0, g1, g1]))
	# inset 0 0 24px #000000b3
	for i in 8:
		var d := float(i) * 3.0
		GiltDraw.box(self, r.grow(-d - 1.0), Color.TRANSPARENT, Color(0, 0, 0, 0.7 * pow(1.0 - float(i) / 8.0, 2.0) * 0.45), 3.0, 3.0)
	GiltDraw.box(self, r.grow(-5.0), Color.TRANSPARENT, ART_TRIM, 2.0)
	GiltDraw.box(self, r, Color.TRANSPARENT, ART_EDGE.lerp(EDGE_HI, k), 3.0, 1.5)
	var mc := Vector2(r.get_center().x, r.end.y - 34.0)
	draw_circle(mc, MEDAL / 2.0, MEDAL_FILL)
	draw_arc(mc, MEDAL / 2.0 - 0.6, 0.0, TAU, 64, Gilt.GOLD_HI, 1.2, true)
	var ic := Gilt.icon(icon_name)
	if ic != null:
		draw_texture_rect(ic, Rect2(mc - Vector2(ICON, ICON) / 2.0, Vector2(ICON, ICON)), false, Gilt.GOLD_L)


## The part of an art of `tex_size` px drawn into a frame of `frame` px: the cover crop at `focus` (batch 4: the
## top), less ART_CUT of the art's width at each side and at the top (some card art has a pale line at an
## edge), keeping the frame's aspect.
static func art_region(tex_size: Vector2, frame: Vector2, focus: Vector2) -> Rect2:
	var k := maxf(frame.x / tex_size.x, frame.y / tex_size.y)
	var src := frame / k
	var trim := tex_size.x * ART_CUT
	var shrink := minf((src.x - 2.0 * trim) / src.x, (src.y - trim) / src.y)
	var sz := src * shrink
	var pos := Vector2((tex_size.x - sz.x) * focus.x, trim + maxf(0.0, tex_size.y - trim - sz.y) * focus.y)
	return Rect2(pos, sz)


## `s` in as few lines as wrap_lines gives at `w`, but with the lines as even as they go (owner, 9 Dec 2026,
## batch 4, design review M7: no word left alone on the last line): the narrowest width that keeps the line count.
static func balanced_lines(s: String, f: Font, px: int, w: float) -> PackedStringArray:
	var lines := wrap_lines(s, f, px, w)
	if lines.size() < 2:
		return lines
	var lo := w * 0.3
	var hi := w
	for i in 14:
		var mid := (lo + hi) / 2.0
		if wrap_lines(s, f, px, mid).size() > lines.size():
			lo = mid
		else:
			hi = mid
	return wrap_lines(s, f, px, hi)


## `s` broken into lines no wider than `w` at `px` (greedy, by words).
static func wrap_lines(s: String, f: Font, px: int, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in s.split(" ", false):
		var t := word if line == "" else line + " " + word
		if line != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out
