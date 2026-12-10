class_name GiltAvatar
extends Control
## Round portrait with a 1.5 px gold ring (profile, lobby seats). `focus_y` picks which part of a tall
## portrait shows (0 top .. 1 bottom); card art faces sit near the top. Card art is zoomed in on the face
## (DEFAULT_ZOOM); a texture that is already a face (a Steam avatar) carries the meta ZOOM_META = 1.0.
## A texture may carry FOCUS_META (Vector2, fractions of the texture): the point the crop centres on (a card icon's
## focal point, PlayerProfile / data/card_icons.json); it overrides `focus_y` and centres across too.

## Texture meta: how far to zoom into the texture (1.0 = the whole texture fills the circle).
const ZOOM_META := &"avatar_zoom"
## Texture meta: the crop's centre as fractions of the texture (Vector2).
const FOCUS_META := &"avatar_focus"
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
		var f := Vector2(0.5, focus_y)
		if texture.has_meta(FOCUS_META) and texture.get_meta(FOCUS_META) is Vector2:
			f = texture.get_meta(FOCUS_META)
		var off := Vector2(clampf(f.x - vis.x / 2.0, 0.0, maxf(0.0, 1.0 - vis.x)), clampf(f.y - vis.y / 2.0, 0.0, maxf(0.0, 1.0 - vis.y)))
		for i in n:
			var a := TAU * float(i) / float(n)
			var p := c + Vector2(cos(a), sin(a)) * (r - 0.5)
			pts.append(p)
			uvs.append(off + (p / size) * vis)
		draw_colored_polygon(pts, Color.WHITE, uvs, texture)
	draw_arc(c, r - 0.75, 0.0, TAU, 64, ring, 1.5, true)
