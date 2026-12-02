class_name RewardRow
extends Control
## One reward of the rewards list (rewards v2, owner 24 Nov 2026), or one card type of Draft a card's
## list (no cost of its own): a colour-coded bar with the
## reward's icon, its name and its cost as amber gems. The open reward is lit with a gold rim and
## points into the content pane beside the list with a notch; a reward that cannot be taken now (too
## few points, nothing to apply it to, or an offer waiting to be picked) is greyed out and inert.
## Clicks, Enter / the accept button and the pointer are its input; `hovered` drives the points
## preview (the gems it would spend).

signal pressed
signal hovered(on: bool)

## Width of the notch pointing into the pane (px).
const NOTCH := 12.0
## Corner radius of the bar.
const RADIUS := 8.0
## Cost gem radius and the step between gem centres.
const GEM_R := 7.5
const GEM_STEP := 18.0

## The reward key ("draft", "add", ...).
var key: String = ""
## Points the reward costs.
var cost: int = 1
## [fill top, fill bottom, rim, text] (GameRewardPanels.PALETTE).
var palette: Array = []
var selected: bool = false:
	set(v):
		selected = v
		queue_redraw()
var disabled: bool = false:
	set(v):
		disabled = v
		_apply_state()
var _hover := false
var _title: Label
var _icon: ChoiceTile.Icon
var _gems: Control


func _init(k: String, title: String, icon_kind: String, points: int, pal: Array, h: float, font_px: int = 16) -> void:
	key = k
	cost = points
	palette = pal
	name = "Reward_" + k
	custom_minimum_size = Vector2(0, h)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10
	hb.offset_right = -NOTCH - 10
	add_child(hb)
	_icon = ChoiceTile.Icon.new(icon_kind, (pal[2] as Color), h - 10.0)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_icon)
	_title = UIStyle.label(title, font_px, pal[3], false, true)
	_title.name = "Title"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_title)
	_gems = CostGems.new(points)
	_gems.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gems.visible = points > 0   # a row without a cost of its own (Draft a card's card types)
	hb.add_child(_gems)
	mouse_entered.connect(func():
		_hover = true
		queue_redraw()
		if not disabled:
			Sfx.hover_item()
			hovered.emit(true))
	mouse_exited.connect(func():
		_hover = false
		queue_redraw()
		hovered.emit(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Overrides the icon's size (rows taller than their content, e.g. Draft a card's card types).
func set_icon_size(px: float) -> void:
	_icon.custom_minimum_size = Vector2(px, px)


## The reward's name as shown.
func title() -> String:
	return _title.text


func _apply_state() -> void:
	modulate = Color(1, 1, 1, 0.38) if disabled else Color.WHITE
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	(_gems as CostGems).dim = disabled
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or (has_focus() and event.is_action_pressed("ui_accept")):
		Sfx.play("click_primary", 0.0, 0.03)
		pressed.emit()
		accept_event()


func _draw() -> void:
	var body := Rect2(Vector2(0, 0), Vector2(size.x - NOTCH, size.y))
	var top: Color = palette[0]
	var bot: Color = palette[1]
	var rim: Color = palette[2]
	var lit := 0.12 if (_hover and not disabled) else 0.0
	if selected:
		lit = 0.16
	if selected:
		# The notch pointing into the pane, in the bar's colour with the gold rim.
		var cy := size.y / 2.0
		var tri := PackedVector2Array([Vector2(body.end.x - 2.0, cy - NOTCH), Vector2(size.x, cy), Vector2(body.end.x - 2.0, cy + NOTCH)])
		draw_colored_polygon(tri, top.lerp(bot, 0.5).lightened(lit))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2]]), UIStyle.GOLD_HI, 2.0, true)
		# A soft glow around the lit bar.
		draw_colored_polygon(Ornate.rounded_points(body.grow(4.0), RADIUS + 4.0, RADIUS + 4.0), Color(UIStyle.GOLD, 0.16))
	Ornate.rounded_gradient(self, body, RADIUS, RADIUS, top.lightened(lit), bot.lightened(lit))
	# A sheen along the top edge.
	Ornate.rounded_gradient(self, Rect2(body.position, Vector2(body.size.x, minf(16.0, body.size.y * 0.4))), RADIUS, 0.0, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0))
	var edge := Ornate.rounded_points(body, RADIUS, RADIUS)
	edge.append(edge[0])
	draw_polyline(edge, UIStyle.GOLD_HI if selected else Color(rim, 0.85 if _hover else 0.6), 2.0 if selected else 1.2, true)
	if has_focus() and not selected:
		Ornate.round_frame(self, body.grow(-3.0), RADIUS - 2.0, Color(UIStyle.GOLD_HI, 0.9), 1.5)


## The cost of a reward as a row of small amber gems (greyed sockets when the reward is out of reach).
class CostGems extends Control:
	var n := 1
	var dim := false:
		set(v):
			dim = v
			queue_redraw()

	func _init(points: int) -> void:
		n = maxi(points, 0)
		name = "Cost"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(width_for(n), RewardRow.GEM_R * 2.0 + 4.0)

	## Width of `points` gems.
	static func width_for(points: int) -> float:
		return RewardRow.GEM_STEP * float(maxi(points, 1)) - (RewardRow.GEM_STEP - RewardRow.GEM_R * 2.0) + 2.0

	func _draw() -> void:
		for i in n:
			var c := Vector2(1.0 + RewardRow.GEM_R + RewardRow.GEM_STEP * float(i), size.y / 2.0)
			if dim:
				PickPips.draw_socket(self, c, RewardRow.GEM_R)
			else:
				PickPips.draw_gem(self, c, RewardRow.GEM_R, UIStyle.COST_COLORS["ap"])
