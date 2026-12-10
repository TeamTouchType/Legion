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
## An item's optional fourth entry "danger" draws its row in ember red (owner, 9 Dec 2026: the in-game menu's
## Return to menu, Concede game and Quit to desktop). The in-game menu (GameMenu) builds its rows from Row too.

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


## `items`: [label, id, icon] per row, and an optional fourth flag: "danger" (ember red, see above) or "plain" (a
## line shown, not a choice: no hover, no focus, no click; the campaign map's seed), and an optional fifth entry:
## the row's tooltip (owner, 10 Dec 2026: the seed line says "Seed" on hover).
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
		var flag := String(it[3]) if it.size() > 3 else ""
		var r := Row.new(String(it[0]), String(it[1]), String(it[2]) if it.size() > 2 else "", flag != "plain")
		r.danger = flag == "danger"
		if it.size() > 4:
			r.set_tip(String(it[4]))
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
		# Plain lines take no focus: step past them.
		for k in rows.size():
			if rows[nxt].active:
				break
			nxt = posmod(nxt + step, rows.size())
		if rows[nxt].active:
			rows[nxt].grab_focus()
		get_viewport().set_input_as_handled()


## One row of the dropdown: icon and Cinzel label; gold wash and bar while hovered or focused. A `danger` row
## (a step that ends or forfeits something) is ember red, its wash and bar too.
class Row extends BaseButton:
	## Ember red of a danger row at rest and lit (FieldButton / GiltButton "danger").
	const DANGER := Color("e8564a")
	const DANGER_HI := Color("ff8a7a")
	const WASH := Color(0.831, 0.686, 0.416)
	const DANGER_WASH := Color(0.91, 0.34, 0.29)
	## Left inset, icon size and the gap after it, and the right inset (px).
	const INSET := 16.0
	const ICON := 16.0
	const ICON_GAP := 14.0
	const LABEL_PX := 15

	## The label as written (drawn in capitals); setting it redraws the row.
	var label := "":
		set(v):
			label = v
			queue_redraw()
	var id := ""
	var icon_name := ""
	## Ember red instead of gold and parchment.
	var danger := false:
		set(v):
			danger = v
			queue_redraw()
	## False for a plain line (not a choice).
	var active := true
	## Where the icon starts (px from the left; INSET by default). The profile chooser sets it so its column of
	## rows sits centred as a block (owner, 9 Dec 2026, batch 4); the wash and bar still span the row.
	var inset := INSET:
		set(v):
			inset = v
			queue_redraw()
	var _k := 0.0
	var _tw: Tween

	func _init(p_label: String, p_id: String, p_icon: String, p_active: bool = true) -> void:
		label = p_label
		id = p_id
		icon_name = p_icon
		active = p_active
		name = "Row_" + p_id
		custom_minimum_size = Vector2(GiltDropdown.WIDTH - GiltDropdown.PAD * 2.0, GiltDropdown.ROW_H)
		if not active:
			disabled = true
			focus_mode = Control.FOCUS_NONE
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			return
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _anim(1.0))
		mouse_exited.connect(func(): _anim(1.0 if has_focus() else 0.0))
		focus_entered.connect(func(): _anim(1.0))
		focus_exited.connect(func(): _anim(1.0 if is_hovered() else 0.0))

	## Shows `tip` on hover. A plain line (not a choice) still takes no click or focus, only the hover.
	func set_tip(tip: String) -> void:
		tooltip_text = tip
		if not active:
			mouse_filter = Control.MOUSE_FILTER_PASS

	## The width the row needs for its icon and label (px).
	func content_width() -> float:
		var hf := Gilt.heading_font(2.0)
		var w := hf.get_string_size(label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_PX).x + 0.5 * label.length()
		var ic := (ICON + ICON_GAP) if Gilt.icon(icon_name) != null else 0.0
		return ceilf(INSET + ic + w + INSET)

	## Back to rest (no wash), for a menu shown again after a row was lit.
	func reset() -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_k = 1.0 if is_hovered() else 0.0
		queue_redraw()

	func _anim(to: float) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(v): _k = v; queue_redraw(), _k, to, UIStyle.dur(0.12))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var wash := DANGER_WASH if danger else WASH
		if _k > 0.0:
			var c0 := Color(wash, 0.15 * _k)
			var c1 := Color(wash, 0.0)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
			GiltDraw.vline(self, Vector2(1, 4), Vector2(1, size.y - 4), Color(wash, 0.67 * _k), Color(wash, 0.67 * _k), 2.0)
		var ic := Gilt.icon(icon_name)
		var x := inset
		if ic != null:
			var icol := DANGER.lerp(DANGER_HI, _k) if danger else Gilt.GOLD.lerp(Gilt.GOLD_L, _k)
			draw_texture_rect(ic, Rect2(Vector2(x, (size.y - ICON) / 2.0), Vector2(ICON, ICON)), false, icol)
			x += ICON + ICON_GAP
		var hf := Gilt.heading_font(2.0)
		var y := (size.y - hf.get_height(LABEL_PX)) / 2.0 + hf.get_ascent(LABEL_PX)
		var tcol := DANGER.lerp(DANGER_HI, _k) if danger else Gilt.PARCH.lerp(Gilt.GOLD_L, _k)
		if not active:
			tcol = Gilt.GOLD
		GiltDraw.text(self, hf, Vector2(x, y), label.to_upper(), LABEL_PX, tcol, 0.5)
		if not active:
			# A plain line: a faint rule under it sets it apart from the choices.
			var g := Color(WASH, 0.35)
			GiltDraw.hline(self, Vector2(8, size.y), Vector2(size.x - 8, size.y), g, Color(g, 0.0))
