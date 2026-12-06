class_name GiltSeat
extends Control
## A lobby seat card (host-game.png "Lobby Preview"): 76 px, a round portrait (GiltAvatar) or an icon in
## a thin gold circle, the seat's name in Cinzel and an italic sub line ("Host · Rank IV"). An open seat
## is drawn dashed and dim with the user-plus icon.
##
##   GiltSeat.new("Fergus", "Host · Rank IV", PlayerProfile.avatar())
##   GiltSeat.new("Open Seat", "", null, "user-plus", true)

const H := 76.0
const AVATAR := 44.0

var title := ""
var sub := ""
var open := false
var icon_name := ""
var avatar: GiltAvatar


func _init(p_title: String = "", p_sub: String = "", p_avatar: Texture2D = null, p_icon: String = "user",
		p_open: bool = false) -> void:
	title = p_title
	sub = p_sub
	open = p_open
	icon_name = p_icon
	custom_minimum_size = Vector2(240, H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if p_avatar != null:
		avatar = GiltAvatar.new(p_avatar, AVATAR)
		avatar.name = "Avatar"
		add_child(avatar)
	resized.connect(_place)
	_place()


func _place() -> void:
	if avatar != null:
		avatar.position = Vector2(18, (size.y - AVATAR) / 2.0).round()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if open:
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.5), Color.TRANSPARENT, 4.0)
		_dashed(r.grow(-0.5), Color(0.788, 0.631, 0.369, 0.25))
	else:
		GiltDraw.box(self, r, Gilt.INK, Gilt.LINE, 4.0)
	var c := Vector2(18 + AVATAR / 2.0, size.y / 2.0)
	if avatar == null:
		draw_arc(c, AVATAR / 2.0 - 0.5, 0.0, TAU, 48, Color(0.788, 0.631, 0.369, 0.35), 1.0, true)
		var ic := Gilt.icon(icon_name)
		if ic != null:
			draw_texture_rect(ic, Rect2(c - Vector2(9, 9), Vector2(18, 18)), false, Gilt.GOLD if not open else Gilt.MUTED)
	var x := 18.0 + AVATAR + 14.0
	var hf := Gilt.heading_font(1.0)
	var lf := Gilt.label_font(1.0)
	var th := hf.get_height(16)
	var sh := lf.get_height(13) + 2.0 if sub != "" else 0.0
	var y := (size.y - th - sh) / 2.0
	var t := title
	while t.length() > 1 and hf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > size.x - x - 12.0:
		t = t.substr(0, t.length() - 2) + "…"   # a long Steam name
	GiltDraw.text(self, hf, Vector2(x, y + hf.get_ascent(16)), t, 16, Gilt.MUTED if open else Gilt.IVORY, 0.0 if open else 0.6,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 12.0)
	if sub != "":
		draw_string(lf, Vector2(x, y + th + 2.0 + lf.get_ascent(13)), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 12.0, 13, Gilt.DIM)


## A 1 px dashed outline round `r` (CSS outline: 1px dashed).
func _dashed(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		draw_dashed_line(pts[i], pts[i + 1], col, 1.0, 4.0, true)
