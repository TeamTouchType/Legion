class_name CardGeometry
extends RefCounted
## Pure polygon helpers for the drawn cards (no drawing, no state): regular polygons, rounded rects, outward
## offsets, closed polylines, and the texture coordinates of an outline.


## Regular `n`-gon of radius `r` around `c`, first vertex at angle `rot`.
static func poly(c: Vector2, r: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := rot + float(i) * TAU / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


## Pushes every point away from `c` by `amount` (negative = inward).
static func grow_pts(pts: PackedVector2Array, c: Vector2, amount: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - c).normalized() * amount)
	return out


## Outline of `rect` with its corners rounded to `rad` (each corner `seg` segments), clockwise from
## the top-left corner's top end. A `rad` of 0 is the plain rectangle.
static func round_rect_pts(rect: Rect2, rad: float, seg: int = 5) -> PackedVector2Array:
	var r := clampf(rad, 0.0, minf(rect.size.x, rect.size.y) / 2.0)
	var pts := PackedVector2Array()
	var centres := [Vector2(rect.end.x - r, rect.position.y + r), Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r), Vector2(rect.position.x + r, rect.position.y + r)]
	for k in 4:
		var a0 := -PI / 2.0 + float(k) * PI / 2.0
		for i in seg + 1:
			var a := a0 + float(i) / float(seg) * PI / 2.0
			pts.append((centres[k] as Vector2) + Vector2(cos(a), sin(a)) * r)
	return pts


## Copy of `pts` with the first point appended, for drawing a closed outline with draw_polyline.
static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array(pts)
	o.append(pts[0])
	return o


## The part (0..1) of a texture `tex` px large that covers a `dst`-sized box without stretching it: the overflow is
## cropped about `focus` (0..1 of the spare length; the middle by default).
static func cover_uv(tex: Vector2, dst: Vector2, focus: Vector2 = Vector2(0.5, 0.5)) -> Rect2:
	var k := maxf(dst.x / tex.x, dst.y / tex.y)
	var vis := dst / (tex * k)
	return Rect2((Vector2.ONE - vis) * focus, vis)


## Texture coordinates of the outline `pts` in `rect` for the part `uv` (0..1) of a texture laid over the whole rect.
static func uvs_in(pts: PackedVector2Array, rect: Rect2, uv: Rect2 = Rect2(0, 0, 1, 1)) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(uv.position + ((p - rect.position) / rect.size) * uv.size)
	return out
