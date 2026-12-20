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
##
## Lobby (owner, 6 Dec 2026): `set_player` changes who sits there (a guest joining or leaving the Host Game
## screen) and `ready_mark` draws a green tick badge at the right edge (the guest pressed Ready up).
##
## Owner, 10 Dec 2026 (each lobby player picks their own deck or draft): `deck_art` ("stack" a deck, "draft" a
## draft, "" none) draws that choice's picture (the Decks tiles' illustration, small) before the ready badge.
## Owner, 10 Dec 2026, batch b (#18: nothing preselected): "pending" draws an empty dashed card slot with a question
## mark instead, for a seated player who has not chosen yet.

## Emitted when a clickable seat is clicked (or activated from the keyboard).
signal pressed

const H := 76.0
const AVATAR := 44.0
## The ready badge: diameter and its right margin.
const READY_D := 26.0
const READY_PAD := 18.0
## The deck choice picture: the Decks tile's 220 x 118 illustration at this scale, and its gap to what follows.
const DECK_ART_SCALE := 0.3
const DECK_ART_GAP := 10.0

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
		if not v and hover_k > 0.0:
			if _tw != null and _tw.is_valid():
				_tw.kill()   # a lit seat that is taken goes dark
			hover_k = 0.0
			queue_redraw()
## The seat's player is ready (the green tick badge).
var ready_mark := false:
	set(v):
		ready_mark = v
		queue_redraw()
## The seat's deck choice picture: "stack" (a deck), "draft", "pending" (not chosen yet) or "" (none shown).
var deck_art := "":
	set(v):
		deck_art = v
		queue_redraw()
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


## The local player's seat: their name, the placeholder rank (after `role`, "Host" or "Guest", when given) and avatar.
static func yours(role: String = "") -> GiltSeat:
	var s := GiltSeat.new(PlayerProfile.display_name(),
		PlayerProfile.RANK_SHORT if role == "" else "%s  ·  %s" % [role, PlayerProfile.RANK_SHORT], PlayerProfile.avatar())
	s.name = "YouSeat"
	return s


## Seats `a` and `b` with "VS" ("Versus") between them.
static func pair(a: GiltSeat, b: GiltSeat) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.name = "Seats"
	h.add_theme_constant_override("separation", 16)
	h.add_child(a)
	var vs := Gilt.heading("VS", 16, Gilt.GOLD, 3.0, false)
	vs.name = "Versus"
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(vs)
	h.add_child(b)
	return h


## Seats a different player (or opens the seat again): name, sub line, portrait (or `icon` in the ring
## when null) and the open (dashed) look.
func set_player(p_title: String, p_sub: String = "", p_avatar: Texture2D = null, p_icon: String = "user",
		p_open: bool = false) -> void:
	title = p_title
	sub = p_sub
	icon_name = p_icon
	open = p_open
	if p_avatar == null and avatar != null:
		avatar.queue_free()
		avatar = null
	elif p_avatar != null:
		if avatar == null:
			avatar = GiltAvatar.new(p_avatar, AVATAR)
			avatar.name = "Avatar"
			add_child(avatar)
		else:
			avatar.texture = p_avatar
			avatar.queue_redraw()
	_place()
	queue_redraw()


func _light(on: bool) -> void:
	if not clickable:
		return
	_tw = UIStyle.ease_to(self, _tw, func(k: float): hover_k = k; queue_redraw(), hover_k, 1.0 if on else 0.0, UIStyle.dur(0.12 if on else 0.18))


func _gui_input(e: InputEvent) -> void:
	if clickable and GiltPress.activated(self, e):
		_activate()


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
		GiltDraw.dashed_box(self, r.grow(-0.5), Color(0.788, 0.631, 0.369, 0.25 * (1.0 - k)))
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
	var right := 12.0 + (READY_D + READY_PAD if ready_mark else 0.0)
	if ready_mark:
		_ready_badge(Vector2(size.x - READY_PAD - READY_D / 2.0, size.y / 2.0))
	if deck_art != "":
		var aw := 220.0 * DECK_ART_SCALE
		var ah := 118.0 * DECK_ART_SCALE
		var o := Vector2(size.x - right - aw, (size.y - ah) / 2.0).round()
		if deck_art == "pending":
			_pending_slot(Rect2(o, Vector2(aw, ah)))
		else:
			draw_set_transform(o, 0.0, Vector2(DECK_ART_SCALE, DECK_ART_SCALE))
			if deck_art == "draft":
				DeckModePicker.draw_draft(self, Vector2.ZERO)
			else:
				DeckModePicker.draw_stack(self, Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
		right += aw + DECK_ART_GAP
	var hf := Gilt.heading_font(1.0)
	var lf := Gilt.label_font(1.0)
	var th := hf.get_height(16)
	var sh := lf.get_height(13) + 2.0 if sub != "" else 0.0
	var y := (size.y - th - sh) / 2.0
	var t := title
	while t.length() > 1 and hf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > size.x - x - right:
		t = t.substr(0, t.length() - 2) + "…"   # a long Steam name
	var tcol := (Gilt.MUTED if open else Gilt.IVORY).lerp(Gilt.GOLD_L, k)
	GiltDraw.text(self, hf, Vector2(x, y + hf.get_ascent(16)), t, 16, tcol, 0.0 if open else 0.6,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - x - right)
	if sub != "":
		draw_string(lf, Vector2(x, y + th + 2.0 + lf.get_ascent(13)), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - right, 13, Gilt.DIM.lerp(Gilt.GOLD, k))


## The ready badge at `c`: a dark disc with a soft green glow, a thin green ring and the check icon.
func _ready_badge(c: Vector2) -> void:
	var r := READY_D / 2.0
	for i in 4:
		draw_circle(c, r + 2.0 + i * 2.0, Color(Gilt.GOOD, 0.05), true, -1.0, true)
	draw_circle(c, r, Color(0.043, 0.06, 0.045, 0.95), true, -1.0, true)
	draw_arc(c, r - 0.5, 0.0, TAU, 48, Color(Gilt.GOOD, 0.9), 1.2, true)
	var ic := Gilt.icon("check")
	if ic != null:
		draw_texture_rect(ic, Rect2(c - Vector2(7, 7), Vector2(14, 14)), false, Gilt.GOOD)


## The not-chosen deck picture in `area` (the deck art's footprint): one card's dashed slot, centred, with the
## question-mark icon in dim gold.
func _pending_slot(area: Rect2) -> void:
	var cs := Vector2(24, 34)
	var r := Rect2((area.get_center() - cs / 2.0).round(), cs)
	GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.6), Color.TRANSPARENT, 3.0)
	GiltDraw.dashed_box(self, r.grow(-0.5), Color(Gilt.GOLD, 0.45))
	var ic := Gilt.icon("circle-help")
	if ic != null:
		draw_texture_rect(ic, Rect2(r.get_center() - Vector2(7, 7), Vector2(14, 14)), false, Color(Gilt.GOLD, 0.7))


## The hover's gold wash, fading to the right (the lit segment's linear-gradient).
func _wash(r: Rect2, k: float) -> void:
	GiltDraw.wash(self, r, Color(Gilt.GOLD, 0.2 * k), Color(Gilt.GOLD, 0.06 * k))
