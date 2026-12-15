class_name GiltIconButton
extends BaseButton
## A bare Lucide icon that acts as a button (no box): the main menu's settings gear, the settings
## screen's speaker (mute) toggle. Muted at rest, pale gold on hover; a toggle can show another icon
## while pressed (`icon_on`, e.g. "volume-x" for a muted speaker) in `color_on`. `held` keeps the hover
## look while the button's popup is open (owner O30, 7 Dec 2026: GiltDropdown sets it).
## `ringed` (owner, 11 Dec 2026, #24: "each one in the top bar has a round container with the dark background and light
## border like we use elsewhere"): the icon sits in GiltRoundButton's circle (RING_D across, a dark #0D0B0Acc fill and a
## thin gold line that warms on hover), in parchment warming to gold; the icon keeps its size. Every icon button of the
## menu-side top bars wears it (the menu button, the campaign map's and the series pages' tools).

## The ring's diameter (GiltRoundButton's 36 px).
const RING_D := 36.0

var icon_name := "settings":
	set(v):
		icon_name = v
		queue_redraw()
## Icon shown while a toggle is pressed ("" = the same icon).
var icon_on := "":
	set(v):
		icon_on = v
		queue_redraw()
var px := 20.0
var color := Gilt.MUTED
var color_hover := Gilt.GOLD_L
var color_on := Gilt.DIM
var _hover := false
## In the round container (#24, see above).
var ringed := false:
	set(v):
		ringed = v
		if v and color == Gilt.MUTED:
			color = Gilt.PARCH
		_size_to_ring()
		queue_redraw()
## The ring's diameter (RING_D; the post-game gem screen's 44 px, the height of the gem pill beside it). A ringed button
## is a square of at least this size, so the ring is a true circle (owner, 14 Dec 2026, #19: "not round, it has a
## slightly flat top and bottom").
var ring_d := RING_D:
	set(v):
		ring_d = v
		_size_to_ring()
		queue_redraw()
## The ring's fill and line (GiltRoundButton's; the post-game screen matches its gem pill).
var ring_fill := Color(0.051, 0.043, 0.039, 0.8)
var ring_line := Gilt.LINE
## Shown hovered whatever the pointer does (its popup is open, O30).
var held := false:
	set(v):
		held = v
		queue_redraw()
## Extra click and hover area around the button, px each side (x, y): the button looks the same size but
## takes the pointer from further out (owner B11, 7 Dec 2026). The parent must not clip its children.
var hit_margin := Vector2.ZERO


func _has_point(p: Vector2) -> bool:
	var m := hit_margin
	if ringed:
		m = Vector2.ONE * maxf(m.x, m.y)   # #19: a round button takes the pointer over a square, as it looks
	return Rect2(-m, size + m * 2.0).has_point(p)


## The least size: a square holding the ring (ringed) or the icon with 4 px around it.
func _size_to_ring() -> void:
	var side := maxf(ring_d, px + 8.0) if ringed else px + 8.0
	custom_minimum_size = Vector2(side, side)


## True while the icon shows its hover look (pointer over it, or held by its open popup).
func lit() -> bool:
	return _hover or held


func _init(p_icon: String = "settings", p_px: float = 20.0, p_toggle: bool = false, p_icon_on: String = "") -> void:
	icon_name = p_icon
	px = p_px
	toggle_mode = p_toggle
	icon_on = p_icon_on
	custom_minimum_size = Vector2(p_px + 8.0, p_px + 8.0)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	toggled.connect(func(_on): queue_redraw())


func _draw() -> void:
	var on := toggle_mode and button_pressed
	var name_now := icon_on if (on and icon_on != "") else icon_name
	var ic := Gilt.icon(name_now)
	if ic == null:
		return
	var col := color_on if on else color
	if lit():
		col = color_hover
	if disabled:
		col.a *= 0.4
	var r := Rect2((size - Vector2(px, px)) / 2.0, Vector2(px, px))
	if ringed:
		# A circle whatever the button's shape: the shorter side bounds it (#19).
		var d := minf(ring_d, minf(size.x, size.y))
		var ring := Rect2((size - Vector2(d, d)) / 2.0, Vector2(d, d))
		var edge := ring_line.lerp(Color(Gilt.GOLD_HI, 0.85), 1.0 if lit() else 0.0)
		GiltDraw.box(self, ring, ring_fill, edge, d / 2.0)
	elif lit():
		draw_circle(size / 2.0, px * 0.72, Color(Gilt.GOLD, 0.08))
	draw_texture_rect(ic, r, false, col)
