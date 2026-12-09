class_name RewardRow
extends Control
## One reward of the "SPEND YOUR PICKS" list (reward-screen.png): a 56 px row with the reward's round icon
## chip (the gold type ring; the glyph keeps the reward's colour, owner 24 Nov), its name in Cinzel and its
## cost in gold at the right (owner, 8 Dec 2026: was small gold diamonds, one per point). The open reward is lit (warm fill, pale gold line), a hovered
## one warms, a reward out of reach (too few picks, nothing to apply it to, an offer pending) is faded and
## inert. Clicking opens the reward; `hovered` lets the picks wallet preview what it would spend.

signal pressed
signal hovered(on: bool)

const PAD_X := 12.0
const CHIP := 34.0
const GLYPH := 17.0

## The reward key ("draft", "add", ...).
var key: String = ""
## Its cost in gold.
var cost: int = 1
## [fill top, fill bottom, rim, text] of the reward (GameRewardPanels.PALETTE): the glyph takes the rim.
var palette: Array = []
var selected: bool = false:
	set(v):
		selected = v
		_apply_state()
var disabled: bool = false:
	set(v):
		disabled = v
		_apply_state()
var icon_name := "layers"
## A picture icon drawn in its own colours instead of the tinted `icon_name` glyph (null: the glyph). The draft's
## category rows use the category icons (CardIcons.category; owner, 8 Dec 2026).
var icon_tex: Texture2D
var _hover := 0.0
var _title: Label
var _icon_px := GLYPH
var _chip_px := CHIP
var _gems: GoldCost
var _tw: Tween


## The reward name's size and letter spacing (owner, 9 Dec 2026: "Duplicate a card" and "Change basic units" were cut
## off; every reward name is a little smaller so all of them fit).
const TITLE_PX := 12
const TITLE_TRACK := 1.0


func _init(k: String, title: String, icon_kind: String, points: int, pal: Array, h: float, font_px: int = TITLE_PX) -> void:
	key = k
	cost = points
	palette = pal
	icon_name = icon_kind
	name = "Reward_" + k
	custom_minimum_size = Vector2(0, h)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	_title = Gilt.heading(title, font_px, Gilt.IVORY, TITLE_TRACK, false)
	_title.name = "Title"
	_title.uppercase = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	add_child(_title)
	_gems = GoldCost.new(points)
	_gems.name = "Cost"
	_gems.visible = points > 0
	add_child(_gems)
	mouse_entered.connect(func():
		if not disabled:
			Sfx.hover_item()
		_ease(1.0)
		hovered.emit(true))
	mouse_exited.connect(func():
		_ease(0.0)
		hovered.emit(false))
	resized.connect(_layout)
	_apply_state()


## The round chip's size (the glyph scales with it).
func set_icon_size(px: float) -> void:
	_chip_px = px
	_icon_px = px * 0.5
	_layout()


## The reward's name as listed.
func title() -> String:
	return _title.text


func _ease(to: float) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		_hover = to
		queue_redraw()
		return
	_tw = create_tween()
	_tw.tween_method(func(v): _hover = v; queue_redraw(), _hover, to, UIStyle.dur(0.12 if to > 0.0 else 0.18))


func _apply_state() -> void:
	modulate.a = 0.4 if disabled else 1.0
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	if _title != null:
		_title.add_theme_color_override("font_color", Gilt.GOLD_L if selected else Gilt.IVORY)
	if _gems != null:
		_gems.dim = disabled
	queue_redraw()


func _layout() -> void:
	var gw := _gems.custom_minimum_size.x if _gems.visible else 0.0
	_gems.size = _gems.custom_minimum_size
	_gems.position = Vector2(size.x - PAD_X - gw, (size.y - _gems.size.y) / 2.0)
	var tx := PAD_X + _chip_px + 12.0
	var th := _title.get_combined_minimum_size().y
	_title.position = Vector2(tx, (size.y - th) / 2.0)
	_title.size = Vector2(maxf(0.0, size.x - tx - PAD_X - gw - 10.0), th)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or (has_focus() and event.is_action_pressed("ui_accept")):
		accept_event()
		pressed.emit()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var hv := 0.0 if disabled else _hover
	if selected:
		GiltDraw.box(self, r, Color("2a1f12"), Color.TRANSPARENT, 3.0)
		_wash(r, 0.19, 0.03)
		GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.GOLD_HI, 3.0)
	else:
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.5), Color.TRANSPARENT, 3.0)
		if hv > 0.0:
			_wash(r, 0.10 * hv, 0.02 * hv)
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(0.788, 0.631, 0.369, 0.2 + 0.35 * hv), 3.0)
	var cc := Vector2(PAD_X + _chip_px / 2.0, size.y / 2.0)
	GiltDraw.tex(self, Gilt.part("type_ring"), Rect2(cc - Vector2(_chip_px, _chip_px) / 2.0, Vector2(_chip_px, _chip_px)))
	if icon_tex != null:
		draw_texture_rect(icon_tex, Rect2(cc - Vector2(_icon_px, _icon_px) / 2.0, Vector2(_icon_px, _icon_px)), false)
		return
	var ic := Gilt.icon(icon_name)
	if ic != null:
		var col: Color = (palette[2] as Color) if palette.size() > 2 else Gilt.GOLD
		col = col.lerp(Gilt.GOLD_L, 0.25 if selected else 0.0)
		draw_texture_rect(ic, Rect2(cc - Vector2(_icon_px, _icon_px) / 2.0, Vector2(_icon_px, _icon_px)), false, col)


func _wash(r: Rect2, a0: float, a1: float) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	draw_polygon(pts, PackedColorArray([Color(Gilt.GOLD, a0), Color(Gilt.GOLD, a1), Color(Gilt.GOLD, a1), Color(Gilt.GOLD, a0)]))


## The cost in gold (owner, 8 Dec 2026): a small coins icon and the amount; dimmed with its row.
class GoldCost extends HBoxContainer:
	var dim := false:
		set(v):
			dim = v
			modulate.a = 0.45 if dim else 1.0

	func _init(gold: int) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 5)
		var ic := Gilt.icon_rect("coins", 13.0, Gilt.GOLD)
		ic.name = "Coin"
		add_child(ic)
		var l := Gilt.heading(str(maxi(gold, 0)), 14, Gilt.GOLD_L, 1.0, false)
		l.name = "Gold"
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)
		custom_minimum_size = get_combined_minimum_size()


## The cost: `n` small gold diamonds (8 px, 6 px apart).
class CostGems extends Control:
	const PX := 8.0
	const STEP := 14.0
	var n := 1
	var dim := false:
		set(v):
			dim = v
			queue_redraw()

	func _init(points: int) -> void:
		n = maxi(points, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(CostGems.width_for(n), PX + 2.0)

	## Width of `n` diamonds.
	static func width_for(points: int) -> float:
		return maxf(0.0, points * PX + maxf(0, points - 1) * (STEP - PX))

	func _draw() -> void:
		for i in n:
			GiltDraw.diamond(self, Vector2(PX / 2.0 + i * STEP, size.y / 2.0), PX)
