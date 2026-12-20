class_name GiltDraw
extends RefCounted
## Static drawing primitives of the Gilt kit, shared by every Gilt control and the card painter:
## gradient diamonds, faded gold hairlines, textured panel fills, outlined boxes and soft glows.
## All take a CanvasItem so they draw into whatever control is painting.


## Gold gradient diamond centred at `c`, `w` wide and `h` tall (h defaults to w), light at the top,
## dark at the bottom, with a thin dark edge (giltlib `diamond`). `alpha` fades it; `cols` overrides
## the three gradient stops (e.g. an empty pip).
static func diamond(ci: CanvasItem, c: Vector2, w: float, h: float = -1.0, alpha: float = 1.0,
		cols: Array = [], edge: Color = Color("2a1c0c")) -> void:
	if h < 0.0:
		h = w
	var g: Array = cols if not cols.is_empty() else Gilt.GOLD_GRAD
	var pts := PackedVector2Array([c + Vector2(0, -h / 2.0), c + Vector2(w / 2.0, 0), c + Vector2(0, h / 2.0),
		c + Vector2(-w / 2.0, 0)])
	var top: Color = g[0]
	var mid: Color = g[1]
	var bot: Color = g[2]
	top.a *= alpha
	mid.a *= alpha
	bot.a *= alpha
	ci.draw_polygon(pts, PackedColorArray([top, mid, bot, mid]))
	var e := edge
	e.a *= alpha * 0.9
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	ci.draw_polyline(closed, e, maxf(0.6, w / 16.0), true)


## A 1 px-high horizontal hairline from `a` to `b` whose colour runs from `c0` (left) to `c1` (right).
static func hline(ci: CanvasItem, a: Vector2, b: Vector2, c0: Color, c1: Color, thick: float = 1.0) -> void:
	var h := thick / 2.0
	var pts := PackedVector2Array([Vector2(a.x, a.y - h), Vector2(b.x, b.y - h), Vector2(b.x, b.y + h),
		Vector2(a.x, a.y + h)])
	ci.draw_polygon(pts, PackedColorArray([c0, c1, c1, c0]))


## Vertical hairline from `a` (top, colour c0) to `b` (bottom, colour c1).
static func vline(ci: CanvasItem, a: Vector2, b: Vector2, c0: Color, c1: Color, thick: float = 1.0) -> void:
	var h := thick / 2.0
	var pts := PackedVector2Array([Vector2(a.x - h, a.y), Vector2(a.x + h, a.y), Vector2(b.x + h, b.y),
		Vector2(b.x - h, b.y)])
	ci.draw_polygon(pts, PackedColorArray([c0, c0, c1, c1]))


## Fills `rect` with a fade from `left` to `right` (the gold wash of a lit row or tile).
static func wash(ci: CanvasItem, rect: Rect2, left: Color, right: Color) -> void:
	ci.draw_polygon(_corners(rect), PackedColorArray([left, right, right, left]))


## Fills `rect` with a fade from `top` to `bottom`.
static func wash_down(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(_corners(rect), PackedColorArray([top, top, bottom, bottom]))


static func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


## An empty pip: a dark diamond `px` wide with a dim gold edge (GiltDraw.diamond is the filled one).
static func empty_pip(ci: CanvasItem, c: Vector2, px: float, alpha: float = 1.0, edge: Color = Gilt.GOLD_D) -> void:
	diamond(ci, c, px, px, alpha, [Gilt.PIP_DARK, Gilt.PIP_DARK, Gilt.PIP_DARK], edge)


## The gold check badge centred at `c`: a `px` disc in the gold gradient with a dark edge and a dark check, over a soft
## drop shadow.
static func check_badge(ci: CanvasItem, c: Vector2, px: float = 24.0) -> void:
	var r := px / 2.0
	ci.draw_circle(c + Vector2(0, 1.5), r + 1.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	var n := 40
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := c + Vector2(cos(a), sin(a)) * r
		pts.append(p)
		cols.append(Gilt.gold_at(clampf((p.y - (c.y - r)) / (2.0 * r), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)
	ci.draw_arc(c, r - 0.5, 0.0, TAU, 48, Color("2a1c0c"), 1.0, true)
	var ic := Gilt.icon("check")
	if ic != null:
		var s := px * 0.58
		ci.draw_texture_rect(ic, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color("2a1c0c"))


## A 1 px dashed outline round `rect`, 4 px dashes.
static func dashed_box(ci: CanvasItem, rect: Rect2, col: Color, antialiased: bool = false) -> void:
	var pts := _corners(rect)
	for i in 4:
		ci.draw_dashed_line(pts[i], pts[(i + 1) % 4], col, 1.0, 4.0, true, antialiased)


## The 2 px ring of a "Best of n" dial round `c`, pale gold at the top shading to bronze at the bottom, in `n` steps.
static func dial_ring(ci: CanvasItem, c: Vector2, r: float, n: int) -> void:
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		# sin() of the mid angle runs -1 at the top to +1 at the bottom (y grows downwards).
		var col := Gilt.GOLD_L.lerp(Gilt.GOLD_GRAD[2], clampf((sin((a0 + a1) / 2.0) + 1.0) / 2.0, 0.0, 1.0))
		ci.draw_arc(c, r - 1.0, a0, a1 + 0.002, 2, col, 2.0, true)


## A soft round glow of colour `c`: full at the centre, gone at the edge (shared: never change it).
static func glow(c: Color) -> GradientTexture2D:
	return RadialTexture.of([c, Color(c, c.a * 0.35), Color(c, 0.0)], [0.0, 0.45, 1.0], 512)


## A round glow filling `rect` (a CSS radial gradient): `colors` at `offsets` from the centre (0) to the edge (1).
static func glow_rect(node_name: String, area: Rect2, colors: Array, offsets: Array) -> TextureRect:
	var cols: Array[Color] = []
	cols.assign(colors)
	var offs: Array[float] = []
	offs.assign(offsets)
	var t := RadialTexture.rect(RadialTexture.of(cols, offs, 512))
	t.name = node_name
	t.position = area.position
	t.size = area.size
	return t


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


## The Gilt Rule (giltlib `rule`): hairline, centre diamond, hairline, across `rect` (vertically centred).
## fade_l / fade_r fade the outer ends to transparent.
static func rule(ci: CanvasItem, rect: Rect2, fade_l: bool = true, fade_r: bool = true, d: float = 9.0,
		gap: float = 6.0, col: Color = Color(0.831, 0.686, 0.416, 0.8), alpha: float = 1.0) -> void:
	var y := rect.position.y + rect.size.y / 2.0
	var cx := rect.position.x + rect.size.x / 2.0
	var c := col
	c.a *= alpha
	var clear := Color(c, 0.0)
	hline(ci, Vector2(rect.position.x, y), Vector2(cx - d / 2.0 - gap, y), clear if fade_l else c, c)
	hline(ci, Vector2(cx + d / 2.0 + gap, y), Vector2(rect.end.x, y), c, clear if fade_r else c)
	diamond(ci, Vector2(cx, y), d, d, alpha)


## Rounded box: optional fill, 1 px outline inset by half a pixel (CSS outline-offset -0.5px).
static func box(ci: CanvasItem, rect: Rect2, fill: Color, border: Color = Color.TRANSPARENT, radius: float = 3.0,
		width: float = 1.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.draw_center = fill.a > 0.0
	sb.border_color = border
	sb.set_border_width_all(int(round(width)) if border.a > 0.0 else 0)
	sb.set_corner_radius_all(int(round(radius)))
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.6
	ci.draw_style_box(sb, rect)


## Soft outer glow / drop shadow behind `rect` (CSS box-shadow 0 dy blur col).
static func shadow(ci: CanvasItem, rect: Rect2, col: Color, blur: float, dy: float = 0.0, radius: float = 4.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.bg_color = Color(0, 0, 0, 0)
	sb.shadow_color = col
	sb.shadow_size = int(round(blur))
	sb.shadow_offset = Vector2(0, dy)
	sb.set_corner_radius_all(int(round(radius)))
	# A shadow needs a drawn box: draw a fully transparent centre with the shadow around it.
	sb.draw_center = true
	ci.draw_style_box(sb, rect)


## Panel surface (giltlib `panel`): `fill`, the greyscale leather blended in at `grain`, 1 px gold line.
static func panel(ci: CanvasItem, rect: Rect2, fill: Color = Gilt.PANEL_FILL, grain: float = 0.14,
		border: Color = Gilt.LINE, radius: float = 4.0) -> void:
	box(ci, rect, fill, Color.TRANSPARENT, radius)
	if grain > 0.0:
		leather(ci, rect.grow(-1.0), grain)
	if border.a > 0.0:
		box(ci, rect, Color.TRANSPARENT, border, radius)


## The leather grain stretched to cover `rect` (the design scales the texture over the panel), at `alpha`.
static func leather(ci: CanvasItem, rect: Rect2, alpha: float) -> void:
	var t := Gilt.leather()
	if t == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var ts := Vector2(t.get_size())
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y) * 1.12
	var src_sz := rect.size / k
	var src := Rect2((ts - src_sz) / 2.0, src_sz)
	ci.draw_texture_rect_region(t, rect, src, Color(1, 1, 1, alpha))


## Top and bottom centre ornament diamonds of a framed panel (10 px, straddling the edge).
static func ornaments(ci: CanvasItem, rect: Rect2, d: float = 10.0, top: bool = true, bottom: bool = true) -> void:
	var cx := rect.position.x + rect.size.x / 2.0
	if top:
		diamond(ci, Vector2(cx, rect.position.y), d)
	if bottom:
		diamond(ci, Vector2(cx, rect.end.y), d)


## Draws `tex` stretched into `rect` (no-op when null).
static func tex(ci: CanvasItem, t: Texture2D, rect: Rect2, mod: Color = Color.WHITE) -> void:
	if t != null:
		ci.draw_texture_rect(t, rect, false, mod)


## `tex` fitted inside `rect` keeping its aspect ratio, centred.
static func tex_fit(ci: CanvasItem, t: Texture2D, rect: Rect2, mod: Color = Color.WHITE) -> void:
	if t == null:
		return
	var ts := Vector2(t.get_size())
	var k := minf(rect.size.x / ts.x, rect.size.y / ts.y)
	var sz := ts * k
	ci.draw_texture_rect(t, Rect2(rect.position + (rect.size - sz) / 2.0, sz), false, mod)


## `tex` scaled to cover `rect` (cropping the overflow equally), the CSS background-size: cover.
static func tex_cover(ci: CanvasItem, t: Texture2D, rect: Rect2, mod: Color = Color.WHITE, focus: Vector2 = Vector2(0.5, 0.5)) -> void:
	if t == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var ts := Vector2(t.get_size())
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var src_sz := rect.size / k
	var src := Rect2((ts - src_sz) * focus, src_sz)
	ci.draw_texture_rect_region(t, rect, src, mod)


## Text drawn with the design's soft drop shadow, left-aligned at baseline `pos`.
static func text(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int, col: Color, shadow_a: float = 0.85,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	if shadow_a > 0.0:
		ci.draw_string(f, pos + Vector2(0, 2), s, align, width, size, Color(0, 0, 0, shadow_a * 0.6))
		ci.draw_string(f, pos + Vector2(0, 1), s, align, width, size, Color(0, 0, 0, shadow_a * 0.5))
	ci.draw_string(f, pos, s, align, width, size, col)


## Text centred horizontally and vertically in `rect` (single line).
static func text_centered(ci: CanvasItem, f: Font, rect: Rect2, s: String, size: int, col: Color, shadow_a: float = 0.85) -> void:
	var asc := f.get_ascent(size)
	var desc := f.get_descent(size)
	var y := rect.position.y + (rect.size.y - (asc + desc)) / 2.0 + asc
	text(ci, f, Vector2(rect.position.x, y), s, size, col, shadow_a, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
