class_name TablePreview
extends Control
## Customisation's Preview Table: the chosen table full screen, as the board shows it (UIStyle's match
## table with its veil and the field's vignette), with the real empty field laid on it (owner, 10 Dec 2026 b, #34:
## "show an empty field layout and put the cards in the draw zone, rather than randomly on the side"): both sides'
## empty Unit, Trap / Spell and Power zones and their piles (FieldGeo, the match's own geometry and zone drawing),
## each Draw pile a stack of cards in the chosen back. A Close button at the foot. A click anywhere, Close or Esc
## returns to the menu.

## Emitted once the preview is closed (it frees itself).
signal closed

## Cards in each Draw pile (a full deck's stack: as thick as a pile is drawn).
const DRAW_CARDS := 24
## Room kept around the field (px at window scale): the sides and top, and the foot (the Close button's band).
const MARGIN := 28.0
const FOOT := 128.0
## Slots per zone, as on the board (GameBoardView.ZONE_SLOTS).
const ZONE_SLOTS := {"unit": 6, "backrow": 3, "power": 4}

## The field: the empty zones and the piles, each placed at its board rect scaled into the window (field_layout),
## sized rather than scaled so they draw crisp, as the match does (O32).
var field: Control
## Each zone / pile node -> its board-local rect (scale 1).
var _rects: Dictionary = {}
## The field's scale and top-left of the last layout.
var field_k: float = 1.0
var field_origin: Vector2 = Vector2.ZERO
## "side:zone:slot" -> the empty zone's CardWidget (side 1 = the bottom half).
var zones: Dictionary = {}
## [side][zone] -> PileStack.
var piles: Array = [{}, {}]


func _init() -> void:
	name = "TablePreview"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.CONFIRM_DIALOG
	var bg := UIStyle.table_background()
	bg.name = "Table"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := FieldShade.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.rail_x = 1.0e6   # no sidebar here, so no rail shade
	add_child(shade)
	field = Control.new()
	field.name = "Field"
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	_build_field()
	var close_btn := GiltButton.new("Close", "secondary")
	close_btn.name = "Close"
	close_btn.set_meta(Sfx.BUTTON_META, "back")
	close_btn.pressed.connect(close)
	add_child(close_btn)
	resized.connect(func():
		close_btn.size = close_btn.custom_minimum_size
		close_btn.position = Vector2((size.x - close_btn.size.x) / 2.0, size.y - 48.0 - close_btn.size.y).round()
		_layout()
		shade.focus = Rect2(field_origin, FieldGeo.board_rect().size * field_k))


## Fades in over `parent` (full rect).
func open(parent: Node) -> TablePreview:
	parent.add_child(self)
	if not UIStyle.reduce_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.2))
	return self


func close() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("panel_close")
	closed.emit()
	queue_free()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		accept_event()
		close()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## The field's scale and top-left in a `w` x `h` window: the whole board block (FieldGeo.board_rect) as large as
## fits inside MARGIN at the sides and top and FOOT at the foot, centred across the window. {"k", "origin"}.
static func field_layout(w: float, h: float) -> Dictionary:
	var b := FieldGeo.board_rect().size
	var k := maxf(0.1, minf((w - 2.0 * MARGIN) / b.x, (h - MARGIN - FOOT) / b.y))
	var origin := Vector2((w - b.x * k) / 2.0, MARGIN + ((h - MARGIN - FOOT) - b.y * k) / 2.0)
	return {"k": k, "origin": origin.round()}


## Board-local rect `r` (scale 1) in the window at the last layout.
func to_window(r: Rect2) -> Rect2:
	return Rect2(field_origin + r.position * field_k, r.size * field_k)


## Board-local rect (scale 1) of a zone slot on side `side` (1 = the bottom half), as the match places it.
static func zone_rect(side: int, zone: String, slot: int) -> Rect2:
	var mine := side == 1
	match zone:
		"unit": return FieldGeo.unit_rect(mine, slot)
		"backrow": return FieldGeo.trap_rect(mine, slot)
	return FieldGeo.power_rect(mine, GameBoardView.power_cell(side, slot))


# Every empty zone (the match's empty-zone drawing) and pile; _layout places them.
func _build_field() -> void:
	for side in 2:
		for zone in ZONE_SLOTS:
			for slot in ZONE_SLOTS[zone]:
				var z := CardWidget.new()
				z.auto_hover = false
				z.show_tooltip = false
				z.setup(null, Zones.KIND[zone], "")
				z.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_rects[z] = zone_rect(side, zone, slot)
				field.add_child(z)
				zones["%d:%s:%d" % [side, zone, slot]] = z
		for zt in GameBoardView.PILE_ZONES:
			var ps := PileStack.new()
			ps.zone = zt[0]
			ps.title = zt[1]
			ps.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_rects[ps] = FieldGeo.pile_rect(side == 1, zt[0])
			ps.set_pile(DRAW_CARDS if zt[0] == "draw" else 0, false)
			field.add_child(ps)
			piles[side][zt[0]] = ps


func _layout() -> void:
	var l := field_layout(size.x, size.y)
	field_k = float(l["k"])
	field_origin = l["origin"]
	for n in _rects:
		var r := to_window(_rects[n])
		var c := n as Control
		c.position = r.position
		c.size = r.size
