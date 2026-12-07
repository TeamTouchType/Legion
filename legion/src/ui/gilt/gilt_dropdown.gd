class_name GiltDropdown
extends Control
## A small Gilt dropdown menu hanging from a button (owner M5, 6 Dec 2026: the main menu's cog opens
## Settings, Customisation, Statistics and Credits). A full-rect catcher (a click outside or Esc closes
## it) holds a framed panel: the dark modal fill with the leather grain, a thin gold line, a small
## diamond notch pointing at the button, and one row per item (Lucide icon and Cinzel label). Rows light
## with the gold wash and 2 px bar of the menu items on hover or keyboard focus; Up / Down move the focus.
##
##   var dd := GiltDropdown.new([["Settings", "settings", "settings"], ["Credits", "credits", "scroll"]])
##   dd.chosen.connect(func(id): ...)
##   dd.open_at(parent, gear.get_global_rect(), gear)
##
## Owner O30 (7 Dec 2026): the anchor button keeps its hover look (its `held`, when it has one) and the
## pointing-hand cursor shows over it while the menu is open; clicking it again closes the menu.

## Emitted with the item's id when a row is clicked (the menu closes itself first).
signal chosen(id: String)
## Emitted once the menu has closed (chosen or dismissed).
signal closed

const ROW_H := 44.0
const WIDTH := 236.0
const PAD := 8.0
## Gap between the anchor button and the panel.
const DROP := 10.0

## The rows, in order.
var rows: Array[Row] = []
var panel: GiltPanel
## The small gold diamond on the panel's top edge, under the anchor button.
var notch: GiltDiamond
## The button the menu hangs from (or null) and its rect in this menu's coordinates.
var anchor_button: Control
var anchor_local := Rect2()
var _closing := false


## `items`: [label, id, icon] per row.
func _init(items: Array) -> void:
	name = "GiltDropdown"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	panel = GiltPanel.new(Vector4(PAD, PAD, PAD, PAD), false)
	panel.name = "Panel"
	panel.fill = Gilt.MODAL_FILL
	panel.grain = 0.16
	panel.shadow_blur = 22.0
	panel.shadow_dy = 10.0
	panel.shadow_color = Color(0, 0, 0, 0.7)
	panel.radius = 3.0
	add_child(panel)
	var v := VBoxContainer.new()
	v.name = "Rows"
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	for it in items:
		var r := Row.new(String(it[0]), String(it[1]), String(it[2]) if it.size() > 2 else "")
		r.pressed.connect(_pick.bind(r.id))
		v.add_child(r)
		rows.append(r)
	panel.size = Vector2(WIDTH, PAD * 2.0 + items.size() * ROW_H + maxf(0.0, items.size() - 1) * 2.0)
	notch = GiltDiamond.new(9.0)
	notch.name = "Notch"
	add_child(notch)


## Adds the menu to `parent` (full rect) under `anchor` (a global rect), right edges aligned, and fades
## it in. `button` (optional) is the anchor's button: it stays lit while the menu is open (O30).
## Returns self.
func open_at(parent: Node, anchor: Rect2, button: Control = null) -> GiltDropdown:
	parent.add_child(self)
	var local := anchor
	if parent is Control:
		local.position -= (parent as Control).get_global_position()
	anchor_local = local
	anchor_button = button
	_hold(true)
	panel.position = Vector2(roundf(local.end.x - panel.size.x + 6.0), roundf(local.end.y + DROP))
	var nx := clampf(local.get_center().x, panel.position.x + 14.0, panel.position.x + panel.size.x - 14.0)
	notch.position = Vector2(nx, panel.position.y) - notch.size / 2.0
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.12))
	Sfx.play("panel_open")
	return self


## Closes the menu (no choice).
func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_hold(false)
	closed.emit()
	if UIStyle.reduce_motion or not is_inside_tree():
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.1))
	tw.tween_callback(queue_free)


## True until the menu starts closing.
func is_open() -> bool:
	return not _closing


func _pick(id: String) -> void:
	if _closing:
		return
	close()
	chosen.emit(id)


## Lights (or releases) the anchor button (O30).
func _hold(on: bool) -> void:
	if anchor_button != null and is_instance_valid(anchor_button) and "held" in anchor_button:
		anchor_button.set("held", on)


## The cursor this menu's catcher shows at local point `p`: the pointing hand over the anchor button.
func cursor_at(p: Vector2) -> Control.CursorShape:
	if anchor_button != null and not _closing and anchor_local.has_point(p):
		return Control.CURSOR_POINTING_HAND
	return Control.CURSOR_ARROW


func _exit_tree() -> void:
	_hold(false)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse_default_cursor_shape = cursor_at((e as InputEventMouseMotion).position)
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if not panel.get_global_rect().has_point((e as InputEventMouseButton).global_position):
			close()
			accept_event()


## In _input, not _unhandled_input: the collection screens take Esc in their own _input (as Back), and
## this menu, later in the tree, must close first.
func _input(e: InputEvent) -> void:
	if _closing or not is_visible_in_tree():
		return
	if e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_down") or e.is_action_pressed("ui_up"):
		var at := -1
		for i in rows.size():
			if rows[i].has_focus():
				at = i
		var step := 1 if e.is_action_pressed("ui_down") else -1
		var nxt := 0 if at == -1 and step == 1 else posmod(at + step, rows.size())
		rows[nxt].grab_focus()
		get_viewport().set_input_as_handled()


## One row of the dropdown: icon and Cinzel label; gold wash and bar while hovered or focused.
class Row extends BaseButton:
	var label := ""
	var id := ""
	var icon_name := ""
	var _k := 0.0
	var _tw: Tween

	func _init(p_label: String, p_id: String, p_icon: String) -> void:
		label = p_label
		id = p_id
		icon_name = p_icon
		name = "Row_" + p_id
		custom_minimum_size = Vector2(GiltDropdown.WIDTH - GiltDropdown.PAD * 2.0, GiltDropdown.ROW_H)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _anim(1.0))
		mouse_exited.connect(func(): _anim(1.0 if has_focus() else 0.0))
		focus_entered.connect(func(): _anim(1.0))
		focus_exited.connect(func(): _anim(1.0 if is_hovered() else 0.0))

	func _anim(to: float) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(v): _k = v; queue_redraw(), _k, to, UIStyle.dur(0.12))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _k > 0.0:
			var c0 := Color(0.831, 0.686, 0.416, 0.15 * _k)
			var c1 := Color(0.831, 0.686, 0.416, 0.0)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
			GiltDraw.vline(self, Vector2(1, 4), Vector2(1, size.y - 4), Color(0.831, 0.686, 0.416, 0.67 * _k),
				Color(0.831, 0.686, 0.416, 0.67 * _k), 2.0)
		var ic := Gilt.icon(icon_name)
		var x := 16.0
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(x, (size.y - 16.0) / 2.0), Vector2(16, 16)), false, Gilt.GOLD.lerp(Gilt.GOLD_L, _k))
			x += 16.0 + 14.0
		var hf := Gilt.heading_font(2.0)
		var y := (size.y - hf.get_height(15)) / 2.0 + hf.get_ascent(15)
		GiltDraw.text(self, hf, Vector2(x, y), label.to_upper(), 15, Gilt.PARCH.lerp(Gilt.GOLD_L, _k), 0.5)
