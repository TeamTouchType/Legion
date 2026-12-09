class_name GiltAvatar
extends Control
## Round portrait with a 1.5 px gold ring (profile, lobby seats). `focus_y` picks which part of a tall
## portrait shows (0 top .. 1 bottom); card art faces sit near the top. Card art is zoomed in on the face
## (DEFAULT_ZOOM); a texture that is already a face (a Steam avatar) carries the meta ZOOM_META = 1.0.

## Texture meta: how far to zoom into the texture (1.0 = the whole texture fills the circle).
const ZOOM_META := &"avatar_zoom"
## Zoom of a texture without ZOOM_META (card art: in on the face).
const DEFAULT_ZOOM := 1.6

var texture: Texture2D
var focus_y := 0.22
var ring := Gilt.GOLD


func _init(tex: Texture2D = null, px: float = 44.0) -> void:
	texture = tex
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	var n := 48
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	draw_circle(c, r, Color("0f0c0b"))
	if texture != null:
		var ts := Vector2(texture.get_size())
		var k := maxf(size.x / ts.x, size.y / ts.y) * float(texture.get_meta(ZOOM_META, DEFAULT_ZOOM))
		var vis := size / (ts * k)
		var off := Vector2((1.0 - vis.x) / 2.0, clampf(focus_y - vis.y / 2.0, 0.0, 1.0 - vis.y))
		for i in n:
			var a := TAU * float(i) / float(n)
			var p := c + Vector2(cos(a), sin(a)) * (r - 0.5)
			pts.append(p)
			uvs.append(off + (p / size) * vis)
		draw_colored_polygon(pts, Color.WHITE, uvs, texture)
	draw_arc(c, r - 0.75, 0.0, TAU, 64, ring, 1.5, true)
