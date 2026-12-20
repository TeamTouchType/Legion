class_name CardJewel
extends RefCounted
## A gem's metal setting, its drop shadow and its glint, for the Type pip (TypeIcons) and the tick medallion: drawing
## helpers on any CanvasItem, every shape a closed outline (CardGeometry).
##
## Light falls from the upper left (LIGHT), as on the AP gems and the HP vial. A setting is a gilded band (bright at the
## top, bronze at the foot) with a dark outline and an inner shadow line. No textures, no shaders.

const LIGHT := Vector2(-0.6, -0.8)
## Gilded setting: top, middle and foot colours, and the dark outline round it.
const METAL_HI := Color("fbe7a8")
const METAL := Color("d4a64a")
const METAL_LO := Color("9a7038")
const METAL_EDGE := Color(0.06, 0.04, 0.02, 0.95)
## The darkest a gem's facets get (also its girdle edge).
const GEM_EDGE := Color(0.07, 0.04, 0.03, 0.95)


## A gilded band filling `outer` (closed outline around `c`) `width` px deep: dark outline, a
## vertical metal gradient, a fine highlight along the lit upper edge and a shadow line on the inside.
## Returns the band's inner outline (where the gem sits).
static func setting(ci: CanvasItem, outer: PackedVector2Array, c: Vector2, width: float, s: float) -> PackedVector2Array:
	ci.draw_colored_polygon(CardGeometry.grow_pts(outer, c, maxf(0.8, 0.8 * s)), METAL_EDGE)
	var top := INF
	var bot := -INF
	for p in outer:
		top = minf(top, p.y)
		bot = maxf(bot, p.y)
	var cols := PackedColorArray()
	for p in outer:
		var t := clampf((p.y - top) / maxf(1.0, bot - top), 0.0, 1.0)
		cols.append(METAL_HI.lerp(METAL, minf(1.0, t * 1.4)).lerp(METAL_LO, maxf(0.0, t * 1.4 - 0.7)))
	ci.draw_polygon(outer, cols)
	# Polygons are not anti-aliased: a fine AA stroke on the outline smooths the silhouette.
	ci.draw_polyline(CardGeometry.closed(CardGeometry.grow_pts(outer, c, 0.55 * s)), METAL_EDGE, 1.0, true)
	var inner := CardGeometry.grow_pts(outer, c, -width)
	_lit_edge(ci, CardGeometry.grow_pts(outer, c, -0.45 * s), c, Color(1, 0.97, 0.85, 0.7), maxf(0.7, 0.6 * s))
	ci.draw_polyline(CardGeometry.closed(CardGeometry.grow_pts(inner, c, 0.25 * s)), Color(0, 0, 0, 0.45), maxf(0.6, 0.55 * s), true)
	return inner


## A soft shadow under the closed outline `pts` (around `c`), cast down `1.4 s` px.
static func drop_shadow(ci: CanvasItem, pts: PackedVector2Array, c: Vector2, s: float, a: float = 0.42) -> void:
	var off := Vector2(0, 1.4 * s)
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + off)
	ci.draw_colored_polygon(CardGeometry.grow_pts(sh, c + off, 0.9 * s), Color(0, 0, 0, a))


## A white glint: a dot with a short horizontal flare, `a` its alpha.
static func sparkle(ci: CanvasItem, p: Vector2, r: float, a: float) -> void:
	ci.draw_circle(p, r * 0.55, Color(1, 1, 1, a), true, -1.0, true)
	ci.draw_line(p + Vector2(-r * 1.3, 0), p + Vector2(r * 1.3, 0), Color(1, 1, 1, a * 0.55), maxf(1.0, r * 0.35), true)
	ci.draw_line(p + Vector2(0, -r), p + Vector2(0, r), Color(1, 1, 1, a * 0.4), maxf(1.0, r * 0.3), true)


## The rim of `pts` stroked in `col`, strongest where it faces the light and fading out elsewhere:
## one continuous AA polyline with per-point alpha (separate segments left notches at the joins).
static func _lit_edge(ci: CanvasItem, pts: PackedVector2Array, c: Vector2, col: Color, w: float) -> void:
	var light := LIGHT.normalized()
	var cols := PackedColorArray()
	for p in pts:
		var lit := clampf(((p - c).normalized().dot(light) - 0.1) * 1.4, 0.0, 1.0)
		cols.append(Color(col, col.a * lit))
	cols.append(cols[0])
	ci.draw_polyline_colors(CardGeometry.closed(pts), cols, w, true)
