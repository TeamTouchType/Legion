class_name GiltSeat
extends Control
## A lobby seat card (host-game.png "Lobby Preview"): 76 px, a round portrait (GiltAvatar) or an icon in
## a thin gold circle, the seat's name in Cinzel and an italic sub line ("Host · Rank IV"). An open seat
## is drawn dashed and dim with the user-plus icon.
##
##   GiltSeat.new("Fergus", "Host · Rank IV", PlayerProfile.avatar())
##   GiltSeat.new("Open Seat", "", null, "user-plus", true)
##
## A `clickable` seat (owner M6, 6 Dec 2026: the host's Open Seat invites a friend) takes clicks and
## Enter / Space and emits `pressed`; hovered or focused it lights in gold: a solid gold line, a soft
## gold glow and wash, the icon ring and the name in pale gold.

## Emitted when a clickable seat is clicked (or activated from the keyboard).
signal pressed

const H := 76.0
const AVATAR := 44.0

var title := ""
var sub := ""
var open := false
var icon_name := ""
var avatar: GiltAvatar
## Takes clicks and shows the gold hover state (see the header).
var clickable := false:
	set(v):
		clickable = v
		mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_ALL if v else Control.FOCUS_NONE
## Hover / focus light 0..1 (animated).
var hover_k := 0.0
var _tw: Tween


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
	mouse_entered.connect(func(): _light(true))
	mouse_exited.connect(func(): _light(has_focus()))
	focus_entered.connect(func(): _light(true))
	focus_exited.connect(func(): _light(false))
	_place()


func _light(on: bool) -> void:
	if not clickable:
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(k): hover_k = k; queue_redraw(), hover_k, 1.0 if on else 0.0, UIStyle.dur(0.12 if on else 0.18))


func _gui_input(e: InputEvent) -> void:
	if not clickable:
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		if Rect2(Vector2.ZERO, size).has_point(mb.position):
			_activate()
		accept_event()
	elif e.is_action_pressed("ui_accept"):
		_activate()
		accept_event()


func _activate() -> void:
	Sfx.play("click_primary")
	pressed.emit()


func _place() -> void:
	if avatar != null:
		avatar.position = Vector2(18, (size.y - AVATAR) / 2.0).round()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var k := hover_k
	if k > 0.0:
		GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.22 * k), 14.0, 0.0, 4.0)
	if open:
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.5).lerp(Color("1e160d"), k), Color.TRANSPARENT, 4.0)
		if k > 0.0:
			_wash(r, k)
		_dashed(r.grow(-0.5), Color(0.788, 0.631, 0.369, 0.25 * (1.0 - k)))
		if k > 0.0:
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD_HI, k), 4.0)
	else:
		GiltDraw.box(self, r, Gilt.INK, Gilt.LINE, 4.0)
	var c := Vector2(18 + AVATAR / 2.0, size.y / 2.0)
	if avatar == null:
		draw_arc(c, AVATAR / 2.0 - 0.5, 0.0, TAU, 48, Color(0.788, 0.631, 0.369, 0.35).lerp(Color(Gilt.GOLD_HI, 0.9), k), 1.0, true)
		var ic := Gilt.icon(icon_name)
		if ic != null:
			var icol := Gilt.GOLD if (not open or clickable) else Gilt.MUTED
			draw_texture_rect(ic, Rect2(c - Vector2(9, 9), Vector2(18, 18)), false, icol.lerp(Gilt.GOLD_L, k))
	var x := 18.0 + AVATAR + 14.0
	var hf := Gilt.heading_font(1.0)
	var lf := Gilt.label_font(1.0)
	var th := hf.get_height(16)
	var sh := lf.get_height(13) + 2.0 if sub != "" else 0.0
	var y := (size.y - th - sh) / 2.0
	var t := title
	while t.length() > 1 and hf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > size.x - x - 12.0:
		t = t.substr(0, t.length() - 2) + "…"   # a long Steam name
	var tcol := (Gilt.MUTED if open else Gilt.IVORY).lerp(Gilt.GOLD_L, k)
	GiltDraw.text(self, hf, Vector2(x, y + hf.get_ascent(16)), t, 16, tcol, 0.0 if open else 0.6,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 12.0)
	if sub != "":
		draw_string(lf, Vector2(x, y + th + 2.0 + lf.get_ascent(13)), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 12.0, 13, Gilt.DIM.lerp(Gilt.GOLD, k))


## The hover's gold wash, fading to the right (the lit segment's linear-gradient).
func _wash(r: Rect2, k: float) -> void:
	var c0 := Color(Gilt.GOLD, 0.2 * k)
	var c1 := Color(Gilt.GOLD, 0.06 * k)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([c0, c1, c1, c0]))


## A 1 px dashed outline round `r` (CSS outline: 1px dashed).
func _dashed(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		draw_dashed_line(pts[i], pts[i + 1], col, 1.0, 4.0, true)
